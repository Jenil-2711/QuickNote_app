import Foundation

/// Keeps whatever you typed in the leaf, so closing the popup never throws it away.
enum LeafDraft {
    private static let textKey = "leafDraft.text"
    private static let colorKey = "leafDraft.color"
    private static let boardKey = "leafDraft.board"
    private static let pictureKey = "leafDraft.picture"

    static var text: String {
        get { UserDefaults.standard.string(forKey: textKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: textKey) }
    }

    static var color: NoteColor {
        get { NoteColor(rawValue: UserDefaults.standard.string(forKey: colorKey) ?? "") ?? .yellow }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: colorKey) }
    }

    /// The board chosen for this thought; nil is the one you used last.
    static var board: UUID? {
        get { UserDefaults.standard.string(forKey: boardKey).flatMap(UUID.init) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: boardKey) }
    }

    static var picture: NotePicture? {
        get { UserDefaults.standard.data(forKey: pictureKey).flatMap { try? JSONDecoder().decode(NotePicture.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: pictureKey) }
    }

    static func clearText() {
        UserDefaults.standard.removeObject(forKey: textKey)
    }
}
