import Foundation

/// Checks the model's output against the program text and turns it into review drafts.
///
/// The model only reads. Every decision here is made in Swift: a session must cite real lines,
/// its title and start time must appear in those lines, rooms and speakers not in the text are dropped,
/// and anything uncertain becomes a "Check this" issue or a conflict for the user.
nonisolated struct ExtractionValidator {
    var lines: [TextLine]
    var context: EventContext

    /// Sessions longer than this are flagged.
    static let maxDurationMinutes = 12 * 60
    /// Words that split one printed room field into several rooms.
    private static let roomSplitters = [" / ", "/", " or ", " أو ", " او ", ";", " & "]

    private var lineByIndex: [Int: TextLine] { Dictionary(lines.map { ($0.index, $0) }, uniquingKeysWith: { a, _ in a }) }

    func validate(_ raw: RawSession) -> Result<SessionDraft, Rejection> {
        let title = raw.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return .failure(.emptyTitle) }
        let indices = Array(Set(raw.sourceLineIndices)).sorted()
        guard !indices.isEmpty else { return .failure(.noSourceLines(title: title)) }
        let byIndex = lineByIndex
        var source: [TextLine] = []
        for index in indices {
            guard let line = byIndex[index] else { return .failure(.sourceLineMissing(title: title, index: index)) }
            source.append(line)
        }
        if source.contains(where: { InjectionGuard.isSuspicious($0.text) }) {
            return .failure(.suspiciousSource(title: title))
        }
        let sourceText = source.map(\.text).joined(separator: "\n")
        let normalizedSource = TimeParser.normalizeForMatching(sourceText)

        guard Self.appears(title, in: normalizedSource) else { return .failure(.titleNotInSource(title: title)) }

        // Times: the start must be printed in the cited lines. Swift reads the actual values from the source.
        let sourceTimes = TimeParser.findTimes(in: sourceText)
        guard let printedStart = TimeParser.parseTime(raw.startTime),
              var start = sourceTimes.first(where: { $0.minutes % 720 == printedStart.minutes % 720 }) else {
            return .failure(.startTimeNotInSource(title: title, time: raw.startTime))
        }
        var issues: [ReviewIssue] = []
        var end: TimeParser.ClockTime?
        if let range = source.lazy.compactMap({ TimeParser.findRange(in: $0.text) }).first(where: { $0.start.minutes % 720 == start.minutes % 720 }) {
            start = range.start
            end = range.end
        }
        if let printedEnd = raw.endTime.flatMap(TimeParser.parseTime) {
            if let match = sourceTimes.first(where: { $0.minutes % 720 == printedEnd.minutes % 720 }) {
                if end == nil { end = match }
            } else {
                issues.append(.endNotInSource)
            }
        }
        if !start.hadMeridiem, printedStart.hadMeridiem { start.minutes = printedStart.minutes; start.hadMeridiem = true }
        if start.isAmbiguous { issues.append(.ambiguousMeridiem) }

        // More than one start time printed for this session (not counting the end) is a conflict.
        var startOptions = [start.minutes]
        for time in sourceTimes where time.minutes % 720 != start.minutes % 720 && time.minutes % 720 != (end?.minutes ?? -1) % 720 {
            if !startOptions.contains(time.minutes) { startOptions.append(time.minutes) }
        }
        if startOptions.count > 1 { issues.append(.multipleTimes) }

        if let end {
            if end.minutes <= start.minutes { issues.append(.endBeforeStart) }
            else if end.minutes - start.minutes > Self.maxDurationMinutes { issues.append(.tooLong) }
        }

        // Rooms and speakers must be in the text. Never invent them. They may be printed on the lines under
        // the cited ones (time, title, then room), up to the next line with a time or a day heading.
        let nearby = TimeParser.normalizeForMatching(sourceText + "\n" + linesBelow(indices.last ?? 0).map(\.text).joined(separator: "\n"))
        var rooms: [String] = []
        for field in raw.rooms {
            for room in Self.split(field) {
                if Self.appears(room, in: nearby) {
                    if !rooms.contains(where: { TimeParser.normalizeForMatching($0) == TimeParser.normalizeForMatching(room) }) {
                        rooms.append(room)
                    }
                } else {
                    issues.append(.roomNotInSource(room))
                }
            }
        }
        if rooms.count > 1 { issues.append(.multipleRooms) }
        var speakers: [String] = []
        for speaker in raw.speakers.map({ $0.trimmingCharacters(in: .whitespaces) }) where !speaker.isEmpty {
            if Self.appears(speaker, in: nearby) { speakers.append(speaker) } else { issues.append(.speakerNotInSource(speaker)) }
        }
        let track = raw.track.flatMap { Self.appears($0, in: nearby) ? $0 : nil }

        // Day: printed by the model, else the nearest heading above the session, else the only day.
        var dayIndex = raw.day.flatMap { TimeParser.dayIndex(fromPrinted: $0, context: context) }
        if dayIndex == nil, let first = indices.first { dayIndex = headingDay(before: first) }
        if dayIndex == nil, context.dayCount == 1 { dayIndex = 0 }
        if let day = dayIndex {
            if !(0..<context.dayCount).contains(day) { issues.append(.outsideEventDates) }
        } else {
            issues.append(.unknownDay)
        }

        if source.contains(where: { $0.confidence < ConfidencePolicy.checkThreshold }) { issues.append(.lowConfidence) }

        return .success(SessionDraft(
            title: title, dayIndex: dayIndex, startMinutes: start.minutes, endMinutes: end?.minutes,
            roomOptions: rooms, room: rooms.count == 1 ? rooms[0] : nil, startOptions: startOptions,
            speakers: speakers, track: track, sourceLineIndices: indices, sourceText: sourceText, issues: issues
        ))
    }

    /// Up to two lines right after `lineIndex` that belong to the same session: no time, not a day heading.
    func linesBelow(_ lineIndex: Int) -> [TextLine] {
        var result: [TextLine] = []
        for line in lines where line.index > lineIndex {
            if result.count == 2 || !TimeParser.findTimes(in: line.text).isEmpty || TimeParser.isDayHeading(line.text, context: context) { break }
            result.append(line)
        }
        return result
    }

    /// The day of the closest heading line above `lineIndex`.
    func headingDay(before lineIndex: Int) -> Int? {
        lines.filter { $0.index <= lineIndex }
            .reversed()
            .first { TimeParser.isDayHeading($0.text, context: context) }
            .flatMap { TimeParser.dayIndex(fromPrinted: $0.text, context: context) }
    }

    /// True if `text` is in the normalized source, or at least 70% of its words are.
    static func appears(_ text: String, in normalizedSource: String) -> Bool {
        let needle = TimeParser.normalizeForMatching(text)
        guard !needle.isEmpty else { return false }
        if normalizedSource.contains(needle) { return true }
        let sourceWords = Set(normalizedSource.split(separator: " ").map(String.init))
        let words = needle.split(separator: " ").map(String.init).filter { $0.count >= 2 }
        guard words.count >= 2 else { return false }
        let found = words.filter { sourceWords.contains($0) }.count
        return Double(found) / Double(words.count) >= 0.7
    }

    private static func split(_ field: String) -> [String] {
        var parts = [field]
        for splitter in roomSplitters {
            parts = parts.flatMap { $0.components(separatedBy: splitter) }
        }
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

/// Merges sessions found in different chunks and removes duplicates.
nonisolated enum SessionMerger {
    static func merge(_ drafts: [SessionDraft]) -> [SessionDraft] {
        var result: [SessionDraft] = []
        for draft in drafts {
            if let existing = result.firstIndex(where: { isDuplicate($0, draft) }) {
                if draft.issues.count < result[existing].issues.count { result[existing] = draft }
            } else {
                result.append(draft)
            }
        }
        return result.sorted {
            ($0.dayIndex ?? Int.max, $0.startMinutes, $0.sourceLineIndices.first ?? 0) <
            ($1.dayIndex ?? Int.max, $1.startMinutes, $1.sourceLineIndices.first ?? 0)
        }
    }

    static func isDuplicate(_ a: SessionDraft, _ b: SessionDraft) -> Bool {
        if a.sourceLineIndices == b.sourceLineIndices { return true }
        return a.dayIndex == b.dayIndex && a.startMinutes == b.startMinutes
            && TimeParser.normalizeForMatching(a.title) == TimeParser.normalizeForMatching(b.title)
    }
}

/// Splits long programs into pieces that fit the on-device model's context.
nonisolated enum Chunker {
    /// About 1,000 tokens of program text, leaving room for instructions and the answer in a 4,096-token context.
    static let defaultBudget = 2_800

    static func chunks(_ lines: [TextLine], budget: Int = defaultBudget) -> [[TextLine]] {
        var chunks: [[TextLine]] = []
        var current: [TextLine] = []
        var size = 0
        for line in lines {
            let cost = line.text.count + 8
            let pageBreak = current.last.map { $0.page != line.page } ?? false
            if !current.isEmpty && (size + cost > budget || (pageBreak && size > budget / 2)) {
                chunks.append(current)
                current = []
                size = 0
            }
            current.append(line)
            size += cost
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    /// The text the model sees: each line prefixed with its number in brackets.
    static func prompt(for lines: [TextLine]) -> String {
        lines.map { "[\($0.index)] \($0.text)" }.joined(separator: "\n")
    }
}
