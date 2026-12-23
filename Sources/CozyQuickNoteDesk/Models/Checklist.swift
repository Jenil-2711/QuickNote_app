import Foundation

/// Tick boxes inside the text of a note. A line that starts with "☐ " is open and one that starts with
/// "☑ " is done; every other line is ordinary text. Because the boxes are part of the text, the notes
/// file needs no new format, and search, reminders and older versions of the app keep working.
///
/// Places in the text are counted the way text views count them (UTF-16).
enum Checklist {
    static let open = "☐ "
    static let done = "☑ "
    /// Both marks are this long.
    static let markLength = 2

    /// Replace the text in `range` with `text`.
    struct Edit: Equatable {
        var range: NSRange
        var text: String

        func applied(to whole: String) -> String {
            (whole as NSString).replacingCharacters(in: range, with: text)
        }
    }

    /// The boxes in a text, from top to bottom.
    struct Item: Equatable {
        /// Where the mark stands.
        var mark: NSRange
        /// The whole line, without its line break.
        var line: NSRange
        var isDone: Bool
    }

    static func items(in text: String) -> [Item] {
        lines(of: text).compactMap { item(in: text as NSString, line: $0) }
    }

    /// How many boxes are ticked, or nil when the note has none.
    static func progress(of text: String) -> (done: Int, total: Int)? {
        let all = items(in: text)
        return all.isEmpty ? nil : (all.filter(\.isDone).count, all.count)
    }

    /// The text as it is read out: words instead of box symbols.
    static func spoken(_ text: String) -> String {
        text.components(separatedBy: "\n").map { line in
            if line.hasPrefix(done) { return "done: " + line.dropFirst(markLength) }
            if line.hasPrefix(open) { return "to do: " + line.dropFirst(markLength) }
            return line
        }.joined(separator: "\n")
    }

    // MARK: - Edits

    /// Ticks or unticks the box on the line at `place`; nil when that line has no box.
    static func toggleTick(in text: String, at place: Int) -> Edit? {
        let whole = text as NSString
        guard let item = item(in: whole, line: line(in: whole, at: place)) else { return nil }
        return Edit(range: item.mark, text: item.isDone ? open : done)
    }

    /// Turns lines into tick boxes, or back into plain lines when they all have one already.
    /// With `selection`, only the lines it touches; without, the whole note. Empty lines are left alone,
    /// except when there is nothing else: then the first box is made, ready to write in.
    static func toggleBoxes(in text: String, selection: NSRange?) -> Edit {
        let whole = text as NSString
        let area = selection.map { covering(whole, $0) } ?? NSRange(location: 0, length: whole.length)
        let part = whole.substring(with: area)
        var lines = part.components(separatedBy: "\n")

        func isBlank(_ line: String) -> Bool { line.trimmingCharacters(in: .whitespaces).isEmpty }
        func hasBox(_ line: String) -> Bool { line.hasPrefix(open) || line.hasPrefix(done) }
        let written = lines.filter { !isBlank($0) }

        if written.isEmpty {
            lines[0] = open
        } else if written.allSatisfy(hasBox) {
            lines = lines.map { hasBox($0) ? String($0.dropFirst(markLength)) : $0 }
        } else {
            lines = lines.map { isBlank($0) || hasBox($0) ? $0 : open + $0 }
        }
        return Edit(range: area, text: lines.joined(separator: "\n"))
    }

    /// What Return does at `place` in a list: a new open box, or the end of the list when the box is
    /// still empty. Nil on an ordinary line.
    static func newLine(in text: String, at place: Int) -> Edit? {
        let whole = text as NSString
        let place = min(place, whole.length)
        guard let item = item(in: whole, line: line(in: whole, at: place)), place >= NSMaxRange(item.mark) else { return nil }
        let words = whole.substring(with: NSRange(location: NSMaxRange(item.mark), length: NSMaxRange(item.line) - NSMaxRange(item.mark)))
        if words.trimmingCharacters(in: .whitespaces).isEmpty { return Edit(range: item.line, text: "") }
        return Edit(range: NSRange(location: place, length: 0), text: "\n" + open)
    }

    /// Backspace right after a box removes the whole box. Nil anywhere else.
    static func deleteBackward(in text: String, at place: Int) -> Edit? {
        let whole = text as NSString
        guard let item = item(in: whole, line: line(in: whole, at: place)),
              place > item.mark.location, place <= NSMaxRange(item.mark) else { return nil }
        return Edit(range: item.mark, text: "")
    }

    // MARK: - Lines

    private static func item(in whole: NSString, line: NSRange) -> Item? {
        guard line.length >= markLength else { return nil }
        let mark = NSRange(location: line.location, length: markLength)
        switch whole.substring(with: mark) {
        case open: return Item(mark: mark, line: line, isDone: false)
        case done: return Item(mark: mark, line: line, isDone: true)
        default:   return nil
        }
    }

    private static func lines(of text: String) -> [NSRange] {
        var start = 0
        return text.components(separatedBy: "\n").map { line in
            let length = (line as NSString).length
            defer { start += length + 1 }
            return NSRange(location: start, length: length)
        }
    }

    /// The line at `place`, without its line break.
    private static func line(in whole: NSString, at place: Int) -> NSRange {
        covering(whole, NSRange(location: min(max(place, 0), whole.length), length: 0))
    }

    /// All lines that `range` touches, without the last line break.
    private static func covering(_ whole: NSString, _ range: NSRange) -> NSRange {
        let from = min(max(range.location, 0), whole.length)
        var to = min(max(NSMaxRange(range), from), whole.length)
        // A selection that ends just after a line break does not reach into the next line.
        if to > from, whole.substring(with: NSRange(location: to - 1, length: 1)) == "\n" { to -= 1 }
        let before = whole.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: from))
        let after = whole.range(of: "\n", options: [], range: NSRange(location: to, length: whole.length - to))
        let start = before.location == NSNotFound ? 0 : NSMaxRange(before)
        let end = after.location == NSNotFound ? whole.length : after.location
        return NSRange(location: start, length: max(0, end - start))
    }
}
