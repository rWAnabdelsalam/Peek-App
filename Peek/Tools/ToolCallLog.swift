import Foundation
import os

/// One tool call made by Ask Peek: what the model asked and which sessions Swift returned.
nonisolated struct ToolCallRecord: Hashable, Sendable {
    var tool: String
    var arguments: String
    var sessionIDs: [UUID]
    var date: Date
}

/// Collects the tool calls of one answer. The sessions shown under an answer come from here, never from the model's text.
actor ToolCallLog {
    private(set) var records: [ToolCallRecord] = []
    private let logger = Logger(subsystem: "Peek", category: "AskPeek")

    func record(_ tool: String, arguments: String, sessionIDs: [UUID]) {
        records.append(ToolCallRecord(tool: tool, arguments: arguments, sessionIDs: sessionIDs, date: .now))
        #if DEBUG
        // Debug builds only, and the arguments stay private in the system log.
        logger.debug("Tool \(tool, privacy: .public) args \(arguments, privacy: .private) -> \(sessionIDs.count) sessions")
        #endif
    }

    /// Every session the tools returned, in first-seen order.
    var sessionIDs: [UUID] {
        var seen = Set<UUID>()
        return records.flatMap(\.sessionIDs).filter { seen.insert($0).inserted }
    }
}

#if DEBUG
/// Recent Ask Peek tool calls, kept in memory for the debug screen and README screenshots.
@MainActor
enum ToolCallHistory {
    static var recent: [(question: String, records: [ToolCallRecord])] = []
    static func add(question: String, records: [ToolCallRecord]) {
        recent.insert((question, records), at: 0)
        recent = Array(recent.prefix(20))
    }
}
#endif
