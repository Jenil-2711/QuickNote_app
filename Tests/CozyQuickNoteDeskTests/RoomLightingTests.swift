import XCTest
@testable import CozyQuickNoteDesk

final class RoomLightingTests: XCTestCase {

    func testNoonIsBrightAndMidnightIsDark() {
        XCTAssertEqual(Daylight.light(atHour: 12), Daylight.day)
        XCTAssertEqual(Daylight.light(atHour: 0), Daylight.night)
        XCTAssertEqual(Daylight.light(atHour: 24), Daylight.night)
    }

    func testTheLightNeverJumps() {
        var last = Daylight.light(atHour: 0)
        for minute in 1...(24 * 60) {
            let next = Daylight.light(atHour: Double(minute) / 60)
            XCTAssertLessThan(abs(next.brightness - last.brightness), 0.01, "at minute \(minute)")
            last = next
        }
    }

    func testTheChosenLightIsUsed() {
        let noon = Date(timeIntervalSince1970: 1_800_014_400)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertEqual(calendar.component(.hour, from: noon), 12)
        XCTAssertEqual(RoomTime.clock.light(at: noon, systemIsDark: true, calendar: calendar), Daylight.day)
        XCTAssertEqual(RoomTime.night.light(at: noon, systemIsDark: false, calendar: calendar), Daylight.night)
        XCTAssertEqual(RoomTime.system.light(at: noon, systemIsDark: true, calendar: calendar), Daylight.night)
        XCTAssertEqual(RoomTime.system.light(at: noon, systemIsDark: false, calendar: calendar), Daylight.day)
    }

    func testBlinkingIsAlwaysSlow() {
        for speed in [-1, 0, 0.5, 1, 9] {
            XCTAssertGreaterThanOrEqual(LightMode.blink.period(speed: speed), 2.4)
        }
        XCTAssertLessThan(LightMode.blink.period(speed: 1), LightMode.blink.period(speed: 0))
    }

    func testLevelsStayBetweenOffAndFull() {
        for mode in LightMode.allCases {
            for tick in 0..<400 {
                let time = Double(tick) * 0.13
                XCTAssertTrue((0.0...1.0001).contains(mode.roomLevel(time: time, speed: 0.7)))
                XCTAssertTrue((0.0...1.0001).contains(mode.bulbLevel(tick, time: time, speed: 0.7)))
            }
        }
        XCTAssertEqual(LightMode.steady.bulbLevel(3, time: 1, speed: 1), LightMode.steady.bulbLevel(3, time: 99, speed: 1))
    }

    func testOnlyColourFlowChangesTheColour() {
        let pink = LightColor(red: 1, green: 0.4, blue: 0.7)
        XCTAssertEqual(LightMode.twinkle.color(pink, time: 50, speed: 1), pink)
        XCTAssertNotEqual(LightMode.flow.color(pink, time: 0, speed: 1), LightMode.flow.color(pink, time: 5, speed: 1))
    }

    @MainActor
    func testChoicesAreRememberedAndTheOldSwitchStillCounts() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "RoomLightingTests-\(UUID().uuidString)"))
        defaults.set(false, forKey: "showDecorations")           // set by an earlier version
        let first = RoomLighting(defaults: defaults)
        XCTAssertFalse(first.lightsOn)
        XCTAssertTrue(first.lampOn)

        first.lampOn = false
        first.lampLevel = 0.3
        first.lightsColor = LightColor(red: 0.1, green: 0.2, blue: 0.3)
        first.lightsMode = .flow
        first.time = .night
        let second = RoomLighting(defaults: defaults)
        XCTAssertFalse(second.lampOn)
        XCTAssertEqual(second.lampLevel, 0.3)
        XCTAssertEqual(second.lightsColor, LightColor(red: 0.1, green: 0.2, blue: 0.3))
        XCTAssertEqual(second.lightsMode, .flow)
        XCTAssertEqual(second.time, .night)
    }

    func testNothingOnTheDeskCoversTheBoardAndEverythingIsInTheRoom() {
        let cork = RoomLayout.board
        for (item, frame) in RoomLayout.items {
            XCTAssertTrue(CGRect(x: 0, y: 0, width: 1, height: 1).contains(frame), "\(item)")
            XCTAssertFalse(frame.intersects(cork), "\(item)")
        }
        XCTAssertEqual(Set(RoomLayout.items.map(\.item)), Set(DeskItem.allCases))
        XCTAssertFalse(RoomLayout.switchboard.intersects(cork))
    }

    func testEveryPictureIsThere() {
        for item in DeskItem.allCases { XCTAssertNotNil(AppResources.image("item_\(item.rawValue)"), "\(item)") }
        for name in ["room", "light_ambient", "light_lamp", "light_bulbs"] { XCTAssertNotNil(AppResources.image(name), name) }
    }
}
