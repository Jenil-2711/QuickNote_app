import SwiftUI

/// Whether macOS will really show this app's reminders. Notes use it to cross out a bell that cannot ring.
@MainActor
final class ReminderPermission: ObservableObject {
    static let shared = ReminderPermission()

    @Published private(set) var allowed = true

    /// Looks again (the setting can change in System Settings at any time). When notifications have
    /// been switched back on, reminders that were saved in the meantime are scheduled.
    func refresh() async {
        update(await SystemReminders.shared.notificationsAllowed())
    }

    /// Asks for permission if macOS has not asked yet.
    func request() async {
        _ = await SystemReminders.shared.prepare()
        await refresh()
    }

    private func update(_ now: Bool) {
        guard now != allowed else { return }
        allowed = now
        if now { NoteManager.shared.syncReminders() }
    }
}
