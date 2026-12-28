import XCTest
@testable import CozyQuickNoteDesk

final class ReminderTimingTests: XCTestCase {
    func testAVeryLongNumberIsNoProblem() {
        XCTAssertEqual(ReminderTiming.interval(hours: .max, minutes: .max, seconds: .max), ReminderTiming.maximumSeconds)
        XCTAssertEqual(ReminderTiming.interval(hours: .min, minutes: 1, seconds: 0), 60)
    }


    func testAnyHoursMinutesAndSecondsAddUp() {
        XCTAssertEqual(ReminderTiming.interval(hours: 0, minutes: 0, seconds: 10), 10)
        XCTAssertEqual(ReminderTiming.interval(hours: 0, minutes: 10, seconds: 0), 600)
        XCTAssertEqual(ReminderTiming.interval(hours: 2, minutes: 0, seconds: 0), 7200)
        XCTAssertEqual(ReminderTiming.interval(hours: 1, minutes: 30, seconds: 15), 5415)
    }

    func testOddNumbersStillWork() {
        XCTAssertEqual(ReminderTiming.interval(hours: 0, minutes: 90, seconds: 0), 5400)      // 90 minutes
        XCTAssertEqual(ReminderTiming.interval(hours: 0, minutes: 0, seconds: 125), 125)      // 125 seconds
    }

    func testNegativeNumbersCountAsZeroAndHugeOnesAreCapped() {
        XCTAssertEqual(ReminderTiming.interval(hours: -5, minutes: -1, seconds: 4), 4)
        XCTAssertEqual(ReminderTiming.interval(hours: 100_000, minutes: 0, seconds: 0), ReminderTiming.maximumSeconds)
    }

    func testTooShortOrTooLongIsNotValid() {
        XCTAssertFalse(ReminderTiming.isValid(0))
        XCTAssertFalse(ReminderTiming.isValid(2))
        XCTAssertTrue(ReminderTiming.isValid(3))
        XCTAssertTrue(ReminderTiming.isValid(ReminderTiming.maximumSeconds))
        XCTAssertFalse(ReminderTiming.isValid(ReminderTiming.maximumSeconds + 1))
    }

    func testDescribingATime() {
        XCTAssertEqual(ReminderTiming.describe(10), "10 sec")
        XCTAssertEqual(ReminderTiming.describe(600), "10 min")
        XCTAssertEqual(ReminderTiming.describe(7200), "2 hr")
        XCTAssertEqual(ReminderTiming.describe(3900), "1 hr 5 min")
        XCTAssertEqual(ReminderTiming.describe(90_061), "1 day 1 hr 1 min 1 sec")
        XCTAssertEqual(ReminderTiming.describe(0), "now")
    }

    func testQuickAddCarriesIntoMinutesAndHours() {
        let sum = ReminderTiming.adding(600, hours: 0, minutes: 55, seconds: 30)       // 55 min 30 s + 10 min
        XCTAssertEqual(sum.hours, 1)
        XCTAssertEqual(sum.minutes, 5)
        XCTAssertEqual(sum.seconds, 30)
    }

    func testQuickAddFromNothing() {
        let sum = ReminderTiming.adding(300, hours: 0, minutes: 0, seconds: 0)
        XCTAssertEqual(sum.hours, 0)
        XCTAssertEqual(sum.minutes, 5)
        XCTAssertEqual(sum.seconds, 0)
    }

    func testTheReasonATimeCannotBeUsedIsTheRealOne() {
        XCTAssertNil(ReminderTiming.problem(with: 600))
        XCTAssertEqual(ReminderTiming.problem(with: -5), "Pick a time in the future.")
        XCTAssertTrue(ReminderTiming.problem(with: ReminderTiming.maximumSeconds + 60)?.contains("30 days") == true)
    }
}
