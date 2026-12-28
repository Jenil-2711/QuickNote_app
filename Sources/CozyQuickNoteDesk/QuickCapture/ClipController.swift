import AppKit
import SwiftUI

/// The small sheet "Pin this?" that appears when you press the shortcut for what you copied.
@MainActor
final class ClipController: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = ClipController()

    enum Stage: Equatable {
        case confirm(Clipping)
        case done(String)
        case nothing
        /// It comes from a password manager.
        case secret
        case problem(String)
    }

    @Published private(set) var stage = Stage.nothing
    private var panel: ClipPanel?
    private var closing: Task<Void, Never>?
    private static let size = NSSize(width: 400, height: 300)

    /// The shortcut was pressed.
    func start() {
        if panel?.isVisible == true { return close() }
        if NotesLock.shared.isLocked, !NotesLock.shared.canWrite { return NotesLock.shared.whenOpen { self.start() } }
        let copied = CopiedText(from: .general)
        if copied.isSecret { return show(.secret) }
        show(copied.clipping.map(Stage.confirm) ?? Stage.nothing)
    }

    /// Return, or "Pin it".
    func pin() {
        guard case .confirm(let clipping) = stage else { return close() }
        guard NoteManager.shared.pin(clipping) else {
            stage = .problem("This could not be saved. Nothing was pinned.")
            return
        }
        stage = .done(Self.boardName(clipping))
        closing?.cancel()
        closing = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            if !Task.isCancelled { self?.close() }
        }
    }

    /// The name you gave the board stays hidden while the notes are locked.
    static func boardName(_ clipping: Clipping) -> String {
        let own = NotesLock.shared.isLocked ? nil : NoteManager.shared.allBoards.first { $0.id == clipping.board.id }?.name
        return own ?? clipping.board.name
    }

    func close() {
        closing?.cancel()
        panel?.orderOut(nil)
        panel?.contentView = nil
    }

    private func show(_ new: Stage) {
        closing?.cancel()
        stage = new
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let host = NSHostingView(rootView: ClipSheet().modifier(InSystemLight()))
        host.frame = NSRect(origin: .zero, size: Self.size)
        panel.contentView = host
        panel.setFrameOrigin(Self.origin(near: NSEvent.mouseLocation))
        panel.makeKeyAndOrderFront(nil)
    }

    /// Below the mouse, and always on its screen.
    private static func origin(near mouse: NSPoint) -> NSPoint {
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let free = screen?.visibleFrame else { return mouse }
        return NSPoint(x: min(max(mouse.x - size.width / 2, free.minX), free.maxX - size.width),
                       y: min(max(mouse.y - size.height - 12, free.minY), free.maxY - size.height))
    }

    private func makePanel() -> ClipPanel {
        let panel = ClipPanel(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.appearance = NSAppearance(named: .aqua)      // paper is always light, also in Dark Mode
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.delegate = self
        return panel
    }

    /// A click anywhere else puts it away; nothing is pinned.
    func windowDidResignKey(_ notification: Notification) {
        if case .done = stage { return }
        close()
    }
}

final class ClipPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

struct ClipSheet: View {
    @ObservedObject private var controller = ClipController.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch controller.stage {
            case .confirm(let clipping):
                title("Pin this?")
                preview(clipping)
                HStack(spacing: 10) {
                    Text("Goes to “\(ClipController.boardName(clipping))”").font(Theme.hand(14)).foregroundColor(Theme.ink.opacity(0.9)).lineLimit(1)
                    Spacer(minLength: 4)
                    Button("Cancel") { controller.close() }.buttonStyle(CozyButtonStyle(kind: .plain)).keyboardShortcut(.cancelAction)
                    Button("Pin it") { controller.pin() }.buttonStyle(CozyButtonStyle(kind: .primary)).keyboardShortcut(.defaultAction)
                }
            case .done(let board):
                title("Pinned to “\(board)”")
            case .nothing:
                title("Nothing is copied")
                words("Copy some words or the address of a page with ⌘C first, and then press your keys.")
                ok
            case .secret:
                title("Not pinned")
                words("This was copied from a password manager, so the app does not read it.")
                ok
            case .problem(let text):
                title("Not pinned")
                words(text)
                ok
            }
        }
        .foregroundColor(Theme.ink)
        .padding(16)
        .frame(width: 370, alignment: .leading)
        .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 14)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
        .modifier(DimmedPanel(cornerRadius: 14))
        .shadow(color: .black.opacity(0.35), radius: 9, x: 0, y: 5)
        .frame(width: 400, height: 300, alignment: .top)
        .padding(.top, 6)
    }

    private var ok: some View {
        HStack {
            Spacer(minLength: 0)
            Button("OK") { controller.close() }.buttonStyle(CozyButtonStyle(kind: .plain)).keyboardShortcut(.defaultAction)
        }
    }

    private func title(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "leaf.fill").foregroundColor(Theme.sage).accessibilityHidden(true)
            Text(text).font(Theme.serif(17)).lineLimit(1)
        }
    }

    private func words(_ text: String) -> some View {
        Text(text).font(Theme.hand(14)).fixedSize(horizontal: false, vertical: true)
    }

    private func preview(_ clipping: Clipping) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(clipping.text).font(Theme.hand(15)).lineLimit(3)
            if let source = clipping.source {
                Text(clipping.kind == .link ? source.shortAddress : source.line)
                    .font(Theme.serif(11, weight: .regular)).foregroundColor(LightColor.link.color).lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.cream))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.walnut.opacity(0.25), lineWidth: 1))
    }
}
