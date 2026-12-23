import XCTest
@testable import CozyQuickNoteDesk

private final class GroupStore: NoteStoring {
    var saved: [Note] = []
    var saves = 0
    func load() throws -> [Note] { saved }
    func save(_ notes: [Note]) throws { saved = notes; saves += 1 }
}

private final class GroupReminders: ReminderScheduling {
    var scheduled: Set<UUID> = []
    func schedule(noteID: UUID, text: String, at date: Date) { scheduled.insert(noteID) }
    func cancel(noteID: UUID) { scheduled.remove(noteID) }
    func syncAll(_ notes: [Note]) {}
}

@MainActor
final class SelectionTests: XCTestCase {
    private let store = GroupStore()
    private let reminders = GroupReminders()
    private lazy var manager = NoteManager(store: store, saveDelay: 60, reminders: reminders)
    private var played: [SoundEffect] = []

    private func makeNotes(_ count: Int = 4) -> [Note] {
        for i in 0..<count {
            let note = manager.addNote(text: "note \(i)", color: .sage)
            manager.move(id: note.id, toX: 0.2 + Double(i) * 0.15, y: 0.3 + Double(i) * 0.1)
        }
        manager.play = { [weak self] in self?.played.append($0) }
        return manager.notes
    }

    func testArchivingAGroupIsOneStepAndOneSound() {
        let before = makeNotes()
        manager.setReminder(id: before[0].id, at: Date().addingTimeInterval(600))
        let ids = Set(before.prefix(3).map(\.id)), saves = store.saves
        manager.complete(ids: ids)
        XCTAssertEqual(manager.activeNotes.map(\.text), ["note 3"])
        XCTAssertEqual(manager.archivedNotes.count, 3)
        XCTAssertTrue(reminders.scheduled.isEmpty)
        XCTAssertEqual(store.saves, saves + 1)
        XCTAssertEqual(played, [.tick])
        manager.undoLastStep()
        XCTAssertEqual(manager.activeNotes.count, 4)
        XCTAssertEqual(reminders.scheduled, [before[0].id])
    }

    func testDeletingAGroupAndUndo() {
        let before = makeNotes()
        manager.moveToTrash(ids: Set(before.prefix(2).map(\.id)))
        XCTAssertEqual(manager.trashedNotes.count, 2)
        XCTAssertEqual(played, [.rustle])
        manager.undoLastStep()
        XCTAssertEqual(manager.notes, before)
    }

    func testColourAndStarForAGroupAndUndo() {
        let before = makeNotes()
        manager.updateColor(id: before[1].id, color: .pink)
        let mixed = manager.notes
        let ids = Set(before.prefix(3).map(\.id))

        manager.setColor(.peach, ids: ids)
        XCTAssertEqual(manager.notes.map(\.color), [.peach, .peach, .peach, .sage])
        manager.undoLastStep()
        XCTAssertEqual(manager.notes.map(\.color), mixed.map(\.color))

        manager.toggleImportant(id: before[0].id)
        manager.toggleImportant(ids: ids)                       // some have it: now all do
        XCTAssertEqual(manager.notes.map(\.isImportant), [true, true, true, false])
        manager.toggleImportant(ids: ids)                       // all have it: now none does
        XCTAssertEqual(manager.notes.map(\.isImportant), [false, false, false, false])
        manager.updateText(id: before[0].id, text: "typed since")
        manager.undoLastStep()
        XCTAssertEqual(manager.notes.map(\.isImportant), [true, true, true, false])
        XCTAssertEqual(manager.notes[0].text, "typed since")
    }

    func testAGroupKeepsItsArrangementEvenAtTheEdge() {
        let before = makeNotes()
        manager.moveTogether(ids: Set(before.map(\.id)), dx: 5, dy: -5)
        for (old, new) in zip(before, manager.notes) {
            XCTAssertEqual(new.positionX - manager.notes[0].positionX, old.positionX - before[0].positionX, accuracy: 0.0001)
            XCTAssertEqual(new.positionY - manager.notes[0].positionY, old.positionY - before[0].positionY, accuracy: 0.0001)
            XCTAssertTrue((0.049...0.951).contains(new.positionX) && (0.079...0.841).contains(new.positionY))
        }
        manager.undoLastStep()
        XCTAssertEqual(manager.notes.map(\.positionX), before.map(\.positionX))
        XCTAssertEqual(manager.notes.map(\.positionY), before.map(\.positionY))
    }

    func testANoteBeyondTheEdgeIsNotPulledAround() {
        let before = makeNotes(2)
        manager.tidy(.date, on: CGSize(width: 1000, height: 500)) { _ in CGRect(x: -20, y: -20, width: 40, height: 40) }
        let tidy = manager.notes
        manager.moveTogether(ids: Set(before.map(\.id)), dx: 0, dy: 0)
        XCTAssertEqual(manager.notes.map(\.positionX), tidy.map(\.positionX))
        XCTAssertEqual(manager.notes.map(\.positionY), tidy.map(\.positionY))
    }

    func testOnlyNotesOnTheBoardAreTouched() {
        let before = makeNotes()
        manager.complete(id: before[0].id)
        manager.moveToTrash(id: before[1].id)
        let ids = Set(before.map(\.id)).union([UUID()])
        manager.setColor(.cream, ids: ids)
        XCTAssertEqual(manager.notes.map(\.color), [.sage, .sage, .cream, .cream])
        manager.complete(ids: [])
        manager.moveToTrash(ids: [UUID()])
        XCTAssertEqual(manager.activeNotes.count, 2)
    }

    func testSoundsForSingleNotes() {
        let notes = makeNotes(1)
        manager.addNote(text: "new", color: .sage)
        manager.complete(id: notes[0].id, afterFade: 60)
        manager.prepareToQuit()
        XCTAssertEqual(played, [.pin, .tick])                   // one tick, although it is filed later
    }
}
