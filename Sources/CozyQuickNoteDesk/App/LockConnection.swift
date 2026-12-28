import AppKit
import UserNotifications

extension NotesLock {
    /// Before another room is seen: its lock, and then everything that makes it look as it does.
    private static func enterEverywhere(_ room: UUID) {
        NotesLock.shared.enter(room)
        RoomChoice.shared.enter(room)
        RoomLighting.shared.enter(room)
        RoomWindow.shared.enter(room)
    }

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
            navigation.roomToDelete = nil
            navigation.largePicture = nil
            navigation.focusedNoteID = nil
        }
        onOthers = { SearchController.shared.hide() }
        NoteManager.shared.onRoom = Self.enterEverywhere
        NoteManager.shared.onRoomsGone = { NotesLock.shared.roomsGone($0) }
        NoteManager.shared.onRoomsBack = { NotesLock.shared.roomsBack($0) }
        roomsBack(Set(NoteManager.shared.rooms.map(\.id)))
        RoomChoice.shared.onView = { RoomWindow.shared.lookAgain() }
        Self.enterEverywhere(NoteManager.shared.room.id)       // the notes know best which rooms there are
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
