import Foundation

/// Formats times in the event's time zone, so the schedule is right wherever the user is.
nonisolated enum PeekFormat {
    /// The user's locale with Western digits. Programs print times as 9:30, so Arabic screens use the same digits
    /// instead of mixing ٩:٣٠ with the program's own text.
    static var locale: Locale {
        var components = Locale.Components(locale: .current)
        components.numberingSystem = "latn"
        return Locale(components: components)
    }

    static func time(_ date: Date, in timeZone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
    }

    /// "Cairo" style names instead of "Africa/Cairo".
    static func timeZoneName(_ timeZone: TimeZone) -> String {
        timeZone.localizedName(for: .generic, locale: .current) ?? timeZone.identifier
    }

    /// Uses the system's interval format so ranges read correctly in right-to-left languages.
    static func timeRange(_ start: Date, _ end: Date?, in timeZone: TimeZone) -> String {
        guard let end, end > start else { return time(start, in: timeZone) }
        return (start..<end).formatted(Date.IntervalFormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
    }

    static func day(_ date: Date, in timeZone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(locale: locale, timeZone: timeZone).weekday(.abbreviated).day().month(.abbreviated))
    }

    /// A range of minutes after midnight, for drafts.
    static func minutesRange(_ start: Int, _ end: Int?) -> String {
        let from = Date(timeIntervalSince1970: TimeInterval(start * 60))
        return timeRange(from, end.map { Date(timeIntervalSince1970: TimeInterval($0 * 60)) }, in: .gmt)
    }

    /// "8 min", "1 hr, 5 min". Rounded up to the minute so it never says 0 before a start.
    static func duration(_ interval: TimeInterval) -> String {
        let minutes = max(1, Int((interval / 60).rounded(.up)))
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated).locale(locale))
    }

    /// Minutes after midnight as a time, for drafts that aren't dates yet.
    static func minutes(_ minutes: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(minutes * 60))
        return time(date, in: .gmt)
    }

    /// "in 8 min" / "started 3 min ago" for a session, as a sentence.
    /// Just the amount, for big countdowns: "8 min".
    static func until(_ start: Date, end: Date?, now: Date) -> String {
        if now < start { return duration(start.timeIntervalSince(now)) }
        let finish = end ?? start.addingTimeInterval(ScheduleLogic.assumedDuration)
        return now < finish ? duration(finish.timeIntervalSince(now)) : ""
    }

    static func countdown(to start: Date, end: Date?, now: Date) -> String {
        if now < start {
            return String(localized: "Starts in \(duration(start.timeIntervalSince(now)))", locale: locale)
        }
        let finish = end ?? start.addingTimeInterval(ScheduleLogic.assumedDuration)
        if now < finish {
            return String(localized: "Ends in \(duration(finish.timeIntervalSince(now)))", locale: locale)
        }
        return String(localized: "Ended")
    }
}
