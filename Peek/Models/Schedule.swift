import Foundation
import SwiftData

/// A confirmed event. Only schedule data is stored: no personal data.
@Model
final class Event {
    @Attribute(.unique) var id: UUID
    var name: String
    var timeZoneID: String
    var firstYear: Int
    var firstMonth: Int
    var firstDay: Int
    var dayCount: Int
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \Session.event) var sessions: [Session] = []

    init(id: UUID = UUID(), name: String, context: EventContext, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.timeZoneID = context.timeZone.identifier
        self.firstYear = context.firstDay.year ?? 2026
        self.firstMonth = context.firstDay.month ?? 1
        self.firstDay = context.firstDay.day ?? 1
        self.dayCount = context.dayCount
        self.createdAt = createdAt
    }

    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    var context: EventContext {
        EventContext(timeZone: timeZone, firstDay: DateComponents(year: firstYear, month: firstMonth, day: firstDay), dayCount: dayCount)
    }

    var sortedSessions: [Session] { sessions.sorted { ($0.start, $0.title) < ($1.start, $1.title) } }
}

/// A confirmed session.
@Model
final class Session {
    @Attribute(.unique) var id: UUID
    var title: String
    var start: Date
    var end: Date?
    var room: String
    var speakers: [String]
    var track: String?
    var details: String?
    /// The program lines the session came from, shown one tap away.
    var sourceText: String
    var isStarred: Bool
    var event: Event?

    init(id: UUID = UUID(), title: String, start: Date, end: Date?, room: String, speakers: [String] = [],
         track: String? = nil, details: String? = nil, sourceText: String, isStarred: Bool = false) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.room = room
        self.speakers = speakers
        self.track = track
        self.details = details
        self.sourceText = sourceText
        self.isStarred = isStarred
    }

    var scheduleItem: ScheduleItem { ScheduleItem(id: id, start: start, end: end) }
}
