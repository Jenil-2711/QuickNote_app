import AppKit
import UserNotifications

/// Switching encryption on and off, step by step.
@MainActor
final class SafeKeeper: ObservableObject {
    static let shared = SafeKeeper()

    enum Step: Equatable {
        /// A new key: first you see it, then you type two of its parts.
        case see(Vault), check(Vault, [Int])
        /// Your key, to look at.
        case look(RecoveryKey)
    }

    @Published private(set) var isOn: Bool
    @Published var step: Step?
    @Published private(set) var isWorking = false
    @Published var message: String?
    /// Shown while the files could not all be changed.
    @Published private(set) var problem: String?

    private let safe: NotesSafe
    private let directory: URL
    private var copied = 0

    init(safe: NotesSafe = .shared, directory: URL = JSONNoteStore.defaultDirectory) {
        self.safe = safe
        self.directory = directory
        isOn = safe.isOn
    }

    // MARK: - On, off, a new key

    func begin() {
        message = nil
        do { step = .see(try Vault.new()) } catch { problem = error.localizedDescription }
    }

    func askForParts(of vault: Vault) {
        step = .check(vault, Array((0..<RecoveryKey.partCount).shuffled().prefix(2)).sorted())
    }

    func use(_ vault: Vault) {
        work(done: isOn ? "Everything has the new key. The old recovery key no longer opens these files." : "Everything is encrypted.") {
            try self.safe.use(vault, in: self.directory)
        }
    }

    func switchOff() async {
        guard await isYou("make your notes readable files again") else { return }
        work(done: "Your notes are ordinary files again.") { try self.safe.switchOff(in: self.directory) }
    }

    func beginNewKey() async {
        if await isYou("make a new recovery key") { begin() }
    }

    func look() async {
        guard await isYou("show your recovery key") else { return }
        if let key = safe.vault?.recovery { step = .look(key) } else { problem = "The Keychain did not give the key." }
    }

    private func isYou(_ reason: String) async -> Bool {
        (message, problem) = (nil, nil)
        switch await TouchKeeper.shared.password(reason) {
        case .yes, .nothingToAsk: return true
        default:                  return false
        }
    }

    /// The notes stay still meanwhile: everything is saved first, and nothing else happens in the app until it is done.
    private func work(done: String, _ change: @escaping () throws -> Void) {
        guard !isWorking else { return }
        (isWorking, message, problem) = (true, nil, nil)
        Task {
            try? await Task.sleep(nanoseconds: 150_000_000)      // "Working…" can be seen
            let manager = NoteManager.shared, draft = LeafDraft.text
            MainWindowController.shared.finishWriting()
            manager.saveNow()
            do {
                if let warning = manager.warning { throw NoteManager.RestoreError.notSaved(warning) }
                if manager.needsKey { throw SafeProblem.needsKey }
                try change()
                message = done
            } catch {
                problem = error.localizedDescription
            }
            LeafDraft.text = draft                               // written down in the new way
            isOn = safe.isOn
            // Reminders that were shown before still have the words of their notes.
            if isOn, SystemReminders.isAvailable { UNUserNotificationCenter.current().removeAllDeliveredNotifications() }
            manager.syncReminders()
            SyncKeeper.shared.changed(after: 2)              // online, too
            (isWorking, step) = (false, nil)
        }
    }

    /// When the app starts: goes on where a power cut stopped it.
    func finish() {
        guard safe.isOn, !NoteManager.shared.needsKey else { return }
        do {
            try safe.finish(in: directory)
        } catch {
            problem = "Some files could not be encrypted yet: \(error.localizedDescription)"
        }
        isOn = safe.isOn
    }

    // MARK: - Without the key

    /// Returns what went wrong, if anything did.
    func recover(_ typed: String) -> String? {
        guard let key = RecoveryKey(typed) else { return "This is not a complete recovery key. It has 7 parts with 4 letters or digits each." }
        do {
            try NoteManager.shared.recover(with: key)
        } catch {
            return error.localizedDescription
        }
        opened()
        return NoteManager.shared.needsKey ? "Your notes could not be opened." : nil
    }

    func askKeychainAgain() -> String? {
        safe.askAgain()
        NoteManager.shared.openAgain()
        if NoteManager.shared.needsKey { return "The Keychain did not give the key. Please use your recovery key." }
        opened()
        return nil
    }

    func beginWithoutNotes() -> String? {
        do {
            try NoteManager.shared.beginWithoutLockedNotes()
        } catch {
            return error.localizedDescription
        }
        TemplateLibrary.shared.setLockedAside()
        isOn = safe.isOn
        return nil
    }

    private func opened() {
        TemplateLibrary.shared.openAgain()
        isOn = safe.isOn
        finish()
    }

    // MARK: - Keeping the recovery key

    /// Marked as a secret, so that clipboard managers leave it alone, and gone after two minutes.
    func copy(_ key: RecoveryKey) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(key.shown, forType: .string)
        board.setString("", forType: .init("org.nspasteboard.ConcealedType"))
        let mine = board.changeCount
        copied = mine
        Task {
            try? await Task.sleep(nanoseconds: 120_000_000_000)
            if copied == mine, board.changeCount == mine { board.clearContents() }
        }
    }

    func print(_ key: RecoveryKey) {
        let words = NSMutableAttributedString(string: "Cozy Quick-Note Desk\nRecovery key\n\n", attributes: [.font: NSFont.systemFont(ofSize: 18, weight: .semibold)])
        words.append(NSAttributedString(string: key.shown, attributes: [.font: NSFont.monospacedSystemFont(ofSize: 20, weight: .bold)]))
        words.append(NSAttributedString(string: "\n\nThis key opens your encrypted notes on a new Mac. Without it, and without your Mac, nobody can open them. Keep this paper in a safe place.",
                                        attributes: [.font: NSFont.systemFont(ofSize: 13)]))
        let page = NSTextView(frame: NSRect(x: 0, y: 0, width: 460, height: 400))
        page.textStorage?.setAttributedString(words)
        page.textColor = .black
        NSPrintOperation(view: page).run()
    }
}
