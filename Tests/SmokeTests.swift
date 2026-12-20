import Testing
@testable import Peek

struct SmokeTests {
    @Test func fakeAvailabilityReportsStatus() {
        #expect(FakeModelAvailability(fixed: .modelNotReady).status() == .modelNotReady)
    }
}
