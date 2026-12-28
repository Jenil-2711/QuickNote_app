import Foundation
import UserNotifications

/// What the app needs from the notification system, so tests can use a stand-in.
protocol ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date)
    func cancel(noteID: UUID)
    /// Makes the scheduled notifications match exactly the notes that have a future reminder.
    func syncAll(_ notes: [Note])
}

/// Schedules real macOS notifications. macOS delivers them at the right time even when the app
/// is not in front, and when the room window is closed.
final class SystemReminders: ReminderScheduling, @unchecked Sendable {
    static let shared = SystemReminders()
    /// Receives clicks on a notification and opens the note.
    static let delegate = ReminderDelegate()

    /// Notifications need a real app bundle: they do not work with `swift run`, and are skipped in tests.
    static var isAvailable: Bool {
        Bundle.main.bundlePath.hasSuffix(".app")
            && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
    }

    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    func schedule(noteID: UUID, text: String, at date: Date) {
        guard Self.isAvailable, date > Date() else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Reminder"
            content.body = Self.body(for: text)
            content.sound = .default
            content.userInfo = ["noteID": noteID.uuidString]

            // Work out the wait now: the permission question may have taken a while to answer.
            let remaining = date.timeIntervalSinceNow
            guard remaining > 1 else { return }
            let trigger: UNNotificationTrigger
            if remaining <= 3600 {
                trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)   // exact to the second
            } else {
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            }
            // The note's id is the request's id, so scheduling again simply replaces the old one.
            let request = UNNotificationRequest(identifier: noteID.uuidString, content: content, trigger: trigger)
            self.center.add(request)
        }
    }

    func cancel(noteID: UUID) {
        guard Self.isAvailable else { return }
        center.removePendingNotificationRequests(withIdentifiers: [noteID.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [noteID.uuidString])
    }

    func syncAll(_ notes: [Note]) {
        guard Self.isAvailable else { return }
        let due = notes.filter { !$0.isCompleted && $0.deletedAt == nil && ($0.reminderDate ?? .distantPast) > Date() }
        let valid = Set(due.map { $0.id.uuidString })
        center.getPendingNotificationRequests { pending in
            let stale = pending.map(\.identifier).filter { !valid.contains($0) }
            self.center.removePendingNotificationRequests(withIdentifiers: stale)
        }
        for note in due {
            if let date = note.reminderDate { schedule(noteID: note.id, text: note.text, at: date) }
        }
    }

    /// Asks for permission if it has not been asked yet. True when notifications can be shown.
    func prepare() async -> Bool {
        guard Self.isAvailable else { return true }
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// False only when the user has switched notifications off for the app in System Settings.
    func notificationsAllowed() async -> Bool {
        guard Self.isAvailable else { return true }
        let settings = await center.notificationSettings()
        return settings.authorizationStatus != .denied
    }

    /// With the lock or encryption switched on, the words of a note do not go to macOS.
    static func body(for text: String, defaults: UserDefaults = .standard) -> String {
        defaults.bool(forKey: NotesLock.onKey) || defaults.bool(forKey: NotesSafe.onKey) ? "You have a reminder." : preview(of: text)
    }

    static func preview(of text: String) -> String {
        let flat = NoteMarkup.plain(text).replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        if flat.isEmpty { return "You have a note to look at." }
        return flat.count > 120 ? String(flat.prefix(120)) + "…" : flat
    }
}

/// Shows reminders as banners and opens the note when one is clicked.
final class ReminderDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let idString = response.notification.request.content.userInfo["noteID"] as? String
        let isTimer = response.notification.request.content.userInfo["focusTimer"] != nil
        completionHandler()
        if isTimer { Task { @MainActor in MainWindowController.shared.show() } }
        guard let idString, let id = UUID(uuidString: idString) else { return }
        Task { @MainActor in
            if let note = NoteManager.shared.notes.first(where: { $0.id == id }) {
                AppNavigation.shared.reveal(note)
                MainWindowController.shared.show()
            }
        }
    }
}
