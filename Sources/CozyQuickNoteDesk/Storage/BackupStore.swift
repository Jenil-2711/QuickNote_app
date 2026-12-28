import Foundation

/// Keeps one copy of the notes file for each day it changes, and the newest 14 of them.
/// The copies are ordinary notes files in a "Backups" folder beside the notes file.
final class BackupStore {
    struct Backup: Identifiable, Equatable {
        enum Kind { case daily, beforeRestore }
        let url: URL
        let kind: Kind
        let date: Date
        let noteCount: Int
        var id: String { url.lastPathComponent }
    }

    static let keptDaily = 14
    static let keptBeforeRestore = 5

    let folder: URL
    private let notesURL: URL
    private let calendar: Calendar
    private let safe: NotesSafe
    /// The day already dealt with, so that saving stays quick.
    private var finishedDay: String?

    private static let dailyPrefix = "notes-"
    private static let beforeRestorePrefix = "before-restore-"

    init(directory: URL = JSONNoteStore.defaultDirectory, calendar: Calendar = .current, safe: NotesSafe = .shared) {
        self.safe = safe
        notesURL = directory.appendingPathComponent("notes.json")
        folder = directory.appendingPathComponent("Backups", isDirectory: true)
        self.calendar = calendar
    }

    /// Call before the notes file is replaced. The first time each day, the file is copied as it is:
    /// the notes as they were before today's changes. An empty or damaged file is never copied, so
    /// it cannot push a good backup out.
    func backUpIfNeeded(now: Date = Date()) throws {
        let day = stamp(now, withTime: false)
        guard finishedDay != day else { return }
        let target = folder.appendingPathComponent("\(Self.dailyPrefix)\(day).json")
        if FileManager.default.fileExists(atPath: target.path) {
            finishedDay = day
            return
        }
        guard FileManager.default.fileExists(atPath: notesURL.path) else { return }
        let data = try safe.open(Data(contentsOf: notesURL))
        guard let file = try? JSONNoteStore.file(in: data), !file.notes.isEmpty else { return }

        // Nothing has changed since the last backup: a second copy would only push out an older day.
        if let newest = files(prefix: Self.dailyPrefix).last, (try? safe.open(Data(contentsOf: newest))) == data {
            finishedDay = day
            return
        }
        try write(data, to: target)
        finishedDay = day
        removeOldest(prefix: Self.dailyPrefix, keeping: Self.keptDaily)
    }

    /// Copies the notes file just before a restore replaces it, so a restore can itself be undone.
    func backUpBeforeRestore(now: Date = Date()) throws {
        guard FileManager.default.fileExists(atPath: notesURL.path) else { return }
        let data = try safe.open(Data(contentsOf: notesURL))
        var target = folder.appendingPathComponent("\(Self.beforeRestorePrefix)\(stamp(now, withTime: true)).json")
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = folder.appendingPathComponent("\(Self.beforeRestorePrefix)\(stamp(now, withTime: true))-\(number).json")
            number += 1
        }
        try write(data, to: target)
        removeOldest(prefix: Self.beforeRestorePrefix, keeping: Self.keptBeforeRestore)
    }

    /// Every backup that can be opened, newest first.
    func list() -> [Backup] {
        let found = [(Self.dailyPrefix, Backup.Kind.daily), (Self.beforeRestorePrefix, .beforeRestore)]
            .flatMap { prefix, kind in
                files(prefix: prefix).compactMap { url -> Backup? in
                    guard let data = try? Data(contentsOf: url), let file = try? JSONNoteStore.file(in: data, safe: safe) else { return nil }
                    let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    return Backup(url: url, kind: kind, date: modified ?? .distantPast, noteCount: file.notes.count)
                }
            }
        return found.sorted { $0.date > $1.date }
    }

    func file(in backup: Backup) throws -> NotesFile {
        try JSONNoteStore.file(in: Data(contentsOf: backup.url), safe: safe)
    }

    // MARK: - Helpers

    private func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try safe.seal(data).write(to: url, options: .atomic)
    }

    /// Only files this class named itself, oldest first (the date in the name sorts correctly).
    private func files(prefix: String) -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return all
            .filter { $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func removeOldest(prefix: String, keeping count: Int) {
        for url in files(prefix: prefix).dropLast(count) { try? FileManager.default.removeItem(at: url) }
    }

    private func stamp(_ date: Date, withTime: Bool) -> String {
        let p = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let day = String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
        return withTime ? day + String(format: "-%02d%02d%02d", p.hour ?? 0, p.minute ?? 0, p.second ?? 0) : day
    }
}
