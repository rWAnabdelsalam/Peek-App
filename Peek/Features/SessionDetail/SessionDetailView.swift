import SwiftData
import SwiftUI

/// One session as a ticket: title and countdown on top, the facts under the tear line,
/// and the program's own words at the bottom, where a ticket has its barcode.
struct SessionDetailView: View {
    let session: Session
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var timeZone: TimeZone { session.event?.timeZone ?? .current }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    ticket(now: timeline.date)
                }
                .compositingGroup()
        .shadow(color: .black.opacity(0.18), radius: 24, y: 12)

                Button {
                    services.toggleStar(session, context: modelContext)
                } label: {
                    Text(session.isStarred ? "In your plan" : "Add to my plan")
                        .contentTransition(.opacity)
                }
                .buttonStyle(PillButtonStyle(systemImage: session.isStarred ? "star.fill" : "star",
                                             tint: session.isStarred ? .white : .brandYellow))
                .animation(PeekMotion.animation(reduceMotion), value: session.isStarred)
                .sensoryFeedback(.selection, trigger: session.isStarred)
                .accessibilityLabel(session.isStarred ? Text("Remove star from \(session.title)") : Text("Star \(session.title)"))
            }
            .padding(PeekMetrics.padding)
            .padding(.bottom, 24)
        }
        .background(PeekBackdrop().ignoresSafeArea())
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ticket(now: Date) -> some View {
        let phase = ScheduleLogic.phase(of: session.scheduleItem, at: now)
        let until = PeekFormat.until(session.start, end: session.end, now: now)
        return Ticket {
            VStack(alignment: .leading, spacing: 12) {
                switch phase {
                case .ongoing:
                    StatusLabel(title: "On now", systemImage: "dot.radiowaves.left.and.right", tint: .brandYellow, filled: true)
                case .upcoming:
                    StatusLabel(title: "Coming up", systemImage: "door.left.hand.open", tint: .brandBlue)
                case .past:
                    StatusLabel(title: "Ended", systemImage: "checkmark.circle", tint: .secondary)
                }
                Text(session.title)
                    .font(PeekFont.heroTitle)
                    .fixedSize(horizontal: false, vertical: true)
                if !until.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(phase == .ongoing ? "Ends in" : "Starts in")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(verbatim: until)
                            .font(PeekFont.bigTime)
                            .foregroundStyle(Color.brandBlue)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText(countsDown: true))
                            .animation(PeekMotion.animation(reduceMotion), value: until)
                    }
                }
            }
        } bottom: {
            VStack(alignment: .leading, spacing: 18) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 16) {
                    GridRow {
                        LabeledValue(label: "Day", value: PeekFormat.day(session.start, in: timeZone))
                        LabeledValue(label: "Time", value: PeekFormat.timeRange(session.start, session.end, in: timeZone))
                    }
                    GridRow {
                        LabeledValue(label: "Room", value: session.room.isEmpty ? "—" : session.room)
                        if let track = session.track {
                            LabeledValue(label: "Track", value: track)
                        }
                    }
                }
                if !session.speakers.isEmpty {
                    LabeledValue(label: "Speakers", value: session.speakers.joined(separator: ", "))
                }
                if let details = session.details, !details.isEmpty {
                    Text(details).font(.body)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Label("As printed in the program", systemImage: "text.quote")
                        .labelStyle(TightLabelStyle())
                        .font(PeekFont.label)
                        .foregroundStyle(.secondary)
                    Text(verbatim: session.sourceText)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.paper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        if let session = PreviewData.session { SessionDetailView(session: session) }
    }
    .previewEnvironment()
}
#endif
