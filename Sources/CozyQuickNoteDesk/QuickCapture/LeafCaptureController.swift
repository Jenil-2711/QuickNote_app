import AppKit
import SwiftUI

/// A borderless, fully transparent panel: only the leaf is visible on screen.
final class LeafPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Shows and hides the floating leaf when the global shortcut is pressed.
@MainActor
final class LeafCaptureController: NSObject {
    static let shared = LeafCaptureController()

    private var panel: LeafPanel?
    private let panelSize = NSSize(width: 620, height: 720)

    var isShowing: Bool { panel?.isVisible == true }

    func toggle() {
        if isShowing { hide() } else { show() }
    }

    func show() {
        if NotesLock.shared.isLocked, !NotesLock.shared.canWrite { return NotesLock.shared.whenOpen { self.show() } }
        let panel = self.panel ?? makePanel()
        self.panel = panel

        // Fresh view every time so the text box gets focus and the saved draft is reloaded.
        let view = LeafCaptureView(
            onSave: { [weak self] text, color, board in self?.save(text: text, color: color, board: board) ?? false },
            onClose: { [weak self] in self?.hide() }
        )
        .modifier(InSystemLight())
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(origin: .zero, size: panelSize)
        panel.contentView = host

        panel.setFrameOrigin(origin(on: screenUnderMouse()))
        panel.makeKeyAndOrderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.letPicturesThrough() }
    }

    /// The text box would write the name of a dropped file; without its own interest in drops, the leaf gets the picture.
    private func letPicturesThrough() {
        var views = [panel?.contentView].compactMap { $0 }
        while let view = views.popLast() {
            if view is NSTextView { view.unregisterDraggedTypes() }
            views += view.subviews
        }
    }

    func hide() {
        panel?.orderOut(nil)
        panel?.contentView = nil          // release the leaf's views while it is out of sight
    }

    // MARK: - Private

    /// Returns false when the note could not be written to disk: the leaf then stays open and the
    /// draft is kept, so the text is never only in memory.
    private func save(text: String, color: NoteColor, board: UUID) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let picture = NotePictures.shared.onLeaf
        if !trimmed.isEmpty || picture != nil {
            guard NoteManager.shared.addNoteIfSaved(text: trimmed, color: color, on: board, picture: picture) else { return false }
            LeafDraft.clearText()
            LeafDraft.board = nil
            NotePictures.shared.onLeaf = nil
        }
        hide()
        return true
    }

    private func makePanel() -> LeafPanel {
        let panel = LeafPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.appearance = NSAppearance(named: .aqua)      // paper is always light, also in Dark Mode
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // Appears on the desktop you are on when summoned, then stays on that desktop.
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        return panel
    }

    private func screenUnderMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    private func origin(on screen: NSScreen?) -> NSPoint {
        guard let frame = screen?.visibleFrame else { return .zero }
        return NSPoint(
            x: frame.midX - panelSize.width / 2,
            y: frame.midY - panelSize.height / 2 + 30
        )
    }
}
