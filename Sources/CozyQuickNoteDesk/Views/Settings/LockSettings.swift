import SwiftUI

/// The lock on the page "Notes and boards".
@MainActor
struct LockChoices: View {
    @ObservedObject private var lock = NotesLock.shared
    @State private var message: String?
    @State private var isAsking = false

    var body: some View {
        SettingsGroup(title: "Lock") {
            SettingsSwitch(title: "Lock the room “\(NoteManager.shared.room.name)”", isOn: Binding(get: { lock.isOn }, set: { ask($0) })).disabled(isAsking)
            if let message { SettingsHint(text: message, isProblem: true) }
            if lock.hasAnyLock {
                HStack(spacing: 12) {
                    Text("Lock all of them after")
                    Spacer(minLength: 8)
                    Picker("Lock after", selection: $lock.delay) {
                        ForEach(LockDelay.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                SettingsHint(text: lock.delay.hint)
                SettingsSwitch(title: "Also when the Mac sleeps or its screen locks", isOn: $lock.locksWithMac)
                SettingsSwitch(title: "Write new notes while locked", isOn: $lock.canWrite)
                Button("Lock now") { lock.lock() }.buttonStyle(CozyButtonStyle(kind: .plain)).disabled(!lock.isAnyOpen).opacity(lock.isAnyOpen ? 1 : 0.5)
            }
            SettingsHint(text: "Each room has its own lock; everything else here is the same for all. Curtains hide your notes until you use \(lock.hasTouchID ? "Touch ID or " : "")the password of your Mac. They are always closed when the app starts. This hides your notes in the app; “Encryption” protects the files.")
        }
    }

    private func ask(_ on: Bool) {
        isAsking = true
        Task {
            message = await lock.setOn(on)
            isAsking = false
        }
    }
}

/// In place of a page that would show your boards or your backups.
@MainActor
struct LockedSettings: View {
    var body: some View {
        SettingsHint(text: "Your notes are locked. Open the curtains in the room to see this page.")
        Button("Go to the room") { MainWindowController.shared.show() }.buttonStyle(CozyButtonStyle(kind: .plain))
    }
}
