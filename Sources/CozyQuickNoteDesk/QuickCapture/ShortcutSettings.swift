import SwiftUI
import Carbon.HIToolbox

/// The app's two global shortcuts.
enum ShortcutAction {
    case capture      // opens the leaf
    case search       // opens the note search
    case clip         // pins what you copied

    var hotKeyID: UInt32 {
        switch self {
        case .capture: return 1
        case .search:  return 2
        case .clip:    return 3
        }
    }

    var storageKey: String {
        switch self {
        case .capture: return "quickCaptureShortcut"
        case .search:  return "searchShortcut"
        case .clip:    return "clipShortcut"
        }
    }

    var title: String {
        switch self {
        case .capture: return "Quick capture"
        case .search:  return "Search notes"
        case .clip:    return "Pin what I copied"
        }
    }

    /// Nil: you choose the keys yourself.
    var defaultShortcut: Shortcut? {
        switch self {
        case .capture:
            return Shortcut.defaultShortcut                       // Control + Option + N
        case .search:
            return Shortcut(keyCode: UInt32(kVK_ANSI_F),          // Control + Option + F
                            modifiers: UInt32(controlKey | optionKey), keyLabel: "F")
        case .clip:
            return nil
        }
    }
}

/// One shortcut the user can change. Changing it takes effect immediately and is remembered.
@MainActor
final class ShortcutSettings: ObservableObject {
    static let capture = ShortcutSettings(action: .capture)
    static let search = ShortcutSettings(action: .search)
    static let clip = ShortcutSettings(action: .clip)
    static var all: [ShortcutSettings] { [capture, search, clip] }

    /// The quick-capture shortcut (kept so older call sites still work).
    static var shared: ShortcutSettings { capture }

    let action: ShortcutAction

    @Published private(set) var shortcut: Shortcut?
    /// Pinning what you copied is off until you switch them on; the others are always on.
    @Published private(set) var isOn: Bool
    /// A short explanation shown in Settings when a shortcut could not be used.
    @Published var message: String?
    /// Set while the shortcut does not work because something else owned it when the app started.
    /// Shown in the menu bar and on the board, not only in Settings.
    @Published private(set) var launchProblem: String?

    private init(action: ShortcutAction) {
        self.action = action
        shortcut = Shortcut.saved(key: action.storageKey) ?? action.defaultShortcut
        isOn = action != .clip || UserDefaults.standard.bool(forKey: "clip.on")
    }

    var display: String { shortcut?.display ?? "Click to choose keys" }

    /// Switches pinning what you copied on or off.
    func setOn(_ on: Bool) {
        guard action == .clip else { return }
        isOn = on
        UserDefaults.standard.set(on, forKey: "clip.on")
        message = nil
        if on { applyAtLaunch() } else { HotKeyManager.shared.unregister(id: action.hotKeyID); launchProblem = nil }
    }

    /// Registers the saved shortcut when the app starts.
    func applyAtLaunch() {
        guard isOn, let shortcut else { return }
        if !HotKeyManager.shared.register(shortcut, id: action.hotKeyID) {
            message = "\(shortcut.display) is already in use. Choose a different shortcut."
            launchProblem = "\(action.title): \(shortcut.display) is used by another app. Choose another in Settings."
        }
    }

    /// Tries `new` as this shortcut. If it can't be used, the old one stays active.
    func change(to new: Shortcut) {
        guard new.isAcceptable else {
            message = "Use at least one of ⌃ ⌥ ⌘ together with a key, or a function key."
            Self.resumeAll()
            return
        }
        Self.resumeAll()                                          // all current shortcuts are on again
        let previous = shortcut
        if HotKeyManager.shared.register(new, id: action.hotKeyID) {
            shortcut = new
            new.save(key: action.storageKey)
            message = nil
            launchProblem = nil
        } else {
            message = "\(new.display) is already used by another app or by another of your shortcuts. Try a different one."
            if let previous { HotKeyManager.shared.register(previous, id: action.hotKeyID) }
        }
    }

    func resetToDefault() {
        if let usual = action.defaultShortcut { return change(to: usual) }
        // Without usual keys there are none until you choose again.
        Self.resumeAll()
        HotKeyManager.shared.unregister(id: action.hotKeyID)
        shortcut = nil
        message = nil
        launchProblem = nil
        UserDefaults.standard.removeObject(forKey: action.storageKey)
    }

    /// Turns this shortcut back on (used after a cancelled recording).
    func resumeHotKey() {
        guard isOn, let shortcut else { return }
        if HotKeyManager.shared.register(shortcut, id: action.hotKeyID), launchProblem != nil {
            launchProblem = nil          // the other app has let go of it
        }
    }

    // MARK: - All shortcuts at once

    /// While a new shortcut is being recorded, all are switched off, so pressing one of them records it.
    static func suspendAll() {
        for one in all { HotKeyManager.shared.unregister(id: one.action.hotKeyID) }
    }

    static func resumeAll() {
        for one in all { one.resumeHotKey() }
    }
}
