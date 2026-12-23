import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

/// The real text box, in a window that is never shown.
@MainActor
final class NoteTextBoxTests: XCTestCase {
    private var window: NSWindow!
    private var changes: [String] = []
    private let id = UUID()

    private func makeBox(_ text: String) throws -> NoteTextView {
        let box = NoteTextBox(noteID: id, text: text, fontSize: 15, ink: .ink, onChange: { [weak self] in self?.changes.append($0) }, onFocus: { _ in })
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 220, height: 220), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: box.frame(width: 220, height: 220))
        window.contentView?.layoutSubtreeIfNeeded()
        let view = try XCTUnwrap(NoteTextView.view(for: id))
        window.makeFirstResponder(view)
        return view
    }

    override func tearDown() async throws {
        window?.close()
        window = nil
    }

    private func click(_ view: NoteTextView, at point: NSPoint) throws {
        let place = view.convert(point, to: nil)
        let event = try XCTUnwrap(NSEvent.mouseEvent(with: .leftMouseDown, location: place, modifierFlags: [], timestamp: 0,
                                                     windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        view.mouseDown(with: event)
    }

    func testTheListButtonAddsBoxesAndUndoTakesThemBack() throws {
        let view = try makeBox("milk\nbread")
        view.toggleBoxes()
        XCTAssertEqual(view.string, "☐ milk\n☐ bread")
        XCTAssertEqual(changes.last, "☐ milk\n☐ bread")            // what is saved
        view.undoManager?.undo()
        XCTAssertEqual(view.string, "milk\nbread")
        XCTAssertEqual(changes.last, "milk\nbread")
    }

    func testClickingABoxTicksItsLine() throws {
        let view = try makeBox("☐ milk\n☐ bread")
        let layout = try XCTUnwrap(view.layoutManager)
        let container = try XCTUnwrap(view.textContainer)
        layout.ensureLayout(for: container)
        let glyphs = layout.glyphRange(forCharacterRange: NSRange(location: 7, length: 1), actualCharacterRange: nil)
        let second = layout.boundingRect(forGlyphRange: glyphs, in: container)
        try click(view, at: NSPoint(x: view.textContainerOrigin.x + second.midX, y: view.textContainerOrigin.y + second.midY))
        XCTAssertEqual(view.string, "☐ milk\n☑ bread")
    }

    func testReturnAndBackspaceInAList() throws {
        let view = try makeBox("☐ milk")
        view.setSelectedRange(NSRange(location: 6, length: 0))
        view.insertNewline(nil)
        XCTAssertEqual(view.string, "☐ milk\n☐ ")
        XCTAssertEqual(view.selectedRange().location, 9)
        view.deleteBackward(nil)
        XCTAssertEqual(view.string, "☐ milk\n")
    }

    func testBoldKeepsTheWordsSelectedAndUndoTakesItBack() throws {
        let view = try makeBox("buy milk now")
        view.setSelectedRange(NSRange(location: 4, length: 4))
        view.toggle(.bold)
        XCTAssertEqual(view.string, "buy **milk** now")
        XCTAssertEqual((view.string as NSString).substring(with: view.selectedRange()), "milk")
        XCTAssertEqual(changes.last, "buy **milk** now")
        view.undoManager?.undo()
        XCTAssertEqual(view.string, "buy milk now")
    }

    func testMarksTakeNoRoomUntilTheCursorIsOnThem() throws {
        let view = try makeBox("buy **milk** now")
        func markSize() -> CGFloat { (view.textStorage?.attribute(.font, at: 4, effectiveRange: nil) as? NSFont)?.pointSize ?? 0 }
        view.setSelectedRange(NSRange(location: 0, length: 0))
        XCTAssertLessThan(markSize(), 1)
        view.setSelectedRange(NSRange(location: 8, length: 0))
        XCTAssertGreaterThan(markSize(), 10)
    }

    func testALinkIsFoundOnlyUnderThePointer() throws {
        let view = try makeBox("www.apple.com")
        let layout = try XCTUnwrap(view.layoutManager), container = try XCTUnwrap(view.textContainer)
        layout.ensureLayout(for: container)
        let letter = layout.boundingRect(forGlyphRange: NSRange(location: 2, length: 1), in: container)
        XCTAssertEqual(view.link(at: NSPoint(x: view.textContainerOrigin.x + letter.midX, y: view.textContainerOrigin.y + letter.midY))?.host, "www.apple.com")
        XCTAssertNil(view.link(at: NSPoint(x: 200, y: 200)))
    }

    func testStylingNeverChangesTheText() throws {
        let text = "Shopping 🛒\n☑ **milk**\n☐ _bread_\n\n- plain https://a.com/_b_"
        let view = try makeBox(text)
        view.applyLook()
        view.look = .init(fontSize: 20, ink: .cream)
        XCTAssertEqual(view.string, text)
        XCTAssertTrue(changes.isEmpty)
    }
}
