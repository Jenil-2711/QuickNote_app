import XCTest
@testable import CozyQuickNoteDesk

private final class RecordingStore: NoteStoring {
    var saved: [Note] = []
    func load() throws -> [Note] { saved }
    func save(_ notes: [Note]) throws { saved = notes }
}

@MainActor
final class NoteImportanceTests: XCTestCase {

    func testNotesFromOlderFilesAreNotImportant() throws {
        let json = """
        {"id":"\(UUID().uuidString)","text":"old note","color":"sage","shape":"tapePad","isCompleted":false,
        "createdAt":"2026-11-20T10:00:00Z","updatedAt":"2026-11-20T10:00:00Z",
        "positionX":0.4,"positionY":0.5,"tiltDegrees":1,"displayOrder":2}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let note = try decoder.decode(Note.self, from: Data(json.utf8))
        XCTAssertFalse(note.isImportant)
        XCTAssertEqual(note.text, "old note")
    }

    func testTheMarkCanBeSetClearedAndIsSaved() {
        let store = RecordingStore()
        let manager = NoteManager(store: store, saveDelay: 60)
        let note = manager.addNote(text: "pay rent", color: .peach)

        manager.toggleImportant(id: note.id)
        XCTAssertEqual(store.saved.first?.isImportant, true)

        manager.toggleImportant(id: note.id)
        XCTAssertEqual(store.saved.first?.isImportant, false)
    }

    func testTheMarkSurvivesSavingAndLoadingAFile() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let manager = NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60)
        let note = manager.addNote(text: "submit report", color: .pink)
        manager.toggleImportant(id: note.id)

        let reloaded = try JSONNoteStore(directory: directory).load()
        XCTAssertEqual(reloaded.first?.isImportant, true)
    }

    func testImportantNotesSortToTheFront() {
        let manager = NoteManager(store: RecordingStore(), saveDelay: 60)
        let first = manager.addNote(text: "first", color: .yellow)
        manager.addNote(text: "second", color: .sage)
        manager.addNote(text: "third", color: .cream)

        manager.toggleImportant(id: first.id)
        XCTAssertEqual(manager.activeNotes.last?.text, "first")     // the last one is drawn in front
    }

    func testSearchListsImportantNotesFirst() {
        let manager = NoteManager(store: RecordingStore(), saveDelay: 60)
        manager.addNote(text: "exam plan newer", color: .yellow)
        let older = manager.addNote(text: "exam plan important", color: .sage)
        manager.toggleImportant(id: older.id)

        let results = NoteSearch.results(for: "exam", in: manager.notes)
        XCTAssertEqual(results.first?.text, "exam plan important")
    }
}
