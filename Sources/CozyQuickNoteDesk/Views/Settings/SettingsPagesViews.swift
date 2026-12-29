import SwiftUI

@MainActor
struct GeneralSettings: View {
    @State private var openAtLogin = LoginItem.isEnabled
    @State private var startupMessage: String?

    var body: some View {
        SettingsGroup(title: "Start") {
            SettingsSwitch(title: "Open at login", isOn: openAtLoginBinding).disabled(!LoginItem.isAvailable)
            if let startupMessage { SettingsHint(text: startupMessage, isProblem: true) }
            SettingsHint(text: LoginItem.isAvailable
                         ? "Keeps the app quietly in the menu bar after you log in, so the shortcut always works."
                         : "Available once the app is installed in your Applications folder.")
        }
        SettingsGroup(title: "Help") {
            Button("Show the welcome tour") {
                AppNavigation.shared.replayWelcome()
                MainWindowController.shared.show()
            }
            .buttonStyle(CozyButtonStyle(kind: .plain))
            SettingsHint(text: "All the things you can do are on the page “Tips”, and all keys on “Shortcuts”.")
        }
        if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            SettingsHint(text: "\(AppConstants.appName) \(version). " + (AccountKeeper.shared.account == nil ? "Your notes, pictures and settings stay on this Mac." : "Your notes are on this Mac and in your own Google Drive."))
        }
    }

    private var openAtLoginBinding: Binding<Bool> {
        Binding(
            get: { openAtLogin },
            set: { wanted in
                do {
                    try LoginItem.setEnabled(wanted)
                    startupMessage = LoginItem.needsApproval
                        ? "Also allow it in System Settings → General → Login Items."
                        : nil
                } catch {
                    startupMessage = "Couldn't change this: \(error.localizedDescription)"
                }
                openAtLogin = LoginItem.isEnabled
            }
        )
    }
}

/// Your account, or the way to one.
@MainActor
struct AccountSettings: View {
    @ObservedObject var keeper: AccountKeeper
    @ObservedObject private var sync = SyncKeeper.shared
    @State private var isLeaving = false
    @State private var isDeleting = false
    @State private var typedKey = ""
    @State private var keyProblem: String?

    var body: some View {
        if let me = keeper.account {
            HStack(spacing: 14) {
                Text(me.name.prefix(1).uppercased())
                    .font(Theme.serif(22)).foregroundColor(Theme.cream)
                    .frame(width: 46, height: 46).background(Circle().fill(Theme.sage)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(me.name).font(Theme.serif(17)).lineLimit(1)
                    Text(me.email).font(Theme.hand(14)).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 8)
                Button("Log out…") { isLeaving = true }.buttonStyle(CozyButtonStyle(kind: .plain)).disabled(keeper.isBusy)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.beige.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.walnut.opacity(0.25), lineWidth: 1))
            .alert("Log out?", isPresented: $isLeaving) {
                Button("Stay", role: .cancel) {}
                Button("Log out") {
                    Task { await keeper.logOut() }
                    MainWindowController.shared.show()
                }
            } message: {
                Text("Your notes are safe in your Google Drive. Log in again, and everything is back. They leave the board on this Mac; a copy stays in its backups.")
            }
            SettingsGroup(title: "Your notes on every Mac") {
                HStack(spacing: 12) {
                    Text(words)
                    Spacer(minLength: 8)
                    if case .working = sync.state { ProgressView().controlSize(.small) }
                    Button("Sync now") { Task { await sync.sync() } }
                        .buttonStyle(CozyButtonStyle(kind: .plain)).disabled(sync.state == .working || sync.state == .off)
                }
                if case .problem(let reason) = sync.state {
                    SettingsHint(text: reason, isProblem: true)
                    Button("Log in again…") { Task { await keeper.logInAgain() } }.buttonStyle(CozyButtonStyle(kind: .plain)).disabled(keeper.isBusy)
                }
                if sync.state == .needsKey {
                    SettingsHint(text: "Your notes online are encrypted. Type your recovery key once. This Mac is then encrypted with the same key.")
                    HStack(spacing: 10) {
                        TextField("Your recovery key", text: $typedKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .onSubmit(unlock)
                        Button("Open", action: unlock).buttonStyle(CozyButtonStyle(kind: .primary))
                    }
                    if let keyProblem { SettingsHint(text: keyProblem, isProblem: true) }
                }
                SettingsHint(text: "Notes, boards, rooms, pictures on notes, and the look, view and light of each room. Photos in the frames, shortcuts, sounds and the lock belong to each Mac.")
                SettingsHint(text: "They are in a hidden folder of your own Google Drive, which only this app can open. " + (SafeKeeper.shared.isOn ? "They are encrypted there, too." : "To encrypt them there, too, switch on “Encryption” on the page “Notes and boards”."))
            }
            SettingsGroup(title: "Leave") {
                Button("Delete my account…") { isDeleting = true }.buttonStyle(CozyButtonStyle(kind: .danger)).disabled(keeper.isBusy)
                    .alert("Delete your account?", isPresented: $isDeleting) {
                        Button("Keep it", role: .cancel) {}
                        Button("Delete", role: .destructive) { Task { await keeper.deleteAccount() } }
                    } message: {
                        Text("Everything the app keeps in your Google Drive is deleted, and your Macs no longer share their notes. The notes on this Mac stay.")
                    }
                SettingsHint(text: "Your notes stay on this Mac. Online nothing is left.")
            }
        } else {
            SettingsHint(text: "With an account your notes are the same on every Mac. Without one, the app works as it always did.")
            Button("Sign up or log in…") {
                keeper.showLogin()
                MainWindowController.shared.show()
            }
            .buttonStyle(CozyButtonStyle(kind: .primary))
            .disabled(!keeper.isAvailable)
        }
        if let problem = keeper.problem { SettingsHint(text: problem, isProblem: true) }
    }

    private var words: String {
        switch sync.state {
        case .off, .working:   return "Looking for changes…"
        case .done(let date):  return "Everything is the same everywhere, since \(date.formatted(date: .omitted, time: .shortened))"
        case .problem:         return "Not everything is the same yet"
        case .needsKey:        return "The recovery key is needed"
        }
    }

    private func unlock() {
        guard let key = RecoveryKey(typedKey) else { return keyProblem = "This is not a whole recovery key. Look again at each letter." }
        keyProblem = nil
        Task {
            do { try await sync.unlock(with: key); typedKey = "" } catch { keyProblem = error.localizedDescription }
        }
    }
}

@MainActor
struct NotesSettings: View {
    @AppStorage("noteFontSize") private var noteFontSize = 15.0
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var library = TemplateLibrary.shared
    @State private var message: String?

    var body: some View {
        SettingsGroup(title: "Notes") {
            Stepper("Size of the words: \(Int(noteFontSize))", value: $noteFontSize, in: 12...22)
            WoolItems()
        }
        LockChoices()
        SafeChoices()
        SettingsGroup(title: "Boards") {
            ForEach(manager.boards) { board in
                HStack(spacing: 12) {
                    Circle().fill(board.color.color)
                        .overlay(Circle().strokeBorder(Theme.walnut.opacity(0.45), lineWidth: 1))
                        .frame(width: 16, height: 16)
                    Text(board.name).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(board.background.label).font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9))
                    Button("Change…") { edit(.change(board.id)) }
                        .buttonStyle(CozyButtonStyle(kind: .plain))
                        .accessibilityLabel("Change the board \(board.name)")
                }
            }
            if manager.noteBoards.count < NoteBoard.most {
                Button("New board…") { edit(.new([])) }.buttonStyle(CozyButtonStyle(kind: .plain))
            }
            SettingsHint(text: "Name, colour and background. Right-click a tab on the board to move or delete it.")
        }
        SettingsGroup(title: "My templates") {
            ForEach(library.saved) { template in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 3).fill(template.color.color)
                        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))
                        .frame(width: 14, height: 18)
                    Text(template.name).lineLimit(1)
                    Spacer(minLength: 8)
                    Button("Remove") { message = library.remove(id: template.id) }
                        .buttonStyle(CozyButtonStyle(kind: .plain))
                        .accessibilityLabel("Remove the template \(template.name)")
                }
            }
            if let message { SettingsHint(text: message) }
            if library.saved.isEmpty { SettingsHint(text: "Right-click a note on the board and choose “Save as Template” to add your own.") }
            if manager.rooms.count > 1 { SettingsHint(text: "Your templates are there in every room, also those you save in a room with a lock.") }
        }
    }

    /// The panel for a board opens in the room.
    private func edit(_ editor: BoardEditor) {
        AppNavigation.shared.tab = .board
        MainWindowController.shared.show()
        AppNavigation.shared.boardEditor = editor
    }
}

@MainActor
struct RoomSettings: View {
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var choice = RoomChoice.shared
    @ObservedObject private var manager = NoteManager.shared

    var body: some View {
        SettingsGroup(title: "The room “\(manager.room.name)”") {
            RoomLooks(chosen: choice.style) { choice.choose($0) }
            SettingsHint(text: choice.style.hint + " The look, the light, the wall and the desk belong to this room; its notes stay the same.")
            SettingsHint(text: "Go to another room, or make a new one, with the green button at the upper left of the room.")
        }
        LightChoices()
        SettingsGroup(title: "Desk") {
            HStack(spacing: 10) {
                Button("Edit room…") { RoomTip.Place.editRoom.show() }
                    .buttonStyle(CozyButtonStyle(kind: .plain))
                Button("Put everything back") { desk.reset() }
                    .buttonStyle(CozyButtonStyle(kind: .plain))
                    .disabled(desk.layout == .standard)
                    .opacity(desk.layout == .standard ? 0.5 : 1)
            }
            SettingsHint(text: "In “Edit room” you drag the things on the desk where you like them, or put them away.")
        }
    }
}

@MainActor
struct SoundSettings: View {
    @ObservedObject private var sounds = SoundEffects.shared

    var body: some View {
        SoundChoices()
        SettingsGroup(title: "Notes") {
            SettingsSwitch(title: "Soft sounds", isOn: Binding(get: { sounds.isOn }, set: { sounds.isOn = $0; sounds.play(.pin) }))
            HStack(spacing: 10) {
                Image(systemName: "speaker.fill").accessibilityHidden(true)
                Slider(value: $sounds.volume, in: 0.05...1) { editing in
                    if !editing { sounds.play(.pin) }          // hear the new volume once you let go
                }
                .accessibilityLabel("Volume of the sounds")
                Image(systemName: "speaker.wave.2.fill").accessibilityHidden(true)
            }
            .disabled(!sounds.isOn)
            .opacity(sounds.isOn ? 1 : 0.5)
            SettingsHint(text: "A pin, a pencil tick and a rustle of paper when you pin, finish or delete a note.")
        }
    }
}

@MainActor
struct KittenSettings: View {
    @ObservedObject private var companion = CatCompanion.shared
    @State private var name = ""
    @State private var isLeaving = false

    var body: some View {
        if let cat = companion.cat {
            // What you choose is seen in the room at once.
            CatColours(draft: Binding(get: { companion.cat ?? cat }, set: { companion.welcome($0) }))
            HStack(spacing: 10) {
                Text("Name").font(Theme.serif(14))
                TextField(Cat.usualName, text: $name)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)
                    .onChange(of: name) { typed in
                        if typed.count > Cat.longestName { name = String(typed.prefix(Cat.longestName)); return }
                        guard var renamed = companion.cat else { return }
                        renamed.rename(typed)
                        if renamed != companion.cat { companion.welcome(renamed) }
                    }
                    .accessibilityLabel("Name of the kitten")
                Spacer(minLength: 0)
            }
            .onAppear { name = cat.name }
            SettingsSwitch(title: "Sounds of the kitten", isOn: $companion.soundOn)
            SettingsHint(text: "The bell, and a meow now and then when you pet it.")
            Button("Say goodbye…") { isLeaving = true }
                .buttonStyle(CozyButtonStyle(kind: .danger))
                .alert("Say goodbye to \(cat.name)?", isPresented: $isLeaving) {
                    Button("Stay", role: .cancel) {}
                    Button("Say goodbye", role: .destructive) { AppNavigation.shared.sayGoodbyeToTheKitten() }
                } message: {
                    Text("The kitten, its house and its cushion leave the room. It can come back just as it was.")
                }
        } else {
            SettingsHint(text: "A kitten can live in your room. It comes when you ring for it, and otherwise it is quiet.")
            Button("Get a kitten…") {
                RoomTip.Place.room.show()
                companion.showChooser = true
            }
            .buttonStyle(CozyButtonStyle(kind: .primary))
        }
    }
}

@MainActor
struct ShortcutsSettings: View {
    @ObservedObject private var capture = ShortcutSettings.capture
    @ObservedObject private var search = ShortcutSettings.search
    @ObservedObject private var clip = ShortcutSettings.clip

    var body: some View {
        SettingsGroup(title: "From any app") {
            row(capture)
            row(search)
            SettingsHint(text: "Click a shortcut, then press the keys you want. Esc cancels, Delete resets it.")
        }
        SettingsGroup(title: "Snippets and links") {
            SettingsSwitch(title: "Pin what I copied", isOn: Binding(get: { clip.isOn }, set: { clip.setOn($0) }))
            if clip.isOn {
                HStack(spacing: 12) {
                    Text("Its keys")
                    Spacer(minLength: 8)
                    ShortcutRecorder(settings: clip)
                }
                if let message = clip.message { SettingsHint(text: message, isProblem: true) }
            }
            SettingsHint(text: "Copy words or the address of a page in any app with ⌘C, then press these keys. A small sheet asks before anything is pinned. Snippets and links have boards of their own, which appear with the first one.")
            SettingsHint(text: "The app reads only what you copied, and only when you press the keys. It needs no permission for this.")
        }
        ForEach(ShortcutGuide.groups) { group in
            SettingsGroup(title: group.name) {
                ForEach(group.entries) { entry in
                    HStack(spacing: 6) {
                        Text(entry.title)
                        Spacer(minLength: 8)
                        ForEach(entry.keys.components(separatedBy: " "), id: \.self) { keys in
                            Text(keys)
                                .font(.system(size: 13, weight: .medium))
                                .padding(.horizontal, keys == "…" ? 0 : 8)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 6).fill(keys == "…" ? .clear : Theme.cream))
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.walnut.opacity(keys == "…" ? 0 : 0.35), lineWidth: 1))
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func row(_ settings: ShortcutSettings) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text(settings.action.title)
                Spacer(minLength: 8)
                ShortcutRecorder(settings: settings)
            }
            if let message = settings.message { SettingsHint(text: message, isProblem: true) }
        }
    }
}

@MainActor
struct TipsSettings: View {
    var body: some View {
        SettingsHint(text: "What you can do with the mouse. Click a line, and the app takes you there.")
        ForEach(RoomTip.groups) { group in
            SettingsGroup(title: group.name) {
                ForEach(group.tips) { tip in
                    Button { tip.place.show() } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Circle().fill(Theme.sage).frame(width: 6, height: 6).accessibilityHidden(true)
                            Text(tip.text).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                                .foregroundColor(Theme.ink.opacity(0.6)).accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

extension RoomTip.Place {
    /// Shows the room at the place where this can be tried.
    @MainActor
    func show() {
        if self == .leaf { return LeafCaptureController.shared.show() }
        if self == .shortcuts { return SettingsWindowController.shared.show(.shortcuts) }
        let navigation = AppNavigation.shared
        navigation.tab = .board
        MainWindowController.shared.show()
        switch self {
        case .board:
            navigation.liftBoard()
        case .room:
            navigation.restBoard()
        case .window:
            navigation.restBoard()
            navigation.showWindowPanel = true
        case .remote:
            navigation.restBoard()
            RoomLighting.shared.showRemote = true
        case .editRoom:
            BoardSelection.shared.clear()
            DeskArrangement.shared.begin()
        case .leaf, .shortcuts:
            break
        }
    }
}
