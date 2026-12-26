import SwiftUI

/// The app has no window of its own at start-up: it lives in the menu bar. The study-room
/// window is created on demand by MainWindowController.
@main
struct CozyQuickNoteDeskApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        SingleInstance.claimOrExit()      // a second copy hands over to the first and quits
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
        } label: {
            MenuBarIcon()
        }

        Settings {
            SettingsView()
        }
        .commands {
            NotesCommands()
            RoomCommands()
        }
    }
}

/// A leaf, or a warning sign while something needs your attention: the menu bar is the only part
/// of the app that is always visible.
struct MenuBarIcon: View {
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var captureShortcut = ShortcutSettings.capture
    @ObservedObject private var searchShortcut = ShortcutSettings.search
    @ObservedObject private var clipShortcut = ShortcutSettings.clip

    private var needsAttention: Bool {
        manager.warning != nil || manager.loadNotice != nil || manager.backupProblem != nil
            || captureShortcut.launchProblem != nil || searchShortcut.launchProblem != nil || clipShortcut.launchProblem != nil
    }

    var body: some View {
        Image(systemName: needsAttention ? "exclamationmark.triangle.fill" : "leaf.fill")
            .accessibilityLabel(needsAttention ? "\(AppConstants.appName), needs attention" : AppConstants.appName)
    }
}

struct MenuBarContent: View {
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var captureShortcut = ShortcutSettings.capture
    @ObservedObject private var searchShortcut = ShortcutSettings.search
    @ObservedObject private var clipShortcut = ShortcutSettings.clip

    var body: some View {
        if manager.warning != nil || manager.loadNotice != nil {
            Button("⚠︎ There is a problem with your notes file…") {
                AppNavigation.shared.tab = .board
                MainWindowController.shared.show()
            }
        }
        if manager.backupProblem != nil {
            Button("⚠︎ Today's backup could not be made…") { SettingsWindowController.shared.show(.backups) }
        }
        ForEach([captureShortcut, searchShortcut, clipShortcut].compactMap(\.launchProblem), id: \.self) { problem in
            Button("⚠︎ \(problem)") { SettingsWindowController.shared.show(.shortcuts) }
        }
        Button("Drop a Leaf of Thought  (\(captureShortcut.display))") {
            LeafCaptureController.shared.show()
        }
        Button("Search Notes  (\(searchShortcut.display))") {
            SearchController.shared.show()
        }
        Button("Open the Study Room") {
            MainWindowController.shared.show()
        }
        Button("Welcome Tour") {
            AppNavigation.shared.replayWelcome()
            MainWindowController.shared.show()
        }
        Button("Settings…") {
            SettingsWindowController.shared.show()
        }
        Divider()
        Button("Quit Completely (turns the shortcut off)") {
            AppLifecycle.allowQuit = true
            NSApp.terminate(nil)
        }
    }
}
