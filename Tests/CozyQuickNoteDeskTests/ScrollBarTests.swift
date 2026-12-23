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

    /// However a note is tilted and however large it is drawn, its lines are as wide as its writing area.
    /// Otherwise the ends of long lines are cut off.
    func testLinesAreAsWideAsThePaper() throws {
        let manager = NoteManager(store: EmptyStore(), saveDelay: 60)
        let note = manager.addNote(text: "a line that is long enough to need the whole width of the paper", color: .sage)
        func view(_ scale: CGFloat, _ tilt: Double) -> some View {
            var tilted = note
            tilted.tiltDegrees = tilt
            return StickyNoteView(note: tilted, board: CGRect(x: 0, y: 0, width: 900 * scale, height: 450 * scale),
                           usualBoard: CGSize(width: 900, height: 450), boardScale: scale, isResting: scale < 1)
                .environmentObject(manager)
        }
        let host = NSHostingView(rootView: view(1.18, 0))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        let usual = NoteMetrics.side(of: note, on: CGSize(width: 900, height: 450), fontSize: 15)
        for (scale, tilt) in [(CGFloat(1.18), 0.0), (0.8, 4), (1.18, -4), (0.8, -4), (0.8, 2)] {
            host.rootView = view(scale, tilt)
            host.layoutSubtreeIfNeeded()
            guard let scroll = textScrollView(in: host), let text = scroll.documentView as? NSTextView, let lines = text.textContainer else {
                throw XCTSkip("this macOS builds the text box differently")
            }
            let paper = note.design.textRect.width * usual * scale
            XCTAssertEqual(text.frame.width, paper, accuracy: 0.5, "\(scale) \(tilt)")
            XCTAssertEqual(lines.size.width, paper - 2 * text.textContainerInset.width, accuracy: 0.5, "\(scale) \(tilt)")
        }
    }
}

private struct EmptyStore: NoteStoring {
    func load() throws -> [Note] { [] }
    func save(_ notes: [Note]) throws {}
}
