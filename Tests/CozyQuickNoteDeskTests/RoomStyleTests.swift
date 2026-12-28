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

    func testTheHighRiseBeginsWithItsView() {
        XCTAssertEqual(RoomStyle.highrise.usualView, .skyline)
        XCTAssertTrue(WindowView.skyline.isWindow)
        XCTAssertEqual(WindowView.wall.label(in: .highrise), "Concrete")
        XCTAssertEqual(WindowView.sea.label(in: .highrise), "Sea")
        XCTAssertEqual(RoomStyle.highrise.names("item_books", .winter).last, "item_books")
    }

    func testTheLibraryHasBooksForAWall() {
        XCTAssertEqual(RoomStyle.library.usualView, .wall)
        XCTAssertEqual(WindowView.wall.label(in: .library), "Bookshelves")
        XCTAssertEqual(WindowView.wall.label(in: .study), WindowView.wall.label)
        XCTAssertEqual(RoomStyle.library.lightsName, "Brass lights")
        XCTAssertEqual(Set(RoomStyle.allCases.map(\.wallName)).count, RoomStyle.allCases.count)
    }

    func testTheTrainLooksOutAtTheHills() {
        XCTAssertEqual(RoomStyle.train.usualView, .hills)
        XCTAssertEqual(WindowView.wall.label(in: .train), "Blind down")
        XCTAssertEqual(RoomStyle.train.lightsName, "Wall lamps")
        for style in RoomStyle.allCases { XCTAssertTrue(style.usualView == .wall || style.usualView.isWindow, style.label) }
    }

    func testTheAtticLooksOutAtTheMountains() {
        XCTAssertEqual(RoomStyle.attic.usualView, .mountains)
        XCTAssertEqual(WindowView.wall.label(in: .attic), "Shutters closed")
        XCTAssertEqual(RoomStyle.attic.lightsName, "String of lights")
        XCTAssertFalse(RoomStyle.attic.modes.contains { !RoomStyle.studio.modes.contains($0) })
    }

    func testTheCafeLooksOutAtTheStreet() {
        XCTAssertEqual(RoomStyle.cafe.usualView, .street)
        XCTAssertTrue(WindowView.street.isWindow)
        XCTAssertEqual(WindowView.wall.label(in: .cafe), "Curtain drawn")
        XCTAssertEqual(RoomStyle.cafe.lightsName, "Hanging lamps")
        XCTAssertEqual(Set(WindowView.drawn.map(\.label)).count, WindowView.drawn.count)
    }

    func testThingsBesideThePictureGetTheLightOfTheirRoom() {
        let night = Daylight.night, usual = Daylight.onDesk(in: night, lamp: 0.8, bulbs: 0.8, bulbsColor: .warmWhite)
        XCTAssertEqual(RoomStyle.study.onDeskExposed(in: night, lamp: 0.8, bulbs: 0.8, bulbsColor: .warmWhite), usual)
        for style in RoomStyle.allCases where !style.hasBulbs {
            let tone = style.onDeskExposed(in: night, lamp: 0.8, bulbs: 0.8, bulbsColor: .warmWhite)
            XCTAssertLessThan(tone.brightness, usual.brightness, style.label)
            XCTAssertGreaterThan(tone.red, tone.blue, "warm light makes the kitten warm in the \(style.label)")
        }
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
        for style in RoomStyle.allCases where !style.hasBulbs {
            for hour in [Daylight.night, Daylight.sunset, Daylight.day] {
                let outside = style.daylight(hour), strength = Daylight.lampStrength(in: hour) * style.lampsLeft(in: hour) * 0.8
                for (name, color) in LightColor.presets {
                    let strips = style.lights(color), level = min(1, strength * style.lightsShare), lamp = 0.5 * strength * style.lampShare
                    for (part, own) in [(\LightColor.red, 1.0), (\.green, 0.8), (\.blue, 0.52)] {
                        let sum = (outside[keyPath: part] + strips[keyPath: part] * level + own * lamp) * style.exposure
                        XCTAssertLessThan(sum, 1.02, "\(name) in the \(style.label)")
                    }
                }
            }
        }
        let studio = RoomStyle.studio, night = studio.daylight(Daylight.night)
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
