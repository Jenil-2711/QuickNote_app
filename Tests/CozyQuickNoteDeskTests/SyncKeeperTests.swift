import Foundation
import XCTest
@testable import CozyQuickNoteDesk

/// Real notes files of several Macs, and a folder in the memory in place of the Drive.
@MainActor
final class SyncKeeperTests: XCTestCase {
    private final class Folder: SyncPlace {
        struct Entry { var name: String, data: Data, time: Int }
        var entries: [String: Entry] = [:], count = 0, writes = 0, reads = 0
        var isOffline = false, delay: UInt64 = 0, asked = 0

        init(hasAccount: Bool = true) { if hasAccount { entries["card"] = Entry(name: GoogleWords.accountFile, data: Data(), time: 0) } }
        /// Like the real one: whoever is cancelled gets nothing.
        private func check() async throws {
            asked += 1
            if isOffline || Task.isCancelled { throw LoginProblem.offline }
            if delay > 0 { try await Task.sleep(nanoseconds: delay) }
        }
        func files() async throws -> [GoogleWords.File] {
            try await check()
            return entries.map { GoogleWords.File(id: $0.key, name: $0.value.name, modifiedTime: "\($0.value.time)") }
        }
        func read(_ id: String) async throws -> Data { try await check(); reads += 1; return try XCTUnwrap(entries[id]).data }
        func write(_ data: Data, to name: String, replacing old: String?) async throws {
            try await check()
            (count, writes) = (count + 1, writes + 1)
            entries[old ?? "f\(count)"] = Entry(name: name, data: data, time: count)
        }
        func delete(_ id: String) async throws { try await check(); entries[id] = nil }
        func names(_ start: String) -> [String] { entries.values.map(\.name).filter { $0.hasPrefix(start) }.sorted() }
    }

    private final class Chest: KeyChest {
        var data: Data?
        func load() throws -> Data? { data }
        func save(_ data: Data) throws { self.data = data }
        func remove() { data = nil }
    }

    private struct Quiet: ReminderScheduling {
        func schedule(noteID: UUID, text: String, at date: Date) {}
        func cancel(noteID: UUID) {}
        func syncAll(_ notes: [Note]) {}
    }

    @MainActor
    private final class Mac {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SyncKeeperTests-\(UUID().uuidString)", isDirectory: true)
        let defaults = UserDefaults(suiteName: "SyncKeeperTests-\(UUID().uuidString)")!
        let safe: NotesSafe
        private(set) var manager: NoteManager
        private(set) var keeper: SyncKeeper
        var settings: [String: String] = [:]
        let folder: Folder

        init(_ folder: Folder) throws {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            self.folder = folder
            safe = NotesSafe(chest: Chest(), defaults: defaults)
            manager = NoteManager(store: JSONNoteStore(directory: directory, safe: safe), reminders: Quiet(), backups: BackupStore(directory: directory, safe: safe), defaults: defaults)
            keeper = SyncKeeper(manager: manager, directory: directory, safe: safe, defaults: defaults)
            connect()
        }

        func connect() {
            keeper.settings = { [unowned self] in settings }
            keeper.useSettings = { [unowned self] in settings = $0 }
            manager.onReplaced = { [unowned self] in keeper.notesWereReplaced() }
            keeper.begin(folder, account: "mia")
        }

        func restart() {
            manager = NoteManager(store: JSONNoteStore(directory: directory, safe: safe), reminders: Quiet(), backups: BackupStore(directory: directory, safe: safe), defaults: defaults)
            keeper = SyncKeeper(manager: manager, directory: directory, safe: safe, defaults: defaults)
            connect()
        }

        var texts: [String] { manager.notes.map(\.text).sorted() }
        func picture(_ name: String) -> URL { directory.appendingPathComponent("Pictures/\(name)") }
    }

    private func isDone(_ mac: Mac) -> Bool { if case .done = mac.keeper.state { return true } else { return false } }

    func testANewMacGetsAllNotesPicturesAndLooks() async throws {
        let folder = Folder(), old = try Mac(folder), new = try Mac(folder)
        let note = old.manager.addNote(text: "hello", color: .sage)
        let room = try XCTUnwrap(old.manager.addRoom(name: "College"))
        old.settings["room.style|\(room.id.uuidString)"] = "library"
        try FileManager.default.createDirectory(at: old.picture("x").deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("print".utf8).write(to: old.picture("a.jpg"))
        old.manager.setPicture(NotePicture(file: "a.jpg", aspect: 1), of: note.id)
        let a = await old.keeper.sync(), b = await new.keeper.sync()
        XCTAssertTrue(a && b)
        XCTAssertEqual(new.texts, ["hello"])
        XCTAssertEqual(new.manager.rooms.map(\.name), ["My study", "College"])
        XCTAssertEqual(new.settings, old.settings)
        XCTAssertEqual(try Data(contentsOf: new.picture("a.jpg")), Data("print".utf8))
        new.restart()                                      // it is on the disk
        XCTAssertEqual(new.texts, ["hello"])
    }

    /// Nobody presses a button: this is how it is after logging in, and after each change.
    func testItSyncsByItself() async throws {
        let folder = Folder(), old = try Mac(folder), new = try Mac(folder)
        folder.delay = 2_000_000
        old.manager.addNote(text: "hello", color: .sage)
        old.keeper.changed(after: 0.01)
        try await wait { self.isDone(old) }
        new.keeper.changed(after: 0.01)
        try await wait { self.isDone(new) }
        XCTAssertEqual(new.texts, ["hello"])
        new.manager.addNote(text: "and back", color: .sage)
        new.keeper.changed(after: 0.01)
        try await wait { folder.writes >= 3 && self.isDone(new) }
        old.keeper.changed(after: 0.01)
        try await wait { old.texts.count == 2 }
        XCTAssertEqual(old.texts, ["and back", "hello"])
    }

    func testLoggingOutWaitsForASyncThatIsRunning() async throws {
        let folder = Folder(), a = try Mac(folder)
        folder.delay = 20_000_000
        a.manager.addNote(text: "mine", color: .sage)
        a.keeper.changed(after: 0)
        try await wait { folder.asked > 0 }
        try await a.keeper.emptyThisMac()
        XCTAssertEqual(a.texts, [])
        let other = try Mac(folder)
        _ = await other.keeper.sync()
        XCTAssertEqual(other.texts, ["mine"])
    }

    func testTheKeyIsAskedForOnce() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        a.manager.addNote(text: "secret", color: .sage)
        try a.safe.use(try Vault.new(), in: a.directory)
        _ = await a.keeper.sync()
        var asked = 0
        b.keeper.onNeedsKey = { asked += 1 }
        for _ in 0..<3 { _ = await b.keeper.sync() }
        XCTAssertEqual(b.keeper.state, .needsKey)
        XCTAssertEqual(asked, 1)
    }

    private func wait(_ isTrue: () -> Bool) async throws {
        for _ in 0..<500 where !isTrue() { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(isTrue(), "it did not happen in five seconds")
    }

    func testOnceTheSameNothingIsSentAgain() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        a.manager.addNote(text: "x", color: .sage)
        for _ in 0..<3 { _ = await a.keeper.sync(); _ = await b.keeper.sync() }
        let writes = folder.writes, reads = folder.reads
        for _ in 0..<3 { _ = await a.keeper.sync(); _ = await b.keeper.sync() }
        XCTAssertEqual(folder.writes, writes)
        XCTAssertEqual(folder.reads, reads)
        a.restart()
        _ = await a.keeper.sync()
        XCTAssertEqual(folder.writes, writes, "also after a restart")
    }

    func testTheFirstTimeABackupIsMade() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        a.manager.addNote(text: "from a", color: .sage)
        b.manager.addNote(text: "from b", color: .sage)
        _ = await a.keeper.sync()
        _ = await b.keeper.sync()
        XCTAssertEqual(b.texts, ["from a", "from b"])
        let copies = b.manager.listBackups().filter { $0.kind == .beforeRestore }
        XCTAssertEqual(copies.map(\.noteCount), [1])
    }

    func testWithoutInternetNothingHappensAndLaterEverything() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        folder.isOffline = true
        a.manager.addNote(text: "written on a train", color: .sage)
        let worked = await a.keeper.sync()
        XCTAssertFalse(worked)
        XCTAssertEqual(a.keeper.state, .problem(LoginProblem.offline.errorDescription!))
        XCTAssertEqual(a.texts, ["written on a train"])
        folder.isOffline = false
        _ = await a.keeper.sync()
        _ = await b.keeper.sync()
        XCTAssertEqual(b.texts, ["written on a train"])
    }

    func testNothingChangesWhileYouWrite() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        a.manager.addNote(text: "from a", color: .sage)
        b.manager.addNote(text: "being written", color: .sage)
        _ = await a.keeper.sync()
        var isWriting = true
        b.keeper.isWriting = { isWriting }
        _ = await b.keeper.sync()
        XCTAssertEqual(b.texts, ["being written"])
        isWriting = false
        _ = await b.keeper.sync()
        XCTAssertEqual(b.texts, ["being written", "from a"])
        _ = await a.keeper.sync()
        XCTAssertEqual(a.texts, ["being written", "from a"])       // what was written there went out all the same
    }

    func testLoggingOutEmptiesThisMacAndLoggingInBringsEverythingBack() async throws {
        let folder = Folder(), a = try Mac(folder)
        a.manager.addNote(text: "mine", color: .sage)
        folder.isOffline = true
        do { try await a.keeper.emptyThisMac(); XCTFail("not everything was online") } catch {}
        XCTAssertEqual(a.texts, ["mine"])
        folder.isOffline = false
        try await a.keeper.emptyThisMac()
        XCTAssertEqual(a.texts, [])
        XCTAssertEqual(a.keeper.state, .off)
        XCTAssertFalse(FileManager.default.fileExists(atPath: a.directory.appendingPathComponent(SyncKeeper.memoryName).path))
        XCTAssertTrue(a.manager.listBackups().contains { $0.noteCount == 1 })
        a.restart()
        _ = await a.keeper.sync()
        XCTAssertEqual(a.texts, ["mine"])
        _ = await a.keeper.sync()
        XCTAssertEqual(folder.names("mac-").count, 1, "the file from before is tidied away")
        let other = try Mac(folder)
        _ = await other.keeper.sync()
        XCTAssertEqual(other.texts, ["mine"])
    }

    func testABackupReplacesTheNotesEverywhere() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        a.manager.addNote(text: "good", color: .sage)
        a.manager.saveNow()
        try BackupStore(directory: a.directory, safe: a.safe).backUpBeforeRestore()
        a.manager.addNote(text: "mistake", color: .sage)
        for _ in 0..<2 { _ = await a.keeper.sync(); _ = await b.keeper.sync() }
        XCTAssertEqual(b.texts, ["good", "mistake"])
        try a.manager.restore(from: try XCTUnwrap(a.manager.listBackups().first { $0.kind == .beforeRestore }))
        for _ in 0..<2 { _ = await a.keeper.sync(); _ = await b.keeper.sync() }
        XCTAssertEqual(a.texts, ["good"])
        XCTAssertEqual(b.texts, ["good"])
    }

    func testEncryptedNotesAreEncryptedOnlineAndNeedTheRecoveryKeyOnce() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        a.manager.addNote(text: "a secret", color: .sage)
        b.manager.addNote(text: "from b", color: .sage)
        _ = await a.keeper.sync()
        XCTAssertTrue(folder.entries.values.contains { $0.data.range(of: Data("a secret".utf8)) != nil })
        let vault = try Vault.new()
        try a.safe.use(vault, in: a.directory)
        _ = await a.keeper.sync()                          // switching it on is enough for a new file
        XCTAssertFalse(folder.entries.values.contains { $0.data.range(of: Data("a secret".utf8)) != nil })
        let worked = await b.keeper.sync()
        XCTAssertFalse(worked)
        XCTAssertEqual(b.keeper.state, .needsKey)
        XCTAssertEqual(b.texts, ["from b"])
        do { try await b.keeper.unlock(with: try Vault.new().recovery); XCTFail("a wrong key") } catch {}
        XCTAssertFalse(b.safe.isOn)
        try await b.keeper.unlock(with: vault.recovery)
        XCTAssertTrue(isDone(b))
        XCTAssertEqual(b.texts, ["a secret", "from b"])
        XCTAssertTrue(b.safe.isOn)
        XCTAssertFalse(folder.entries.values.contains { $0.data.range(of: Data("from b".utf8)) != nil })
        for file in ["notes.json", SyncKeeper.memoryName] { XCTAssertTrue(Vault.isSealed(try Data(contentsOf: b.directory.appendingPathComponent(file))), file) }
        _ = await a.keeper.sync()
        XCTAssertEqual(a.texts, ["a secret", "from b"])
    }

    func testAnAccountThatIsGoneTakesNoNotesAway() async throws {
        let folder = Folder(), a = try Mac(folder)
        a.manager.addNote(text: "mine", color: .sage)
        _ = await a.keeper.sync()
        folder.entries = [:]
        var isGone = false
        a.keeper.onAccountGone = { isGone = true; a.keeper.end() }
        _ = await a.keeper.sync()
        XCTAssertTrue(isGone)
        XCTAssertEqual(a.keeper.state, .off)
        XCTAssertEqual(a.texts, ["mine"])
    }

    func testAMacThatLostItsMemoryLosesNoWords() async throws {
        let folder = Folder(), a = try Mac(folder), b = try Mac(folder)
        let note = a.manager.addNote(text: "first", color: .sage)
        for _ in 0..<2 { _ = await a.keeper.sync(); _ = await b.keeper.sync() }
        b.manager.updateText(id: note.id, text: "from b")
        _ = await b.keeper.sync()
        a.manager.updateText(id: note.id, text: "from a")
        a.manager.saveNow()
        try FileManager.default.removeItem(at: a.directory.appendingPathComponent(SyncKeeper.memoryName))
        a.restart()
        for _ in 0..<2 { _ = await a.keeper.sync(); _ = await b.keeper.sync() }
        XCTAssertEqual(a.texts, ["from a", "from b"])
        XCTAssertEqual(b.texts, a.texts)
    }

    func testANewerAppIsNotDisturbed() async throws {
        let folder = Folder(), a = try Mac(folder)
        folder.entries["new"] = .init(name: "mac-other.json", data: Data(#"{"format":99,"strange":true}"#.utf8), time: 1)
        a.manager.addNote(text: "mine", color: .sage)
        let worked = await a.keeper.sync()
        XCTAssertFalse(worked)
        XCTAssertEqual(folder.names("mac-"), ["mac-other.json"])
        XCTAssertEqual(a.texts, ["mine"])
    }
}
