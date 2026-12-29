import AppKit

extension SyncKeeper {
    static let shared = SyncKeeper(manager: .shared, directory: JSONNoteStore.defaultDirectory, safe: .shared, defaults: .standard)

    /// Joins the syncing to the rest of the app. Called once, when the app starts.
    func connect() {
        let keeper = AccountKeeper.shared
        guard keeper.isAvailable, !PretendLogin.isWanted else { return }
        settings = { RoomSync.read() }
        useSettings = { RoomSync.use($0) }
        isWriting = { AppNavigation.shared.focusedNoteID != nil }
        onNeedsKey = { AppNavigation.shared.tell("Your notes online are encrypted. Type your recovery key once, in Settings > Account.") }
        onAccountGone = {
            await AccountKeeper.shared.accountIsGone()
            AppNavigation.shared.tell("Your account was deleted on another Mac. Your notes stay on this one.")
        }
        NoteManager.shared.onSaved = { SyncKeeper.shared.changed() }
        NoteManager.shared.onReplaced = { SyncKeeper.shared.notesWereReplaced() }

        keeper.beforeLogOut = {
            MainWindowController.shared.finishWriting()
            AppNavigation.shared.focusedNoteID = nil
            try await SyncKeeper.shared.emptyThisMac()
        }
        keeper.beforeDelete = { SyncKeeper.shared.end() }
        keeper.onChange = { SyncKeeper.shared.follow(AccountKeeper.shared.account) }
        follow(keeper.account)

        // What the others wrote is looked for when you come to the app, and now and then while you are in it.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { SyncKeeper.shared.lookSoon() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { SyncKeeper.shared.changed(after: 15) }
        }
        let clock = Timer(timeInterval: 180, repeats: true) { _ in
            MainActor.assumeIsolated { if NSApp.isActive { SyncKeeper.shared.lookSoon() } }
        }
        clock.tolerance = 60
        RunLoop.main.add(clock, forMode: .common)
    }

    private func follow(_ account: Account?) {
        guard let account else { return end() }
        begin(GoogleLogin.shared, account: account.id)
        changed(after: 0.5)
    }

    private func lookSoon() {
        if case .done(let date) = state, Date().timeIntervalSince(date) < 30 { return }
        changed(after: 1)
    }
}

/// The look, the view and the light of each room, as they are kept in the settings of this Mac.
@MainActor
enum RoomSync {
    private static let names = [RoomChoice.key, "window.view", "window.weather", "room.time", "room.lightsColor", "room.lightsMode"]

    /// "room.style|<room>" and its value. What was never changed is left out.
    static func read(_ defaults: UserDefaults = .standard, rooms: [UUID]? = nil) -> [String: String] {
        var all: [String: String] = [:]
        for room in rooms ?? NoteManager.shared.rooms.map(\.id) {
            for name in names { all["\(name)|\(room.uuidString)"] = value(defaults, name, room) }
        }
        return all
    }

    private static func value(_ defaults: UserDefaults, _ name: String, _ room: UUID) -> String? {
        switch defaults.object(forKey: RoomKeys.key(name, room)) {
        case let text as String: return "s" + text
        case let data as Data:   return "d" + data.base64EncodedString()
        default:                 return nil
        }
    }

    /// Writes what is different, and gives back which rooms changed.
    @discardableResult
    static func write(_ all: [String: String], _ defaults: UserDefaults) -> Set<UUID> {
        var changed: Set<UUID> = []
        for (key, new) in all {
            let parts = key.split(separator: "|")
            guard parts.count == 2, let room = UUID(uuidString: String(parts[1])), names.contains(String(parts[0])), value(defaults, String(parts[0]), room) != new else { continue }
            let text = String(new.dropFirst())
            if new.hasPrefix("s") { defaults.set(text, forKey: RoomKeys.key(String(parts[0]), room)) } else if let data = Data(base64Encoded: text) { defaults.set(data, forKey: RoomKeys.key(String(parts[0]), room)) }
            changed.insert(room)
        }
        return changed
    }

    static func use(_ all: [String: String]) {
        let here = NoteManager.shared.room.id
        // The look comes first, because it brings its own view with it.
        if let look = all["\(RoomChoice.key)|\(here.uuidString)"], let style = RoomStyle(rawValue: String(look.dropFirst())) { RoomChoice.shared.choose(style) }
        let changed = write(all, .standard)
        if changed.contains(here) {
            RoomWindow.shared.lookAgain()
            RoomLighting.shared.lookAgain()
        }
        if !changed.isEmpty { RoomChoice.shared.objectWillChange.send() }       // the list of rooms
    }
}
