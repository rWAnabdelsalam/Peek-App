import SwiftUI
import WidgetKit

struct NextSessionEntry: TimelineEntry {
    let date: Date
    /// The session on now, if any.
    let current: UpcomingSession?
    let next: UpcomingSession?
    let following: UpcomingSession?
}

/// Builds entries from the snapshot the app writes into the App Group: one at each session start and end,
/// so the widget moves on without the app running.
struct NextSessionProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextSessionEntry {
        NextSessionEntry(date: .now, current: nil, next: Self.example, following: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextSessionEntry) -> Void) {
        let snapshot = UpcomingSnapshot.load()
        completion(context.isPreview && snapshot == nil ? placeholder(in: context) : Self.entry(snapshot, at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextSessionEntry>) -> Void) {
        let snapshot = UpcomingSnapshot.load()
        let now = Date.now
        var dates = [now]
        for session in snapshot?.sessions ?? [] {
            dates.append(session.start)
            dates.append(session.end ?? session.start.addingTimeInterval(UpcomingSnapshot.assumedDuration))
        }
        let entries = Set(dates.filter { $0 >= now }).sorted().prefix(30).map { Self.entry(snapshot, at: $0) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    static func entry(_ snapshot: UpcomingSnapshot?, at date: Date) -> NextSessionEntry {
        let upcoming = snapshot?.sessions.filter { $0.start > date }.sorted { $0.start < $1.start } ?? []
        return NextSessionEntry(date: date, current: snapshot?.current(at: date),
                                next: upcoming.first, following: upcoming.dropFirst().first)
    }

    static let example = UpcomingSession(id: UUID(), title: "Opening keynote", room: "Main Hall",
                                         start: .now.addingTimeInterval(8 * 60), end: nil, eventName: "Design Week",
                                         timeZoneID: TimeZone.current.identifier)
}

struct NextSessionWidgetView: View {
    let entry: NextSessionEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let session = entry.current ?? entry.next {
                if family == .systemMedium {
                    HStack(alignment: .top, spacing: 16) {
                        block(session, isNow: entry.current != nil)
                        if let other = entry.current != nil ? entry.next : entry.following {
                            Divider().overlay(.white.opacity(0.4))
                            block(other, isNow: false, compact: true)
                        }
                    }
                } else {
                    block(session, isNow: entry.current != nil)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "star").font(.title2)
                    Text("Star sessions in Peek to see what's next.").font(.footnote.weight(.semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { Color("WidgetBackground") }
    }

    private func block(_ session: UpcomingSession, isNow: Bool, compact: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(isNow ? "Now" : "Next", systemImage: isNow ? "dot.radiowaves.left.and.right" : "door.left.hand.open")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color("BrandYellow"))
            Text(session.start, format: .dateTime.hour().minute())
                .font(.system(compact ? .title3 : .title2, design: .rounded).weight(.bold).monospacedDigit())
                .environment(\.timeZone, session.timeZone)
            Text(session.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
            if !session.room.isEmpty {
                Label(session.room, systemImage: "mappin.and.ellipse").font(.caption).lineLimit(1)
            }
            Spacer(minLength: 0)
            if isNow {
                Text("On now").font(.caption2.weight(.semibold))
            } else {
                Text(session.start, style: .relative)
                    .font(.caption2.weight(.semibold).monospacedDigit())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

struct NextSessionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextSession", provider: NextSessionProvider()) { entry in
            NextSessionWidgetView(entry: entry)
        }
        .configurationDisplayName("Next Session")
        .description("Your next starred session, its room and a countdown.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemMedium) {
    NextSessionWidget()
} timeline: {
    NextSessionEntry(date: .now, current: nil, next: NextSessionProvider.example, following: NextSessionProvider.example)
}
