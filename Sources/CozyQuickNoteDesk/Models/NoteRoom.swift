import Foundation

/// A room with its own boards and notes. How it looks is not here but in the settings of this Mac (RoomKeys).
struct NoteRoom: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    /// When the room was deleted. It is remembered as long as one of its notes could still come back.
    var deletedAt: Date?

    static let most = 6
    static let longestName = 20
    /// Everything written before there were several rooms is here.
    static let first = NoteRoom(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1)), name: "My study")

    init(id: UUID = UUID(), name: String, deletedAt: Date? = nil) {
        (self.id, self.name, self.deletedAt) = (id, name, deletedAt)
    }

    static func tidyName(_ typed: String, instead: String) -> String { NoteBoard.tidyName(typed, instead: instead) }
}

/// Each room has its own settings. The first one keeps the names from when it was the only one.
enum RoomKeys {
    static let shown = "room.shown"

    static func key(_ name: String, _ room: UUID) -> String { room == NoteRoom.first.id ? name : "\(name).\(room.uuidString)" }

    /// The room that was open last.
    static func shown(in defaults: UserDefaults) -> UUID { defaults.string(forKey: shown).flatMap(UUID.init) ?? NoteRoom.first.id }

    /// Nothing of a deleted room stays behind.
    static func forget(_ room: UUID, in defaults: UserDefaults) {
        guard room != NoteRoom.first.id else { return }
        for name in defaults.dictionaryRepresentation().keys where name.hasSuffix(".\(room.uuidString)") { defaults.removeObject(forKey: name) }
    }
}
