import Foundation

/// Parses printed times and days. Supports 12- and 24-hour clocks, Arabic-Indic digits,
/// Arabic AM/PM words and "Day 2" style headings. Foundation only, fully unit tested.
nonisolated enum TimeParser {
    /// A time of day found in text.
    struct ClockTime: Equatable, Hashable, Sendable {
        /// Minutes after midnight, 0..<1440.
        var minutes: Int
        /// True if the text said AM or PM (or ص / م), so the hour is certain.
        var hadMeridiem: Bool
        /// Where the time was found in the normalized string.
        var range: Range<Int>

        var hour: Int { minutes / 60 }
        /// Hours 1–7 without AM/PM are probably afternoon at an event, so Peek asks instead of guessing.
        var isAmbiguous: Bool { !hadMeridiem && (1...7).contains(hour) }
    }

    // MARK: Digits and normalization

    /// Converts Arabic-Indic (٠–٩) and Eastern Arabic-Indic (۰–۹) digits to ASCII, and Arabic time separators to ":".
    static func normalizeDigits(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0660...0x0669: result.unicodeScalars.append(Unicode.Scalar(scalar.value - 0x0660 + 48)!)
            case 0x06F0...0x06F9: result.unicodeScalars.append(Unicode.Scalar(scalar.value - 0x06F0 + 48)!)
            case 0x066B, 0xFF1A: result.append(":")  // Arabic decimal separator, fullwidth colon
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    /// Lowercased, digits normalized, accents and Arabic diacritics removed, punctuation collapsed to spaces.
    /// Used to check that a title really appears in the program.
    static func normalizeForMatching(_ text: String) -> String {
        let folded = normalizeDigits(text)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "أ", with: "ا").replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا").replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ى", with: "ي")
        let mapped = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(mapped).split(separator: " ").joined(separator: " ")
    }

    // MARK: Times

    private static let timePattern =
        #"(?<![\d./:])(\d{1,2})(?:\s?[:.hH]\s?(\d{2}))?(?![\d/])(?:\s?(a\.?\s?m\.?|p\.?\s?m\.?|صباحا|صباحًا|صباحاً|مساء|مساءً|مساءا|ظهرا|ظهرًا|ص|م)(?![\p{L}]))?"#
    private static let rangeSeparator = #"^\s*(-|–|—|to|until|till|الى|إلى|حتى|~|→)\s*$"#

    /// Every time printed in `text`, in order. Bare numbers without minutes or AM/PM are ignored ("Hall 2", "Day 1").
    static func findTimes(in text: String) -> [ClockTime] {
        let normalized = normalizeDigits(text)
        guard let regex = try? NSRegularExpression(pattern: timePattern, options: [.caseInsensitive]) else { return [] }
        let ns = normalized as NSString
        return regex.matches(in: normalized, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            guard let hour = Int(ns.substring(with: match.range(at: 1))) else { return nil }
            let minuteRange = match.range(at: 2)
            let meridiemRange = match.range(at: 3)
            let hasMinutes = minuteRange.location != NSNotFound
            let meridiem = meridiemRange.location != NSNotFound ? ns.substring(with: meridiemRange).lowercased() : nil
            guard hasMinutes || meridiem != nil else { return nil }
            let minute = hasMinutes ? Int(ns.substring(with: minuteRange)) ?? 0 : 0
            guard minute < 60 else { return nil }
            var hour24 = hour
            if let meridiem {
                guard (1...12).contains(hour) else { return nil }
                let isPM = meridiem.hasPrefix("p") || meridiem.hasPrefix("م") || meridiem.hasPrefix("ظ")
                if isPM && hour < 12 { hour24 = hour + 12 }
                if !isPM && hour == 12 { hour24 = 0 }
                // "12 ظهرا" is noon.
                if meridiem.hasPrefix("ظ") && hour == 12 { hour24 = 12 }
            } else {
                guard hour < 24 else { return nil }
            }
            return ClockTime(minutes: hour24 * 60 + minute, hadMeridiem: meridiem != nil,
                             range: match.range.location..<(match.range.location + match.range.length))
        }
    }

    /// The first time in `text`.
    static func parseTime(_ text: String) -> ClockTime? { findTimes(in: text).first }

    /// A printed range such as "9:30 - 10:15 AM". AM/PM printed once applies to both ends when that keeps start before end.
    static func findRange(in text: String) -> (start: ClockTime, end: ClockTime)? {
        let normalized = normalizeDigits(text)
        let times = findTimes(in: normalized)
        guard times.count >= 2 else { return nil }
        let ns = normalized as NSString
        for (first, second) in zip(times, times.dropFirst()) {
            let between = ns.substring(with: NSRange(location: first.range.upperBound,
                                                     length: max(0, second.range.lowerBound - first.range.upperBound)))
            guard between.range(of: rangeSeparator, options: [.regularExpression, .caseInsensitive]) != nil else { continue }
            var start = first
            var end = second
            if !start.hadMeridiem && end.hadMeridiem {
                let sameHalf = (end.minutes >= 720 ? start.minutes % 720 + 720 : start.minutes % 720)
                if sameHalf <= end.minutes { start.minutes = sameHalf; start.hadMeridiem = true }
            }
            if start.hadMeridiem && !end.hadMeridiem && end.minutes < start.minutes && end.minutes + 720 < 1440 {
                end.minutes += 720
            }
            return (start, end)
        }
        return nil
    }

    // MARK: Days

    private static let ordinalWords: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5,
        "الاول": 1, "الثاني": 2, "الثالث": 3, "الرابع": 4, "الخامس": 5, "السادس": 6, "السابع": 7,
    ]

    private static let weekdays: [String: Int] = [  // Calendar weekday: Sunday = 1
        "sunday": 1, "sun": 1, "monday": 2, "mon": 2, "tuesday": 3, "tue": 3, "tues": 3,
        "wednesday": 4, "wed": 4, "thursday": 5, "thu": 5, "thurs": 5, "friday": 6, "fri": 6, "saturday": 7, "sat": 7,
        "الاحد": 1, "الاثنين": 2, "الاتنين": 2, "الثلاثاء": 3, "الاربعاء": 4, "الخميس": 5, "الجمعه": 6, "السبت": 7,
    ]

    private static let months: [String: Int] = [
        "january": 1, "jan": 1, "february": 2, "feb": 2, "march": 3, "mar": 3, "april": 4, "apr": 4,
        "may": 5, "june": 6, "jun": 6, "july": 7, "jul": 7, "august": 8, "aug": 8,
        "september": 9, "sep": 9, "sept": 9, "october": 10, "oct": 10, "november": 11, "nov": 11, "december": 12, "dec": 12,
        "يناير": 1, "فبراير": 2, "مارس": 3, "ابريل": 4, "مايو": 5, "يونيو": 6, "يوليو": 7,
        "اغسطس": 8, "سبتمبر": 9, "اكتوبر": 10, "نوفمبر": 11, "ديسمبر": 12,
        "كانون الثاني": 1, "شباط": 2, "اذار": 3, "نيسان": 4, "ايار": 5, "حزيران": 6, "تموز": 7, "اب": 8,
        "ايلول": 9, "تشرين الاول": 10, "تشرين الثاني": 11, "كانون الاول": 12,
    ]

    /// A calendar date printed in text. `year` is nil when not printed.
    struct PrintedDate: Equatable, Sendable {
        var year: Int?
        var month: Int
        var day: Int
    }

    /// Finds a date such as "12 March", "March 12, 2026", "2026-03-12", "12/03/2026" or "١٢ مارس".
    static func findDate(in text: String) -> PrintedDate? {
        let words = normalizeForMatching(text).split(separator: " ").map(String.init)
        // ISO and numeric dates first.
        let digits = normalizeDigits(text)
        if let match = digits.firstMatch(of: /(\d{4})-(\d{1,2})-(\d{1,2})/),
           let y = Int(match.1), let m = Int(match.2), let d = Int(match.3), valid(m, d) {
            return PrintedDate(year: y, month: m, day: d)
        }
        if let regex = try? NSRegularExpression(pattern: #"(?<![\d:])(\d{1,2})[/.](\d{1,2})(?:[/.](\d{2,4}))?(?![\d:])"#),
           let match = regex.firstMatch(in: digits, range: NSRange(digits.startIndex..., in: digits)) {
            let ns = digits as NSString
            let hasYear = match.range(at: 3).location != NSNotFound
            if let d = Int(ns.substring(with: match.range(at: 1))), let m = Int(ns.substring(with: match.range(at: 2))),
               valid(m, d), digits.contains("/") || hasYear {
                // Day first, as printed in most of the world. Out-of-range results are flagged by the validator.
                let year = hasYear ? Int(ns.substring(with: match.range(at: 3))).map { $0 < 100 ? 2000 + $0 : $0 } : nil
                return PrintedDate(year: year, month: m, day: d)
            }
        }
        for (index, word) in words.enumerated() {
            var month = months[word]
            var span = 1
            if month == nil, index + 1 < words.count { month = months[word + " " + words[index + 1]]; span = 2 }
            guard let month else { continue }
            let year = words.compactMap { Int($0) }.first { $0 >= 2000 && $0 < 2100 }
            let before = index > 0 ? Int(words[index - 1]) : nil
            let after = index + span < words.count ? Int(words[index + span]) : nil
            if let day = before, valid(month, day) { return PrintedDate(year: year, month: month, day: day) }
            if let day = after, valid(month, day) { return PrintedDate(year: year, month: month, day: day) }
        }
        return nil
    }

    private static func valid(_ month: Int, _ day: Int) -> Bool { (1...12).contains(month) && (1...31).contains(day) }

    /// The 0-based event day a printed day refers to: "Day 2", "اليوم الثاني", "Tuesday", "12 March".
    static func dayIndex(fromPrinted text: String, context: EventContext) -> Int? {
        let words = normalizeForMatching(text).split(separator: " ").map(String.init)
        for (index, word) in words.enumerated() where word == "day" || word == "اليوم" || word == "يوم" {
            guard index + 1 < words.count else { continue }
            let next = words[index + 1]
            if let number = Int(next) ?? ordinalWords[next] { return number - 1 }
        }
        if let date = findDate(in: text) { return context.dayIndex(of: date) }
        for word in words {
            if let weekday = weekdays[word] { return context.dayIndex(ofWeekday: weekday) }
        }
        return nil
    }

    /// True if a line looks like a day heading ("Day 2", "Tuesday 12 March") and not a session.
    static func isDayHeading(_ text: String, context: EventContext) -> Bool {
        text.count <= 48 && findTimes(in: text).isEmpty && dayIndex(fromPrinted: text, context: context) != nil
    }
}
