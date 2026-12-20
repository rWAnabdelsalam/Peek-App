import Foundation
import FoundationModels
import Testing
@testable import Peek

struct AskPeekTests {
    // Day 1 is 10 March 2026 in London (GMT in March).
    static let context = EventContext(timeZone: TimeZone(identifier: "Europe/London")!,
                                      firstDay: DateComponents(year: 2026, month: 3, day: 10), dayCount: 2)

    static func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        context.date(dayIndex: day, minutes: hour * 60 + minute)!
    }

    static let keynote = QuerySession(id: UUID(), title: "Opening keynote", start: at(0, 9), end: at(0, 10), room: "Main Hall",
                                      speakers: ["Lina Haddad"], track: nil, isStarred: true)
    static let typeTalk = QuerySession(id: UUID(), title: "Type on small screens", start: at(0, 13, 30), end: at(0, 14, 15),
                                       room: "Hall B", speakers: [], track: "Design", isStarred: true)
    static let workshop = QuerySession(id: UUID(), title: "Workshop: Paper prototyping", start: at(0, 14), end: at(0, 15),
                                       room: "Studio 2", speakers: [], track: nil, isStarred: false)
    static let dayTwo = QuerySession(id: UUID(), title: "Design tools panel", start: at(1, 10), end: at(1, 11), room: "Hall B",
                                     speakers: [], track: nil, isStarred: false)

    static func query(now: Date = at(0, 12)) -> ScheduleQuery {
        ScheduleQuery(sessions: [keynote, typeTalk, workshop, dayTwo], context: context, now: now)
    }

    // MARK: Query logic

    @Test func findsByTimeWindowOnToday() {
        let found = Self.query().find(after: "13:00", before: "14:30", room: nil, keyword: nil, day: nil)
        #expect(found.map(\.title) == ["Type on small screens", "Workshop: Paper prototyping"])
    }

    @Test func readsBareAfternoonHoursAsPM() {
        let found = Self.query().find(after: "2", before: nil, room: nil, keyword: nil, day: nil)
        #expect(found.map(\.title) == ["Workshop: Paper prototyping"])
        let pm = Self.query().find(after: "2:00", before: nil, room: nil, keyword: nil, day: nil)
        #expect(pm.map(\.title) == ["Workshop: Paper prototyping"])
    }

    @Test func findsByRoomAndKeywordAcrossDays() {
        #expect(Self.query().find(after: nil, before: nil, room: "hall b", keyword: nil, day: nil).map(\.title) ==
                ["Type on small screens", "Design tools panel"])
        #expect(Self.query().find(after: nil, before: nil, room: nil, keyword: "design", day: nil).map(\.title) ==
                ["Type on small screens", "Design tools panel"])
        #expect(Self.query().find(after: nil, before: nil, room: nil, keyword: nil, day: "Day 2").map(\.title) == ["Design tools panel"])
        #expect(Self.query().find(after: nil, before: nil, room: nil, keyword: nil, day: "tomorrow").map(\.title) == ["Design tools panel"])
    }

    @Test func withNoWindowOnlyReachableSessionsCount() {
        let found = Self.query().find(after: nil, before: nil, room: nil, keyword: nil, day: nil)
        #expect(!found.contains(Self.keynote))
    }

    @Test func overlapAndTimeUntil() throws {
        let pairs = Self.query().overlaps(ids: [Self.typeTalk.id, Self.workshop.id, Self.keynote.id])
        #expect(pairs.count == 1)
        let (session, wait) = try #require(Self.query().timeUntil(id: Self.typeTalk.id))
        #expect(session == Self.typeTalk)
        #expect(wait == .startsIn(90 * 60))
        #expect(Self.query(now: Self.at(0, 13, 45)).timeUntil(id: Self.typeTalk.id)?.1 == .onNow(endsIn: 30 * 60))
        #expect(Self.query().timeUntil(id: Self.keynote.id)?.1 == .ended)
        #expect(Self.query().timeUntil(id: UUID()) == nil)
    }

    // MARK: Tools

    @Test func findSessionsToolReturnsIDsAndLogsTheCall() async throws {
        let log = ToolCallLog()
        let tool = FindSessionsTool(query: Self.query(), log: log)
        let output = try await tool.call(arguments: .init(after: nil, before: nil, room: "Studio", keyword: nil, day: nil))
        #expect(output.contains(Self.workshop.id.uuidString))
        #expect(output.contains("Studio 2"))
        #expect(await log.sessionIDs == [Self.workshop.id])
        let none = try await tool.call(arguments: .init(after: nil, before: nil, room: "Basement", keyword: nil, day: nil))
        #expect(none == "No sessions match.")
    }

    @Test func checkOverlapTool() async throws {
        let log = ToolCallLog()
        let tool = CheckOverlapTool(query: Self.query(), log: log)
        let output = try await tool.call(arguments: .init(sessionIDs: [Self.typeTalk.id.uuidString, Self.workshop.id.uuidString]))
        #expect(output.contains("overlaps"))
        let clear = try await tool.call(arguments: .init(sessionIDs: [Self.keynote.id.uuidString, Self.workshop.id.uuidString]))
        #expect(clear == "None of these sessions overlap.")
    }

    @Test func timeUntilTool() async throws {
        let tool = TimeUntilTool(query: Self.query(), log: ToolCallLog())
        let output = try await tool.call(arguments: .init(sessionID: Self.typeTalk.id.uuidString))
        #expect(output.contains("starts in"))
        #expect(try await tool.call(arguments: .init(sessionID: "nope")) == "No session has that id.")
    }

    // MARK: Grounding

    /// Stands in for the model: optionally calls findSessions, then returns fixed text.
    struct FakeAsker: AskPeekAnswering {
        var room: String?
        var callsTool = true
        var text = "Here you go."
        func respond(to question: String, tools: [any Tool]) async throws -> String {
            if callsTool, let find = tools.compactMap({ $0 as? FindSessionsTool }).first {
                _ = try await find.call(arguments: .init(after: nil, before: nil, room: room, keyword: nil, day: nil))
            }
            return text
        }
    }

    @Test func answersShowOnlySessionsTheToolsReturned() async throws {
        let service = AskPeekService(answerer: FakeAsker(room: "Hall B"), availability: FakeModelAvailability())
        let answer = try await service.ask("Anything in Hall B?", query: Self.query())
        #expect(answer.sessionIDs == [Self.typeTalk.id, Self.dayTwo.id])
        #expect(answer.toolCalls.count == 1)
    }

    @Test func emptyToolResultsReplaceTheModelText() async throws {
        let service = AskPeekService(answerer: FakeAsker(room: "Basement", text: "The Basement Rave starts at 22:00!"),
                                     availability: FakeModelAvailability())
        let answer = try await service.ask("Anything in the basement?", query: Self.query())
        #expect(answer.sessionIDs.isEmpty)
        #expect(!answer.text.contains("Rave"))
    }

    @Test func answersWithoutToolCallsAreNotShown() async throws {
        let service = AskPeekService(answerer: FakeAsker(callsTool: false, text: "Made-up answer"), availability: FakeModelAvailability())
        let answer = try await service.ask("Hello", query: Self.query())
        #expect(!answer.text.contains("Made-up"))
    }

    @Test func refusesWhenTheModelIsUnavailable() async {
        let service = AskPeekService(answerer: FakeAsker(), availability: FakeModelAvailability(fixed: .modelNotReady))
        await #expect(throws: AskPeekService.AskError.unavailable(.modelNotReady)) {
            try await service.ask("What's next?", query: Self.query())
        }
    }
}
