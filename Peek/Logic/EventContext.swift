import Foundation

/// Where and when an event happens. Every date Peek computes is in the event's time zone,
/// so times stay right when the user travels.
nonisolated struct EventContext: Equatable, Sendable {
    var timeZone: TimeZone
    /// The first day, as year, month and day.
    var firstDay: DateComponents
    var dayCount: Int

    init(timeZone: TimeZone = .current, firstDay: DateComponents, dayCount: Int = 1) {
        self.timeZone = timeZone
        self.firstDay = DateComponents(year: firstDay.year, month: firstDay.month, day: firstDay.day)
        self.dayCount = max(1, dayCount)
    }

    /// Starts today in `timeZone`.
    static func today(in timeZone: TimeZone = .current, now: Date = .now) -> EventContext {
        let components = calendar(timeZone).dateComponents([.year, .month, .day], from: now)
        return EventContext(timeZone: timeZone, firstDay: components)
    }

    static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    var calendar: Calendar { Self.calendar(timeZone) }

    /// Midnight at the start of the given day in the event's time zone.
    func startOfDay(_ dayIndex: Int) -> Date? {
        guard let first = calendar.date(from: firstDay) else { return nil }
        return calendar.date(byAdding: .day, value: dayIndex, to: first)
    }

    /// A real instant for a day and a time of day. Uses the calendar, so daylight-saving days are handled.
    func date(dayIndex: Int, minutes: Int) -> Date? {
        guard let day = startOfDay(dayIndex) else { return nil }
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = minutes / 60
        components.minute = minutes % 60
        return calendar.date(from: components)
    }

    /// The event day that matches a printed date, which may be outside the event (negative or past the end).
    func dayIndex(of date: TimeParser.PrintedDate) -> Int? {
        guard let first = calendar.date(from: firstDay) else { return nil }
        let year = date.year ?? firstDay.year
        guard let target = calendar.date(from: DateComponents(year: year, month: date.month, day: date.day)) else { return nil }
        return calendar.dateComponents([.day], from: first, to: target).day
    }

    /// The first event day that falls on a weekday (Sunday = 1).
    func dayIndex(ofWeekday weekday: Int) -> Int? {
        (0..<dayCount).first { index in
            startOfDay(index).map { calendar.component(.weekday, from: $0) == weekday } ?? false
        }
    }

    /// Which event day `date` falls on, or nil if outside the event.
    func dayIndex(containing date: Date) -> Int? {
        (0..<dayCount).first { index in
            guard let start = startOfDay(index), let end = startOfDay(index + 1) else { return false }
            return start <= date && date < end
        }
    }

    /// Guesses the first day and day count from the program text: the first printed date and the highest "Day N".
    /// The user confirms both on the review screen.
    static func guess(from lines: [TextLine], timeZone: TimeZone = .current, now: Date = .now) -> EventContext {
        var context = EventContext.today(in: timeZone, now: now)
        if let printed = lines.lazy.compactMap({ TimeParser.findDate(in: $0.text) }).first {
            let year = printed.year ?? context.firstDay.year
            context.firstDay = DateComponents(year: year, month: printed.month, day: printed.day)
        }
        let probe = EventContext(timeZone: timeZone, firstDay: context.firstDay, dayCount: 14)
        let headingDays = lines.compactMap { line in
            TimeParser.isDayHeading(line.text, context: probe) ? TimeParser.dayIndex(fromPrinted: line.text, context: probe) : nil
        }
        context.dayCount = max(1, min(14, (headingDays.max() ?? 0) + 1))
        return context
    }
}
