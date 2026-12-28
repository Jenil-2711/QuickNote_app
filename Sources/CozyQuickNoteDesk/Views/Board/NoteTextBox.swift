import AppKit
import SwiftUI

/// The writing area of a note. The text itself is plain; tick boxes, bullets, bold, italic and links are
/// only drawn that way.
struct NoteTextBox: NSViewRepresentable {
    let noteID: UUID
    let text: String
    let fontSize: CGFloat
    /// The width of the writing area on the paper; 0 takes the width of the box.
    var width: CGFloat = 0
    /// The empty space left and right of the words.
    var margin: CGFloat = 5
    let ink: LightColor
    var linkInk = LightColor.link
    var onSaveAsTemplate: () -> Void = {}
    /// The notes that "Move to Board" would move.
    var movingIDs: () -> Set<UUID> = { [] }
    var onShiftClick: () -> Void = {}
    let onChange: (String) -> Void
    let onFocus: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        // Built by hand so that the older, exact layout system is used: it says where each letter stands.
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = false     // NoteScrollView sets the width of the lines
        storage.addLayoutManager(layout)
        layout.addTextContainer(container)

        let view = NoteTextView(frame: .zero, textContainer: container)
        view.ownStorage = storage          // a text view made this way does not keep its storage alive itself
        view.isRichText = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = []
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
        view.noteID = noteID
        view.onFocus = { [weak coordinator = context.coordinator] in coordinator?.box.onFocus($0) }
        view.onShiftClick = { [weak coordinator = context.coordinator] in coordinator?.box.onShiftClick() }
        view.onSaveAsTemplate = { [weak coordinator = context.coordinator] in coordinator?.box.onSaveAsTemplate() }
        view.movingIDs = { [weak coordinator = context.coordinator] in coordinator?.box.movingIDs() ?? [] }
        view.look = NoteTextView.Look(fontSize: fontSize, ink: ink, linkInk: linkInk)
        if view.textContainer?.lineFragmentPadding != margin { view.textContainer?.lineFragmentPadding = margin }
        (view.enclosingScrollView as? NoteScrollView)?.paperWidth = width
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

/// A menu item that runs a closure. The item keeps its action alive.
private final class MenuAction: NSObject {
    private let run: () -> Void
    private init(_ run: @escaping () -> Void) { self.run = run }
    @objc private func runAction(_ sender: Any?) { run() }

    static func item(_ title: String, _ run: @escaping () -> Void) -> NSMenuItem {
        let action = MenuAction(run)
        let item = NSMenuItem(title: title, action: #selector(runAction(_:)), keyEquivalent: "")
        item.target = action
        item.representedObject = action
        return item
    }
}

/// Keeps the text view as wide as the writing area, and at least as tall, so a click below the last word
/// starts writing.
private final class NoteScrollView: NSScrollView {
    /// The width of the writing area, from the note itself. The size of this view is no help: a tilted note
    /// gives it more room than the paper has, and then the ends of long lines were cut off.
    var paperWidth: CGFloat = 0 {
        didSet { if paperWidth != oldValue { fitPaper() } }
    }

    override func tile() {
        super.tile()
        fitPaper()
    }

    override func layout() {
        super.layout()
        fitPaper()
    }

    private func fitPaper() {
        guard let view = documentView as? NSTextView, let lines = view.textContainer else { return }
        let paperWidth = self.paperWidth > 0 ? self.paperWidth : contentSize.width
        view.minSize = NSSize(width: 0, height: contentSize.height)
        if abs(view.frame.width - paperWidth) > 0.1 || view.frame.height < contentSize.height {
            view.setFrameSize(NSSize(width: paperWidth, height: max(view.frame.height, contentSize.height)))
        }
        let width = paperWidth - 2 * view.textContainerInset.width
        if abs(lines.size.width - width) > 0.1 {
            lines.size = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
            // Drawn again a moment later as well: this may run while the window is being laid out.
            view.needsDisplay = true
            DispatchQueue.main.async { [weak view] in view?.needsDisplay = true }
        }
    }
}

/// The text view inside a note.
final class NoteTextView: NSTextView {
    struct Look: Equatable {
        var fontSize: CGFloat
        var ink: LightColor
        var linkInk = LightColor.link
    }

    var look = Look(fontSize: 15, ink: .ink) {
        didSet { if look != oldValue || !hasLook { applyLook() } }
    }
    var onFocus: (Bool) -> Void = { _ in }
    var onSaveAsTemplate: () -> Void = {}
    var movingIDs: () -> Set<UUID> = { [] }
    var onShiftClick: () -> Void = {}
    var noteID: UUID?
    private var hasLook = false
    private var isStyling = false
    /// The formatted words the cursor is in: their marks are shown, so that they can be edited.
    private var opened: [NSRange] = []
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

    /// Formats the words, strikes through what is done and hides boxes and bullets (they are drawn below).
    /// This changes only how the text looks, never the text.
    func applyLook() {
        guard let storage = textStorage, !hasMarkedText(), !isStyling else { return }
        isStyling = true
        defer { isStyling = false }
        hasLook = true
        let font = NoteGrowth.font(size: look.fontSize)
        let ink = NSColor(cgColor: look.ink.cgColor) ?? .black
        let plain: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]

        storage.beginEditing()
        storage.setAttributes(plain, range: NSRange(location: 0, length: storage.length))
        for bullet in NoteMarkup.bullets(in: string) {
            let lineStyle = NSMutableParagraphStyle()
            lineStyle.headIndent = (NoteMarkup.bulletMark as NSString).size(withAttributes: [.font: font]).width
            storage.addAttribute(.paragraphStyle, value: lineStyle, range: bullet.line)
            storage.addAttribute(.foregroundColor, value: NSColor.clear, range: bullet.mark)
        }
        applyFormatting(to: storage, ink: ink)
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

    private func applyFormatting(to storage: NSTextStorage, ink: NSColor) {
        let spans = NoteMarkup.spans(in: string)
        opened = openSpans(spans)
        let hidden: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 0.1), .foregroundColor: NSColor.clear]
        for span in spans {
            switch span.style {
            case .bold:   storage.addAttribute(.font, value: NoteGrowth.boldFont(size: look.fontSize), range: span.words)
            case .italic: storage.addAttribute(.obliqueness, value: 0.22, range: span.words)      // the handwriting has no italic
            }
        }
        // After all words have their style, so that a mark inside other formatted words is hidden too.
        for span in spans {
            for mark in [span.opening, span.closing] {
                if opened.contains(span.whole) {
                    storage.addAttribute(.foregroundColor, value: ink.withAlphaComponent(0.55), range: mark)
                } else {
                    storage.addAttributes(hidden, range: mark)
                }
            }
        }
        let linkInk = NSColor(cgColor: look.linkInk.cgColor) ?? .blue
        for link in NoteMarkup.links(in: string) {
            storage.addAttributes([.foregroundColor: linkInk, .underlineStyle: NSUnderlineStyle.single.rawValue,
                                   .underlineColor: linkInk, .toolTip: "⌘-click to open"], range: link.range)
        }
    }

    private func openSpans(_ spans: [NoteMarkup.Span]) -> [NSRange] {
        guard isFocused else { return [] }
        let cursor = selectedRange()
        return spans.map(\.whole).filter { cursor.location <= NSMaxRange($0) && NSMaxRange(cursor) >= $0.location }
    }

    /// Shows or hides the marks when the cursor enters or leaves formatted words.
    private func updateOpenSpans() {
        guard hasLook, !hasMarkedText(), openSpans(NoteMarkup.spans(in: string)) != opened else { return }
        applyLook()
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if !stillSelecting { updateOpenSpans() }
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
        for bullet in NoteMarkup.bullets(in: string) {
            guard let sign = signRect(at: bullet.mark.location) else { continue }
            let size = max(2, look.fontSize * 0.32)
            ink.setFill()
            NSBezierPath(ovalIn: NSRect(x: sign.midX - size / 2, y: sign.midY - size / 2, width: size, height: size)).fill()
        }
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
        guard let sign = signRect(at: item.mark.location) else { return nil }
        let side = min(look.fontSize * 0.85, max(4, sign.width))
        return NSRect(x: sign.minX + 1, y: sign.midY - side / 2, width: side, height: side)
    }

    /// The place of one character: its own width, and the full height of its line.
    private func signRect(at place: Int) -> NSRect? {
        guard let layoutManager, let textContainer, place < (string as NSString).length else { return nil }
        let glyphs = layoutManager.glyphRange(forCharacterRange: NSRange(location: place, length: 1), actualCharacterRange: nil)
        let sign = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
        let line = layoutManager.lineFragmentUsedRect(forGlyphAt: glyphs.location, effectiveRange: nil)
        return NSRect(x: textContainerOrigin.x + sign.minX, y: textContainerOrigin.y + line.minY, width: sign.width, height: line.height)
    }

    /// The web address under a point, if any.
    func link(at point: NSPoint) -> URL? {
        guard let layoutManager, let textContainer, layoutManager.numberOfGlyphs > 0 else { return nil }
        let inside = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
        let glyph = layoutManager.glyphIndex(for: inside, in: textContainer)
        // The nearest letter is found even far away from the text, so check that the point is really on it.
        guard layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer).contains(inside) else { return nil }
        return NoteMarkup.link(in: string, at: layoutManager.characterIndexForGlyph(at: glyph))
    }

    /// Ticks or unticks the box at a point of this view, if there is one.
    func tickBox(at point: NSPoint) -> Bool {
        for item in Checklist.items(in: string) {
            guard let box = boxRect(of: item), box.insetBy(dx: -4, dy: -4).contains(point) else { continue }
            if let edit = Checklist.toggleTick(in: string, at: item.mark.location) {
                apply(edit, keepCursor: true)
                if edit.text == Checklist.done { SoundEffects.shared.play(.tick) }
            }
            return true
        }
        return false
    }

    override func mouseDown(with event: NSEvent) {
        // ⇧-click selects the note, unless you are writing in it: there it selects text, as everywhere.
        if event.modifierFlags.contains(.shift) && !isFocused {
            onShiftClick()
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        if tickBox(at: point) { return }
        if event.modifierFlags.contains(.command), let url = link(at: point) {
            NSWorkspace.shared.open(url)
            return
        }
        super.mouseDown(with: event)
    }

    // MARK: - Editing

    /// Makes a change the way typing does, so that it is saved and can be undone.
    private func apply(_ edit: Checklist.Edit, keepCursor: Bool = false, selecting selection: NSRange? = nil) {
        let cursor = selectedRange()
        guard shouldChangeText(in: edit.range, replacementString: edit.text) else { return }
        textStorage?.replaceCharacters(in: edit.range, with: edit.text)
        didChangeText()
        let length = (string as NSString).length
        if let selection {
            setSelectedRange(NSIntersectionRange(selection, NSRange(location: 0, length: length)).length > 0
                ? NSIntersectionRange(selection, NSRange(location: 0, length: length))
                : NSRange(location: min(selection.location, length), length: 0))
            return
        }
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

    func toggle(_ style: NoteMarkup.Style) {
        let change = NoteMarkup.toggle(style, in: string, selection: selectedRange())
        apply(change.edit, selecting: change.selection)
    }

    /// Right-click: formatting, and opening a link without the keyboard.
    // MARK: - Pictures

    override func paste(_ sender: Any?) {
        if let noteID, PictureSource.isForPasting(.general), let source = PictureSource.find(in: .general) {
            NotePictures.shared.put(source, on: noteID)
        } else {
            super.paste(sender)
        }
    }

    override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(paste(_:)), noteID != nil, PictureSource.isForPasting(.general) { return true }
        return super.validateUserInterfaceItem(item)
    }

    // A picture held over the words belongs to the note; dragged words are still taken by the text.

    private func takesPicture(_ drag: NSDraggingInfo) -> Bool {
        noteID != nil && AppNavigation.shared.largePicture == nil && !DeskArrangement.shared.isEditing && PictureSource.isIn(drag.draggingPasteboard)
    }

    private func forgetTarget() {
        if AppNavigation.shared.pictureTarget == noteID { AppNavigation.shared.pictureTarget = nil }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard takesPicture(sender) else { return super.draggingEntered(sender) }
        AppNavigation.shared.pictureTarget = noteID
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        takesPicture(sender) ? .copy : super.draggingUpdated(sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        forgetTarget()
        super.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        takesPicture(sender) || super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard takesPicture(sender) else { return super.performDragOperation(sender) }
        forgetTarget()
        guard let noteID, let source = PictureSource.find(in: sender.draggingPasteboard) else { return false }
        NotePictures.shared.put(source, on: noteID)
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        if let sender, takesPicture(sender) { return }
        super.concludeDragOperation(sender)
    }

    private func pictureItem() -> NSMenuItem {
        let id = noteID
        let hasPicture = NoteManager.shared.notes.contains { $0.id == id && $0.picture != nil }
        return MenuAction.item(hasPicture ? "Replace Picture…" : "Add Picture…") { if let id { NotePictures.shared.choose(for: id) } }
    }

    /// "Move to Board" with your other boards.
    private func boardItem() -> NSMenuItem {
        let manager = NoteManager.shared, navigation = AppNavigation.shared, ids = movingIDs()
        let list = NSMenu()
        for board in manager.noteBoards where board.id != manager.board.id {
            list.addItem(MenuAction.item(board.name) { navigation.moveNotes(ids, to: board.id) })
        }
        for room in manager.rooms where room.id != manager.room.id {
            let places = NSMenu()
            for place in OtherRooms.boards(in: room) { places.addItem(MenuAction.item(place.name) { navigation.moveNotes(ids, to: place.id) }) }
            let item = NSMenuItem(title: room.name, action: nil, keyEquivalent: "")
            item.submenu = places
            list.addItem(item)
        }
        if manager.noteBoards.count < NoteBoard.most {
            if !list.items.isEmpty { list.addItem(NSMenuItem.separator()) }
            list.addItem(MenuAction.item("New Board…") { navigation.boardEditor = .new(ids) })
        }
        let item = NSMenuItem(title: "Move to Board", action: nil, keyEquivalent: "")
        item.submenu = list
        return item
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        var items = [MenuAction.item("Bold") { [weak self] in self?.toggle(.bold) },
                     MenuAction.item("Italic") { [weak self] in self?.toggle(.italic) },
                     MenuAction.item("Save as Template") { [weak self] in self?.onSaveAsTemplate() },
                     pictureItem(),
                     boardItem(),
                     NSMenuItem.separator()]
        if let url = link(at: convert(event.locationInWindow, from: nil)) {
            items.insert(MenuAction.item("Open \(url.host ?? "Link")") { NSWorkspace.shared.open(url) }, at: 0)
        }
        for item in items.reversed() { menu.insertItem(item, at: 0) }
        return menu
    }

    override func insertNewline(_ sender: Any?) {
        if selectedRange().length == 0, let edit = Checklist.newLine(in: string, at: selectedRange().location)
            ?? NoteMarkup.newLine(in: string, at: selectedRange().location) {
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

    /// A moment later, when the window knows who has the cursor.
    private func focusChanged(_ focused: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.updateOpenSpans()
            self?.onFocus(focused)
        }
    }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { focusChanged(true) }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted { focusChanged(false) }
        return accepted
    }
}
