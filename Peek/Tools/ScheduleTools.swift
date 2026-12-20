import Foundation
import FoundationModels

/// Finds sessions in the user's confirmed schedule. Swift does the matching and the time math.
nonisolated struct FindSessionsTool: Tool {
    let query: ScheduleQuery
    let log: ToolCallLog

    let name = "findSessions"
    let description = "Finds sessions in the user's confirmed schedule by time window, room or keyword. Leave fields empty to ignore them."

    @Generable
    struct Arguments {
        @Guide(description: "Only sessions starting at or after this time, such as '13:00', '1 pm' or 'now'. Empty for no limit.")
        var after: String?
        @Guide(description: "Only sessions starting before this time, such as '17:00'. Empty for no limit.")
        var before: String?
        @Guide(description: "Part of a room name, such as 'Hall B'. Empty for any room.")
        var room: String?
        @Guide(description: "A topic, title word or speaker name, such as 'design'. Empty for any session.")
        var keyword: String?
        @Guide(description: "The day: 'today', 'tomorrow', 'Day 2' or a weekday. Empty for today.")
        var day: String?
    }

    func call(arguments: Arguments) async throws -> String {
        let found = query.find(after: arguments.after, before: arguments.before, room: arguments.room,
                               keyword: arguments.keyword, day: arguments.day)
        await log.record(name, arguments: "after: \(arguments.after ?? "-"), before: \(arguments.before ?? "-"), room: \(arguments.room ?? "-"), keyword: \(arguments.keyword ?? "-"), day: \(arguments.day ?? "-")",
                         sessionIDs: found.map(\.id))
        guard !found.isEmpty else { return "No sessions match." }
        return found.prefix(12).map(query.describe).joined(separator: "\n")
    }
}

/// Checks which of the given sessions overlap.
nonisolated struct CheckOverlapTool: Tool {
    let query: ScheduleQuery
    let log: ToolCallLog

    let name = "checkOverlap"
    let description = "Checks whether sessions overlap in time. Pass the session ids returned by findSessions."

    @Generable
    struct Arguments {
        @Guide(description: "Session ids from findSessions")
        var sessionIDs: [String]
    }

    func call(arguments: Arguments) async throws -> String {
        let ids = arguments.sessionIDs.compactMap(UUID.init(uuidString:))
        let pairs = query.overlaps(ids: ids)
        await log.record(name, arguments: "\(ids.count) ids", sessionIDs: pairs.flatMap { [$0.0.id, $0.1.id] })
        guard ids.count >= 2 else { return "Give at least two session ids." }
        guard !pairs.isEmpty else { return "None of these sessions overlap." }
        return pairs.map { "\"\($0.0.title)\" overlaps \"\($0.1.title)\"" }.joined(separator: "\n")
    }
}

/// How long until a session starts, or how long it has left.
nonisolated struct TimeUntilTool: Tool {
    let query: ScheduleQuery
    let log: ToolCallLog

    let name = "timeUntil"
    let description = "Says how long until a session starts, or how long is left if it is on now. Pass a session id from findSessions."

    @Generable
    struct Arguments {
        @Guide(description: "A session id from findSessions")
        var sessionID: String
    }

    func call(arguments: Arguments) async throws -> String {
        guard let id = UUID(uuidString: arguments.sessionID), let (session, wait) = query.timeUntil(id: id) else {
            await log.record(name, arguments: arguments.sessionID, sessionIDs: [])
            return "No session has that id."
        }
        await log.record(name, arguments: arguments.sessionID, sessionIDs: [id])
        switch wait {
        case .startsIn(let seconds): return "\"\(session.title)\" starts in \(PeekFormat.duration(seconds))."
        case .onNow(let seconds): return "\"\(session.title)\" is on now and ends in \(PeekFormat.duration(seconds))."
        case .ended: return "\"\(session.title)\" has ended."
        }
    }
}
