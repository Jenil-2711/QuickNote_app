import Foundation

/// Finds notes by what they say. Case, accents and extra spaces do not matter, and every word
/// you type must appear somewhere in the note. Notes on the board come before archived ones,
/// important notes come first, then newer edits.
enum NoteSearch {
    static func results(for query: String, in notes: [Note], limit: Int = 8) -> [Note] {
        Array(matches(for: query, in: notes).prefix(limit))
    }

    /// Every match, best first.
    static func matches(for query: String, in notes: [Note]) -> [Note] {
        let words = normalize(query).split(separator: " ").map(String.init)

        let candidates = notes
            .filter { $0.deletedAt == nil && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { a, b in
                if a.isCompleted != b.isCompleted { return !a.isCompleted }
                if a.isImportant != b.isImportant { return a.isImportant }
                return a.updatedAt > b.updatedAt
            }

        return words.isEmpty
            ? candidates
            : candidates.filter { note in
                let text = normalize([note.text, note.source?.title, note.source?.shortAddress].compactMap { $0 }.joined(separator: " "))
                return words.allSatisfy { text.contains($0) }
            }
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
