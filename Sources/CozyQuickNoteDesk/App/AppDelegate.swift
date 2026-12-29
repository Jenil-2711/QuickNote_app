import AppKit
import CoreServices
import UserNotifications

/// Decides whether "quit" really quits. Normally it only closes the room window, so the
/// shortcut keeps working; the menu bar's "Quit Completely" and a shutdown or logout are real quits.
enum AppLifecycle {
    /// Set by "Quit Completely" in the menu bar.
    static var allowQuit = false
    /// Set when the Mac is shutting down, restarting or logging out.
    static var systemIsEnding = false
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var escapeMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // No Dock icon unless the room window is open.
        NSApp.setActivationPolicy(.accessory)

        // A shutdown, restart or logout must never be blocked.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main
        ) { _ in
            AppLifecycle.systemIsEnding = true
        }

        installEscapeHandler()
        NotesLock.shared.connect()

        // Another copy was started: show the room here instead of running two apps.
        DistributedNotificationCenter.default().addObserver(
            forName: SingleInstance.showRoomNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in MainWindowController.shared.show() }
        }

        HotKeyManager.shared.setHandler(ShortcutAction.capture.hotKeyID) {
            LeafCaptureController.shared.toggle()
        }
        HotKeyManager.shared.setHandler(ShortcutAction.search.hotKeyID) {
            SearchController.shared.toggle()
        }
        HotKeyManager.shared.setHandler(ShortcutAction.clip.hotKeyID) {
            ClipController.shared.start()
        }
        for shortcut in ShortcutSettings.all { shortcut.applyAtLaunch() }

        NoteManager.shared.play = { SoundEffects.shared.play($0) }
        NoteManager.shared.onDone = { CatCompanion.shared.noteDone() }

        // Reminders: a click on a notification opens its note, and the schedule is refreshed.
        if SystemReminders.isAvailable {
            UNUserNotificationCenter.current().delegate = SystemReminders.delegate
        }
        NoteManager.shared.syncReminders()
        SafeKeeper.shared.finish()
        NotePictures.shared.cleanUp()
        SyncKeeper.shared.connect()
        Task { await ReminderPermission.shared.refresh() }

        // A round of the focus timer may have been running when the app was closed.
        _ = FocusTimer.shared

        // The app can run for weeks: let go of old trash each day, not only at start-up.
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { _ in
            Task { @MainActor in
                NoteManager.shared.removeExpiredTrash()
                NotePictures.shared.cleanUp()
            }
        }

        // Started by you: show the room. Started by macOS at login: stay silent in the menu bar.
        if !Self.wasLaunchedAtLogin() {
            MainWindowController.shared.show()
        }
    }

    // MARK: - Quitting

    /// ⌘Q and "Quit" in the Dock close the room instead of ending the app, so the shortcut survives.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if AppLifecycle.allowQuit || AppLifecycle.systemIsEnding { return .terminateNow }
        MainWindowController.shared.close()
        return .terminateCancel
    }

    /// Closing the room must not end the app.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Everything is saved again whenever the app really quits.
    func applicationWillTerminate(_ notification: Notification) {
        NoteManager.shared.prepareToQuit()
    }

    /// You may be coming back from System Settings, where notifications can be switched on or off.
    func applicationDidBecomeActive(_ notification: Notification) {
        Task { await ReminderPermission.shared.refresh() }
        NotesLock.shared.watchTime()             // first look whether the time was over
        NotesLock.shared.used()
    }

    /// Clicking the app's icon again (Launchpad, Finder) brings the room back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !LeafCaptureController.shared.isShowing {
            MainWindowController.shared.show()
        }
        return true
    }

    // MARK: - Starting at login

    /// True when macOS opened the app because it is a login item.
    private static func wasLaunchedAtLogin() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == AEEventID(kAEOpenApplication)
            && event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
                == OSType(keyAELaunchedAsLogInItem)
    }

    // MARK: - Keys

    /// Esc: the first press leaves the text box (stops the blinking cursor);
    /// on the leaf, a second press closes it. In the search window, Esc closes it at once.
    private func installEscapeHandler() {
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let window = event.window ?? NSApp.keyWindow else { return event }

            // The search window: Esc closes it, the arrow keys move through the results.
            if window is SearchPanel {
                switch event.keyCode {
                case 53:  SearchController.shared.hide(); return nil
                case 125: SearchController.shared.model.moveSelection(1); return nil
                case 126: SearchController.shared.model.moveSelection(-1); return nil
                default:  return event
                }
            }

            // Selected notes: Backspace moves them to the Trash.
            let selection = BoardSelection.shared
            let isWriting = window.firstResponder is NSTextView
            if event.keyCode == 51, !isWriting, !NotesLock.shared.isLocked, !selection.ids.isEmpty, !AppNavigation.shared.hasPanel, MainWindowController.shared.owns(window),
               event.modifierFlags.intersection([.command, .option, .control]).isEmpty {
                NoteManager.shared.moveToTrash(ids: selection.ids)
                selection.clear()
                return nil
            }

            // A copied picture goes onto the leaf; copied words are pasted as usual.
            if window is LeafPanel, event.charactersIgnoringModifiers?.lowercased() == "v",
               event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command,
               PictureSource.isForPasting(.general), let source = PictureSource.find(in: .general) {
                NotePictures.shared.take(source) { NotePictures.shared.onLeaf = $0 }
                return nil
            }

            guard event.keyCode == 53 else { return event }
            if AppNavigation.shared.largePicture != nil, MainWindowController.shared.owns(window) {
                AppNavigation.shared.largePicture = nil
                return nil
            }
            if window.firstResponder is NSTextView {
                window.makeFirstResponder(nil)
                return nil
            }
            if !selection.ids.isEmpty, MainWindowController.shared.owns(window) {
                selection.clear()
                return nil
            }
            if DeskArrangement.shared.isEditing, MainWindowController.shared.owns(window) {
                DeskArrangement.shared.finish()
                return nil
            }
            let navigation = AppNavigation.shared
            if navigation.isBoardLifted, navigation.tab == .board, !navigation.showWelcome, !CatCompanion.shared.showChooser, !navigation.hasPanel, MainWindowController.shared.owns(window) {
                navigation.restBoard()
                return nil
            }
            if window is LeafPanel {
                LeafCaptureController.shared.hide()
                return nil
            }
            return event
        }
    }
}
