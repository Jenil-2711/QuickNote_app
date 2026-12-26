import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class BackupTests: XCTestCase {
    private var directory: URL!
    private var file: URL { directory.appendingPathComponent("notes.json") }
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
    private let noon = Date(timeIntervalSince1970: 1_800_014_400)

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        try? FileManager.default.removeItem(at: directory)
    }

    private func write(_ texts: String...) throws {
        let now = Date()
        try JSONNoteStore(directory: directory).save(texts.map {
            Note(id: UUID(), text: $0, color: .sage, design: .tapePad, isCompleted: false, createdAt: now, updatedAt: now,
                 completedAt: nil, positionX: 0.5, positionY: 0.5, tiltDegrees: 0, displayOrder: 1)
        })
    }

    private func day(_ number: Int) -> Date { noon.addingTimeInterval(Double(number) * 86_400) }

    private func names() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("Backups").path)) ?? []).sorted()
    }

    func testOneBackupADayHoldingTheNotesFromBeforeThatDaysChanges() throws {
        let store = BackupStore(directory: directory, calendar: calendar)
        try write("yesterday")
        try store.backUpIfNeeded(now: day(0))
        try write("changed")
        try store.backUpIfNeeded(now: day(0).addingTimeInterval(3600))
        XCTAssertEqual(names().count, 1)
        XCTAssertEqual(try store.file(in: XCTUnwrap(store.list().first)).notes.map(\.text), ["yesterday"])
    }

    func testARestartOnTheSameDayDoesNotReplaceTheBackup() throws {
        try write("morning")
        try BackupStore(directory: directory, calendar: calendar).backUpIfNeeded(now: day(0))
        try write("evening")
        let restarted = BackupStore(directory: directory, calendar: calendar)
        try restarted.backUpIfNeeded(now: day(0))
        XCTAssertEqual(try restarted.file(in: XCTUnwrap(restarted.list().first)).notes.map(\.text), ["morning"])
    }

    func testTheNewest14AreKept() throws {
        let store = BackupStore(directory: directory, calendar: calendar)
        for number in 0..<20 {
            try write("day \(number)")
            try store.backUpIfNeeded(now: day(number))
        }
        XCTAssertEqual(names().count, 14)
        let oldest = try JSONNoteStore.file(in: Data(contentsOf: store.folder.appendingPathComponent(names()[0]))).notes
        XCTAssertEqual(oldest.map(\.text), ["day 6"])
    }

    func testDaysWithoutChangesDoNotPushOldBackupsOut() throws {
        let store = BackupStore(directory: directory, calendar: calendar)
        try write("first")
        try store.backUpIfNeeded(now: day(0))
        try write("second")
        for number in 1..<40 { try store.backUpIfNeeded(now: day(number)) }
        XCTAssertEqual(names().count, 2)
    }

    func testEmptyAndDamagedFilesAreNeverBackedUp() throws {
        let store = BackupStore(directory: directory, calendar: calendar)
        try store.backUpIfNeeded(now: day(0))                    // no file at all
        try write()
        try store.backUpIfNeeded(now: day(0))
        try Data("{ broken".utf8).write(to: file)
        try store.backUpIfNeeded(now: day(0))
        XCTAssertTrue(names().isEmpty)
    }

    func testOtherFilesInTheFolderAreLeftAlone() throws {
        let store = BackupStore(directory: directory, calendar: calendar)
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: store.folder.appendingPathComponent("a-my-own-copy.json"))
        for number in 0..<20 {
            try write("day \(number)")
            try store.backUpIfNeeded(now: day(number))
        }
        XCTAssertTrue(names().contains("a-my-own-copy.json"))
    }

    // MARK: - Through the app

    private func manager() -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: Silent(),
                    backups: BackupStore(directory: directory))
    }

    func testTheFirstChangeOfTheDayKeepsWhatWasThereBefore() throws {
        try write("old one", "old two")
        let manager = manager()
        manager.addNote(text: "new", color: .pink)
        let backup = try XCTUnwrap(manager.listBackups().first)
        XCTAssertEqual(backup.noteCount, 2)
        XCTAssertNil(manager.backupProblem)
    }

    func testRestoringBringsNotesBackAndCanItselfBeUndone() throws {
        try write("precious")
        let manager = manager()
        manager.moveToTrash(id: manager.notes[0].id)
        manager.emptyTrash()
        manager.addNote(text: "written today", color: .pink)

        try manager.restore(from: XCTUnwrap(manager.listBackups().first { $0.kind == .daily }))
        XCTAssertEqual(manager.notes.map(\.text), ["precious"])
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().map(\.text), ["precious"])

        try manager.restore(from: XCTUnwrap(manager.listBackups().first { $0.kind == .beforeRestore }))
        XCTAssertEqual(manager.notes.map(\.text), ["written today"])
    }

    func testABackupThatCannotBeReadChangesNothing() throws {
        try write("old")
        let manager = manager()
        manager.addNote(text: "new", color: .pink)
        let backup = try XCTUnwrap(manager.listBackups().first)
        try Data("broken".utf8).write(to: backup.url)
        XCTAssertThrowsError(try manager.restore(from: backup))
        XCTAssertEqual(manager.notes.map(\.text), ["old", "new"])
    }

    func testNotesAreStillSavedWhenABackupCannotBeMade() throws {
        try write("old")
        try Data("in the way".utf8).write(to: directory.appendingPathComponent("Backups"))     // a file, not a folder
        let manager = manager()
        manager.addNote(text: "new", color: .pink)
        XCTAssertNotNil(manager.backupProblem)
        XCTAssertNil(manager.warning)
        XCTAssertEqual(try JSONNoteStore(directory: directory).load().count, 2)
    }
}

private struct Silent: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
