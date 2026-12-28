import Foundation

protocol NoteStoring {
    func load() throws -> [Note]
    func save(_ notes: [Note]) throws
    /// The notes together with their boards.
    func loadFile() throws -> NotesFile
    func save(_ file: NotesFile) throws
}

extension NoteStoring {
    func loadFile() throws -> NotesFile { NotesFile(notes: try load()) }
    func save(_ file: NotesFile) throws { try save(file.notes) }
}

enum NoteStoreError: LocalizedError {
    case corrupted(movedTo: URL?)
    /// The file is there but could not be opened (for example, its permissions changed).
    case unreadable(reason: String)
    /// The existing file could not be copied or moved to safety, so it was left alone and nothing was saved.
    case cannotProtectExistingFile(reason: String)
    /// The notes are encrypted, and this Mac does not have the key.
    case needsKey

    var errorDescription: String? {
        switch self {
        case .corrupted(let url):
            guard let url else {
                return "The notes file is damaged and could not be set aside. It has not been changed."
            }
            return "The notes file was damaged. It was set aside as \(url.lastPathComponent) and was not deleted."
        case .unreadable(let reason):
            return "Your notes file could not be opened (\(reason)). It has not been changed. If you write new notes before it can be opened again, the old file is kept beside them as notes.unreadable-<date>.json."
        case .needsKey:
            return "your notes are encrypted, and the recovery key is needed to open them"
        case .cannotProtectExistingFile(let reason):
            return "your earlier notes file could not be moved to safety, so it was left untouched: \(reason)"
        }
    }
}

/// Stores every note, and the boards they are pinned to, in one JSON file inside Application Support.
/// Writes are atomic (temp file, then swap) so a crash cannot leave a half-written file.
final class JSONNoteStore: NoteStoring {
    private struct FileFormat: Codable {
        var version: Int
        var notes: [Note]
        var boards: [NoteBoard]?
        var yarns: [Yarn]?
        var rooms: [NoteRoom]?

        /// A file never goes back to an older format, so that there is one copy from before each change.
        init(_ file: NotesFile, atLeast oldest: Int) {
            let needed = file.rooms != [.first] ? 7 : file.boards.contains(where: \.hasStrips) ? 6 : file.boards.contains { $0.surface != nil } ? 5 : !file.yarns.isEmpty ? 4 : file.notes.contains { $0.picture != nil } ? 3 : file.hasOnlyHome ? 1 : 2
            version = max(needed, min(oldest, JSONNoteStore.currentVersion))
            notes = file.notes
            boards = file.hasOnlyHome ? nil : file.boards
            yarns = file.yarns.isEmpty ? nil : file.yarns
            rooms = file.rooms == [.first] ? nil : file.rooms
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            version = try values.decode(Int.self, forKey: .version)
            notes = try values.decode([Note].self, forKey: .notes)
            // Names and yarn that cannot be read must not make the notes count as damaged.
            boards = try? values.decodeIfPresent([NoteBoard].self, forKey: .boards)
            yarns = try? values.decodeIfPresent([Yarn].self, forKey: .yarns)
            rooms = try? values.decodeIfPresent([NoteRoom].self, forKey: .rooms)
        }

        var file: NotesFile { NotesFile(notes: notes, boards: boards ?? [], yarns: yarns ?? [], rooms: rooms ?? [.first]) }
    }

    /// The newest file format this version understands completely. 1 has only notes, 2 has boards, 3 has
    /// pictures, 4 has yarn, 5 has backgrounds, 6 has links and
    /// snippets and 7 has rooms too. A newer format is written only when there is something in it to write.
    private static let currentVersion = 7

    let fileURL: URL
    private let safe: NotesSafe

    /// What must happen to the file on disk before it may be replaced.
    private enum Protection {
        case none
        case moveAside         // its notes were never loaded: replacing it would lose them
        case refuse            // it is encrypted and could not be opened: nothing may take its place
        case copyFirst(Int)    // written in another format: a copy is kept, whatever this version makes of it
    }
    private var protection = Protection.none
    /// The format of the file that was opened, until it is replaced by a newer one.
    private var openedVersion: Int?

    static var defaultDirectory: URL {
        if TestRun.isOn { return TestRun.folder }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CozyQuickNoteDesk", isDirectory: true)
    }

    init(directory: URL = JSONNoteStore.defaultDirectory, fileName: String = "notes.json", safe: NotesSafe = .shared) {
        self.safe = safe
        self.fileURL = directory.appendingPathComponent(fileName)
    }

    func load() throws -> [Note] { try loadFile().notes }

    func loadFile() throws -> NotesFile {
        protection = .none
        openedVersion = nil
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return NotesFile(notes: []) }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            protection = .moveAside
            throw NoteStoreError.unreadable(reason: error.localizedDescription)
        }
        do {
            let file = try Self.makeDecoder().decode(FileFormat.self, from: safe.open(data))
            if file.version > Self.currentVersion { protection = .copyFirst(file.version) }
            openedVersion = file.version
            return file.file
        } catch SafeProblem.needsKey {
            protection = .refuse
            throw NoteStoreError.needsKey
        } catch {
            let moved = try? setAside(as: "damaged")
            if moved == nil { protection = .moveAside }
            throw NoteStoreError.corrupted(movedTo: moved)
        }
    }

    /// The contents of a notes file or a backup.
    static func file(in data: Data, safe: NotesSafe = .shared) throws -> NotesFile {
        try makeDecoder().decode(FileFormat.self, from: safe.open(data)).file
    }

    /// The recovery key opens the notes, and is remembered on this Mac.
    func recover(with key: RecoveryKey) throws {
        try safe.recover(Data(contentsOf: fileURL), with: key)
    }

    /// Begins without the encrypted notes. They are kept beside the new ones.
    func setLockedNotesAside() throws {
        if FileManager.default.fileExists(atPath: fileURL.path) { try setAside(as: "locked") }
        protection = .none
        openedVersion = nil
        safe.letGo()
    }

    func save(_ notes: [Note]) throws { try save(NotesFile(notes: notes)) }

    func save(_ file: NotesFile) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let new = FileFormat(file, atLeast: openedVersion ?? 1)
        let data = try safe.seal(makeEncoder().encode(new))
        // The first extra board, picture or string changes the format: the file from before it is kept.
        if case .none = protection, let openedVersion, openedVersion < new.version { protection = .copyFirst(openedVersion) }
        try protectExistingFile()
        try data.write(to: fileURL, options: .atomic)
        openedVersion = new.version
    }

    // MARK: - Helpers

    /// Throws, leaving the file as it is, when it cannot be kept safe.
    private func protectExistingFile() throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { protection = .none; return }
        do {
            switch protection {
            case .none:
                return
            case .refuse:
                throw NoteStoreError.needsKey
            case .moveAside:
                try setAside(as: "unreadable")
            case .copyFirst(let version):
                try FileManager.default.copyItem(at: fileURL, to: siblingURL("version\(version)-backup"))
            }
        } catch NoteStoreError.needsKey {
            throw NoteStoreError.needsKey
        } catch {
            throw NoteStoreError.cannotProtectExistingFile(reason: error.localizedDescription)
        }
        protection = .none
    }

    @discardableResult
    private func setAside(as kind: String) throws -> URL {
        let target = siblingURL(kind)
        try FileManager.default.moveItem(at: fileURL, to: target)
        return target
    }

    /// "notes.<kind>-<time>.json" beside the notes file; numbered if that name is already taken.
    private func siblingURL(_ kind: String) -> URL {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let folder = fileURL.deletingLastPathComponent()
        var target = folder.appendingPathComponent("notes.\(kind)-\(stamp).json")
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = folder.appendingPathComponent("notes.\(kind)-\(stamp)-\(number).json")
            number += 1
        }
        return target
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
