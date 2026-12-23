import AppKit
import SwiftUI

/// The writing area of a note. A plain text box, except that the box symbols of a checklist are drawn
/// as real tick boxes that you can click.
struct NoteTextBox: NSViewRepresentable {
    let noteID: UUID
    let text: String
    let fontSize: CGFloat
    let ink: LightColor
    let onChange: (String) -> Void
    let onFocus: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        // Built by hand so that the older, exact layout system is used: it says where each letter stands.
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        storage.addLayoutManager(layout)
        layout.addTextContainer(container)

        let view = NoteTextView(frame: .zero, textContainer: container)
        view.ownStorage = storage          // a text view made this way does not keep its storage alive itself
        view.isRichText = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.minSize = .zero
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.setAccessibilityLabel("Note text")
        view.delegate = context.coordinator

        let scroll = NoteScrollView()
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = false        // no strip on the paper, whatever System Settings says
        scroll.hasHorizontalScroller = false
        scroll.documentView = view

        view.string = text
        update(view, context: context)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NoteTextView else { return }
        // Only when the text was changed somewhere else; never while it is being typed here.
        if view.string != text && !view.hasMarkedText() {
            view.string = text
            context.coordinator.undo.removeAllActions()
            view.applyLook()
        }
        update(view, context: context)
    }

    private func update(_ view: NoteTextView, context: Context) {
        context.coordinator.box = self
        NoteTextView.register(view, for: noteID)
        view.onFocus = { [weak coordinator = context.coordinator] in coordinator?.box.onFocus($0) }
        view.look = NoteTextView.Look(fontSize: fontSize, ink: ink)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var box: NoteTextBox
        /// Each note has its own, so undoing in one note never changes another.
        let undo = UndoManager()

        init(_ box: NoteTextBox) { self.box = box }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NoteTextView else { return }
            view.applyLook()
            box.onChange(view.string)
        }

        func undoManager(for view: NSTextView) -> UndoManager? { undo }
    }
}

/// Keeps the text view at least as tall as the paper, so a click below the last word starts writing.
private final class NoteScrollView: NSScrollView {
    override func tile() {
        super.tile()
        guard let view = documentView as? NSTextView else { return }
        view.minSize = NSSize(width: 0, height: contentSize.height)
        if view.frame.height < contentSize.height || view.frame.width != contentSize.width {
            view.setFrameSize(NSSize(width: contentSize.width, height: max(view.frame.height, contentSize.height)))
        }
    }
}

/// The text view inside a note.
final class NoteTextView: NSTextView {
    struct Look: Equatable {
        var fontSize: CGFloat
        var ink: LightColor
    }

    var look = Look(fontSize: 15, ink: .ink) {
        didSet { if look != oldValue || !hasLook { applyLook() } }
    }
    var onFocus: (Bool) -> Void = { _ in }
    private var hasLook = false
    var ownStorage: NSTextStorage?

    // MARK: - Finding the text view of a note

    private static let views = NSMapTable<NSString, NoteTextView>.strongToWeakObjects()

    static func register(_ view: NoteTextView, for note: UUID) {
        views.setObject(view, forKey: note.uuidString as NSString)
    }

    static func view(for note: UUID) -> NoteTextView? {
        views.object(forKey: note.uuidString as NSString)
    }

    // MARK: - Look

    /// Colours the words, strikes through what is done and hides the box symbols (they are drawn below).
    /// This changes only how the text looks, never the text.
    func applyLook() {
        guard let storage = textStorage, !hasMarkedText() else { return }
        hasLook = true
        let font = NoteGrowth.font(size: look.fontSize)
        let ink = NSColor(cgColor: look.ink.cgColor) ?? .black
        let plain: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]

        storage.beginEditing()
        storage.setAttributes(plain, range: NSRange(location: 0, length: storage.length))
        for item in Checklist.items(in: string) {
            let lineStyle = NSMutableParagraphStyle()
            lineStyle.headIndent = markWidth(font)            // wrapped words line up after the box
            storage.addAttribute(.paragraphStyle, value: lineStyle, range: item.line)
            storage.addAttributes([.foregroundColor: NSColor.clear, .font: markFont], range: item.mark)
            if item.isDone {
                let words = NSRange(location: NSMaxRange(item.mark), length: NSMaxRange(item.line) - NSMaxRange(item.mark))
                storage.addAttributes([.strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: ink], range: words)
            }
        }
        storage.endEditing()
        typingAttributes = plain
        insertionPointColor = ink
        needsDisplay = true
    }

    private var markFont: NSFont {
        NSFont(name: "Apple Symbols", size: look.fontSize * 1.15) ?? .systemFont(ofSize: look.fontSize)
    }

    private func markWidth(_ font: NSFont) -> CGFloat {
        (Checklist.open as NSString).size(withAttributes: [.font: markFont]).width
    }

    // MARK: - Boxes

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let ink = NSColor(cgColor: look.ink.cgColor) ?? .black
        for item in Checklist.items(in: string) {
            guard let box = boxRect(of: item), box.intersects(dirtyRect.insetBy(dx: -4, dy: -4)) else { continue }
            let path = NSBezierPath(roundedRect: box, xRadius: box.width * 0.22, yRadius: box.width * 0.22)
            path.lineWidth = max(1.2, box.width * 0.10)
            if item.isDone {
                NSColor(cgColor: LightColor.sage.cgColor)?.setFill()
                path.fill()
                let tick = NSBezierPath()
                tick.move(to: NSPoint(x: box.minX + box.width * 0.24, y: box.minY + box.height * 0.54))
                tick.line(to: NSPoint(x: box.minX + box.width * 0.43, y: box.minY + box.height * 0.73))
                tick.line(to: NSPoint(x: box.minX + box.width * 0.77, y: box.minY + box.height * 0.30))
                tick.lineWidth = max(1.5, box.width * 0.14)
                tick.lineCapStyle = .round
                tick.lineJoinStyle = .round
                NSColor.white.setStroke()
                tick.stroke()
            }
            ink.setStroke()
            path.stroke()
        }
    }

    /// Where the box of a line is drawn, in this view.
    private func boxRect(of item: Checklist.Item) -> NSRect? {
        guard let layoutManager, let textContainer, NSMaxRange(item.mark) <= (string as NSString).length else { return nil }
        let glyphs = layoutManager.glyphRange(forCharacterRange: NSRange(location: item.mark.location, length: 1), actualCharacterRange: nil)
        let symbol = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
        let line = layoutManager.lineFragmentUsedRect(forGlyphAt: glyphs.location, effectiveRange: nil)
        let side = min(look.fontSize * 0.85, max(8, symbol.width))
        return NSRect(x: textContainerOrigin.x + symbol.minX + 1,
                      y: textContainerOrigin.y + line.midY - side / 2, width: side, height: side)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        for item in Checklist.items(in: string) {
            if let box = boxRect(of: item), box.insetBy(dx: -4, dy: -4).contains(point) {
                if let edit = Checklist.toggleTick(in: string, at: item.mark.location) { apply(edit, keepCursor: true) }
                return
            }
        }
        super.mouseDown(with: event)
    }

    // MARK: - Editing

    /// Makes a change the way typing does, so that it is saved and can be undone.
    private func apply(_ edit: Checklist.Edit, keepCursor: Bool = false) {
        let cursor = selectedRange()
        guard shouldChangeText(in: edit.range, replacementString: edit.text) else { return }
        textStorage?.replaceCharacters(in: edit.range, with: edit.text)
        didChangeText()
        let length = (string as NSString).length
        setSelectedRange(keepCursor
            ? NSRange(location: min(cursor.location, length), length: min(cursor.length, max(0, length - cursor.location)))
            : NSRange(location: min(edit.range.location + (edit.text as NSString).length, length), length: 0))
    }

    /// The list button: the selected lines, or the whole note when nothing is selected.
    func toggleBoxes() {
        let selection = isFocused && selectedRange().length > 0 ? selectedRange() : nil
        apply(Checklist.toggleBoxes(in: string, selection: selection))
    }

    /// The keyboard's way: a box on the line with the cursor (or on the selected lines).
    func toggleBoxOnThisLine() { apply(Checklist.toggleBoxes(in: string, selection: selectedRange())) }

    func tickThisLine() {
        if let edit = Checklist.toggleTick(in: string, at: selectedRange().location) { apply(edit, keepCursor: true) }
    }

    override func insertNewline(_ sender: Any?) {
        if selectedRange().length == 0, let edit = Checklist.newLine(in: string, at: selectedRange().location) {
            apply(edit)
        } else {
            super.insertNewline(sender)
        }
    }

    override func deleteBackward(_ sender: Any?) {
        if selectedRange().length == 0, let edit = Checklist.deleteBackward(in: string, at: selectedRange().location) {
            apply(edit)
        } else {
            super.deleteBackward(sender)
        }
    }

    // MARK: - Focus

    var isFocused: Bool { window?.firstResponder === self }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { DispatchQueue.main.async { [weak self] in self?.onFocus(true) } }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted { DispatchQueue.main.async { [weak self] in self?.onFocus(false) } }
        return accepted
    }
}
