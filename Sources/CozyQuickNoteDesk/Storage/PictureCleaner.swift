import Foundation

/// Deletes the copies of pictures that nothing needs any more. A picture is kept as long as its name is found in
/// any notes file: the notes themselves (with their Trash), the daily backups, and every older copy beside them.
enum PictureCleaner {
    /// - Parameters:
    ///   - pictures: the folder with the copies
    ///   - directory: the folder with the notes file and the "Backups"
    ///   - kept: pictures that are in use but not yet in a file, such as one on the leaf
    /// - Returns: what was deleted. Nothing at all when any file could not be read.
    @discardableResult
    static func clean(pictures: URL, notes directory: URL, keeping kept: Set<String> = [], now: Date = Date(), safe: NotesSafe = .shared) -> [String] {
        let files = FileManager.default
        // Without the notes file nobody knows what is needed.
        guard files.fileExists(atPath: directory.appendingPathComponent("notes.json").path),
              let copies = try? files.contentsOfDirectory(at: pictures, includingPropertiesForKeys: [.contentModificationDateKey]) else { return [] }
        // A new copy may belong to a note that is just being made.
        let old = copies.filter { copy in
            guard copy.pathExtension == "jpg", !kept.contains(copy.lastPathComponent),
                  let made = (try? copy.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return false }
            return now.timeIntervalSince(made) > 86_400
        }
        guard !old.isEmpty else { return [] }

        var needed: [Data] = []
        let backups = directory.appendingPathComponent("Backups", isDirectory: true)
        for folder in files.fileExists(atPath: backups.path) ? [directory, backups] : [directory] {
            guard let all = try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
            for file in all where file.pathExtension == "json" {
                // The names cannot be seen in an encrypted file. If one stays closed, no picture is deleted.
                guard let raw = try? Data(contentsOf: file), let data = try? safe.open(raw) else { return [] }
                needed.append(data)
            }
        }
        var gone: [String] = []
        for copy in old {
            let name = Data(copy.lastPathComponent.utf8)
            if needed.contains(where: { $0.range(of: name) != nil }) { continue }
            if (try? files.removeItem(at: copy)) != nil { gone.append(copy.lastPathComponent) }
        }
        return gone
    }
}
