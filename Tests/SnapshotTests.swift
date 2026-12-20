import Foundation
import Testing
@testable import Peek

struct SnapshotTests {
    let base = Date(timeIntervalSince1970: 1_800_000_000)
    private func session(_ title: String, _ startMinute: Double, _ endMinute: Double?) -> UpcomingSession {
        UpcomingSession(id: UUID(), title: title, room: "Hall B", start: base.addingTimeInterval(startMinute * 60),
                        end: endMinute.map { base.addingTimeInterval($0 * 60) }, eventName: "Event", timeZoneID: "UTC")
    }

    @Test func currentAndNext() {
        let snapshot = UpcomingSnapshot(generatedAt: base, sessions: [session("A", -10, 20), session("B", 30, 60), session("C", 90, nil)])
        #expect(snapshot.current(at: base)?.title == "A")
        #expect(snapshot.next(after: base)?.title == "B")
        #expect(snapshot.current(at: base.addingTimeInterval(100 * 60))?.title == "C")
        #expect(snapshot.next(after: base.addingTimeInterval(100 * 60)) == nil)
    }

    @Test func liveActivityShowsTheSessionOnNowThenTheNextOne() throws {
        let snapshot = UpcomingSnapshot(generatedAt: base, sessions: [session("A", -10, 20), session("B", 30, 60)])
        let during = try #require(LiveActivityService.content(from: snapshot, now: base))
        #expect(during.0.title == "A" && during.0.isOngoing)
        #expect(during.1 == base.addingTimeInterval(20 * 60))  // stale when A ends
        let between = try #require(LiveActivityService.content(from: snapshot, now: base.addingTimeInterval(25 * 60)))
        #expect(between.0.title == "B" && !between.0.isOngoing)
        #expect(LiveActivityService.content(from: snapshot, now: base.addingTimeInterval(61 * 60)) == nil)
    }
}
