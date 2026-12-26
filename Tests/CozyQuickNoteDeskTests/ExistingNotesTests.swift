import XCTest
@testable import CozyQuickNoteDesk

/// Notes already on disk must survive every way of failing to read them.
@MainActor
final class ExistingNotesTests: XCTestCase {

    private var directory: URL!
    private var file: URL { directory.appendingPathComponent("notes.json") }

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        try? FileManager.default.removeItem(at: directory)
    }

    private func manager() -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: NoReminders())
    }

    private func setMode(_ mode: Int, _ url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
    }

    private func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    /// A folder holding one saved note whose file cannot be opened.
    private func makeUnreadableFile() throws -> Data {
        try XCTSkipIf(getuid() == 0, "the root user can read anything")
        manager().addNote(text: "my old note", color: .sage)
        let original = try Data(contentsOf: file)
        try setMode(0o000, file)
        return original
    }

    func testQuittingWithAnUnreadableFileLeavesItUntouched() throws {
        let original = try makeUnreadableFile()
        let manager = manager()
        XCTAssertNotNil(manager.loadNotice)
        manager.syncReminders()
        manager.prepareToQuit()

        XCTAssertEqual(try files(), ["notes.json"])
        try setMode(0o600, file)
        XCTAssertEqual(try Data(contentsOf: file), original)
    }

    func testOldNotesComeBackBesideNewOnesOnceTheFileOpensAgain() throws {
        _ = try makeUnreadableFile()
        let manager = manager()
        try setMode(0o600, file)
        manager.addNote(text: "new note", color: .pink)

        XCTAssertEqual(manager.notes.map(\.text), ["my old note", "new note"])
        XCTAssertNil(manager.loadNotice)
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().map(\.text), ["my old note", "new note"])
    }

    func testAFileThatStaysUnreadableIsKeptBesideTheNewOne() throws {
        let original = try makeUnreadableFile()
        let manager = manager()
        manager.addNote(text: "new note", color: .pink)
        XCTAssertNil(manager.warning)
        XCTAssertNotNil(manager.loadNotice)

        let kept = try XCTUnwrap(files().first { $0.hasPrefix("notes.unreadable-") })
        let keptURL = directory.appendingPathComponent(kept)
        try setMode(0o600, keptURL)
        XCTAssertEqual(try Data(contentsOf: keptURL), original)
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().map(\.text), ["new note"])
    }

    func testADamagedFileThatCannotBeMovedIsNeverReplaced() throws {
        try XCTSkipIf(getuid() == 0, "the root user can write anywhere")
        let damaged = Data("{ my notes, cut off".utf8)
        try damaged.write(to: file)
        try setMode(0o500, directory)

        let manager = manager()
        manager.addNote(text: "new", color: .cream)
        XCTAssertNotNil(manager.warning)
        XCTAssertEqual(try Data(contentsOf: file), damaged)

        try setMode(0o755, directory)
        manager.saveNow()                                  // now it can be moved aside first
        XCTAssertNil(manager.warning)
        let kept = try XCTUnwrap(files().first { $0.hasPrefix("notes.unreadable-") })
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(kept)), damaged)
    }

    func testAnUnknownColourDoesNotCondemnTheWholeFile() throws {
        try write(version: 1, color: "turquoise")
        let manager = manager()
        XCTAssertNil(manager.loadNotice)
        XCTAssertEqual(manager.notes.first?.text, "precious")
        XCTAssertEqual(manager.notes.first?.color, .yellow)
    }

    func testAFileFromANewerVersionIsCopiedOnceBeforeItIsRewritten() throws {
        try write(version: 99, color: "turquoise")
        let original = try Data(contentsOf: file)
        let manager = manager()
        XCTAssertEqual(try files(), ["notes.json"])        // only looking changes nothing
        manager.addNote(text: "a", color: .sage)
        manager.addNote(text: "b", color: .sage)

        let backups = try files().filter { $0.hasPrefix("notes.version99-backup-") }
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(backups[0])), original)
    }

    /// A file exactly like the ones the current app writes: opening and saving it must change nothing.
    func testAnOrdinaryFileIsUnchangedByOpeningAndSaving() throws {
        let first = manager()
        let a = first.addNote(text: "one\ntwo é 🍃", color: .lavender)
        first.addNote(text: "", color: .cream)
        first.toggleImportant(id: a.id)
        first.setReminder(id: a.id, at: Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) + 86_400))
        let done = first.addNote(text: "done", color: .peach)
        first.complete(id: done.id)
        let before = try Data(contentsOf: file)

        let second = manager()
        second.syncReminders()
        second.prepareToQuit()
        XCTAssertEqual(try Data(contentsOf: file), before)
        XCTAssertEqual(try files(), ["notes.json"])
    }

    func testQuittingDuringTheFadeStillFilesTheNote() throws {
        let manager = manager()
        let note = manager.addNote(text: "tick me", color: .sage)
        manager.complete(id: note.id, afterFade: 60)
        XCTAssertEqual(manager.activeNotes.count, 1)       // still fading
        manager.prepareToQuit()
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().first?.isCompleted, true)
    }

    func testTheFadeEndsByItself() async throws {
        let manager = manager()
        let note = manager.addNote(text: "tick me", color: .sage)
        manager.complete(id: note.id, afterFade: 0.05)
        try await Task.sleep(nanoseconds: 600_000_000)
        XCTAssertEqual(manager.archivedNotes.count, 1)
    }

    func testAFailedCaptureIsReportedAndLeavesNoHalfSavedNote() throws {
        try XCTSkipIf(getuid() == 0, "the root user can write anywhere")
        let manager = manager()
        try setMode(0o500, directory)
        XCTAssertFalse(manager.addNoteIfSaved(text: "thought", color: .sage))
        XCTAssertTrue(manager.notes.isEmpty)

        try setMode(0o755, directory)
        XCTAssertTrue(manager.addNoteIfSaved(text: "thought", color: .sage))
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().count, 1)
    }

    func testMovingWithTheKeyboardStaysOnTheBoard() {
        let manager = manager()
        let note = manager.addNote(text: "x", color: .sage)
        for _ in 0..<100 { manager.nudge(id: note.id, dx: 0.03, dy: -0.03) }
        XCTAssertEqual(manager.notes[0].positionX, 0.95, accuracy: 0.0001)
        XCTAssertEqual(manager.notes[0].positionY, 0.08, accuracy: 0.0001)
    }

    private func write(version: Int, color: String) throws {
        let json = """
        {"version":\(version),"notes":[{"id":"\(UUID().uuidString)","text":"precious","color":"\(color)",
        "shape":"tapePad","sparkles":true,"isCompleted":false,
        "createdAt":"2026-12-01T10:00:00Z","updatedAt":"2026-12-01T10:00:00Z",
        "positionX":0.5,"positionY":0.5,"tiltDegrees":1,"displayOrder":1}]}
        """
        try Data(json.utf8).write(to: file)
    }
}

private struct NoReminders: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
