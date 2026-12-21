import Foundation

/// The expected sessions for one evaluation sample, written by hand.
nonisolated struct GroundTruth: Codable, Sendable {
    struct Expected: Codable, Sendable {
        var title: String
        /// 1-based event day.
        var day: Int
        /// "HH:mm", 24-hour.
        var start: String
        var room: String?
    }

    var firstDay: String
    var dayCount: Int
    var timeZone: String?
    var sessions: [Expected]

    var context: EventContext? {
        let zone = timeZone.flatMap(TimeZone.init(identifier:)) ?? .current
        let info = PeekFile.EventInfo(name: "", timeZone: zone.identifier, firstDay: firstDay, dayCount: dayCount)
        return PeekFileCodec.context(for: info, timeZone: zone)
    }
}

/// One row of the evaluation report. Counts only; nothing is filled in by hand.
nonisolated struct EvalResult: Sendable, Identifiable {
    var id: String { sample }
    var sample: String
    /// What kind of file the program was: "pdf", "image" or "text".
    var input: String
    var sessionsFound: Int
    /// Nil when the sample has no ground truth.
    var expected: Int?
    var matched: Int?
    var checkThis: Int
    var conflicts: Int
    var rejected: Int
    /// Found sessions that match no expected session and carry no "Check this" or conflict flag:
    /// the errors a user would not be warned about. Nil when the sample has no ground truth.
    var wrongUnflagged: Int?
    var firstTryValid: Bool
    var retried: Bool
    var seconds: Double
    var error: String?
}

nonisolated enum EvalScoring {
    /// A found session matches an expected one when the title matches (normalized, either contains the other),
    /// and the day, start time and (if given) room are the same.
    static func matches(_ draft: SessionDraft, _ expected: GroundTruth.Expected) -> Bool {
        let a = TimeParser.normalizeForMatching(draft.title), b = TimeParser.normalizeForMatching(expected.title)
        guard !a.isEmpty, !b.isEmpty, a.contains(b) || b.contains(a) else { return false }
        guard draft.dayIndex == expected.day - 1, let start = TimeParser.parseTime(expected.start),
              draft.startMinutes == start.minutes else { return false }
        if let room = expected.room, !room.isEmpty {
            let chosen = draft.room ?? draft.roomOptions.first ?? ""
            return TimeParser.normalizeForMatching(chosen) == TimeParser.normalizeForMatching(room)
                || draft.roomOptions.contains { TimeParser.normalizeForMatching($0) == TimeParser.normalizeForMatching(room) }
        }
        return true
    }

    /// Number of expected sessions matched, each found session used at most once.
    static func matchedCount(found: [SessionDraft], expected: [GroundTruth.Expected]) -> Int {
        found.count - unmatched(found: found, expected: expected).count
    }

    /// Found sessions left over after matching each expected session to at most one found session.
    static func unmatched(found: [SessionDraft], expected: [GroundTruth.Expected]) -> [SessionDraft] {
        var unused = found
        for item in expected {
            if let index = unused.firstIndex(where: { matches($0, item) }) { unused.remove(at: index) }
        }
        return unused
    }

    /// Wrong sessions the user would not be warned about: unmatched and shown as ready.
    static func wrongUnflaggedCount(found: [SessionDraft], expected: [GroundTruth.Expected]) -> Int {
        unmatched(found: found, expected: expected).filter { $0.status == .ready }.count
    }
}

/// Minimal CSV writing with quoting.
nonisolated enum CSV {
    static func field(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func make(header: [String], rows: [[String]]) -> String {
        ([header] + rows).map { $0.map(field).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    static func evaluation(_ results: [EvalResult]) -> String {
        make(header: ["sample", "input", "sessions_in_program", "sessions_found", "matched", "check_this", "conflicts",
                      "rejected_by_swift", "wrong_unflagged", "first_try_valid", "retried", "seconds", "error"],
             rows: results.map { r in
                 [r.sample, r.input, r.expected.map(String.init) ?? "", "\(r.sessionsFound)", r.matched.map(String.init) ?? "",
                  "\(r.checkThis)", "\(r.conflicts)", "\(r.rejected)", r.wrongUnflagged.map(String.init) ?? "",
                  r.firstTryValid ? "yes" : "no", r.retried ? "yes" : "no",
                  String(format: "%.2f", r.seconds), r.error ?? ""]
             })
    }
}

/// One timed task in the user test: "find your next session" with the PDF or with Peek.
nonisolated struct UserTestTrial: Codable, Sendable, Identifiable, Hashable {
    enum Condition: String, Codable, Sendable, CaseIterable { case pdf, peek }
    var id = UUID()
    var participant: String
    var condition: Condition
    var seconds: Double
    var date: Date

    static func csv(_ trials: [UserTestTrial]) -> String {
        CSV.make(header: ["participant", "condition", "seconds", "date"],
                 rows: trials.map { [$0.participant, $0.condition.rawValue, String(format: "%.2f", $0.seconds),
                                     ISO8601DateFormatter().string(from: $0.date)] })
    }
}
