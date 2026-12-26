import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class NotePictureTests: XCTestCase {
    private var directory: URL!
    private var pictures: URL { directory.appendingPathComponent("Pictures") }
    private let photo = NotePicture(file: "A.jpg", aspect: 1.5)

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("PictureTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("Pictures"), withIntermediateDirectories: true)
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    private func manager() -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: Quiet(),
                    defaults: UserDefaults(suiteName: directory.lastPathComponent)!)
    }

    private func version() throws -> Int {
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("notes.json"))) as? [String: Any]
        return try XCTUnwrap(json?["version"] as? Int)
    }

    // MARK: - Layout

    func testPictureAndWordsNeverMeetAndStayOnThePaper() {
        for design in NoteDesign.allCases {
            for aspect in [0.05, 0.46, 0.75, 1, 1.5, 2.4, 20] {
                for hasWords in [true, false] {
                    let places = design.places(aspect: aspect, hasWords: hasWords), all = design.textRect
                    guard let print = places.picture else { return XCTFail("no picture") }
                    let name = "\(design) \(aspect)"
                    XCTAssertGreaterThanOrEqual(print.minX, all.minX - 0.001, name)
                    XCTAssertLessThanOrEqual(print.maxX, all.maxX + 0.001, name)
                    XCTAssertGreaterThanOrEqual(places.words.minY, print.maxY, name)
                    XCTAssertEqual(places.words.maxY, all.maxY, accuracy: 0.001, name)
                    XCTAssertGreaterThan(places.words.height * 160 * NotePicture.growth, 18, name)          // a line to write on
                    let edges = 2 * NotePicture.edge
                    if (0.2...8).contains(aspect) {
                        XCTAssertEqual(Double((print.width - edges) / (print.height - edges)), aspect, accuracy: 0.001, name)   // not cropped, not stretched
                    }
                }
            }
            XCTAssertEqual(design.places(aspect: nil, hasWords: true).words, design.textRect)         // as before
            XCTAssertNil(design.places(aspect: .nan, hasWords: true).picture)
        }
    }

    // MARK: - Notes

    func testAPictureIsSavedAndTheOlderFileIsKeptOnce() throws {
        let first = manager()
        let note = first.addNote(text: "timetable", color: .sage)
        XCTAssertEqual(try version(), 1)
        let before = try Data(contentsOf: directory.appendingPathComponent("notes.json"))
        first.setPicture(photo, of: note.id)
        XCTAssertEqual(try version(), 3)
        first.setPicture(nil, of: note.id)
        XCTAssertEqual(try version(), 3)                                              // it does not go back and forth
        first.setPicture(photo, of: note.id)
        XCTAssertEqual(manager().notes.first?.picture, photo)

        let copies = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains("backup-") }
        XCTAssertEqual(copies.count, 1)
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(copies[0])), before)
    }

    func testReplacingAndRemovingCanBeUndone() {
        let manager = manager(), other = NotePicture(file: "B.jpg", aspect: 1)
        let note = manager.addNote(text: "x", color: .sage, picture: photo)
        manager.setPicture(other, of: note.id)
        XCTAssertEqual(manager.notes[0].picture, other)
        manager.updateText(id: note.id, text: "typed since")
        manager.undoLastStep()
        XCTAssertEqual(manager.notes[0].picture, photo)
        XCTAssertEqual(manager.notes[0].text, "typed since")
        manager.setPicture(nil, of: note.id)
        XCTAssertNil(manager.notes[0].picture)
        manager.undoLastStep()
        XCTAssertEqual(manager.notes[0].picture, photo)
    }

    func testADroppedPictureBecomesANoteWhereItFell() {
        let manager = manager()
        manager.addNote(text: "", color: .sage, picture: photo, at: CGPoint(x: 0.3, y: 0.6))
        XCTAssertEqual(manager.notes[0].positionX, 0.3, accuracy: 0.001)
        XCTAssertEqual(manager.notes[0].positionY, 0.6, accuracy: 0.001)
        manager.addNote(text: "", color: .sage, picture: photo, at: CGPoint(x: 1.4, y: -1))        // always within reach
        XCTAssertEqual(manager.notes[1].positionX, 0.95, accuracy: 0.001)
    }

    func testADamagedPictureDoesNotCondemnTheNote() throws {
        manager().addNote(text: "precious", color: .sage, picture: photo)
        let file = directory.appendingPathComponent("notes.json")
        let text = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\"aspect\"", with: "\"aspekt\"")
        try Data(text.utf8).write(to: file)
        let again = manager()
        XCTAssertNil(again.loadNotice)
        XCTAssertEqual(again.notes.map(\.text), ["precious"])
        XCTAssertNil(again.notes[0].picture)
    }

    // MARK: - Letting go of pictures

    private func put(_ name: String, daysOld: Double = 3) throws {
        let file = pictures.appendingPathComponent(name)
        try Data("picture".utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-daysOld * 86_400)], ofItemAtPath: file.path)
    }

    private func left() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: pictures.path).sorted() }

    func testOnlyPicturesThatNothingNeedsAreDeleted() throws {
        for name in ["A.jpg", "trash.jpg", "backup.jpg", "older.jpg", "leaf.jpg", "unused.jpg"] { try put(name) }
        try put("fresh.jpg", daysOld: 0.1)
        let manager = manager()
        manager.addNote(text: "", color: .sage, picture: photo)
        manager.moveToTrash(id: manager.addNote(text: "", color: .sage, picture: NotePicture(file: "trash.jpg", aspect: 1)).id)
        let backups = directory.appendingPathComponent("Backups")
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        try Data("{\"file\":\"backup.jpg\"}".utf8).write(to: backups.appendingPathComponent("notes-2026-01-01.json"))
        try Data("damaged, but older.jpg".utf8).write(to: directory.appendingPathComponent("notes.damaged-1.json"))

        XCTAssertEqual(PictureCleaner.clean(pictures: pictures, notes: directory, keeping: ["leaf.jpg"]), ["unused.jpg"])
        XCTAssertEqual(try left(), ["A.jpg", "backup.jpg", "fresh.jpg", "leaf.jpg", "older.jpg", "trash.jpg"])

        manager.emptyTrash()
        XCTAssertEqual(PictureCleaner.clean(pictures: pictures, notes: directory, keeping: ["leaf.jpg"]), ["trash.jpg"])
    }

    func testNothingIsDeletedWhenTheNotesCannotBeSeen() throws {
        try put("A.jpg")
        XCTAssertEqual(PictureCleaner.clean(pictures: pictures, notes: directory), [])            // there is no notes file
        try Data("{}".utf8).write(to: directory.appendingPathComponent("notes.json"))
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("cannot-be-read.json"), withIntermediateDirectories: true)
        XCTAssertEqual(PictureCleaner.clean(pictures: pictures, notes: directory), [])
        XCTAssertEqual(try left(), ["A.jpg"])
    }
}

private struct Quiet: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
