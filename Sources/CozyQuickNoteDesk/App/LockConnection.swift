import AppKit
import UserNotifications

extension NotesLock {
    /// Joins the lock to the rest of the app. Called once, before anything is shown.
    func connect() {
        isAppActive = { NSApp.isActive }
        showRoom = { MainWindowController.shared.show() }
        onLock = {
            SearchController.shared.hide()
            MainWindowController.shared.finishWriting()
            NoteManager.shared.saveNow()
            BoardSelection.shared.clear()
            DeskArrangement.shared.finish()
            let navigation = AppNavigation.shared
            navigation.restBoard()
            navigation.boardEditor = nil
            navigation.boardToDelete = nil
            navigation.largePicture = nil
            navigation.focusedNoteID = nil
        }
        onSwitch = {
            // Reminders are written down in macOS with their words; they are written again without them.
            if SystemReminders.isAvailable { UNUserNotificationCenter.current().removeAllDeliveredNotifications() }
            NoteManager.shared.syncReminders()
        }

        let workspace = NSWorkspace.shared.notificationCenter, system = DistributedNotificationCenter.default()
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated { NotesLock.shared.macWentAway() } }
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated { NotesLock.shared.macIsBack() } }
        }
        system.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { NotesLock.shared.macWentAway() }
        }
        system.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { NotesLock.shared.macIsBack() }
        }

        // What counts as using the app. This sees only what is meant for this app.
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .leftMouseDragged, .scrollWheel, .mouseMoved]) { event in
            MainActor.assumeIsolated { NotesLock.shared.used() }
            return event
        }
    }
}
