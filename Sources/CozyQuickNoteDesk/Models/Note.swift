import Foundation

/// One sticky note. Position is stored as a fraction (0...1) of the cork board so layouts
/// survive window resizing.
struct Note: Identifiable, Codable, Equatable {
    var id: UUID
    var text: String
    var color: NoteColor
    var design: NoteDesign
    var isCompleted: Bool
    var createdAt: Date
    var updatedAt: Date
    var completedAt: Date?
    var positionX: Double
    var positionY: Double
    var tiltDegrees: Double
    var displayOrder: Int
    /// Important notes stay in front of the others and carry a star. Older files have no such flag.
    var isImportant: Bool = false
    /// When to be reminded about this note. Older files have no such field.
    var reminderDate: Date? = nil
    /// When the note was moved to the Trash, or nil when it is not there. Older files have no such field.
    var deletedAt: Date? = nil
    /// The board it is pinned to; nil is the first one, "Home". Older files have no such field.
    var boardID: UUID? = nil
    /// Older files have no such field.
    var picture: NotePicture? = nil
    /// The page it was pinned from. Older files have no such field.
    var source: NoteSource? = nil

    var board: UUID {
        get { boardID ?? NoteBoard.home.id }
        set { boardID = newValue == NoteBoard.home.id ? nil : newValue }
    }

    /// How long a note stays in the Trash.
    static let trashDays = 30

    /// Whole days until the note leaves the Trash, never less than 1 while it is still there.
    func trashDaysLeft(now: Date) -> Int {
        guard let deletedAt else { return Self.trashDays }
        let left = Double(Self.trashDays) - now.timeIntervalSince(deletedAt) / 86_400
        return min(max(Int(left.rounded(.up)), 1), Self.trashDays)
    }

    func isTrashOver(now: Date) -> Bool {
        guard let deletedAt else { return false }
        return now.timeIntervalSince(deletedAt) >= Double(Self.trashDays) * 86_400
    }

    /// Tilt is kept restrained so text stays readable.
    static let maxTilt = 4.0

    static func randomTilt() -> Double {
        Double.random(in: -maxTilt...maxTilt)
    }

    enum CodingKeys: String, CodingKey {
        case id, text, color, isCompleted, createdAt, updatedAt, completedAt
        case positionX, positionY, tiltDegrees, displayOrder, isImportant, reminderDate, deletedAt, boardID, picture, source
        case design = "shape"       // key name kept so notes saved by older versions still load
    }
}

extension Note {
    /// Reads a note. Fields added in later versions are optional, so files written by older
    /// versions of the app still load.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        text = try values.decode(String.self, forKey: .text)
        color = try values.decode(NoteColor.self, forKey: .color)
        design = try values.decode(NoteDesign.self, forKey: .design)
        isCompleted = try values.decode(Bool.self, forKey: .isCompleted)
        createdAt = try values.decode(Date.self, forKey: .createdAt)
        updatedAt = try values.decode(Date.self, forKey: .updatedAt)
        completedAt = try values.decodeIfPresent(Date.self, forKey: .completedAt)
        positionX = try values.decode(Double.self, forKey: .positionX)
        positionY = try values.decode(Double.self, forKey: .positionY)
        tiltDegrees = try values.decode(Double.self, forKey: .tiltDegrees)
        displayOrder = try values.decode(Int.self, forKey: .displayOrder)
        isImportant = try values.decodeIfPresent(Bool.self, forKey: .isImportant) ?? false
        reminderDate = try values.decodeIfPresent(Date.self, forKey: .reminderDate)
        deletedAt = try values.decodeIfPresent(Date.self, forKey: .deletedAt)
        boardID = try values.decodeIfPresent(UUID.self, forKey: .boardID)
        // A picture that cannot be read must not make the notes count as damaged.
        picture = try? values.decodeIfPresent(NotePicture.self, forKey: .picture)
        source = try? values.decodeIfPresent(NoteSource.self, forKey: .source)
    }
}
