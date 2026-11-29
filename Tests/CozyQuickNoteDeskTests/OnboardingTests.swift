import XCTest
@testable import CozyQuickNoteDesk

final class OnboardingTests: XCTestCase {
    func testTheTourIsNotDoneUntilItIsMarkedDone() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "OnboardingTests-\(UUID().uuidString)"))
        XCTAssertFalse(Onboarding.isDone(defaults))
        Onboarding.markDone(defaults)
        XCTAssertTrue(Onboarding.isDone(defaults))
    }
}
