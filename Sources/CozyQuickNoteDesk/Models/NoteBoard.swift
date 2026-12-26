import Foundation

/// One of your cork boards. Its notes carry its `id`; notes without one belong to the first board, "Home",
/// so everything written before there were several boards is there.
struct NoteBoard: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var color: NoteColor
    /// When the board was deleted. It is remembered as long as a note could still come back to it.
    var deletedAt: Date?
    /// Nil is cork; older files have no such field.
    var surface: BoardBackground?

    var background: BoardBackground {
        get { surface ?? .cork }
        set { surface = newValue == .cork ? nil : newValue }
    }

    static let most = 8
    static let longestName = 20
    static let home = NoteBoard(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)), name: "Home", color: .cream)

    /// The boards for what you pin from other apps. They have long strips in place of notes, and exist only while
    /// something is on them.
    static let links = NoteBoard(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2)), name: "Links", color: .yellow)
    static let snippets = NoteBoard(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3)), name: "Snippets", color: .peach)
    var hasStrips: Bool { id == Self.links.id || id == Self.snippets.id }

    init(id: UUID = UUID(), name: String, color: NoteColor, deletedAt: Date? = nil, background: BoardBackground = .cork) {
        self.id = id
        self.name = name
        self.color = color
        self.deletedAt = deletedAt
        self.background = background
    }

    /// The name as it is kept: one line, not empty and not too long.
    static func tidyName(_ typed: String, instead: String) -> String {
        let line = typed.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let short = String(line.prefix(longestName)).trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? instead : short
    }
}

/// Everything in the notes file.
struct NotesFile: Equatable {
    var notes: [Note]
    var boards: [NoteBoard]
    var yarns: [Yarn]

    /// Every note gets a board that exists: one whose board is unknown (from a damaged or edited file) is never
    /// hidden, and never mixed with others. There is always at least one board for notes.
    /// Yarn is kept only between two notes that exist.
    init(notes: [Note], boards: [NoteBoard] = [.home], yarns: [Yarn] = []) {
        self.notes = notes
        let ids = Set(notes.map(\.id))
        self.yarns = yarns.filter { $0.from.note != $0.to.note && ids.contains($0.from.note) && ids.contains($0.to.note) }
        var known: Set<UUID> = []
        self.boards = boards.filter { known.insert($0.id).inserted }
        for note in notes where !known.contains(note.board) {
            known.insert(note.board)
            self.boards.append([NoteBoard.home, .links, .snippets].first { $0.id == note.board } ?? NoteBoard(id: note.board, name: "Board \(self.boards.count + 1)", color: .yellow))
        }
        if !self.boards.contains(where: { $0.deletedAt == nil && !$0.hasStrips }) {
            if let first = self.boards.firstIndex(where: { !$0.hasStrips }) { self.boards[first].deletedAt = nil } else { self.boards.insert(.home, at: 0) }
        }
    }

    /// Only the board everybody starts with, unchanged: such a file is written as it always was.
    var hasOnlyHome: Bool { boards == [.home] && notes.allSatisfy { $0.boardID == nil } }
}
