import Foundation

/// Changes all files with your words from one key to another, from readable to encrypted, or back.
///
/// First every new file is written into a separate folder, opened again and compared. Only when all of them are right
/// does the first one take the place of its original. A file is replaced in one step, so there is never half a file.
struct SafeMover {
    let directory: URL

    private var workshop: URL { directory.appendingPathComponent("Encrypting", isDirectory: true) }

    /// The notes with all older copies, the templates, the backups, and the pictures on notes.
    func files() throws -> [URL] {
        let manager = FileManager.default
        func all(_ folder: String?, _ isWanted: (String) -> Bool) throws -> [URL] {
            let place = folder.map { directory.appendingPathComponent($0, isDirectory: true) } ?? directory
            guard manager.fileExists(atPath: place.path) else { return [] }
            return try manager.contentsOfDirectory(at: place, includingPropertiesForKeys: nil).filter { isWanted($0.lastPathComponent) }
        }
        let words = try all(nil) { ($0.hasPrefix("notes.") || $0.hasPrefix("templates.")) && $0.hasSuffix(".json") }
        return try words + all("Backups") { $0.hasSuffix(".json") } + all("Pictures") { $0.hasSuffix(".jpg") }
    }

    /// - Parameters:
    ///   - keys: what may open files that are encrypted now
    ///   - new: the key for all files; nil makes them readable
    ///   - ready: every new file is right, and no original was touched yet
    func move(from keys: [Vault], to new: Vault?, ready: () throws -> Void) throws {
        let manager = FileManager.default
        if manager.fileExists(atPath: workshop.path) { try manager.removeItem(at: workshop) }      // left by an interruption
        defer { try? manager.removeItem(at: workshop) }

        var changes: [(made: URL, original: URL)] = []
        for file in try files() {
            if try isDone(file, new) { continue }
            let data = try Data(contentsOf: file)
            guard let plain = try plain(data, keys) else {
                if file.lastPathComponent == "notes.json" { throw SafeProblem.needsKey }
                continue                                   // from another time, with an unknown key: it stays as it is
            }
            if changes.isEmpty { try manager.createDirectory(at: workshop, withIntermediateDirectories: true) }
            let made = workshop.appendingPathComponent("\(changes.count)")
            try (new?.seal(plain) ?? plain).write(to: made, options: .atomic)
            let handle = try FileHandle(forUpdating: made)
            try handle.synchronize()                       // really on the disk, not only on its way there
            try handle.close()

            let again = try Data(contentsOf: made)
            guard try (new?.open(again) ?? again) == plain else { throw SafeProblem.notVerified(file.lastPathComponent) }
            // Backups are listed, and pictures are kept, by their date.
            if let date = try manager.attributesOfItem(atPath: file.path)[.modificationDate] {
                try manager.setAttributes([.modificationDate: date], ofItemAtPath: made.path)
            }
            changes.append((made, file))
        }
        try ready()
        for change in changes {
            guard rename(change.made.path, change.original.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
        }
    }

    private func isDone(_ file: URL, _ new: Vault?) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let start = try handle.read(upToCount: 128) ?? Data()
        guard let new else { return !Vault.isSealed(start) }
        return start.starts(with: new.header)
    }

    private func plain(_ data: Data, _ keys: [Vault]) throws -> Data? {
        guard Vault.isSealed(data) else { return data }
        for key in keys {
            if let plain = try? key.open(data) { return plain }
        }
        return nil
    }
}
