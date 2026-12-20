import SwiftData
import SwiftUI

/// Offers the Live Activity when there's a starred session coming up today. It never starts by itself:
/// iOS only lets Peek start it while open, from a Shortcut, or at a time the user schedules.
struct LiveActivityBanner: View {
    let now: Date
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @State private var running = false
    @State private var message: String?

    private var snapshot: UpcomingSnapshot { SnapshotBuilder.make(from: modelContext, now: now) }

    var body: some View {
        let snapshot = snapshot
        let next = snapshot.current(at: now) ?? snapshot.next(after: now)
        if services.liveActivity.isEnabled, let next, next.start.timeIntervalSince(now) < 12 * 3600 {
            VStack(alignment: .leading, spacing: 10) {
                Label(running ? "Your next session is on the Lock Screen" : "Keep your next session on the Lock Screen",
                      systemImage: "lock.rectangle.on.rectangle")
                    .font(.headline)
                if !running {
                    Text("Peek updates it whenever you open the app.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ViewThatFits(in: .horizontal) {
                    HStack { buttons(snapshot: snapshot, next: next) }
                    VStack(alignment: .leading) { buttons(snapshot: snapshot, next: next) }
                }
                if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
            }
            .peekCard()
            .onAppear { running = services.liveActivity.isRunning }
        }
    }

    @ViewBuilder
    private func buttons(snapshot: UpcomingSnapshot, next: UpcomingSession) -> some View {
        if running {
            Button("Stop") {
                Task { await services.liveActivity.endAll(); running = false }
            }
            .buttonStyle(.glass)
        } else {
            Button("Show Now") {
                Task {
                    do {
                        try await services.liveActivity.start(snapshot: snapshot, now: now)
                        running = true
                    } catch {
                        message = error.localizedDescription
                    }
                }
            }
            .buttonStyle(.glassProminent)
            let scheduled = next.start.addingTimeInterval(-30 * 60)
            if scheduled > now.addingTimeInterval(60) {
                Button("Start 30 min Before") {
                    do {
                        try services.liveActivity.schedule(snapshot: snapshot, at: scheduled)
                        message = String(localized: "It will appear at \(PeekFormat.time(scheduled, in: next.timeZone)).")
                    } catch {
                        message = error.localizedDescription
                    }
                }
                .buttonStyle(.glass)
            }
        }
    }
}
