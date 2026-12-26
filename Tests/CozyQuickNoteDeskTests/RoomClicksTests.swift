import AppKit
import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

/// Clicks must reach what you see: the board may never lie in front of the rest of the room.
@MainActor
final class RoomClicksTests: XCTestCase {
    private let size = CGSize(width: 1200, height: 750)

    private func window<Content: View>(_ content: Content) -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content.frame(width: size.width, height: size.height))
        window.contentView?.layoutSubtreeIfNeeded()
        return window
    }

    /// `place` is measured from the upper left corner.
    private func click(_ place: CGPoint, in window: NSWindow) async throws {
        try await Task.sleep(nanoseconds: 300_000_000)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: NSPoint(x: place.x, y: size.height - place.y), modifierFlags: [],
                                                         timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                         context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            window.sendEvent(event)
            try await Task.sleep(nanoseconds: 60_000_000)
        }
        try await Task.sleep(nanoseconds: 300_000_000)
    }

    func testAClickBesideTheLiftedBoardLowersIt() async throws {
        // Some Macs do not pass made-up clicks to a window that is not shown; then there is nothing to learn here.
        var wasClicked = false
        let plain = window(Color.white.contentShape(Rectangle()).onTapGesture { wasClicked = true })
        try await click(CGPoint(x: 20, y: 700), in: plain)
        try XCTSkipUnless(wasClicked, "made-up clicks do not arrive")

        let manager = NoteManager(store: NoNotes(), saveDelay: 60, defaults: try XCTUnwrap(UserDefaults(suiteName: "RoomClicksTests")))
        manager.addNote(text: "a note", color: .sage)
        let navigation = AppNavigation.shared
        navigation.tab = .board
        navigation.liftBoard()
        defer { navigation.restBoard() }
        let room = window(BoardView().environmentObject(manager))
        try await click(CGPoint(x: 20, y: 700), in: room)
        XCTAssertFalse(navigation.isBoardLifted, "the click beside the board did not arrive")
    }

    func testTheMouseWatcherIsNeverClicked() {
        let view = MouseWatcherView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        XCTAssertNil(view.hitTest(NSPoint(x: 50, y: 50)))
        view.updateTrackingAreas()
        view.updateTrackingAreas()
        XCTAssertEqual(view.trackingAreas.count, 1)
    }
}

private struct NoNotes: NoteStoring {
    func load() throws -> [Note] { [] }
    func save(_ notes: [Note]) throws {}
}
