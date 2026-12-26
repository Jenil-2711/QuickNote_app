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

    func testNoModeFlashesMoreThanThreeTimesASecond() {
        for mode in LightMode.allCases where mode != .steady {
            for speed in stride(from: -1.0, through: 3, by: 0.1) {
                XCTAssertGreaterThanOrEqual(mode.period(speed: speed), LightMode.shortestFlash, "\(mode) at \(speed)")
            }
        }
    }

    func testChoicesSavedByEarlierVersionsKeepTheirMeaning() {
        XCTAssertEqual(LightMode(rawValue: "blink")?.label, "Slow blink")
        XCTAssertEqual(LightMode(rawValue: "twinkle"), .twinkle)
        XCTAssertEqual(LightMode(rawValue: "flow"), .flow)
    }

    func testTheColourWheelGoesRoundSmoothly() {
        for step in 0..<48 {
            let a = LightColor.wheel(Double(step) / 48), b = LightColor.wheel(Double(step + 1) / 48)
            for (x, y) in [(a.red, b.red), (a.green, b.green), (a.blue, b.blue)] {
                XCTAssertLessThan(abs(x - y), 0.11)
                XCTAssertTrue((0.0...1.0).contains(x))
            }
        }
        XCTAssertEqual(LightColor.wheel(0).red, LightColor.wheel(1).red, accuracy: 0.0001)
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
        XCTAssertEqual(Set(RoomLayout.items.map(\.item)), Set(DeskItem.allCases.filter { $0 != .cushion }))
        XCTAssertFalse(RoomLayout.switchboard.intersects(cork))
    }

    func testEveryPictureIsThere() {
        for item in DeskItem.allCases { XCTAssertNotNil(AppResources.image("item_\(item.rawValue)"), "\(item)") }
        for name in ["room", "room_window", "window_glass", "weather_clouds", "room_open", "wall_free", "wall_wood", "wall_brick", "wall_hexagons", "wall_hexagonGlow", "board", "front_photo1", "front_photo2", "front_books", "light_ambient", "light_lamp", "light_bulbs"] { XCTAssertNotNil(AppResources.image(name), name) }
    }

    // MARK: - Notes at night

    private func contrast(_ a: LightColor, _ b: LightColor) -> Double {
        func luminance(_ c: LightColor) -> Double {
            func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue)
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    func testNotesAreUnchangedByDayAndClearlyDarkerAtNight() {
        XCTAssertEqual(Daylight.tone(in: Daylight.day, lamp: 0.8, bulbs: 0.8, bulbsColor: .warmWhite), .white)
        XCTAssertLessThan(Daylight.tone(in: Daylight.night, lamp: 0.8, bulbs: 0.8, bulbsColor: .warmWhite).brightness, 0.75)
        XCTAssertLessThan(Daylight.tone(in: Daylight.night, lamp: 0, bulbs: 0, bulbsColor: .warmWhite).brightness, 0.65)
    }

    func testEveryNoteStaysReadableInEveryLight() {
        for hour in stride(from: 0.0, through: 24, by: 0.5) {
            for light in LightColor.presets.map(\.color) + [.white] {
                for level in [0.0, 1.0] {
                    let tone = Daylight.tone(in: Daylight.light(atHour: hour), lamp: level, bulbs: level, bulbsColor: light)
                    for color in NoteColor.allCases {
                        XCTAssertGreaterThanOrEqual(contrast(color.light.lit(by: tone), Daylight.ink(in: tone)), 4.5,
                                                    "\(color) at \(hour)")
                        XCTAssertGreaterThanOrEqual(contrast(color.light.lit(by: tone), Daylight.link(in: tone)), 4.5,
                                                    "link on \(color) at \(hour)")
                    }
                }
            }
        }
    }

    func testNotesAtNightAreStillLighterThanTheBoard() {
        let cork = LightColor(red: 0.77, green: 0.59, blue: 0.40)
        let onTheBoard = LightColor(red: Daylight.night.red + 0.25, green: Daylight.night.green + 0.21, blue: Daylight.night.blue + 0.14)
        let tone = Daylight.tone(in: Daylight.night, lamp: 0, bulbs: 0, bulbsColor: .warmWhite)
        for color in NoteColor.allCases {
            XCTAssertGreaterThan(color.light.lit(by: tone).brightness, cork.lit(by: onTheBoard).brightness + 0.05, "\(color)")
        }
    }

    func testPanelsAndButtonsStayReadableWhenShaded() {
        for hour in stride(from: 0.0, through: 24, by: 0.5) {
            let tone = Daylight.tone(in: Daylight.light(atHour: hour), lamp: 0, bulbs: 0, bulbsColor: .white)
            let shade = Daylight.shade(in: tone)
            func seen(_ color: LightColor) -> LightColor { color.mixed(with: Daylight.shadeColor, shade) }
            let paper = LightColor(red: 0.93, green: 0.89, blue: 0.80)
            XCTAssertGreaterThanOrEqual(contrast(seen(paper), seen(paper.mixed(with: .ink, 0.9))), 4.5, "small text at \(hour)")
            for button in [LightColor.sage, .terracotta] {
                XCTAssertGreaterThanOrEqual(contrast(seen(.cream), seen(button.lit(by: tone))), 4.5, "button at \(hour)")
            }
        }
    }
}
