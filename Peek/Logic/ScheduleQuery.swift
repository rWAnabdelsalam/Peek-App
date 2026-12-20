import Foundation

/// A session as Ask Peek's tools see it.
nonisolated struct QuerySession: Hashable, Sendable, Identifiable {
    var id: UUID
    var title: String
    var start: Date
    var end: Date?
    var room: String
    var speakers: [String]
    var track: String?
    var isStarred: Bool

    var item: ScheduleItem { ScheduleItem(id: id, start: start, end: end) }
}

/// The time math behind Ask Peek's tools. The model asks; Swift answers from the confirmed schedule.
nonisolated struct ScheduleQuery: Sendable {
    var sessions: [QuerySession]
    var context: EventContext
    var now: Date

    /// Which event day a question means: "today", "tomorrow", "Day 2", a weekday or date; else today if the event is on, else day 1.
    func dayIndex(_ printed: String?) -> Int {
        let today = context.dayIndex(containing: now)
        if let printed = printed?.lowercased().trimmingCharacters(in: .whitespaces), !printed.isEmpty {
            if printed == "today" || printed == "اليوم" { return today ?? 0 }
            if printed == "tomorrow" || printed == "غدا" || printed == "بكرة" { return (today ?? -1) + 1 }
            if let index = TimeParser.dayIndex(fromPrinted: printed, context: context) { return index }
        }
        return today ?? 0
    }

    /// "13:00", "1 pm", "now" → a date on `day`. Nil if not a time.
    func resolve(_ time: String?, day: Int) -> Date? {
        guard let time = time?.trimmingCharacters(in: .whitespaces), !time.isEmpty else { return nil }
        if time.lowercased() == "now" || time == "الآن" { return now }
        // The model may pass a bare hour ("2"); read it as 2:00.
        let bareHour = Int(TimeParser.normalizeDigits(time)).flatMap { (0...23).contains($0) ? "\($0):00" : nil }
        guard let clock = TimeParser.parseTime(bareHour ?? time) else { return nil }
        // "after 2" at an event means 14:00: hours 1–7 without AM/PM are read as afternoon.
        let minutes = clock.isAmbiguous ? clock.minutes + 720 : clock.minutes
        return context.date(dayIndex: day, minutes: minutes)
    }

    /// Sessions starting in the window that match room and keyword. With no window, sessions still reachable from now.
    func find(after: String?, before: String?, room: String?, keyword: String?, day: String?) -> [QuerySession] {
        let dayIndex = dayIndex(day)
        let lower = resolve(after, day: dayIndex)
        let upper = resolve(before, day: dayIndex)
        let dayStart = context.startOfDay(dayIndex)
        let dayEnd = context.startOfDay(dayIndex + 1)
        let roomNeedle = room.map(TimeParser.normalizeForMatching).flatMap { $0.isEmpty ? nil : $0 }
        let keywordNeedle = keyword.map(TimeParser.normalizeForMatching).flatMap { $0.isEmpty ? nil : $0 }
        let explicitDay = day.map { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? false

        return sessions.filter { session in
            if let lower, session.start < lower { return false }
            if let upper, session.start >= upper { return false }
            if lower == nil && upper == nil && !explicitDay && !ScheduleLogic.isReachable(session.item, at: now) { return false }
            if (lower != nil || upper != nil || explicitDay), let dayStart, let dayEnd, !(dayStart..<dayEnd).contains(session.start) { return false }
            if let roomNeedle, !TimeParser.normalizeForMatching(session.room).contains(roomNeedle) { return false }
            if let keywordNeedle {
                let haystack = TimeParser.normalizeForMatching(([session.title, session.track ?? ""] + session.speakers).joined(separator: " "))
                let words = keywordNeedle.split(separator: " ").filter { $0.count >= 3 }
                guard haystack.contains(keywordNeedle) || (!words.isEmpty && words.allSatisfy { haystack.contains($0) }) else { return false }
            }
            return true
        }
        .sorted { $0.start < $1.start }
    }

    /// Pairs of the given sessions that overlap.
    func overlaps(ids: [UUID]) -> [(QuerySession, QuerySession)] {
        let chosen = sessions.filter { ids.contains($0.id) }
        let byID = Dictionary(uniqueKeysWithValues: chosen.map { ($0.id, $0) })
        var pairs: [(QuerySession, QuerySession)] = []
        for (id, others) in ScheduleLogic.overlaps(chosen.map(\.item)) {
            for other in others where id.uuidString < other.uuidString {
                if let a = byID[id], let b = byID[other] { pairs.append((a, b)) }
            }
        }
        return pairs.sorted { $0.0.start < $1.0.start }
    }

    enum Wait: Equatable, Sendable {
        case startsIn(TimeInterval)
        case onNow(endsIn: TimeInterval)
        case ended
    }

    func timeUntil(id: UUID) -> (QuerySession, Wait)? {
        guard let session = sessions.first(where: { $0.id == id }) else { return nil }
        switch ScheduleLogic.phase(of: session.item, at: now) {
        case .upcoming: return (session, .startsIn(session.start.timeIntervalSince(now)))
        case .ongoing: return (session, .onNow(endsIn: ScheduleLogic.effectiveEnd(session.item).timeIntervalSince(now)))
        case .past: return (session, .ended)
        }
    }

    /// One line per session for the model: an ID to refer back to, then facts computed in Swift.
    func describe(_ session: QuerySession) -> String {
        var parts = ["id: \(session.id.uuidString)", "title: \(session.title)",
                     "time: \(PeekFormat.timeRange(session.start, session.end, in: context.timeZone))"]
        if let day = context.dayIndex(containing: session.start) { parts.append("day: \(day + 1)") }
        if !session.room.isEmpty { parts.append("room: \(session.room)") }
        if !session.speakers.isEmpty { parts.append("speakers: \(session.speakers.joined(separator: ", "))") }
        if session.isStarred { parts.append("starred") }
        return parts.joined(separator: "; ")
    }
}
