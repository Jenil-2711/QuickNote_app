import XCTest
@testable import CozyQuickNoteDesk

final class RoomStyleTests: XCTestCase {
    func testTheFirstRoomIsAsItAlwaysWas() {
        let study = RoomStyle.study
        XCTAssertEqual(study.names("room", nil), ["room"])
        XCTAssertEqual(study.names("room", .winter), ["season_winter_room", "room"])
        XCTAssertEqual(study.exposure, 1)
        XCTAssertEqual(study.daylight(Daylight.night), Daylight.night)
        XCTAssertEqual(study.lights(.warmWhite), .warmWhite)
        for mode in LightMode.allCases { XCTAssertEqual(study.mode(mode), mode) }
        XCTAssertEqual(WindowView.wall.label(in: .study), "Cream")
    }

    func testTheStudioTakesWhatItDoesNotHaveFromTheFirstRoom() {
        XCTAssertEqual(RoomStyle.studio.names("item_books", .autumn), ["studio_season_autumn_item_books", "studio_item_books", "item_books"])
        XCTAssertEqual(RoomStyle.studio.names("item_cushion", nil), ["studio_item_cushion", "item_cushion"])
    }

    func testStripsHaveNoSingleBulbs() {
        let studio = RoomStyle.studio
        XCTAssertEqual(studio.mode(.twinkle), .steady)
        XCTAssertEqual(studio.mode(.chase), .steady)
        XCTAssertEqual(studio.mode(.flow), .flow)
        for mode in studio.modes { XCTAssertEqual(studio.mode(mode), mode) }
    }

    /// Warm light may not turn green: where all lights come together, no colour reaches its limit.
    func testAllLightsTogetherStayBelowTheLimit() {
        let studio = RoomStyle.studio, night = studio.daylight(Daylight.night)
        let strength = Daylight.lampStrength(in: Daylight.night)
        for (name, color) in LightColor.presets {
            let strips = studio.lights(color), level = min(1, 0.8 * strength * studio.lightsShare), lamp = 0.5 * 0.8 * strength * studio.lampShare
            for (part, own) in [(\LightColor.red, 1.0), (\.green, 0.8), (\.blue, 0.52)] {
                let sum = (night[keyPath: part] + strips[keyPath: part] * level + own * lamp) * studio.exposure
                XCTAssertLessThan(sum, 1.02, name)
            }
        }
        XCTAssertLessThan(night.brightness, Daylight.night.brightness * 0.95)
        XCTAssertGreaterThan(studio.daylight(Daylight.day).brightness, Daylight.day.brightness * 0.9)
    }

    /// Notes are easy to read in the light of the strips, and nothing changes in the first room.
    func testTheStripsLightTheNotes() {
        func notes(_ style: RoomStyle) -> LightColor {
            Daylight.tone(in: Daylight.night, lamp: 0, bulbs: 0.8 * style.notesShare, bulbsColor: .warmWhite)
        }
        XCTAssertEqual(notes(.study), Daylight.tone(in: Daylight.night, lamp: 0, bulbs: 0.8, bulbsColor: .warmWhite))
        XCTAssertGreaterThan(notes(.studio).brightness, notes(.study).brightness + 0.1)
        XCTAssertLessThan(notes(.studio).brightness, 0.95)
    }

    func testEveryRoomHasItsNameAndItsWords() {
        XCTAssertEqual(Set(RoomStyle.allCases.map(\.label)).count, RoomStyle.allCases.count)
        for style in RoomStyle.allCases { XCTAssertFalse(style.hint.isEmpty) }
        XCTAssertEqual(RoomStyle(rawValue: "studio"), .studio)             // saved under this name
    }
}
