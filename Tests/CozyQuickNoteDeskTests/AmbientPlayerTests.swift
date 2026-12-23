import AVFoundation
import XCTest
@testable import CozyQuickNoteDesk

/// Rules and files only: the volume is 0, so nothing is heard while testing.
@MainActor
final class AmbientPlayerTests: XCTestCase {
    private func makePlayer() throws -> AmbientPlayer {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "AmbientPlayerTests-\(UUID().uuidString)"))
        defaults.set(0.0, forKey: "ambient.volume")
        return AmbientPlayer(defaults: defaults)
    }

    func testItIsSilentUntilYouSwitchItOn() throws {
        let player = try makePlayer()
        player.roomMoved(open: true)
        XCTAssertFalse(player.isOn)
        XCTAssertFalse(player.isAudible)
    }

    /// Working in another app or minimising the room does not close it, so only closing stops the sound.
    func testOnlyClosingTheRoomStopsIt() throws {
        let player = try makePlayer()
        player.roomMoved(open: true)
        player.choose(.sea)
        try XCTSkipUnless(player.isOn, "this machine cannot open sounds")
        XCTAssertTrue(player.isAudible)
        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        XCTAssertTrue(player.isAudible)
        player.roomMoved(open: false)
        XCTAssertFalse(player.isAudible)
        XCTAssertTrue(player.isOn)                              // still your choice when the room opens again
    }

    /// Without the room open nothing is played, so the files need not be real songs.
    func testYouCanChooseSongsOrAFolderAndTheyAreRemembered() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["a.mp3", "b.m4a", "cover.jpg"] { try Data([0]).write(to: folder.appendingPathComponent(name)) }
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "AmbientPlayerTests-\(UUID().uuidString)"))
        defaults.set(0.0, forKey: "ambient.volume")

        let player = AmbientPlayer(defaults: defaults)
        player.useMusic([folder.appendingPathComponent("b.m4a")])
        XCTAssertEqual(player.music.songs.map(\.lastPathComponent), ["b.m4a"])
        XCTAssertEqual(player.sound, .music)
        player.useMusic([folder])
        XCTAssertEqual(player.music.songs.map(\.lastPathComponent), ["a.mp3", "b.m4a"])

        let later = AmbientPlayer(defaults: defaults)
        later.loadMusic()
        XCTAssertEqual(later.music.songs.map(\.lastPathComponent), ["a.mp3", "b.m4a"])
    }

    /// With real sound files: next, back, round the end, past a broken file, and pause.
    func testNextBackAndPause() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let real = try XCTUnwrap(AppResources.bundle.url(forResource: "sound_pin", withExtension: "wav"))
        for name in ["a.wav", "b.wav", "d.wav"] { try FileManager.default.copyItem(at: real, to: folder.appendingPathComponent(name)) }
        try Data("broken".utf8).write(to: folder.appendingPathComponent("c.wav"))

        let player = try makePlayer()
        player.roomMoved(open: true)
        player.useMusic([folder])
        try XCTSkipUnless(player.isOn, "this machine cannot open sounds")
        func now() -> String? { player.song?.lastPathComponent }
        XCTAssertEqual(now(), "a.wav")
        player.nextSong()
        XCTAssertEqual(now(), "b.wav")
        player.nextSong()
        XCTAssertEqual(now(), "d.wav")                          // c cannot be played
        player.nextSong(-1)
        XCTAssertEqual(now(), "b.wav")
        player.nextSong(-1)
        XCTAssertEqual(now(), "a.wav")
        player.nextSong(-1)
        XCTAssertEqual(now(), "d.wav")

        player.toggle()
        XCTAssertFalse(player.isAudible)
        XCTAssertEqual(now(), "d.wav")                          // carries on with the same song
        player.toggle()
        XCTAssertTrue(player.isAudible)
        XCTAssertEqual(now(), "d.wav")
        player.roomMoved(open: false)
    }

    func testEverySoundIsThereAndLongEnoughToLoop() throws {
        for sound in AmbientSound.builtIn {
            let url = try XCTUnwrap(AppResources.bundle.url(forResource: "ambient_\(sound.rawValue)", withExtension: "wav"), sound.rawValue)
            let file = try AVAudioFile(forReading: url)
            XCTAssertGreaterThan(Double(file.length) / file.fileFormat.sampleRate, 20, sound.rawValue)
        }
    }

    func testAFolderWithoutSongsIsRefused() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let player = try makePlayer()
        player.useMusic([folder])
        XCTAssertNotNil(player.problem)
        XCTAssertTrue(player.music.songs.isEmpty)
        XCTAssertFalse(player.isOn)
    }
}
