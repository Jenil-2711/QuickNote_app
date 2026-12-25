import XCTest
@testable import CozyQuickNoteDesk

final class FocusClockTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testItCountsDownAlsoWhileTheMacSleeps() {
        let clock = FocusClock(.focus, minutes: 25, from: start)
        XCTAssertEqual(clock.remaining(at: start), 1500)
        XCTAssertEqual(clock.remaining(at: start.addingTimeInterval(600)), 900)
        XCTAssertFalse(clock.isOver(at: start.addingTimeInterval(1499)))
        XCTAssertTrue(clock.isOver(at: start.addingTimeInterval(9000)))
        XCTAssertEqual(clock.remaining(at: start.addingTimeInterval(9000)), 0)
    }

    func testAPauseKeepsTheTimeThatIsLeft() {
        var clock = FocusClock(.focus, minutes: 25, from: start)
        clock.pause(at: start.addingTimeInterval(300))
        XCTAssertTrue(clock.isPaused)
        XCTAssertEqual(clock.remaining(at: start.addingTimeInterval(5000)), 1200)
        clock.resume(at: start.addingTimeInterval(5000))
        XCTAssertTrue(clock.isRunning)
        XCTAssertEqual(clock.remaining(at: start.addingTimeInterval(5100)), 1100)
        var over = FocusClock(.rest, minutes: 5, from: start)
        over.pause(at: start.addingTimeInterval(301))              // nothing left to pause
        XCTAssertTrue(over.isOver(at: start.addingTimeInterval(302)))
        XCTAssertFalse(over.isPaused)
    }

    func testTheFaceAndTheWords() {
        let clock = FocusClock(.focus, minutes: 30, from: start)
        XCTAssertEqual(clock.share(at: start), 0.5)
        XCTAssertEqual(FocusClock(.focus, minutes: 90, from: start).share(at: start), 1)
        XCTAssertEqual(clock.words(at: start), "30 min left")
        XCTAssertEqual(clock.words(at: start.addingTimeInterval(61)), "29 min left")
        XCTAssertEqual(clock.words(at: start.addingTimeInterval(1770)), "Less than a minute left")
        XCTAssertEqual(clock.words(at: start.addingTimeInterval(1800)), "Time for a break")
    }

    func testItIsRememberedExactly() throws {
        var clock = FocusClock(.rest, minutes: 5, from: start)
        XCTAssertEqual(try JSONDecoder().decode(FocusClock.self, from: JSONEncoder().encode(clock)), clock)
        clock.pause(at: start.addingTimeInterval(10))
        XCTAssertEqual(try JSONDecoder().decode(FocusClock.self, from: JSONEncoder().encode(clock)), clock)
    }

    func testRoundsAreCountedForOneDayOnly() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        var day = FocusDay()
        XCTAssertEqual(day.rounds(on: start, calendar: calendar), 0)
        day.add(on: start, calendar: calendar)
        day.add(on: start.addingTimeInterval(60), calendar: calendar)
        XCTAssertEqual(day.rounds(on: start.addingTimeInterval(120), calendar: calendar), 2)
        let tomorrow = start.addingTimeInterval(86_400)
        XCTAssertEqual(day.rounds(on: tomorrow, calendar: calendar), 0)
        day.add(on: tomorrow, calendar: calendar)
        XCTAssertEqual(day.rounds(on: tomorrow, calendar: calendar), 1)
    }
}
