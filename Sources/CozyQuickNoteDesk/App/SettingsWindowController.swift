import AppKit
import SwiftUI

/// Owns the Settings window. The app opens it itself because the system action that used to do
/// this (`showSettingsWindow:`) no longer works from macOS 14 on.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    /// Opens Settings, at one of its pages if you name it.
    func show(_ page: SettingsPage? = nil) {
        if let page { SettingsPages.shared.current = page }
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window?.contentViewController = nil      // also ends an unfinished shortcut recording
        window = nil
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
        window.title = "Settings"
        window.styleMask = [.titled, .closable]
        window.appearance = NSAppearance(named: .aqua)      // paper is always light, also in Dark Mode
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.center()
        window.delegate = self
        return window
    }
}
