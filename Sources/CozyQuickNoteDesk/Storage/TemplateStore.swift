import Foundation

/// Keeps your own templates in "templates.json" beside the notes file, so nothing about templates can
/// ever touch your notes.
final class TemplateStore {
    private struct FileFormat: Codable {
        var version: Int
        var templates: [NoteTemplate]
    }

    let fileURL: URL
    /// The file is there but could not be used: it is moved aside before a new one is written.
    private var mustMoveAside = false

    init(directory: URL = JSONNoteStore.defaultDirectory) {
        fileURL = directory.appendingPathComponent("templates.json")
    }

    func load() throws -> [NoteTemplate] {
        mustMoveAside = false
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            return try JSONDecoder().decode(FileFormat.self, from: Data(contentsOf: fileURL)).templates
        } catch {
            mustMoveAside = true
            throw error
        }
    }

    func save(_ templates: [NoteTemplate]) throws {
        let folder = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(FileFormat(version: 1, templates: templates))
        if mustMoveAside, FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.moveItem(at: fileURL, to: folder.appendingPathComponent("templates.damaged-\(UUID().uuidString.prefix(8)).json"))
        }
        mustMoveAside = false
        try data.write(to: fileURL, options: .atomic)
    }
}
