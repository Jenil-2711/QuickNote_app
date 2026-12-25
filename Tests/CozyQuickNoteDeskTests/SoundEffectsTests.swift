import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class SoundEffectsTests: XCTestCase {
    func testSoundsAreOffUntilYouSwitchThemOnAndThenRemembered() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SoundEffectsTests-\(UUID().uuidString)"))
        let first = SoundEffects(defaults: defaults)
        XCTAssertFalse(first.isOn)
        XCTAssertEqual(first.volume, 0.5)
        first.isOn = true
        first.volume = 0.2
        let second = SoundEffects(defaults: defaults)
        XCTAssertTrue(second.isOn)
        XCTAssertEqual(second.volume, 0.2)
    }

    func testEverySoundIsThereAndShort() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SoundEffectsTests-\(UUID().uuidString)"))
        let effects = SoundEffects(defaults: defaults)
        for effect in SoundEffect.allCases {
            let sound = try XCTUnwrap(effects.sound(effect), effect.rawValue)
            XCTAssertTrue((0.05...([.chime, .bell].contains(effect) ? 3.0 : 1.0)).contains(sound.duration), effect.rawValue)
        }
    }
}
