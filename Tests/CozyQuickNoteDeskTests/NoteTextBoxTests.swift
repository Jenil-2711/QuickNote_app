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

    func testStylingNeverChangesTheText() throws {
        let text = "Shopping 🛒\n☑ milk\n☐ bread\n\nplain"
        let view = try makeBox(text)
        view.applyLook()
        view.look = .init(fontSize: 20, ink: .cream)
        XCTAssertEqual(view.string, text)
        XCTAssertTrue(changes.isEmpty)
    }
}
