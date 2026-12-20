import Foundation

/// Formats times in the event's time zone, so the schedule is right wherever the user is.
nonisolated enum PeekFormat {
    static func time(_ date: Date, in timeZone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
    }

    /// Uses the system's interval format so ranges read correctly in right-to-left languages.
    static func timeRange(_ start: Date, _ end: Date?, in timeZone: TimeZone) -> String {
        guard let end, end > start else { return time(start, in: timeZone) }
        return (start..<end).formatted(Date.IntervalFormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
    }

    static func day(_ date: Date, in timeZone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated).day().month(.abbreviated))
    }

    /// "8 min", "1 hr, 5 min". Rounded up to the minute so it never says 0 before a start.
    static func duration(_ interval: TimeInterval) -> String {
        let minutes = max(1, Int((interval / 60).rounded(.up)))
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    /// Minutes after midnight as a time, for drafts that aren't dates yet.
    static func minutes(_ minutes: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(minutes * 60))
        return time(date, in: .gmt)
    }

    /// "in 8 min" / "started 3 min ago" for a session, as a sentence.
    static func countdown(to start: Date, end: Date?, now: Date) -> String {
        if now < start {
            return String(localized: "Starts in \(duration(start.timeIntervalSince(now)))")
        }
        let finish = end ?? start.addingTimeInterval(ScheduleLogic.assumedDuration)
        if now < finish {
            return String(localized: "Ends in \(duration(finish.timeIntervalSince(now)))")
        }
        return String(localized: "Ended")
    }
}
