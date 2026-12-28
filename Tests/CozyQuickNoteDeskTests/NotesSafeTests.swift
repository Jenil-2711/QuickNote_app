import XCTest
@testable import CozyQuickNoteDesk

/// Encryption may never cost a note: every test here is about that.
@MainActor
final class NotesSafeTests: XCTestCase {
    private var directory: URL!
    private var defaults: UserDefaults!
    private var chest: FakeChest!
    private let secret = "the code of the safe is 1234"
    private let files = FileManager.default

    override func setUp() async throws {
        directory = files.temporaryDirectory.appendingPathComponent("NotesSafeTests-\(UUID().uuidString)", isDirectory: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "NotesSafeTests-\(UUID().uuidString)"))
        chest = FakeChest()
    }

    override func tearDown() async throws { try? files.removeItem(at: directory) }

    private func safe() -> NotesSafe { NotesSafe(chest: chest, defaults: defaults) }

    private func manager(_ safe: NotesSafe) -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory, safe: safe), saveDelay: 60, reminders: Quiet(),
                    backups: BackupStore(directory: directory, safe: safe), defaults: defaults)
    }

    /// Notes, two backups, a copy of an older format, templates and a picture, all readable.
    private func fill() throws {
        let manager = manager(safe())
        manager.addNote(text: secret, color: .sage)
        manager.saveNow()
        let notes = try Data(contentsOf: url("notes.json"))
        try files.createDirectory(at: url("Backups"), withIntermediateDirectories: true)
        try files.createDirectory(at: url("Pictures"), withIntermediateDirectories: true)
        for name in ["Backups/notes-2026-01-01.json", "Backups/notes-2026-01-02.json", "notes.version1-backup-x.json"] { try notes.write(to: url(name)) }
        try TemplateStore(directory: directory, safe: safe()).save([NoteTemplate(from: manager.notes[0], taken: [])])
        try Data(secret.utf8).write(to: url("Pictures/a.jpg"))
        try Data("a song".utf8).write(to: url("other.txt"))
        for name in ["Backups/notes-2026-01-01.json", "Pictures/a.jpg"] {
            try files.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: url(name).path)
        }
    }

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name) }

    private func contents() throws -> [String: Data] {
        var all: [String: Data] = [:]
        for name in try files.subpathsOfDirectory(atPath: directory.path) {
            var isFolder: ObjCBool = false
            _ = files.fileExists(atPath: url(name).path, isDirectory: &isFolder)
            if !isFolder.boolValue { all[name] = try Data(contentsOf: url(name)) }
        }
        return all
    }

    private func readable() throws -> [String] { try contents().filter { $0.value.range(of: Data("1234".utf8)) != nil }.keys.sorted() }

    // MARK: - The recovery key

    func testEveryKeyIsNewAndCanBeTyped() throws {
        let keys = (0..<300).map { _ in RecoveryKey.random() }
        XCTAssertEqual(Set(keys.map(\.letters)).count, 300)
        for key in keys {
            XCTAssertEqual(key.parts.count, 7)
            XCTAssertTrue(key.parts.allSatisfy { $0.count == 4 })
            XCTAssertEqual(RecoveryKey(key.shown), key)
            XCTAssertEqual(RecoveryKey(" " + key.shown.lowercased().replacingOccurrences(of: " ", with: "-") + "\n"), key)
            XCTAssertEqual(RecoveryKey(key.letters.replacingOccurrences(of: "0", with: "o").replacingOccurrences(of: "1", with: "l")), key)
        }
        XCTAssertNil(RecoveryKey(""))
        XCTAssertNil(RecoveryKey(String(keys[0].letters.dropLast())))
        XCTAssertNil(RecoveryKey(keys[0].letters + "7"))
        // Nearly every typing mistake is noticed at once.
        let noticed = keys.filter { key in
            var letters = Array(key.letters)
            letters[5] = letters[5] == "7" ? "8" : "7"
            return RecoveryKey(String(letters)) == nil
        }
        XCTAssertGreaterThan(noticed.count, 290)
    }

    func testAFileOpensWithTheRecoveryKeyAloneAndNoticesChanges() throws {
        let vault = try Vault.new(), other = try Vault.new(), plain = Data(secret.utf8)
        let file = try vault.seal(plain)
        XCTAssertNil(file.range(of: Data("1234".utf8)))
        XCTAssertNotEqual(file, try vault.seal(plain))
        XCTAssertEqual(try vault.open(file), plain)
        XCTAssertEqual(try Vault(file: file, recovery: vault.recovery).open(file), plain)
        XCTAssertThrowsError(try Vault(file: file, recovery: other.recovery))
        XCTAssertThrowsError(try other.open(file)) { XCTAssertEqual($0 as? SafeProblem, .wrongKey) }
        XCTAssertEqual(try vault.open(vault.seal(Data())), Data())
        for place in [12, 40, 90, file.count - 1] {
            var broken = file
            broken[place] ^= 1
            XCTAssertThrowsError(try vault.open(broken))
        }
        for length in [0, 5, 12, 86, 100] { XCTAssertThrowsError(try vault.open(file.prefix(length))) }
        XCTAssertEqual(Vault(vault.stored), vault)
    }

    // MARK: - On and off

    func testEverythingIsEncryptedAndComesBackTheSame() throws {
        try fill()
        let before = try contents(), safe = safe()
        try safe.use(Vault.new(), in: directory)
        XCTAssertEqual(try readable(), [])
        XCTAssertEqual(try contents().keys.sorted(), before.keys.sorted())       // nothing more, nothing less
        XCTAssertEqual(try contents()["other.txt"], before["other.txt"])
        for name in ["Backups/notes-2026-01-01.json", "Pictures/a.jpg"] {
            XCTAssertEqual(try files.attributesOfItem(atPath: url(name).path)[.modificationDate] as? Date, Date(timeIntervalSince1970: 1_700_000_000))
        }

        // The next start, and what is written then.
        let again = self.safe(), manager = manager(again)
        XCTAssertEqual(manager.notes.map(\.text), [secret])
        XCTAssertNil(manager.loadNotice)
        manager.addNote(text: "1234 again", color: .sage)
        manager.saveNow()
        XCTAssertNil(manager.warning)
        XCTAssertNil(manager.backupProblem)
        XCTAssertEqual(try TemplateStore(directory: directory, safe: again).load().count, 1)
        XCTAssertGreaterThanOrEqual(manager.listBackups().count, 2)
        XCTAssertEqual(try readable(), [])
        try manager.restore(from: try XCTUnwrap(manager.listBackups().last))
        XCTAssertEqual(manager.notes.map(\.text), [secret])
        XCTAssertEqual(try readable(), [])

        try again.switchOff(in: directory)
        XCTAssertFalse(again.isOn)
        XCTAssertNil(chest.data)
        for (name, data) in before where name != "notes.json" { XCTAssertEqual(try contents()[name], data, name) }
        XCTAssertEqual(self.manager(self.safe()).notes.map(\.text), [secret])
    }

    func testANewKeyReplacesTheOldOneEverywhere() throws {
        try fill()
        let safe = safe(), first = try Vault.new(), second = try Vault.new()
        try safe.use(first, in: directory)
        try safe.use(second, in: directory)
        XCTAssertEqual(safe.vault, second)
        for (name, data) in try contents() where name != "other.txt" {
            XCTAssertThrowsError(try first.open(data), name)
            XCTAssertNoThrow(try Vault(file: data, recovery: second.recovery).open(data), name)
        }
        XCTAssertEqual(manager(self.safe()).notes.map(\.text), [secret])
    }

    func testWithoutTheKeychainNothingChanges() throws {
        try fill()
        let before = try contents()
        for trouble in [FakeChest.Trouble.refuses, .forgets] {
            chest.trouble = trouble
            let safe = safe()
            XCTAssertThrowsError(try safe.use(Vault.new(), in: directory))
            XCTAssertFalse(safe.isOn)
            XCTAssertEqual(try contents(), before)
        }
    }

    /// A power cut after some files were changed: the others are still readable, and the next start finishes the work.
    func testAnInterruptionLosesNothing() throws {
        try fill()
        let before = try contents(), safe = safe()
        try safe.use(Vault.new(), in: directory)
        for name in ["notes.json", "Backups/notes-2026-01-02.json"] { try before[name]?.write(to: url(name)) }
        try files.createDirectory(at: url("Encrypting"), withIntermediateDirectories: true)
        try Data("half a file".utf8).write(to: url("Encrypting/0"))

        let next = self.safe()
        XCTAssertEqual(manager(next).notes.map(\.text), [secret])
        try next.finish(in: directory)
        XCTAssertEqual(try readable(), [])
        XCTAssertEqual(try contents().keys.sorted(), before.keys.sorted())
        XCTAssertEqual(manager(self.safe()).notes.map(\.text), [secret])
    }

    /// The same while changing to a new key: the Keychain holds both until every file is done.
    func testAnInterruptedNewKeyLosesNothing() throws {
        try fill()
        let safe = safe(), first = try Vault.new(), second = try Vault.new()
        try safe.use(first, in: directory)
        let old = try contents()
        chest.history = []
        try safe.use(second, in: directory)
        try old["notes.json"]?.write(to: url("notes.json"))
        chest.data = chest.history.first                   // what it held before the first file changed
        let next = self.safe()
        XCTAssertEqual(manager(next).notes.map(\.text), [secret])
        try next.finish(in: directory)
        XCTAssertNoThrow(try second.open(Data(contentsOf: url("notes.json"))))
        XCTAssertEqual(next.vault, second)
        XCTAssertEqual(chest.data, chest.history.last)
    }

    // MARK: - Without the key

    func testWithoutTheKeyNothingIsWrittenAndTheRecoveryKeyBringsAllBack() throws {
        try fill()
        let vault = try Vault.new()
        try safe().use(vault, in: directory)
        let before = try contents()

        // A new Mac: the files are there, the Keychain and the settings are empty.
        chest = FakeChest()
        defaults = try XCTUnwrap(UserDefaults(suiteName: "NotesSafeTests-\(UUID().uuidString)"))
        let manager = manager(safe())
        XCTAssertTrue(manager.needsKey)
        XCTAssertEqual(manager.notes, [])
        XCTAssertFalse(manager.addNoteIfSaved(text: "written meanwhile", color: .sage))
        manager.addNote(text: "kept in the app", color: .sage)
        manager.saveNow()
        manager.prepareToQuit()
        XCTAssertNotNil(manager.warning)
        XCTAssertEqual(try contents(), before)

        XCTAssertThrowsError(try manager.recover(with: .random()))
        XCTAssertTrue(manager.needsKey)
        XCTAssertEqual(try contents(), before)
        try manager.recover(with: try XCTUnwrap(RecoveryKey(vault.recovery.shown)))
        XCTAssertFalse(manager.needsKey)
        XCTAssertTrue(manager.notes.map(\.text).contains(secret))
        XCTAssertTrue(manager.notes.map(\.text).contains("kept in the app"))
        XCTAssertNil(manager.warning)
        XCTAssertGreaterThanOrEqual(manager.listBackups().count, 2)
        XCTAssertEqual(try readable(), [])
        XCTAssertFalse(self.manager(safe()).needsKey)      // remembered
    }

    func testTheKeychainCanBeAskedAgain() throws {
        try fill()
        try safe().use(Vault.new(), in: directory)
        chest.isClosed = true
        let safe = safe(), manager = manager(safe)
        XCTAssertTrue(manager.needsKey)
        chest.isClosed = false
        manager.openAgain()
        XCTAssertTrue(manager.needsKey)                    // not asked over and over
        safe.askAgain()
        manager.openAgain()
        XCTAssertFalse(manager.needsKey)
        XCTAssertEqual(manager.notes.map(\.text), [secret])
    }

    func testBeginningAgainKeepsTheEncryptedNotes() throws {
        try fill()
        let vault = try Vault.new()
        try safe().use(vault, in: directory)
        let old = try Data(contentsOf: url("notes.json"))
        chest = FakeChest()
        let safe = safe(), manager = manager(safe)
        try manager.beginWithoutLockedNotes()
        XCTAssertFalse(manager.needsKey)
        XCTAssertTrue(manager.addNoteIfSaved(text: "a new start", color: .sage))
        XCTAssertEqual(self.manager(self.safe()).notes.map(\.text), ["a new start"])
        let kept = try XCTUnwrap(try contents().first { $0.key.hasPrefix("notes.locked") })
        XCTAssertEqual(kept.value, old)
        XCTAssertEqual(try vault.open(kept.value).range(of: Data("1234".utf8)) != nil, true)
    }

    func testADamagedEncryptedFileIsKept() throws {
        try fill()
        try safe().use(Vault.new(), in: directory)
        var broken = try Data(contentsOf: url("notes.json"))
        broken[broken.count - 3] ^= 1
        try broken.write(to: url("notes.json"))
        let manager = manager(safe())
        XCTAssertFalse(manager.needsKey)
        XCTAssertNotNil(manager.loadNotice)
        XCTAssertTrue(try contents().contains { $0.key.hasPrefix("notes.damaged") && $0.value == broken })
        XCTAssertGreaterThanOrEqual(manager.listBackups().count, 2)
    }

    /// The names of pictures cannot be seen in encrypted notes; the pictures must stay all the same.
    func testPicturesOfEncryptedNotesAreNotCleanedAway() throws {
        try files.createDirectory(at: url("Pictures"), withIntermediateDirectories: true)
        for name in ["used.jpg", "unused.jpg"] {
            try Data("x".utf8).write(to: url("Pictures/\(name)"))
            try files.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: url("Pictures/\(name)").path)
        }
        let first = manager(safe())
        first.addNote(text: "with a picture", color: .sage, picture: NotePicture(file: "used.jpg", aspect: 1))
        first.saveNow()
        try safe().use(Vault.new(), in: directory)
        let key = chest.data
        chest.data = nil
        XCTAssertEqual(PictureCleaner.clean(pictures: url("Pictures"), notes: directory, safe: safe()), [])
        chest.data = key
        XCTAssertEqual(PictureCleaner.clean(pictures: url("Pictures"), notes: directory, safe: safe()), ["unused.jpg"])
    }

    func testWhileItIsOffTheKeychainIsNeverAsked() throws {
        try fill()
        let manager = manager(safe())
        manager.saveNow()
        _ = manager.listBackups()
        XCTAssertEqual(chest.asked, 0)
        XCTAssertFalse(try readable().isEmpty)
    }
}

private final class FakeChest: KeyChest {
    enum Trouble { case none, refuses, forgets }
    var trouble = Trouble.none
    var isClosed = false
    var data: Data?
    var history: [Data] = []
    private(set) var asked = 0

    func load() throws -> Data? {
        asked += 1
        if isClosed { throw SafeProblem.keychain("closed") }
        return data
    }

    func save(_ new: Data) throws {
        if trouble == .refuses { throw SafeProblem.keychain("full") }
        if trouble == .forgets { return }
        data = new
        history.append(new)
    }

    func remove() { data = nil }
}

private struct Quiet: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
