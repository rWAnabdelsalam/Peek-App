import Foundation
import Testing
@testable import Peek

struct ScheduleLogicTests {
    let base = Date(timeIntervalSince1970: 1_800_000_000)
    private func item(_ startMinute: Double, _ endMinute: Double?) -> ScheduleItem {
        ScheduleItem(id: UUID(), start: base.addingTimeInterval(startMinute * 60),
                     end: endMinute.map { base.addingTimeInterval($0 * 60) })
    }
    private func at(_ minute: Double) -> Date { base.addingTimeInterval(minute * 60) }

    @Test func phases() {
        let talk = item(0, 45)
        #expect(ScheduleLogic.phase(of: talk, at: at(-1)) == .upcoming)
        #expect(ScheduleLogic.phase(of: talk, at: at(0)) == .ongoing)
        #expect(ScheduleLogic.phase(of: talk, at: at(45)) == .past)
    }

    @Test func missingEndCountsAsThirtyMinutes() {
        let talk = item(0, nil)
        #expect(ScheduleLogic.phase(of: talk, at: at(29)) == .ongoing)
        #expect(ScheduleLogic.phase(of: talk, at: at(30)) == .past)
    }

    @Test func stillReachableShortlyAfterStart() {
        let talk = item(0, 60)
        #expect(ScheduleLogic.isReachable(talk, at: at(-5)))
        #expect(ScheduleLogic.isReachable(talk, at: at(9)))
        #expect(!ScheduleLogic.isReachable(talk, at: at(11)))
        #expect(!ScheduleLogic.isReachable(talk, at: at(61)))
    }

    @Test func boardSortsByStart() {
        let later = item(120, 150), past = item(-90, -30), now = item(-10, 20), soon = item(30, 60)
        let board = ScheduleLogic.board([later, past, now, soon], at: at(0))
        #expect(board.now == [now])
        #expect(board.next == [soon, later])
        #expect(board.past == [past])
    }

    @Test func findsOverlapsButNotBackToBack() {
        let a = item(0, 60), b = item(30, 90), c = item(90, 120), d = item(200, nil), e = item(210, 240)
        let overlaps = ScheduleLogic.overlaps([a, b, c, d, e])
        #expect(overlaps[a.id] == [b.id])
        #expect(Set(overlaps[b.id] ?? []) == [a.id])
        #expect(overlaps[c.id] == nil)
        #expect(overlaps[d.id] == [e.id])
    }
}
