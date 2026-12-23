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

    /// When the board is lowered its notes become smaller: the lines must follow, or their ends are cut off.
    func testLinesFollowThePaperWhenItShrinks() throws {
        let manager = NoteManager(store: EmptyStore(), saveDelay: 60)
        let note = manager.addNote(text: "a line that is long enough to need the whole width of the paper", color: .sage)
        func view(_ scale: CGFloat) -> some View {
            StickyNoteView(note: note, board: CGRect(x: 0, y: 0, width: 900 * scale, height: 450 * scale),
                           usualBoard: CGSize(width: 900, height: 450), boardScale: scale, isResting: scale < 1)
                .environmentObject(manager)
        }
        let host = NSHostingView(rootView: view(1.18))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        for scale in [1.18, 0.8, 1.18, 0.8] {
            host.rootView = view(scale)
            host.layoutSubtreeIfNeeded()
            guard let scroll = textScrollView(in: host), let text = scroll.documentView as? NSTextView, let lines = text.textContainer else {
                throw XCTSkip("this macOS builds the text box differently")
            }
            XCTAssertEqual(text.frame.width, scroll.contentSize.width, accuracy: 0.5)
            XCTAssertLessThanOrEqual(lines.size.width, scroll.contentSize.width + 0.5)
        }
    }
}

private struct EmptyStore: NoteStoring {
    func load() throws -> [Note] { [] }
    func save(_ notes: [Note]) throws {}
}
