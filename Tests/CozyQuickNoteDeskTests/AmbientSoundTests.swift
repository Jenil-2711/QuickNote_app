import XCTest
@testable import CozyQuickNoteDesk

final class AmbientSoundTests: XCTestCase {
    private func files(_ names: String...) -> [URL] { names.map { URL(fileURLWithPath: "/music/\($0)") } }

    func testOnlySongsAreTakenInTheOrderOfTheirNames() {
        let list = MusicList(files: files("song 10.mp3", "cover.jpg", "song 2.M4A", ".hidden.mp3", "notes.txt", "a.flac"))
        XCTAssertEqual(list.songs.map(\.lastPathComponent), ["a.flac", "song 2.M4A", "song 10.mp3"])
    }

    func testTheListGoesRoundInBothDirections() {
        let list = MusicList(files: files("a.mp3", "b.mp3", "c.mp3"))
        XCTAssertEqual(list.song(after: list.songs[2])?.lastPathComponent, "a.mp3")
        XCTAssertEqual(list.song(after: list.songs[0], step: -1)?.lastPathComponent, "c.mp3")
        XCTAssertEqual(list.song(after: nil)?.lastPathComponent, "a.mp3")
        XCTAssertEqual(list.song(after: URL(fileURLWithPath: "/gone.mp3"))?.lastPathComponent, "a.mp3")
        XCTAssertNil(MusicList(files: []).song(after: nil))
    }

    func testASongIsFoundByPartOfItsName() {
        let list = MusicList(files: files("Quiet_Evening_160K.mp3", "Café Rain.mp3", "Café Rain.mp3"))
        XCTAssertEqual(list.songs.count, 2)
        XCTAssertEqual(list.matching("quiet eve").map(\.lastPathComponent), ["Quiet_Evening_160K.mp3"])
        XCTAssertEqual(list.matching(" cafe ").count, 1)
        XCTAssertEqual(list.matching("").count, 2)
        XCTAssertTrue(list.matching("zzz").isEmpty)
    }

    func testFileNamesBecomeReadableTitles() {
        func title(_ name: String) -> String { MusicList.title(of: URL(fileURLWithPath: "/music/\(name)")) }
        XCTAssertEqual(title("Quiet_Evening_-_slowedMP3_160K.mp3"), "Quiet Evening - slowed")
        XCTAssertEqual(title("01 Morning.m4a"), "01 Morning")
        XCTAssertEqual(title("Area 51.mp3"), "Area 51")
        XCTAssertEqual(title("MP3_160K.mp3"), "MP3_160K.mp3")
    }
}
