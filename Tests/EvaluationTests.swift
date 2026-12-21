import Foundation
import Testing
@testable import Peek

struct EvaluationTests {
    let context = EventContext(timeZone: .gmt, firstDay: DateComponents(year: 2026, month: 3, day: 10), dayCount: 2)

    private func draft(_ title: String, day: Int, start: Int, rooms: [String]) -> SessionDraft {
        SessionDraft(title: title, dayIndex: day, startMinutes: start, endMinutes: nil, roomOptions: rooms,
                     room: rooms.count == 1 ? rooms[0] : nil, startOptions: [start], speakers: [], track: nil,
                     sourceLineIndices: [0], sourceText: "", issues: [])
    }

    @Test func matchesTitleDayStartAndRoom() {
        let found = [draft("Opening Keynote: Designing for glanceability", day: 0, start: 570, rooms: ["Main Hall"]),
                     draft("Type on small screens", day: 0, start: 630, rooms: ["Hall B"])]
        let expected = [GroundTruth.Expected(title: "Opening keynote", day: 1, start: "09:30", room: "main hall"),
                        GroundTruth.Expected(title: "Type on small screens", day: 1, start: "10:30", room: "Studio 1"),
                        GroundTruth.Expected(title: "Closing panel", day: 2, start: "13:00", room: nil)]
        #expect(EvalScoring.matchedCount(found: found, expected: expected) == 1)
    }

    @Test func eachFoundSessionMatchesOnce() {
        let found = [draft("Lunch", day: 0, start: 735, rooms: [])]
        let expected = Array(repeating: GroundTruth.Expected(title: "Lunch", day: 1, start: "12:15", room: nil), count: 2)
        #expect(EvalScoring.matchedCount(found: found, expected: expected) == 1)
    }

    @Test func wrongUnflaggedCountsOnlyReadyLeftovers() {
        var flagged = draft("Made-up session", day: 0, start: 600, rooms: [])
        flagged.issues = [.multipleRooms]
        let found = [draft("Lunch", day: 0, start: 735, rooms: []), draft("Wrong time lunch", day: 0, start: 800, rooms: []), flagged]
        let expected = [GroundTruth.Expected(title: "Lunch", day: 1, start: "12:15", room: nil)]
        #expect(EvalScoring.matchedCount(found: found, expected: expected) == 1)
        #expect(EvalScoring.wrongUnflaggedCount(found: found, expected: expected) == 1)
    }

    @Test func everyEvalSampleHasValidTruth() throws {
        let samples = EvaluationRunner.samples()
        #expect(samples.count >= 10)
        for url in samples {
            let truthURL = url.deletingPathExtension().appendingPathExtension("truth.json")
            let truth = try JSONDecoder().decode(GroundTruth.self, from: Data(contentsOf: truthURL))
            #expect(truth.context != nil, "\(url.lastPathComponent)")
            #expect(!truth.sessions.isEmpty, "\(url.lastPathComponent)")
            for session in truth.sessions {
                #expect(TimeParser.parseTime(session.start) != nil, "\(url.lastPathComponent): \(session.start)")
                #expect((1...truth.dayCount).contains(session.day), "\(url.lastPathComponent): day \(session.day)")
            }
        }
    }

    @Test func csvQuotesFields() {
        let csv = CSV.make(header: ["a", "b"], rows: [["x,y", "say \"hi\""]])
        #expect(csv == "a,b\n\"x,y\",\"say \"\"hi\"\"\"\n")
    }

    @Test func bundledEvalSampleHasValidTruth() throws {
        let url = try #require(Bundle.main.url(forResource: "eval-synthetic-design-week.truth", withExtension: "json"))
        let truth = try JSONDecoder().decode(GroundTruth.self, from: Data(contentsOf: url))
        #expect(truth.context != nil)
        #expect(!truth.sessions.isEmpty)
    }

    @Test func userTestCSV() {
        let trial = UserTestTrial(participant: "P1", condition: .peek, seconds: 12.345, date: Date(timeIntervalSince1970: 0))
        #expect(UserTestTrial.csv([trial]) == "participant,condition,seconds,date\nP1,peek,12.35,1970-01-01T00:00:00Z\n")
    }
}
