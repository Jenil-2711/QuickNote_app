import AppKit
import SwiftUI

/// Owns the study-room window. The window is created only when you ask for it and fully destroyed
/// when you close it, so while you are not looking at your notes the app holds almost no memory,
/// has no Dock icon, and does no drawing at all.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    static let shared = MainWindowController()

    private var window: NSWindow?

    /// The room belongs to ONE desktop (Space), like any ordinary app window: it stays where it is
    /// while you swipe between desktops, and you can drag it to another desktop yourself.
    /// `.moveToActiveSpace` is deliberately NOT used: it pulls the window to whatever desktop is
    /// active each time the app is activated, which made it follow you around.
    /// Opening it from another desktop takes you to the desktop it lives on, as normal apps do.
    private static let desktopBehavior: NSWindow.CollectionBehavior = [.managed]

    /// Opens the room (or brings it to the front) and gives the app its Dock icon while it is open.
    func show() {
        NSApp.setActivationPolicy(.regular)
        if window == nil { window = makeWindow() }
        window?.collectionBehavior = Self.desktopBehavior      // asserted again each time, in case the app's mode changed
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        AmbientPlayer.shared.roomMoved(open: true)
    }

    func owns(_ other: NSWindow) -> Bool { other === window }

    /// Takes the cursor out of the note.
    func finishWriting() { window?.makeFirstResponder(nil) }

    /// Closes the room; the app carries on quietly in the menu bar.
    func close() {
        window?.close()
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window?.contentViewController = nil      // frees the whole SwiftUI view tree
        window = nil
        AppNavigation.shared.focusedNoteID = nil
        AppNavigation.shared.restBoard()
        AppNavigation.shared.closePanels()
        BoardSelection.shared.clear()
        DeskArrangement.shared.stop()
        AmbientPlayer.shared.roomMoved(open: false)
        NotesLock.shared.roomClosed()
        AppResources.clearCache()                // frees the decoded room picture and textures
        NSApp.setActivationPolicy(.accessory)    // Dock icon disappears, shortcut keeps working
    }

    // MARK: - Building the window

    private func makeWindow() -> NSWindow {
        let controller = NSHostingController(rootView: RootView().environmentObject(NoteManager.shared))
        controller.sizingOptions = []

        let window = NSWindow(contentViewController: controller)
        window.title = AppConstants.appName
        window.appearance = NSAppearance(named: .aqua)      // paper is always light, also in Dark Mode
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 920, height: 620)
        window.setContentSize(NSSize(width: 1200, height: 780))
        window.center()
        window.setFrameAutosaveName("StudyRoomWindow")     // remembers where you left it
        window.collectionBehavior = Self.desktopBehavior
        window.delegate = self
        return window
    }
}
