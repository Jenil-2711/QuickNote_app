import Foundation

/// Keeps whatever you typed in the leaf, so closing the popup never throws it away.
enum LeafDraft {
    private static let textKey = "leafDraft.text"
    private static let sealedKey = "leafDraft.sealed"
    /// Only while the key is missing: words are never written down readable then.
    private static var unsaved: String?
    private static let colorKey = "leafDraft.color"
    private static let boardKey = "leafDraft.board"
    private static let pictureKey = "leafDraft.picture"

    static var text: String {
        get { unsaved ?? read(.shared, .standard) }
        set { unsaved = write(newValue, .shared, .standard) ? nil : newValue }
    }

    static func read(_ safe: NotesSafe, _ defaults: UserDefaults) -> String {
        if let sealed = defaults.data(forKey: sealedKey), let plain = try? safe.open(sealed) { return String(decoding: plain, as: UTF8.self) }
        return defaults.string(forKey: textKey) ?? ""
    }

    /// False when it could not be written; an earlier draft then stays.
    static func write(_ text: String, _ safe: NotesSafe, _ defaults: UserDefaults) -> Bool {
        guard let data = try? safe.seal(Data(text.utf8)) else { return false }
        if text.isEmpty {
            defaults.removeObject(forKey: textKey)
            defaults.removeObject(forKey: sealedKey)
        } else if Vault.isSealed(data) {
            defaults.set(data, forKey: sealedKey)
            defaults.removeObject(forKey: textKey)
        } else {
            defaults.set(text, forKey: textKey)
            defaults.removeObject(forKey: sealedKey)
        }
        return true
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
        text = ""
    }
}
