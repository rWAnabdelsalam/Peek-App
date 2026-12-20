import SwiftUI
import WidgetKit

struct NextSessionEntry: TimelineEntry {
    let date: Date
    let session: UpcomingSession?
}

struct NextSessionProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextSessionEntry { NextSessionEntry(date: .now, session: nil) }
    func getSnapshot(in context: Context, completion: @escaping (NextSessionEntry) -> Void) {
        completion(NextSessionEntry(date: .now, session: UpcomingSnapshot.load()?.next(after: .now)))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<NextSessionEntry>) -> Void) {
        completion(Timeline(entries: [NextSessionEntry(date: .now, session: UpcomingSnapshot.load()?.next(after: .now))], policy: .never))
    }
}

struct NextSessionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextSession", provider: NextSessionProvider()) { entry in
            Text(entry.session?.title ?? "No starred sessions")
                .containerBackground(Color("WidgetBackground"), for: .widget)
        }
        .configurationDisplayName("Next Session")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
