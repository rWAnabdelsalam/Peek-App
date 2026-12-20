import Foundation
import Testing
@testable import Peek

struct TimeParserTests {
    @Test(arguments: [
        ("09:30", 570), ("9:30", 570), ("21:05", 1265), ("9.30", 570), ("14h00", 840),
        ("9:30 AM", 570), ("9:30 pm", 1290), ("12 PM", 720), ("12:15 am", 15), ("2 p.m.", 840),
        ("٠٩:٣٠", 570), ("۱۴:۰۰", 840), ("٩:٣٠ م", 1290), ("10 صباحاً", 600), ("12 ظهرا", 720),
    ])
    func parsesTimes(text: String, minutes: Int) {
        #expect(TimeParser.parseTime(text)?.minutes == minutes)
    }

    @Test(arguments: ["Hall 2", "Day 1", "Room 101", "2026", "12/03/2026", "Phone 555"])
    func ignoresNumbersThatAreNotTimes(text: String) {
        #expect(TimeParser.parseTime(text) == nil)
    }

    @Test func flagsHoursWithoutAMOrPMThatCouldBeAfternoon() {
        #expect(TimeParser.parseTime("2:00")?.isAmbiguous == true)
        #expect(TimeParser.parseTime("2:00 PM")?.isAmbiguous == false)
        #expect(TimeParser.parseTime("14:00")?.isAmbiguous == false)
        #expect(TimeParser.parseTime("09:00")?.isAmbiguous == false)
    }

    @Test func readsRangesAndSharesAMOrPM() throws {
        let range = try #require(TimeParser.findRange(in: "1:00 - 1:45 PM  |  Closing panel"))
        #expect(range.start.minutes == 780)
        #expect(range.end.minutes == 825)
        let arabic = try #require(TimeParser.findRange(in: "١٠:٠٠ إلى ١١:٣٠"))
        #expect(arabic.start.minutes == 600 && arabic.end.minutes == 690)
        #expect(TimeParser.findRange(in: "10:00 or 11:00") == nil)
    }

    @Test func findsDates() {
        #expect(TimeParser.findDate(in: "Tuesday 12 March 2026") == .init(year: 2026, month: 3, day: 12))
        #expect(TimeParser.findDate(in: "March 12") == .init(year: nil, month: 3, day: 12))
        #expect(TimeParser.findDate(in: "2026-03-12") == .init(year: 2026, month: 3, day: 12))
        #expect(TimeParser.findDate(in: "12/03/2026") == .init(year: 2026, month: 3, day: 12))
        #expect(TimeParser.findDate(in: "١٢ مارس ٢٠٢٦") == .init(year: 2026, month: 3, day: 12))
        #expect(TimeParser.findDate(in: "Hall B") == nil)
    }

    @Test func mapsPrintedDaysToEventDays() {
        // 10 March 2026 is a Tuesday.
        let context = EventContext(timeZone: TimeZone(identifier: "Europe/London")!,
                                   firstDay: DateComponents(year: 2026, month: 3, day: 10), dayCount: 3)
        #expect(TimeParser.dayIndex(fromPrinted: "Day 2", context: context) == 1)
        #expect(TimeParser.dayIndex(fromPrinted: "DAY THREE", context: context) == 2)
        #expect(TimeParser.dayIndex(fromPrinted: "اليوم الثاني", context: context) == 1)
        #expect(TimeParser.dayIndex(fromPrinted: "اليوم ٣", context: context) == 2)
        #expect(TimeParser.dayIndex(fromPrinted: "Wednesday", context: context) == 1)
        #expect(TimeParser.dayIndex(fromPrinted: "الخميس", context: context) == 2)
        #expect(TimeParser.dayIndex(fromPrinted: "12 March", context: context) == 2)
        #expect(TimeParser.dayIndex(fromPrinted: "20 March", context: context) == 10)
        #expect(TimeParser.isDayHeading("Day 2", context: context))
        #expect(!TimeParser.isDayHeading("Day 2 10:00 Talk", context: context))
    }
}

struct EventContextTests {
    @Test func datesAreInTheEventTimeZone() throws {
        let tokyo = EventContext(timeZone: TimeZone(identifier: "Asia/Tokyo")!,
                                 firstDay: DateComponents(year: 2026, month: 5, day: 1), dayCount: 2)
        let date = try #require(tokyo.date(dayIndex: 1, minutes: 9 * 60 + 30))
        // 09:30 in Tokyo on 2 May is 00:30 UTC.
        #expect(date == ISO8601DateFormatter().date(from: "2026-05-02T00:30:00Z"))
        #expect(tokyo.dayIndex(containing: date) == 1)
    }

    @Test func daylightSavingDayKeepsWallClockTime() throws {
        // Clocks in New York jump forward on 8 March 2026.
        let context = EventContext(timeZone: TimeZone(identifier: "America/New_York")!,
                                   firstDay: DateComponents(year: 2026, month: 3, day: 7), dayCount: 2)
        let date = try #require(context.date(dayIndex: 1, minutes: 10 * 60))
        #expect(context.calendar.component(.hour, from: date) == 10)
    }

    @Test func guessesFirstDayAndDayCountFromHeadings() {
        let lines = TextLines.from(plainText: "Design Week, 10 March 2026\nDay 1\n09:00 Talk\nDay 3\n10:00 Talk")
        let context = EventContext.guess(from: lines, timeZone: .gmt)
        #expect(context.firstDay.month == 3 && context.firstDay.day == 10 && context.firstDay.year == 2026)
        #expect(context.dayCount == 3)
    }
}
