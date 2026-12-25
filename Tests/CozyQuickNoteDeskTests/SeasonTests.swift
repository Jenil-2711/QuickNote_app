import XCTest
@testable import CozyQuickNoteDesk

final class SeasonTests: XCTestCase {
    private func date(_ month: Int, _ day: Int = 15) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func season(_ month: Int, in zone: String) throws -> Season { Season.now(date(month), timeZone: try XCTUnwrap(TimeZone(identifier: zone))) }

    func testTheUsualCalendar() throws {
        for (month, expected) in [(1, Season.winter), (3, .spring), (5, .spring), (6, .summer), (9, .autumn), (12, .winter)] {
            XCTAssertEqual(try season(month, in: "Europe/Berlin"), expected, "\(month)")
            XCTAssertEqual(try season(month, in: "America/New_York"), expected, "\(month)")
        }
    }

    func testIndiaHasAMonsoon() throws {
        let expected: [Season] = [.winter, .spring, .spring, .summer, .summer, .summer, .monsoon, .monsoon, .monsoon, .autumn, .autumn, .winter]
        for month in 1...12 { XCTAssertEqual(try season(month, in: "Asia/Kolkata"), expected[month - 1], "\(month)") }
        XCTAssertEqual(Season.Calendar(timeZone: "Asia/Calcutta"), .monsoon)              // its older name
    }

    func testTheSouthIsTheOtherWayRound() throws {
        for (month, expected) in [(1, Season.summer), (4, .autumn), (7, .winter), (10, .spring), (12, .summer)] {
            XCTAssertEqual(try season(month, in: "Australia/Sydney"), expected, "\(month)")
            XCTAssertEqual(try season(month, in: "America/Argentina/Buenos_Aires"), expected, "\(month)")
        }
    }

    func testAnUnknownPlaceHasTheUsualCalendar() {
        XCTAssertEqual(Season.Calendar(timeZone: "GMT"), .north)
        XCTAssertEqual(Season.Calendar(timeZone: ""), .north)
    }
}
