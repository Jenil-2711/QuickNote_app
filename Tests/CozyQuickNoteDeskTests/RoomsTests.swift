import XCTest
@testable import CozyQuickNoteDesk

/// Rooms with their own boards and notes: nothing may be lost, and nothing may be seen in the wrong room.
@MainActor
final class RoomsTests: XCTestCase {
    private var directory: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("RoomsTests-\(UUID().uuidString)", isDirectory: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "RoomsTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    private func manager() -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: Quiet(), backups: BackupStore(directory: directory), defaults: defaults)
    }

    private func version() throws -> Int {
        let file = try JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("notes.json"))) as? [String: Any]
        return try XCTUnwrap(file?["version"] as? Int)
    }

    private func link(_ address: String) throws -> Clipping { try XCTUnwrap(Clipping(copied: address, title: nil, address: nil)) }

    func testWithOneRoomTheFileStaysAsItWas() throws {
        let manager = manager()
        manager.addNote(text: "a", color: .sage)
        XCTAssertEqual(try version(), 1)
        XCTAssertEqual(manager.rooms, [.first])
        XCTAssertEqual(manager.room.name, "My study")
        XCTAssertFalse(manager.canDeleteRoom(NoteRoom.first.id))
        let text = try String(contentsOf: directory.appendingPathComponent("notes.json"), encoding: .utf8)
        XCTAssertFalse(text.contains("room"))
    }

    func testARoomHasItsOwnBoardsNotesArchiveAndTrash() throws {
        let manager = manager()
        manager.addNote(text: "old", color: .sage)
        let gone = manager.addNote(text: "old, thrown away", color: .sage), done = manager.addNote(text: "old, done", color: .sage)
        manager.moveToTrash(id: gone.id)
        manager.complete(id: done.id)
        var asked: [UUID] = []
        manager.onRoom = { asked.append($0) }
        let college = try XCTUnwrap(manager.addRoom(name: "College"))
        XCTAssertEqual(manager.room, .first)                                       // you go there yourself
        manager.enter(college.id)
        XCTAssertEqual(asked, [college.id])
        XCTAssertEqual(manager.boards.map(\.name), ["Home"])
        XCTAssertEqual(manager.activeNotes, [])
        XCTAssertEqual(manager.archivedNotes, [])
        XCTAssertEqual(manager.trashedNotes, [])
        manager.addNote(text: "essay", color: .sage)
        manager.addBoard(name: "Exams", color: .sage)
        manager.addNote(text: "maths", color: .sage)
        XCTAssertEqual(manager.boards.count, 2)
        XCTAssertEqual(manager.noteCount(in: college.id), 2)
        XCTAssertEqual(manager.noteCount(in: NoteRoom.first.id), 1)
        XCTAssertEqual(try version(), 7)

        manager.enter(NoteRoom.first.id)
        XCTAssertEqual(manager.activeNotes.map(\.text), ["old"])
        XCTAssertEqual(manager.archivedNotes.map(\.text), ["old, done"])
        XCTAssertEqual(manager.trashedNotes.map(\.text), ["old, thrown away"])
        manager.enter(college.id)
        XCTAssertEqual(manager.board.name, "Exams")                                // where you were

        // The next start.
        let again = self.manager()
        XCTAssertEqual(again.room.name, "College")
        XCTAssertEqual(again.board.name, "Exams")
        XCTAssertEqual(again.activeNotes.map(\.text), ["maths"])
        XCTAssertEqual(again.notes.count, 5)
        XCTAssertNil(again.loadNotice)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: directory.path).contains { $0.hasPrefix("notes.version1-backup") })
    }

    func testEmptyingTheTrashOfOneRoomLeavesTheOthers() throws {
        let manager = manager()
        manager.moveToTrash(id: manager.addNote(text: "here", color: .sage).id)
        manager.enter(try XCTUnwrap(manager.addRoom(name: "B")).id)
        manager.moveToTrash(id: manager.addNote(text: "there", color: .sage).id)
        manager.emptyTrash()
        XCTAssertEqual(manager.notes.map(\.text), ["here"])
    }

    func testLinksStayInTheRoomInWhichTheyWerePinned() throws {
        let manager = manager()
        XCTAssertTrue(manager.pin(try link("https://example.org/one")))
        let other = try XCTUnwrap(manager.addRoom(name: "B"))
        manager.enter(other.id)
        XCTAssertEqual(manager.boards.map(\.name), ["Home"])
        XCTAssertTrue(manager.pin(try link("https://example.org/two")))
        XCTAssertTrue(manager.pin(try link("https://example.org/three")))
        XCTAssertEqual(manager.boards.map(\.name), ["Home", "Links"])
        let links = try XCTUnwrap(manager.boards.last)
        XCTAssertEqual(links.kind, .links)
        XCTAssertNotEqual(links.id, NoteBoard.links.id)
        XCTAssertEqual(manager.strips(on: links.id).count, 2)
        manager.enter(NoteRoom.first.id)
        XCTAssertEqual(manager.strips(on: NoteBoard.links.id).count, 1)
        XCTAssertEqual(self.manager().allBoards.filter(\.hasStrips).count, 2)
    }

    func testADeletedRoomComesBackWithUndoOrWithItsFirstNote() throws {
        let manager = manager()
        manager.addNote(text: "old", color: .sage)
        let room = try XCTUnwrap(manager.addRoom(name: "B"))
        manager.enter(room.id)
        manager.addNote(text: "on the board", color: .sage)
        manager.complete(id: manager.addNote(text: "done", color: .sage).id)
        manager.addBoard(name: "Second", color: .sage)
        manager.deleteRoom(room.id)
        XCTAssertEqual(manager.room, .first)
        XCTAssertEqual(manager.rooms, [.first])
        XCTAssertEqual(manager.activeNotes.map(\.text), ["old"])
        XCTAssertEqual(Set(manager.trashedNotes.map(\.text)), ["on the board", "done"])      // seen from here
        XCTAssertTrue(manager.boardPrefix(for: manager.trashedNotes[0]).hasPrefix("B  ·  "))

        manager.undoLastStep()
        XCTAssertEqual(manager.room.name, "B")
        XCTAssertEqual(manager.boards.map(\.name), ["Home", "Second"])
        XCTAssertEqual(manager.archivedNotes.map(\.text), ["done"])
        XCTAssertEqual(manager.trashedNotes, [])

        manager.deleteRoom(room.id)
        let again = self.manager()
        XCTAssertEqual(again.rooms, [.first])
        let note = try XCTUnwrap(again.trashedNotes.first { $0.text == "on the board" })
        again.restoreFromTrash(id: note.id)
        XCTAssertEqual(again.rooms.map(\.name), ["My study", "B"])
        XCTAssertEqual(again.activeNotes(on: note.board).map(\.text), ["on the board"])
        again.enter(room.id)
        XCTAssertEqual(again.trashedNotes.map(\.text), ["done"])
    }

    func testADeletedRoomIsForgottenWithItsLastNote() throws {
        let manager = manager(), room = try XCTUnwrap(manager.addRoom(name: "B"))
        defaults.set(true, forKey: RoomKeys.key("room.lampOn", room.id))
        manager.enter(room.id)
        manager.addNote(text: "x", color: .sage)
        manager.deleteRoom(room.id)
        XCTAssertEqual(manager.allRooms.count, 2)
        manager.emptyTrash()
        XCTAssertEqual(manager.allRooms, [.first])
        XCTAssertNil(defaults.object(forKey: RoomKeys.key("room.lampOn", room.id)))
        XCTAssertEqual(manager.allBoards, [.home])
    }

    func testBoardsAndNotesCanMoveToAnotherRoom() throws {
        let manager = manager()
        let note = manager.addNote(text: "note", color: .sage), room = try XCTUnwrap(manager.addRoom(name: "B"))
        manager.moveBoard(NoteBoard.home.id, toRoom: room.id)
        XCTAssertEqual(manager.boards.map(\.name), ["Home"])                       // the last board stays
        let board = try XCTUnwrap(manager.addBoard(name: "Trips", color: .sage))
        manager.addNote(text: "Rome", color: .sage)
        manager.moveBoard(board.id, toRoom: room.id)
        XCTAssertEqual(manager.boards.map(\.name), ["Home"])
        XCTAssertEqual(manager.activeNotes.map(\.text), ["note"])
        let target = try XCTUnwrap(manager.noteBoards(in: room.id).first)
        manager.move(ids: [note.id], to: target.id)
        XCTAssertEqual(manager.activeNotes, [])
        XCTAssertEqual(manager.room, .first)
        manager.undoLastStep()
        XCTAssertEqual(manager.activeNotes.map(\.text), ["note"])
        manager.enter(room.id)
        XCTAssertEqual(manager.boards.map(\.name), ["Home", "Trips"])
        XCTAssertEqual(manager.noteCount(in: room.id), 1)
    }

    /// The leaf can put a note into another room; you stay where you are.
    func testAnotherRoomIsShownOnlyWhenYouGoThere() throws {
        let manager = manager(), room = try XCTUnwrap(manager.addRoom(name: "B"))
        let board = try XCTUnwrap(manager.noteBoards(in: room.id).first)
        XCTAssertTrue(manager.addNoteIfSaved(text: "for later", color: .sage, on: board.id))
        XCTAssertEqual(manager.room, .first)
        XCTAssertEqual(manager.noteCount(in: room.id), 1)
        manager.show(board.id)                                                     // a click in search
        XCTAssertEqual(manager.room.id, room.id)
        XCTAssertEqual(manager.board.id, board.id)
    }

    func testThereIsAlwaysAPlaceForEverything() throws {
        let lost = NoteBoard(name: "Lost", color: .sage), room = NoteRoom(name: "Empty")
        var strange = lost
        strange.roomID = UUID()
        let file = NotesFile(notes: [], boards: [strange], rooms: [room])
        XCTAssertEqual(file.rooms.map(\.id), [NoteRoom.first.id, room.id])
        XCTAssertEqual(file.boards.first?.room, NoteRoom.first.id)
        XCTAssertEqual(file.boards.filter { $0.room == room.id }.count, 1)
        XCTAssertEqual(NotesFile(notes: [], boards: [], rooms: []).boards, [.home])
        XCTAssertTrue(NotesFile(notes: [], boards: [], rooms: []).hasOnlyHome)
    }

    func testBackupsBringTheRoomsBack() throws {
        let manager = manager(), room = try XCTUnwrap(manager.addRoom(name: "B"))
        manager.enter(room.id)
        manager.addNote(text: "x", color: .sage)
        let backups = BackupStore(directory: directory)
        try backups.backUpBeforeRestore()
        manager.deleteRoom(room.id)
        manager.emptyTrash()
        XCTAssertEqual(manager.allRooms, [.first])
        try manager.restore(from: try XCTUnwrap(backups.list().first { $0.kind == .beforeRestore }))
        XCTAssertEqual(manager.rooms.map(\.name), ["My study", "B"])
        XCTAssertEqual(manager.noteCount(in: room.id), 1)
    }

    func testThereAreOnlyAsManyRoomsAsFit() throws {
        let manager = manager()
        for _ in 1..<NoteRoom.most { XCTAssertNotNil(manager.addRoom(name: "")) }
        XCTAssertNil(manager.addRoom(name: "one more"))
        XCTAssertEqual(manager.rooms.map(\.name), ["My study", "Room 2", "Room 3", "Room 4", "Room 5", "Room 6"])
        manager.renameRoom(NoteRoom.first.id, to: "  Desk\n")
        XCTAssertEqual(self.manager().rooms.first?.name, "Desk")
    }
}

private struct Quiet: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
