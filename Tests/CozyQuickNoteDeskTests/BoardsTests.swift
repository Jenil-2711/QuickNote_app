import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class BoardsTests: XCTestCase {
    private var directory: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("BoardsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: directory.lastPathComponent))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: directory.lastPathComponent)
        try? FileManager.default.removeItem(at: directory)
    }

    private var file: URL { directory.appendingPathComponent("notes.json") }
    private func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted() }
    private func manager(backups: Bool = false) -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: Quiet(),
                    backups: backups ? BackupStore(directory: directory) : nil, defaults: defaults)
    }

    // MARK: - The notes you already have

    func testYourNotesStayOnTheFirstBoardAndTheFileStaysAsItWas() throws {
        let old = """
        {"version":1,"notes":[{"id":"\(UUID().uuidString)","text":"from before","color":"sage","shape":"tapePad","isCompleted":false,
        "createdAt":"2026-12-01T10:00:00Z","updatedAt":"2026-12-01T10:00:00Z","positionX":0.3,"positionY":0.4,"tiltDegrees":1,"displayOrder":1}]}
        """
        try Data(old.utf8).write(to: file)
        let first = manager()
        XCTAssertEqual(first.boards, [.home])
        XCTAssertEqual(first.activeNotes.map(\.text), ["from before"])
        XCTAssertEqual(first.activeNotes[0].positionX, 0.3)

        first.addNote(text: "one more", color: .pink)
        let text = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(text.contains("board"))                                     // still the format every version can read
        XCTAssertTrue(text.contains("\"version\" : 1"))
        XCTAssertEqual(try files(), ["notes.json"])
    }

    func testTheFileFromBeforeTheSecondBoardIsKept() throws {
        manager().addNote(text: "precious", color: .sage)
        let before = try Data(contentsOf: file)
        let second = manager()
        second.addBoard(name: "College", color: .sage)
        second.addBoard(name: "Ideas", color: .pink)
        let copies = try files().filter { $0.hasPrefix("notes.version1-backup-") }
        XCTAssertEqual(copies.count, 1)
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(copies[0])), before)
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().map(\.text), ["precious"])
    }

    func testAnUnknownBoardNeverHidesANote() throws {
        let first = manager()
        first.addNote(text: "home", color: .sage)
        let college = try XCTUnwrap(first.addBoard(name: "College", color: .sage))
        first.addNote(text: "lecture", color: .sage)
        // The names are damaged; the notes are not.
        let text = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\"name\"", with: "\"nome\"")
        try Data(text.utf8).write(to: file)

        let second = manager()
        XCTAssertNil(second.loadNotice)
        XCTAssertEqual(second.boards.count, 2)
        XCTAssertEqual(second.activeNotes(on: NoteBoard.home.id).map(\.text), ["home"])
        XCTAssertEqual(second.activeNotes(on: college.id).map(\.text), ["lecture"])
    }

    // MARK: - Boards

    func testEachBoardHasItsOwnNotes() throws {
        let first = manager()
        first.addNote(text: "milk", color: .cream)
        let college = try XCTUnwrap(first.addBoard(name: "  College \n", color: .sage))
        XCTAssertEqual(college.name, "College")
        XCTAssertEqual(first.board, college)                                       // the new board is in the room
        XCTAssertTrue(first.activeNotes.isEmpty)
        first.addNote(text: "essay", color: .pink)
        XCTAssertEqual(first.activeNotes.map(\.text), ["essay"])

        let second = manager()
        XCTAssertEqual(second.board, college)                                      // the board you used last
        second.show(NoteBoard.home.id)
        XCTAssertEqual(second.activeNotes.map(\.text), ["milk"])
    }

    func testTheLeafCanPinToAnotherBoard() throws {
        let manager = manager()
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        XCTAssertTrue(manager.addNoteIfSaved(text: "eggs", color: .cream, on: NoteBoard.home.id))
        XCTAssertEqual(manager.board, .home)
        XCTAssertEqual(manager.activeNotes.map(\.text), ["eggs"])
        XCTAssertTrue(manager.activeNotes(on: college.id).isEmpty)
        XCTAssertTrue(manager.addNoteIfSaved(text: "bread", color: .cream, on: UUID()))        // a board that is gone
        XCTAssertEqual(manager.activeNotes.count, 2)
    }

    func testAtMostEightBoards() {
        let manager = manager()
        for i in 2...8 { XCTAssertNotNil(manager.addBoard(name: "", color: .sage), "\(i)") }
        XCTAssertNil(manager.addBoard(name: "too many", color: .sage))
        XCTAssertEqual(manager.boards.map(\.name), ["Home"] + (2...8).map { "Board \($0)" })
    }

    func testNamesColoursAndOrder() throws {
        let manager = manager()
        let a = try XCTUnwrap(manager.addBoard(name: "A", color: .sage)), b = try XCTUnwrap(manager.addBoard(name: "B", color: .pink))
        manager.changeBoard(NoteBoard.home.id, name: "Everything", color: .peach)
        manager.changeBoard(a.id, name: "   ", color: .sage)                          // an empty name changes nothing
        manager.moveBoard(b.id, by: -1)
        manager.moveBoard(b.id, by: -1)
        manager.moveBoard(b.id, by: -1)                                               // already the first
        XCTAssertEqual(self.manager().boards.map(\.name), ["B", "Everything", "A"])
        XCTAssertEqual(self.manager().boards[1].color, .peach)
        XCTAssertEqual(NoteBoard.tidyName(String(repeating: "x", count: 50), instead: "y").count, NoteBoard.longestName)
    }

    func testNotesMoveTogetherAndComeBack() throws {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage), b = manager.addNote(text: "b", color: .sage)
        manager.addNote(text: "c", color: .sage)
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        manager.show(NoteBoard.home.id)
        manager.move(ids: [a.id, b.id], to: college.id)
        XCTAssertEqual(manager.activeNotes.map(\.text), ["c"])
        let there = manager.activeNotes(on: college.id)
        XCTAssertEqual(there.map(\.text), ["a", "b"])
        XCTAssertEqual(there[0].positionX, a.positionX)                               // an empty board: they keep their places
        manager.show(college.id)
        manager.undoLastStep()
        XCTAssertEqual(manager.board, .home)
        XCTAssertEqual(Set(manager.activeNotes.map(\.text)), ["a", "b", "c"])
    }

    func testAMovedNoteDoesNotLieOnAnother() throws {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage)
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        let b = manager.addNote(text: "b", color: .sage)
        manager.move(id: a.id, toX: 0.5, y: 0.5)
        manager.move(id: b.id, toX: 0.5, y: 0.5)
        manager.move(ids: [a.id], to: college.id)
        let moved = try XCTUnwrap(manager.notes.first { $0.id == a.id })
        XCTAssertGreaterThan(abs(moved.positionX - 0.5) + abs(moved.positionY - 0.5), 0.1)
    }

    func testEachBoardHasItsOwnBackground() throws {
        let first = manager()
        first.addNote(text: "milk", color: .cream)
        let before = try Data(contentsOf: file)
        XCTAssertEqual(first.board.background, .cork)
        first.changeBoard(NoteBoard.home.id, name: "Home", color: .cream, background: .cork)
        XCTAssertEqual(try Data(contentsOf: file), before)                          // nothing chosen, nothing changed
        let college = try XCTUnwrap(first.addBoard(name: "College", color: .sage, background: .chalk))
        first.changeBoard(college.id, name: "College", color: .pink)                 // another colour, the same background
        first.changeBoard(NoteBoard.home.id, name: "Home", color: .cream, background: .linen)
        XCTAssertEqual(manager().boards.map(\.background), [.linen, .chalk])

        // One from a newer version becomes cork; the names and the notes stay.
        let text = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\"chalk\"", with: "\"marble\"")
        try Data(text.utf8).write(to: file)
        XCTAssertEqual(manager().boards.map(\.name), ["Home", "College"])
        XCTAssertEqual(manager().boards[1].background, .cork)
        XCTAssertEqual(manager().activeNotes(on: NoteBoard.home.id).map(\.text), ["milk"])
    }

    // MARK: - Deleting a board

    func testADeletedBoardComesBackWithItsNotes() throws {
        let first = manager()
        first.addNote(text: "milk", color: .cream)
        let college = try XCTUnwrap(first.addBoard(name: "College", color: .sage))
        let essay = first.addNote(text: "essay", color: .pink)
        first.addNote(text: "lab", color: .pink)
        let done = first.addNote(text: "done", color: .pink)
        first.complete(id: done.id)
        first.deleteBoard(college.id)
        XCTAssertEqual(first.boards, [.home])
        XCTAssertEqual(first.activeNotes.map(\.text), ["milk"])
        XCTAssertEqual(Set(first.trashedNotes.map(\.text)), ["essay", "lab"])
        XCTAssertEqual(first.archivedNotes.map(\.text), ["done"])

        let second = manager()
        second.syncReminders()
        second.restoreFromTrash(id: essay.id)                                         // also after the app was closed
        XCTAssertEqual(second.boards.map(\.name), ["Home", "College"])
        XCTAssertEqual(second.activeNotes(on: college.id).map(\.text), ["essay"])
        XCTAssertEqual(second.trashedNotes.map(\.text), ["lab"])
    }

    func testDeletingABoardCanBeUndone() throws {
        let manager = manager()
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        manager.addNote(text: "essay", color: .pink)
        manager.deleteBoard(college.id)
        manager.undoLastStep()
        XCTAssertEqual(manager.board.name, "College")
        XCTAssertEqual(manager.activeNotes.map(\.text), ["essay"])
        XCTAssertTrue(manager.trashedNotes.isEmpty)

        let empty = try XCTUnwrap(manager.addBoard(name: "Empty", color: .sage))
        manager.deleteBoard(empty.id)
        manager.undoLastStep()
        XCTAssertEqual(manager.board.name, "Empty")
    }

    func testAnArchivedNoteBringsItsBoardBack() throws {
        let manager = manager()
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        let note = manager.addNote(text: "essay", color: .pink)
        manager.complete(id: note.id)
        manager.deleteBoard(college.id)
        manager.emptyTrash()
        manager.restore(id: note.id)
        XCTAssertEqual(manager.activeNotes(on: college.id).map(\.text), ["essay"])
        XCTAssertEqual(manager.boards.count, 2)
    }

    func testTheLastBoardStaysAndEmptyOnesAreForgotten() throws {
        let manager = manager()
        manager.deleteBoard(NoteBoard.home.id)
        XCTAssertEqual(manager.boards, [.home])

        manager.addNote(text: "old", color: .sage)
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        manager.deleteBoard(NoteBoard.home.id)                                        // the first board may go, too
        XCTAssertEqual(manager.boards, [college])
        XCTAssertEqual(self.manager().boards, [college])
        manager.emptyTrash()
        XCTAssertEqual(manager.allBoards, [college])
        manager.addNote(text: "new", color: .sage)
        XCTAssertEqual(self.manager().activeNotes.map(\.text), ["new"])
    }

    // MARK: - Together with the rest

    func testABackupBringsItsBoardsBack() throws {
        let first = manager(backups: true)
        first.addNote(text: "milk", color: .cream)
        first.addBoard(name: "College", color: .sage)
        first.addNote(text: "essay", color: .pink)
        let kept = directory.appendingPathComponent("Backups/notes-2026-01-01.json")
        try? FileManager.default.createDirectory(at: kept.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: file, to: kept)
        first.deleteBoard(first.board.id)
        first.emptyTrash()

        let backup = try XCTUnwrap(first.listBackups().first { $0.url.lastPathComponent == kept.lastPathComponent })
        try first.restore(from: backup)
        XCTAssertEqual(first.boards.map(\.name), ["Home", "College"])
        XCTAssertEqual(first.activeNotes(on: first.boards[1].id).map(\.text), ["essay"])
        XCTAssertNil(first.warning)
    }

    func testTidyingChangesOnlyOneBoard() throws {
        let manager = manager()
        for i in 0..<30 { manager.addNote(text: "\(i)", color: .sage) }
        manager.tidy(.color, on: CGSize(width: 900, height: 450)) { _ in CGRect(x: -80, y: -90, width: 160, height: 180) }
        let small = manager.noteZoom
        XCTAssertLessThan(small, 1)
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        XCTAssertEqual(manager.noteZoom, 1)
        manager.show(NoteBoard.home.id)
        XCTAssertEqual(manager.noteZoom, small)
        manager.show(college.id)
        manager.undoLastStep()                                                        // undoes the tidying, where it was
        XCTAssertEqual(manager.board, .home)
        XCTAssertEqual(manager.noteZoom, 1)
        XCTAssertEqual(self.manager().noteZoom, 1)
    }
}

private struct Quiet: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
