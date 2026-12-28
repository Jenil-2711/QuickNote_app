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
    /// The room it is in; nil is the first one.
    var roomID: UUID?
    /// What the strips on it are, in every room but the first, whose two boards have fixed ids.
    var strips: Strips?

    enum Strips: String, Codable { case links, snippets }

    var room: UUID {
        get { roomID ?? NoteRoom.first.id }
        set { roomID = newValue == NoteRoom.first.id ? nil : newValue }
    }

    var background: BoardBackground {
        get { surface ?? .cork }
        set { surface = newValue == .cork ? nil : newValue }
    }

    static let most = 8
    static let longestName = 20
    static let home = NoteBoard(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)), name: "Home", color: .cream)

    /// The board a new room begins with.
    static func home(in room: UUID) -> NoteBoard {
        var board = NoteBoard(name: home.name, color: home.color)
        board.room = room
        return board
    }

    /// The boards for what you pin from other apps. They have long strips in place of notes, and exist only while
    /// something is on them.
    static let links = NoteBoard(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2)), name: "Links", color: .yellow)
    static let snippets = NoteBoard(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3)), name: "Snippets", color: .peach)
    var hasStrips: Bool { kind != nil }
    var kind: Strips? { id == Self.links.id ? .links : id == Self.snippets.id ? .snippets : strips }

    /// A new board for links or snippets in a room.
    static func new(_ kind: Strips, in room: UUID) -> NoteBoard {
        let usual = kind == .links ? links : snippets
        if room == NoteRoom.first.id { return usual }
        var board = NoteBoard(name: usual.name, color: usual.color)
        (board.room, board.strips) = (room, kind)
        return board
    }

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
    var rooms: [NoteRoom]

    /// Every note gets a board that exists: one whose board is unknown (from a damaged or edited file) is never
    /// hidden, and never mixed with others. There is always at least one board for notes.
    /// Yarn is kept only between two notes that exist.
    /// A board of a room that is not known is in the first one.
    init(notes: [Note], boards: [NoteBoard] = [.home], yarns: [Yarn] = [], rooms: [NoteRoom] = [.first]) {
        self.notes = notes
        var knownRooms: Set<UUID> = []
        self.rooms = rooms.filter { knownRooms.insert($0.id).inserted }
        if !knownRooms.contains(NoteRoom.first.id) {
            self.rooms.insert(.first, at: 0)
            knownRooms.insert(NoteRoom.first.id)
        }
        self.rooms[self.rooms.firstIndex { $0.id == NoteRoom.first.id } ?? 0].deletedAt = nil
        let ids = Set(notes.map(\.id))
        self.yarns = yarns.filter { $0.from.note != $0.to.note && ids.contains($0.from.note) && ids.contains($0.to.note) }
        var known: Set<UUID> = []
        self.boards = boards.filter { known.insert($0.id).inserted }
        for note in notes where !known.contains(note.board) {
            known.insert(note.board)
            self.boards.append([NoteBoard.home, .links, .snippets].first { $0.id == note.board } ?? NoteBoard(id: note.board, name: "Board \(self.boards.count + 1)", color: .yellow))
        }
        for i in self.boards.indices where !knownRooms.contains(self.boards[i].room) { self.boards[i].roomID = nil }
        // A room with a note that is not in the Trash is not deleted: nobody could find that note.
        let placed = Set(notes.filter { $0.deletedAt == nil }.map(\.board)), used = Set(self.boards.filter { placed.contains($0.id) }.map(\.room))
        for i in self.rooms.indices where used.contains(self.rooms[i].id) { self.rooms[i].deletedAt = nil }
        for room in self.rooms where room.deletedAt == nil && !self.boards.contains(where: { $0.room == room.id && $0.deletedAt == nil && !$0.hasStrips }) {
            if let first = self.boards.firstIndex(where: { $0.room == room.id && !$0.hasStrips }) {
                self.boards[first].deletedAt = nil
            } else if room.id == NoteRoom.first.id, !self.boards.contains(where: { $0.id == NoteBoard.home.id }) {
                self.boards.insert(.home, at: 0)
            } else {
                self.boards.append(.home(in: room.id))
            }
        }
    }

    /// Only the board everybody starts with, unchanged: such a file is written as it always was.
    var hasOnlyHome: Bool { rooms == [.first] && boards == [.home] && notes.allSatisfy { $0.boardID == nil } }
}
