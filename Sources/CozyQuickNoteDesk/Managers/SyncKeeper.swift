import Foundation
import SwiftUI

/// Where the files are that all your Macs can read: the hidden folder in your Google Drive.
@MainActor
protocol SyncPlace: AnyObject {
    func files() async throws -> [GoogleWords.File]
    func read(_ id: String) async throws -> Data
    func write(_ data: Data, to name: String, replacing old: String?) async throws
    func delete(_ id: String) async throws
}

/// Keeps the notes the same on all your Macs.
///
/// Each Mac writes one file, `mac-….json`, and reads those of the others. Nothing on this Mac is replaced before it is
/// saved, and the first time a backup is made. While you write, nothing from outside is put into your notes.
@MainActor
final class SyncKeeper: ObservableObject {
    enum State: Equatable { case off, working, done(Date), problem(String), needsKey }

    /// What this Mac remembers between two times. It lies beside the notes and is encrypted with them.
    private struct Memory: Codable {
        /// Each time you log in, this Mac counts as a new one. So nothing it did before can be mistaken for newer.
        var mac = UUID().uuidString
        var account: String
        var document = SyncDocument()
        /// Files of the others that were read already, with their date.
        var read: [String: String] = [:]
        /// How the file of this Mac was written last, and the pictures: readable (""), or with which key.
        var written: String?
        var pictures: [String: String] = [:]
    }

    private struct Letter: Codable { var format: Int, mac: String, document: SyncDocument }

    @Published private(set) var state = State.off
    static let memoryName = "notes.sync.json"             // with this name it is encrypted and changed like the notes

    private let manager: NoteManager
    private let directory: URL
    private let safe: NotesSafe
    private let defaults: UserDefaults
    private let now: () -> Date
    private var place: SyncPlace?
    private var account: String?
    private var memory: Memory?
    private var isRunning = false, wantsMore = false, isAdopting = false, hasAskedForKey = false
    private var waiting: Task<Void, Never>?
    /// A file that only a recovery key can open.
    private var closed: Data?

    /// The looks of the rooms are settings of this Mac and not in the notes file.
    var settings: @MainActor () -> [String: String] = { [:] }
    var useSettings: @MainActor ([String: String]) -> Void = { _ in }
    /// You are writing in a note.
    var isWriting: @MainActor () -> Bool = { false }
    /// The notes online are encrypted, and this Mac does not have the key.
    var onNeedsKey: @MainActor () -> Void = {}
    /// The account was deleted on another Mac.
    var onAccountGone: @MainActor () async -> Void = {}

    private static let oldKey = "sync.oldMacs"
    private var memoryURL: URL { directory.appendingPathComponent(Self.memoryName) }
    private var pictures: URL { directory.appendingPathComponent("Pictures", isDirectory: true) }

    init(manager: NoteManager, directory: URL, safe: NotesSafe, defaults: UserDefaults, now: @escaping () -> Date = { Date() }) {
        (self.manager, self.directory, self.safe, self.defaults, self.now) = (manager, directory, safe, defaults, now)
    }

    // MARK: - On and off

    func begin(_ place: SyncPlace, account: String) {
        (self.place, self.account, memory) = (place, account, nil)
        state = .working
    }

    /// Without an account. The notes stay where they are.
    func end() {
        waiting?.cancel()
        if let mac = (memory ?? load())?.mac { rememberOld(mac) }
        (place, account, memory, closed, waiting) = (nil, nil, nil, nil, nil)
        try? FileManager.default.removeItem(at: memoryURL)
        state = .off
    }

    /// Before you log out: everything is online, a copy stays in the backups, and the notes leave this Mac.
    func emptyThisMac() async throws {
        guard place != nil else { return }
        while isRunning { try await Task.sleep(nanoseconds: 100_000_000) }
        guard await sync(), await sync() else {
            throw LoginProblem.other("Your last changes could not be saved online yet, so you are still logged in. Try again when there is a connection.")
        }
        let whole = manager.file
        guard manager.isWhole, SyncNotes.file(from: memory?.document ?? SyncDocument(), over: whole) == whole, try manager.adopt(NotesFile(notes: []), keepingCopy: true) else {
            throw LoginProblem.other("Something changed just now. Please try again.")
        }
        end()
    }

    private func rememberOld(_ mac: String) {
        defaults.set(Array(Set((defaults.stringArray(forKey: Self.oldKey) ?? []) + [mac])).sorted(), forKey: Self.oldKey)
    }

    // MARK: - When

    /// Something changed here. It goes online when you have paused for a moment.
    func changed(after seconds: Double = 15) {
        guard place != nil, !isAdopting else { return }
        guard !isRunning else { wantsMore = true; return }
        waiting?.cancel()
        waiting = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            waiting = nil                                  // from here on it is the syncing itself, which must not stop itself
            await sync()
        }
    }

    /// You went back to a backup.
    func notesWereReplaced() {
        guard place != nil, var memory = memory ?? load() else { return }
        SyncNotes.update(&memory.document, with: manager.file, settings: settings(), by: memory.mac, now: now(), replaced: true)
        memory.written = nil
        keep(memory)
        changed()
    }

    // MARK: - Once

    /// Brings what is new to this Mac, and what is new here to the others. True if everything is the same now.
    @discardableResult
    func sync() async -> Bool {
        guard let place, let account else { return false }
        guard !isRunning else { wantsMore = true; return false }
        guard manager.isWhole else { return false }
        (isRunning, wantsMore) = (true, false)
        waiting?.cancel()
        state = .working
        do {
            try await exchange(place, account)
            isRunning = false
            if self.place != nil { state = .done(now()) }
            hasAskedForKey = false
            if wantsMore { changed(after: isWriting() ? 30 : 5) }
            return self.place != nil
        } catch {
            isRunning = false
            if self.place == nil { return false }
            if case SafeProblem.needsKey = error {
                state = .needsKey
                if !hasAskedForKey { onNeedsKey() }        // once is enough
                hasAskedForKey = true
            } else {
                state = .problem((error as? LoginProblem)?.errorDescription ?? error.localizedDescription)
            }
            return false
        }
    }

    private func exchange(_ place: SyncPlace, _ account: String) async throws {
        let isFirst = memory == nil && load()?.account != account
        var memory = memory ?? load().flatMap { $0.account == account ? $0 : nil } ?? Memory(account: account)
        let files = try await place.files()
        guard files.contains(where: { $0.name == GoogleWords.accountFile }) else { return await onAccountGone() }

        // 1. What the others wrote.
        let mine = "mac-\(memory.mac).json"
        var letters: [(file: GoogleWords.File, document: SyncDocument)] = []
        for file in files where file.name.hasPrefix("mac-") && file.name != mine && (file.modifiedTime == nil || memory.read[file.id] != file.modifiedTime) {
            let data = try await place.read(file.id)
            closed = data
            let plain = try safe.open(data)                // without the key nothing else happens
            closed = nil
            guard let format = (try? JSONDecoder().decode(Format.self, from: plain))?.format else { continue }
            if format > SyncDocument.currentFormat { throw LoginProblem.other("Another Mac has a newer version of the app. Please update this one, too.") }
            if let letter = try? JSONDecoder().decode(Letter.self, from: plain) { letters.append((file, letter.document)) }
        }
        guard self.place != nil else { return }
        if isWriting() && !letters.isEmpty { (letters, wantsMore) = ([], true) }

        // 2. All at once, without waiting for anything in between: this Mac and the others.
        guard manager.isWhole else { return }
        var document = memory.document
        SyncNotes.update(&document, with: manager.file, settings: settings(), by: memory.mac, now: now())
        if !letters.isEmpty {
            // The others first among themselves: what one of them has replaced already is no news for this Mac.
            document = document.merged(with: letters.map(\.document).reduce(SyncDocument()) { $0.merged(with: $1) })
            let here = manager.file, together = SyncNotes.file(from: document, over: here)
            if together != here {
                // First on the disk. Only then does this Mac remember that it knows it.
                isAdopting = true
                defer { isAdopting = false }
                guard try manager.adopt(together, keepingCopy: isFirst && !here.notes.isEmpty) else { throw LoginProblem.other(manager.warning ?? "The notes could not be saved.") }
            }
            useSettings(SyncNotes.settings(in: document))
            SyncNotes.update(&document, with: manager.file, settings: settings(), by: memory.mac, now: now())
            for letter in letters { memory.read[letter.file.id] = letter.file.modifiedTime }
        }
        let seal = safe.isOn ? safe.vault.map { $0.header.base64EncodedString() } ?? "?" : ""
        let isNew = document != memory.document || memory.written != seal || !files.contains { $0.name == mine }
        memory.document = document
        if isNew { memory.written = nil }
        keep(memory)

        // 3. Pictures, before the notes that need them.
        try await exchangePictures(place, files, seal, &memory)
        guard self.place != nil else { return }

        // 4. What this Mac knows.
        if isNew {
            let letter = try safe.seal(JSONEncoder().encode(Letter(format: SyncDocument.currentFormat, mac: memory.mac, document: document)))
            try await place.write(letter, to: mine, replacing: files.first { $0.name == mine }?.id)
            memory.written = seal
        }
        guard self.place != nil else { return }
        keep(memory)

        // 5. Files from earlier logins of this Mac. All that is in them is in the new one now.
        let old = Set((defaults.stringArray(forKey: Self.oldKey) ?? []).map { "mac-\($0).json" })
        for file in files where old.contains(file.name) && file.name != mine && memory.read[file.id] == file.modifiedTime && file.modifiedTime != nil { try await place.delete(file.id) }
        if !old.isEmpty, !wantsMore { defaults.removeObject(forKey: Self.oldKey) }
    }

    private struct Format: Decodable { var format: Int }

    private func exchangePictures(_ place: SyncPlace, _ files: [GoogleWords.File], _ seal: String, _ memory: inout Memory) async throws {
        let online = Dictionary(files.filter { $0.name.hasPrefix("picture-") }.map { (String($0.name.dropFirst(8)), $0.id) }, uniquingKeysWith: { one, _ in one })
        for name in Set(manager.notes.compactMap { $0.picture?.file }).sorted() where !name.contains("/") && !name.hasPrefix(".") {
            let file = pictures.appendingPathComponent(name)
            if let here = try? Data(contentsOf: file) {
                if online[name] != nil, memory.pictures[name] == seal { continue }
                // One that came from another Mac is there already, as that one wrote it.
                try await place.write(try safe.seal(safe.open(here)), to: "picture-" + name, replacing: online[name])
            } else if let id = online[name] {
                let plain = try safe.open(await place.read(id))
                try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
                try safe.seal(plain).write(to: file, options: .atomic)
                manager.pictureArrived()
            } else { continue }                            // the other Mac has not sent it yet
            memory.pictures[name] = seal
            guard self.place != nil else { return }
            keep(memory)
        }
    }

    // MARK: - The recovery key

    /// The notes online are encrypted. Your recovery key opens them, and this Mac is encrypted with the same key from then on.
    func unlock(with key: RecoveryKey) async throws {
        guard let closed else { return }
        let vault = try Vault(file: closed, recovery: key)
        _ = try vault.open(closed)
        manager.saveNow()
        if let warning = manager.warning { throw NoteManager.RestoreError.notSaved(warning) }
        try safe.use(vault, in: directory)
        self.closed = nil
        await sync()
    }

    // MARK: - Memory

    private func load() -> Memory? {
        guard let data = try? Data(contentsOf: memoryURL), let plain = try? safe.open(data) else { return nil }
        return try? JSONDecoder().decode(Memory.self, from: plain)
    }

    private func keep(_ new: Memory) {
        memory = new
        // If it cannot be written, the next start begins again as a new Mac. That is slower, but loses nothing.
        do { try safe.seal(JSONEncoder().encode(new)).write(to: memoryURL, options: .atomic) } catch { try? FileManager.default.removeItem(at: memoryURL) }
    }
}
