import XCTest
@testable import CozyQuickNoteDesk

final class WindowSceneTests: XCTestCase {
    func testTheSkyAgreesWithTheLightInTheRoom() {
        let day = Sky(in: Daylight.day), sunset = Sky(in: Daylight.sunset), night = Sky(in: Daylight.night)
        XCTAssertEqual(day.sunset, 0)
        XCTAssertEqual(day.night, 0)
        XCTAssertEqual(sunset.sunset, 1)
        XCTAssertEqual(sunset.night, 0)
        XCTAssertEqual(night.sunset, 0)
        XCTAssertEqual(night.night, 1)
    }

    /// No jumps through the day: the view changes as smoothly as the light.
    func testTheSkyChangesSmoothly() {
        var last = Sky(in: Daylight.light(atHour: 0))
        for minute in stride(from: 5, through: 24 * 60, by: 5) {
            let next = Sky(in: Daylight.light(atHour: Double(minute) / 60))
            XCTAssertLessThan(abs(next.sunset - last.sunset), 0.25, "\(minute / 60):\(minute % 60)")
            XCTAssertLessThan(abs(next.night - last.night), 0.15, "\(minute / 60):\(minute % 60)")
            last = next
        }
    }

    func testNothingGlowsOutsideAtNight() {
        let night = Sky(in: Daylight.night)
        XCTAssertLessThan(night.dimmed(.white).brightness, 0.35)
        for weather in Weather.allCases { XCTAssertLessThan(night.dimmed(weather.veil.color).brightness, 0.30) }
        XCTAssertEqual(Sky(in: Daylight.day).dimmed(.white), .white)
    }

    func testTheWeatherIsCalmAndAlwaysCoversTheWindow() {
        let wall = CGSize(width: 2400, height: 1165)
        for weather in Weather.allCases {
            let sheets = WeatherSheet.sheets(for: weather)
            XCTAssertEqual(sheets.isEmpty, !weather.canMove, weather.rawValue)
            for sheet in sheets {
                XCTAssertGreaterThan(sheet.seconds, 0.5)
                // Every corner of the window, seen from the turned sheet, is on the sheet.
                let cover = sheet.cover(wall), turn = -sheet.angle * .pi / 180
                for x in [-wall.width / 2, wall.width / 2] {
                    for y in [-wall.height / 2, wall.height / 2] {
                        XCTAssertLessThanOrEqual(abs(x * cos(turn) - y * sin(turn)), cover.width / 2 + 0.01, weather.rawValue)
                        XCTAssertLessThanOrEqual(abs(x * sin(turn) + y * cos(turn)), cover.height / 2 + 0.01, weather.rawValue)
                    }
                }
            }
        }
        XCTAssertGreaterThan(WeatherSheet.sheets(for: .snow)[0].seconds, 15)
    }

    func testEveryChoiceIsAWallOrAWindow() {
        XCTAssertEqual(WindowView.walls.count + WindowView.windows.count, WindowView.allCases.count)
        XCTAssertTrue(Set(WindowView.walls).isDisjoint(with: WindowView.windows))
        XCTAssertEqual(WindowView(rawValue: "own"), .own)                   // saved by the version before the walls
        for view in WindowView.walls { XCTAssertFalse(view.isWindow) }
    }

    func testSnowLiesOnTheHills() {
        XCTAssertEqual(WindowView.hills.picture(in: .snow), "hillsSnow")
        XCTAssertEqual(WindowView.hills.picture(in: .rain), "hills")
        XCTAssertEqual(WindowView.city.picture(in: .snow), "city")
    }
}
