import Foundation

/// One starred session, in the small form the widget, App Intents and Live Activity read.
nonisolated struct UpcomingSession: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var title: String
    var room: String
    var start: Date
    var end: Date?
    var eventName: String
    /// The event's time zone, so times show as printed in the program.
    var timeZoneID: String

    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }
}

/// The starred sessions that are not over yet, written by the app into the App Group.
///
/// The widget and the "What's next" intent read this file instead of the app's database,
/// so they never need the database to be unlocked or migrated.
nonisolated struct UpcomingSnapshot: Codable, Sendable, Equatable {
    var generatedAt: Date
    var sessions: [UpcomingSession]

    static let fileName = "upcoming.json"
    /// A session with no printed end is treated as this long, matching `ScheduleLogic`.
    static let assumedDuration: TimeInterval = 30 * 60

    static var fileURL: URL? { SharedConfig.containerURL?.appendingPathComponent(fileName) }

    static func load() -> UpcomingSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(UpcomingSnapshot.self, from: data)
    }

    func save() throws {
        guard let url = Self.fileURL else { return }
        let data = try JSONEncoder().encode(self)
        // Readable after first unlock so the widget can refresh on the Lock Screen.
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// The session happening at `now`, if any.
    func current(at now: Date) -> UpcomingSession? {
        sessions.first { $0.start <= now && now < ($0.end ?? $0.start.addingTimeInterval(Self.assumedDuration)) }
    }

    /// The first session that starts after `now`.
    func next(after now: Date) -> UpcomingSession? {
        sessions.filter { $0.start > now }.min { $0.start < $1.start }
    }
}
