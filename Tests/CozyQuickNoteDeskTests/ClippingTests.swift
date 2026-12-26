import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class ClippingTests: XCTestCase {
    private var directory: URL!
    private let page = "https://www.example.org/energy/wind-turbines/"

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("ClippingTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    private func manager() -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: Quiet(),
                    defaults: UserDefaults(suiteName: directory.lastPathComponent)!)
    }

    private func link(_ address: String = "https://example.org/a", _ title: String = "A page") throws -> Clipping {
        try XCTUnwrap(Clipping(copied: nil, title: title, address: address))
    }

    // MARK: - What it is

    func testWordsAreASnippetAndAPageIsALink() throws {
        let words = try XCTUnwrap(Clipping(copied: "  The blades turn slowly.\n", title: "How wind turbines work", address: page))
        XCTAssertEqual(words.kind, .snippet)
        XCTAssertEqual(words.text, "The blades turn slowly.")
        XCTAssertEqual(words.source?.title, "How wind turbines work")
        XCTAssertEqual(words.source?.shortAddress, "example.org/energy/wind-turbines")
        XCTAssertEqual(words.source?.site, "example.org")

        let nothing = try XCTUnwrap(Clipping(copied: " \n", title: "How wind turbines work", address: page))
        XCTAssertEqual(nothing.kind, .link)
        XCTAssertEqual(nothing.text, "How wind turbines work")

        for selected in ["https://example.com/x?y=1", "www.example.com"] {
            let address = try XCTUnwrap(Clipping(copied: selected, title: "Another page", address: page))
            XCTAssertEqual(address.kind, .link, selected)
            XCTAssertEqual(address.source?.site, "example.com")                      // the selected address, not the page around it
        }
        XCTAssertEqual(Clipping(copied: "see https://example.com today", title: nil, address: nil)?.kind, .snippet)
        XCTAssertNil(Clipping(copied: "words", title: "Letter", address: "file:///Users/me/letter.txt")?.source)
        XCTAssertNil(Clipping(copied: nil, title: "Letter", address: "file:///Users/me/letter.txt"))
        XCTAssertNil(Clipping(copied: "", title: "Nothing", address: nil))
        for odd in ["javascript:alert(1)", "mailto:a@example.com", "https://", "not an address", "facetime://1"] { XCTAssertNil(NoteSource(title: nil, address: odd), odd) }
    }

    func testALinkHasAReadableName() {
        for (address, name) in [("https://example.org/energy/wind-turbines.html", "Wind turbines"), ("https://example.org/", "example.org"),
                                ("https://www.example.org/watch?v=x1", "Watch"), ("https://example.org/a/1234567", "example.org"),
                                ("https://example.org/books/The_little%20house/", "The little house"), ("https://example.org/index.html", "example.org")] {
            XCTAssertEqual(NoteSource(title: nil, address: address)?.title, name, address)
        }
        XCTAssertEqual(NoteSource(title: nil, address: "https://example.org/a/9")?.line, "example.org/a/9")
        XCTAssertEqual(NoteSource(title: "Wind", address: "https://example.org/a/9")?.line, "Wind  ·  example.org")
    }

    // MARK: - The two boards

    func testABoardIsMadeOnlyWithItsFirstStrip() throws {
        let first = manager()
        first.addNote(text: "milk", color: .sage)
        XCTAssertEqual(first.boards, [.home])
        XCTAssertTrue(first.pin(try link()))
        XCTAssertEqual(first.boards.map(\.name), ["Home", "Links"])                   // no "Snippets" yet
        XCTAssertEqual(first.board, .home)                                            // the room stays where it is
        XCTAssertTrue(first.pin(try XCTUnwrap(Clipping(copied: "words", title: nil, address: nil))))
        XCTAssertEqual(manager().boards.map(\.name), ["Home", "Links", "Snippets"])

        first.moveToTrash(id: first.strips(on: NoteBoard.links.id)[0].id)
        XCTAssertEqual(first.boards.map(\.name), ["Home", "Snippets"])                // empty: gone again
        first.undoLastStep()
        XCTAssertEqual(first.boards.map(\.name), ["Home", "Links", "Snippets"])
        XCTAssertEqual(manager().activeNotes(on: NoteBoard.home.id).map(\.text), ["milk"])
    }

    func testTheNewestIsFirstAndAPageIsThereOnce() throws {
        let manager = manager()
        for (name, letter) in [("one", "a"), ("two", "b"), ("one again", "a")] { XCTAssertTrue(manager.pin(try link("https://example.org/\(letter)", name))) }
        XCTAssertEqual(manager.strips(on: NoteBoard.links.id).map(\.text), ["one again", "two"])
        XCTAssertEqual(Set(manager.strips(on: NoteBoard.links.id).map(\.color)).count, 1)       // one site, one colour
    }

    func testNotesNeverGoToAStripBoard() throws {
        let manager = manager()
        XCTAssertTrue(manager.pin(try link()))
        manager.show(NoteBoard.links.id)
        XCTAssertTrue(manager.board.hasStrips)
        let note = manager.addNote(text: "typed on the leaf", color: .sage)
        XCTAssertEqual(note.board, NoteBoard.home.id)
        manager.move(ids: [note.id], to: NoteBoard.links.id)
        XCTAssertEqual(manager.activeNotes(on: NoteBoard.home.id).count, 1)
        manager.move(ids: [manager.strips(on: NoteBoard.links.id)[0].id], to: NoteBoard.home.id)
        XCTAssertEqual(manager.activeNotes(on: NoteBoard.home.id).count, 1)
    }

    /// The notes keep their size, and you are back at the board you came from.
    func testWhenAStripBoardLeavesTheNotesLookAsBefore() throws {
        let manager = manager()
        let college = try XCTUnwrap(manager.addBoard(name: "College", color: .sage))
        for i in 0..<30 { manager.addNote(text: "\(i)", color: .sage) }
        manager.tidy(.color, on: CGSize(width: 900, height: 450)) { _ in CGRect(x: -80, y: -90, width: 160, height: 180) }
        let small = manager.noteZoom
        XCTAssertLessThan(small, 1)
        for isTicked in [true, false] {
            XCTAssertTrue(manager.pin(try link()))
            manager.show(NoteBoard.links.id)
            XCTAssertEqual(manager.noteZoom, 1)
            let strip = manager.strips(on: NoteBoard.links.id)[0]
            if isTicked { manager.complete(id: strip.id) } else { manager.moveToTrash(id: strip.id) }
            XCTAssertEqual(manager.board, college)
            XCTAssertEqual(manager.noteZoom, small)
            XCTAssertTrue(manager.pin(try link("https://example.net/next")))
            XCTAssertEqual(manager.board, college)                                    // a new link does not take you away
            manager.moveToTrash(id: manager.strips(on: NoteBoard.links.id)[0].id)
        }
        XCTAssertEqual(self.manager().noteZoom, small)
        manager.undoLastStep()
        XCTAssertEqual(manager.board.id, NoteBoard.links.id)
        XCTAssertEqual(manager.addNote(text: "new", color: .sage).board, college.id)
    }

    func testDeletingAndTheLastBoardForNotes() throws {
        let manager = manager()
        XCTAssertTrue(manager.pin(try link()))
        manager.deleteBoard(NoteBoard.home.id)                                        // links are no place for notes
        XCTAssertEqual(manager.noteBoards, [.home])
        manager.show(NoteBoard.links.id)
        manager.deleteBoard(NoteBoard.links.id)
        XCTAssertEqual(manager.boards, [.home])
        XCTAssertEqual(manager.trashedNotes.count, 1)
        manager.restoreFromTrash(id: manager.trashedNotes[0].id)
        XCTAssertEqual(manager.boards.map(\.name), ["Home", "Links"])
        for i in 2...8 { XCTAssertNotNil(manager.addBoard(name: "\(i)", color: .sage)) }        // links do not take a place
        XCTAssertNil(manager.addBoard(name: "9", color: .sage))
    }

    func testANameAndColourYouChoseStay() throws {
        let first = manager()
        XCTAssertTrue(first.pin(try link()))
        first.changeBoard(NoteBoard.links.id, name: "Reading list", color: .pink, background: .chalk)
        first.moveToTrash(id: first.strips(on: NoteBoard.links.id)[0].id)
        first.emptyTrash()
        XCTAssertTrue(first.pin(try link("https://example.net/later")))
        XCTAssertEqual(manager().boards.last?.name, "Reading list")
        XCTAssertEqual(manager().boards.last?.background, .chalk)
    }

    func testSearchArchiveAndTheOlderFile() throws {
        let first = manager()
        first.addNote(text: "milk", color: .sage)
        let before = try Data(contentsOf: directory.appendingPathComponent("notes.json"))
        XCTAssertTrue(first.pin(try link("https://example.org/library", "Opening hours")))
        XCTAssertEqual(NoteSearch.results(for: "example.org library", in: first.notes).map(\.text), ["Opening hours"])
        let strip = first.strips(on: NoteBoard.links.id)[0]
        first.complete(id: strip.id)
        XCTAssertEqual(first.boards, [.home])
        first.restore(id: strip.id)
        XCTAssertEqual(manager().strips(on: NoteBoard.links.id).first?.source, strip.source)
        let copies = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains("backup-") }
        XCTAssertEqual(copies.count, 1)
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(copies[0])), before)
    }

    func testWhatIsNotSavedLeavesNothingBehind() throws {
        let manager = NoteManager(store: Broken(), saveDelay: 60, reminders: Quiet(), defaults: UserDefaults(suiteName: directory.lastPathComponent)!)
        XCTAssertFalse(manager.pin(try link()))
        XCTAssertTrue(manager.notes.isEmpty)
        XCTAssertEqual(manager.allBoards, [.home])
    }
}

private struct Quiet: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}

private struct Broken: NoteStoring {
    func load() throws -> [Note] { [] }
    func save(_ notes: [Note]) throws { throw CocoaError(.fileWriteNoPermission) }
}
