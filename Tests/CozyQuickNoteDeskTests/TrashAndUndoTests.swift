import XCTest
@testable import CozyQuickNoteDesk

private final class TrashStore: NoteStoring {
    var saved: [Note] = []
    func load() throws -> [Note] { saved }
    func save(_ notes: [Note]) throws { saved = notes }
}

private final class ReminderLog: ReminderScheduling {
    var scheduled: Set<UUID> = []
    func schedule(noteID: UUID, text: String, at date: Date) { scheduled.insert(noteID) }
    func cancel(noteID: UUID) { scheduled.remove(noteID) }
    func syncAll(_ notes: [Note]) {}
}

@MainActor
final class TrashAndUndoTests: XCTestCase {
    private let store = TrashStore()
    private let reminders = ReminderLog()
    private lazy var manager = NoteManager(store: store, saveDelay: 60, reminders: reminders)

    func testADeletedNoteLeavesTheBoardAndSearchButIsKept() {
        let note = manager.addNote(text: "buy milk", color: .sage)
        manager.moveToTrash(id: note.id)
        XCTAssertTrue(manager.activeNotes.isEmpty)
        XCTAssertTrue(manager.archivedNotes.isEmpty)
        XCTAssertTrue(NoteSearch.results(for: "milk", in: manager.notes).isEmpty)
        XCTAssertEqual(manager.trashedNotes.map(\.text), ["buy milk"])
        XCTAssertNotNil(store.saved.first?.deletedAt)
    }

    func testUndoPutsADeletedNoteBackWithItsReminder() {
        let note = manager.addNote(text: "x", color: .sage)
        manager.move(id: note.id, toX: 0.3, y: 0.4)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(600))
        let before = manager.notes[0]

        manager.moveToTrash(id: note.id)
        XCTAssertTrue(reminders.scheduled.isEmpty)
        manager.undoLastStep()
        XCTAssertEqual(manager.notes, [before])
        XCTAssertEqual(reminders.scheduled, [note.id])
        XCTAssertNil(manager.lastStep)
    }

    func testUndoTakesBackATickAndKeepsLaterEdits() {
        let note = manager.addNote(text: "x", color: .sage)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(600))
        manager.complete(id: note.id)
        manager.updateText(id: note.id, text: "edited since")
        manager.undoLastStep()
        XCTAssertEqual(manager.activeNotes.first?.text, "edited since")
        XCTAssertNotNil(manager.activeNotes.first?.reminderDate)
        XCTAssertEqual(reminders.scheduled, [note.id])
    }

    func testUndoBringsBackTheWholeArchive() {
        for text in ["a", "b", "c"] { manager.complete(id: manager.addNote(text: text, color: .pink).id) }
        XCTAssertEqual(manager.moveArchiveToTrash(), 3)
        manager.undoLastStep()
        XCTAssertEqual(Set(manager.archivedNotes.map(\.text)), ["a", "b", "c"])
        XCTAssertTrue(manager.trashedNotes.isEmpty)
    }

    func testRestoringReturnsANoteToWhereItWas() {
        let active = manager.addNote(text: "active", color: .sage)
        let done = manager.addNote(text: "done", color: .sage)
        manager.complete(id: done.id)
        manager.moveToTrash(id: active.id)
        manager.moveToTrash(id: done.id)
        manager.restoreFromTrash(id: active.id)
        manager.restoreFromTrash(id: done.id)
        XCTAssertEqual(manager.activeNotes.map(\.text), ["active"])
        XCTAssertEqual(manager.archivedNotes.map(\.text), ["done"])
    }

    func testNotesLeaveTheTrashAfter30DaysAndNotBefore() throws {
        let note = manager.addNote(text: "old", color: .sage)
        manager.addNote(text: "keep", color: .sage)
        manager.moveToTrash(id: note.id)
        let deleted = try XCTUnwrap(manager.trashedNotes.first?.deletedAt)

        manager.removeExpiredTrash(now: deleted.addingTimeInterval(30 * 86_400 - 60))
        XCTAssertEqual(manager.trashedNotes.count, 1)
        manager.removeExpiredTrash(now: deleted.addingTimeInterval(30 * 86_400 + 1))
        XCTAssertTrue(manager.trashedNotes.isEmpty)
        XCTAssertEqual(manager.notes.map(\.text), ["keep"])
        XCTAssertNil(manager.lastStep)                       // nothing is left to undo
    }

    func testDaysLeft() {
        var note = manager.addNote(text: "x", color: .sage)
        let now = Date()
        note.deletedAt = now
        XCTAssertEqual(note.trashDaysLeft(now: now), 30)
        XCTAssertEqual(note.trashDaysLeft(now: now.addingTimeInterval(1.5 * 86_400)), 29)
        XCTAssertEqual(note.trashDaysLeft(now: now.addingTimeInterval(29.9 * 86_400)), 1)
    }

    func testEmptyingTheTrashTouchesNothingElse() {
        let gone = manager.addNote(text: "gone", color: .sage)
        manager.addNote(text: "board", color: .sage)
        manager.complete(id: manager.addNote(text: "archive", color: .sage).id)
        manager.moveToTrash(id: gone.id)
        manager.emptyTrash()
        XCTAssertEqual(Set(store.saved.map(\.text)), ["board", "archive"])
    }

    func testANoteDeletedWhileItFadesIsNotFiled() {
        let note = manager.addNote(text: "x", color: .sage)
        manager.complete(id: note.id, afterFade: 60)
        manager.moveToTrash(id: note.id)
        manager.prepareToQuit()
        XCTAssertEqual(manager.trashedNotes.first?.isCompleted, false)
    }

    func testOlderFilesHaveNothingInTheTrash() throws {
        let json = """
        {"id":"\(UUID().uuidString)","text":"old","color":"sage","shape":"tapePad","isCompleted":false,
        "createdAt":"2026-11-20T10:00:00Z","updatedAt":"2026-11-20T10:00:00Z",
        "positionX":0.4,"positionY":0.5,"tiltDegrees":1,"displayOrder":2}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        XCTAssertNil(try decoder.decode(Note.self, from: Data(json.utf8)).deletedAt)
    }
}
