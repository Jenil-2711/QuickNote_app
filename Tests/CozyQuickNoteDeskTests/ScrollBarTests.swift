import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class ScrollBarTests: XCTestCase {
    private func textScrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView, scroll.documentView is NSTextView { return scroll }
        return view.subviews.lazy.compactMap { self.textScrollView(in: $0) }.first
    }

    func testANoteShowsNoScrollBarEvenWhenTheMacAlwaysShowsThem() throws {
        let manager = NoteManager(store: EmptyStore(), saveDelay: 60)
        let note = manager.addNote(text: "short", color: .sage)
        let host = NSHostingView(rootView: StickyNoteView(note: note, board: CGRect(x: 0, y: 0, width: 900, height: 450),
                                                               usualBoard: CGSize(width: 900, height: 450), boardScale: 1, isResting: false)
            .environmentObject(manager))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()

        guard let scroll = textScrollView(in: host) else { throw XCTSkip("this macOS builds the text box differently") }
        scroll.scrollerStyle = .legacy                       // "Show scroll bars: Always"
        host.layoutSubtreeIfNeeded()
        XCTAssertTrue(!scroll.hasVerticalScroller || scroll.verticalScroller?.isHidden != false)
    }
}

private struct EmptyStore: NoteStoring {
    func load() throws -> [Note] { [] }
    func save(_ notes: [Note]) throws {}
}
