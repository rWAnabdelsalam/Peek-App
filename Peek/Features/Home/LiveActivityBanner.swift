import SwiftData
import SwiftUI

/// Offers the Live Activity for your next starred session. It never starts by itself:
/// iOS only lets Peek start it while open, from a Shortcut, or at a time the user schedules.
struct LiveActivityBanner: View {
    let now: Date
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var running = false
    @State private var message: String?

    private var snapshot: UpcomingSnapshot { SnapshotBuilder.make(from: modelContext, now: now) }

    var body: some View {
        let snapshot = snapshot
        let next = snapshot.current(at: now) ?? snapshot.next(after: now)
        if services.liveActivity.isEnabled, let next, next.start.timeIntervalSince(now) < 12 * 3600 {
            VStack(alignment: .leading, spacing: 10) {
                if running {
                    Button {
                        Task {
                            await services.liveActivity.endAll()
                            withAnimation(PeekMotion.animation(reduceMotion)) { running = false }
                        }
                    } label: {
                        pillText("On your Lock Screen", detail: Text("Tap to remove"))
                    }
                    .buttonStyle(PillButtonStyle(systemImage: "checkmark", tint: .white))
                } else {
                    Button {
                        Task {
                            do {
                                try await services.liveActivity.start(snapshot: snapshot, now: now)
                                withAnimation(PeekMotion.animation(reduceMotion)) { running = true }
                            } catch {
                                message = error.localizedDescription
                            }
                        }
                    } label: {
                        pillText("Show on Lock Screen", detail: Text(verbatim: next.title))
                    }
                    .buttonStyle(PillButtonStyle(systemImage: "lock.fill"))
                    let scheduled = next.start.addingTimeInterval(-30 * 60)
                    if scheduled > now.addingTimeInterval(60) {
                        Button("Or start it 30 min before") {
                            do {
                                try services.liveActivity.schedule(snapshot: snapshot, at: scheduled)
                                message = String(localized: "It will appear at \(PeekFormat.time(scheduled, in: next.timeZone)).")
                            } catch {
                                message = error.localizedDescription
                            }
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                    }
                }
                if let message {
                    Text(message).font(.footnote).foregroundStyle(.white.opacity(0.85)).padding(.horizontal, 8)
                }
            }
            .onAppear { running = services.liveActivity.isRunning }
        }
    }

    private func pillText(_ title: LocalizedStringKey, detail: Text) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
            detail.font(.caption).opacity(0.65).lineLimit(1)
        }
    }
}
