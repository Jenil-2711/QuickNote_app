import Foundation

/// Simple formatting inside the text of a note: **bold**, _italic_, "- " for a bullet, and web links.
/// Like the boxes of a checklist, it is all part of the text, so the notes file keeps its format.
///
/// Places in the text are counted the way text views count them (UTF-16).
enum NoteMarkup {
    enum Style: CaseIterable {
        case bold, italic
        var mark: String { self == .bold ? "**" : "_" }
        fileprivate var length: Int { mark.count }
    }

    struct Span: Equatable {
        var style: Style
        /// Everything, with the marks.
        var whole: NSRange
        /// The words between the marks.
        var words: NSRange

        var opening: NSRange { NSRange(location: whole.location, length: words.location - whole.location) }
        var closing: NSRange { NSRange(location: NSMaxRange(words), length: NSMaxRange(whole) - NSMaxRange(words)) }
    }

    struct Link: Equatable {
        var range: NSRange
        var url: URL
    }

    struct Bullet: Equatable {
        var mark: NSRange
        var line: NSRange
    }

    static let bulletMark = "- "

    // MARK: - Reading

    /// A mark counts only at the edge of a word, so snake_case, 2*3*4 and lines of stars stay as they are.
    private static let patterns: [(Style, NSRegularExpression)] = [
        (.bold, regex(#"(?<![*\p{L}\p{N}])\*\*(?=[^\s*])(.+?)(?<=[^\s*])\*\*(?![*\p{L}\p{N}])"#)),
        (.italic, regex(#"(?<![_\p{L}\p{N}])_(?=[^\s_])(.+?)(?<=[^\s_])_(?![_\p{L}\p{N}])"#))
    ]
    private static let linkPattern = regex(#"(?<![\p{L}\p{N}@/.])(?:https?://|www\.)[^\s<>"]+"#, [.caseInsensitive])
    private static let bulletPattern = regex(#"^- (?=.*$)"#, [.anchorsMatchLines])

    private static func regex(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
        // The patterns are fixed and covered by tests, so this cannot fail at run time.
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    static func spans(in text: String) -> [Span] {
        let all = NSRange(location: 0, length: (text as NSString).length)
        let links = links(in: text)
        return patterns.flatMap { style, pattern in
            pattern.matches(in: text, range: all).map { Span(style: style, whole: $0.range, words: $0.range(at: 1)) }
        }
        .filter { span in
            // Not inside an address, where these signs mean something else.
            !links.contains { NSIntersectionRange($0.range, span.opening).length > 0 || NSIntersectionRange($0.range, span.closing).length > 0 }
        }
        .sorted { $0.whole.location < $1.whole.location }
    }

    /// Web addresses only (http and https), never anything that could open a file or start a program.
    static func links(in text: String) -> [Link] {
        let whole = text as NSString
        return linkPattern.matches(in: text, range: NSRange(location: 0, length: whole.length)).compactMap { match in
            var address = whole.substring(with: match.range)
            // Punctuation after an address, and formatting around it, belongs to the sentence.
            while let last = address.last, ".,;:!?'*_".contains(last)
                    || (last == ")" && address.filter({ $0 == ")" }).count > address.filter({ $0 == "(" }).count) {
                address.removeLast()
            }
            let full = address.lowercased().hasPrefix("www.") ? "https://" + address : address
            guard let url = URL(string: full), let host = url.host, host.contains("."), !host.hasSuffix(".") else { return nil }
            return Link(range: NSRange(location: match.range.location, length: (address as NSString).length), url: url)
        }
    }

    static func link(in text: String, at place: Int) -> URL? {
        links(in: text).first { NSLocationInRange(place, $0.range) }?.url
    }

    static func bullets(in text: String) -> [Bullet] {
        let whole = text as NSString
        return bulletPattern.matches(in: text, range: NSRange(location: 0, length: whole.length)).map { match in
            let after = whole.range(of: "\n", options: [], range: NSRange(location: match.range.location, length: whole.length - match.range.location))
            let end = after.location == NSNotFound ? whole.length : after.location
            return Bullet(mark: match.range, line: NSRange(location: match.range.location, length: end - match.range.location))
        }
    }

    /// The words without the marks, for places that show a note as plain text.
    static func plain(_ text: String) -> String {
        var marks = spans(in: text).flatMap { [$0.opening, $0.closing] }.map { ($0, "") }
        marks += bullets(in: text).map { ($0.mark, "• ") }
        let result = NSMutableString(string: text)
        for (range, replacement) in marks.sorted(by: { $0.0.location > $1.0.location }) {
            result.replaceCharacters(in: range, with: replacement)
        }
        return result as String
    }

    // MARK: - Editing

    /// Adds a style to the selected words, or takes it away when they have it already. Without a selection it
    /// uses the word at the cursor; with no word there, it makes an empty pair of marks to write in.
    /// Returns the change and what should be selected after it.
    static func toggle(_ style: Style, in text: String, selection: NSRange) -> (edit: Checklist.Edit, selection: NSRange) {
        let whole = text as NSString
        let from = min(max(selection.location, 0), whole.length)
        var chosen = NSRange(location: from, length: min(max(selection.length, 0), whole.length - from))
        if whole.length > 0 {                     // never cut through an emoji
            if chosen.length > 0 {
                chosen = whole.rangeOfComposedCharacterSequences(for: chosen)
            } else if from < whole.length {
                chosen.location = whole.rangeOfComposedCharacterSequence(at: from).location
            }
        }

        // Already in this style: take the marks away.
        if let span = spans(in: text).first(where: {
            $0.style == style && $0.whole.location <= chosen.location && NSMaxRange($0.whole) >= NSMaxRange(chosen)
        }) {
            let words = whole.substring(with: span.words)
            return (Checklist.Edit(range: span.whole, text: words),
                    NSRange(location: span.whole.location, length: span.words.length))
        }

        let area = wholeWords(whole, chosen)
        guard area.length > 0 else {
            return (Checklist.Edit(range: NSRange(location: chosen.location, length: 0), text: style.mark + style.mark),
                    NSRange(location: chosen.location + style.length, length: 0))
        }

        // Each line gets its own marks, after its box or bullet, because a style never runs over a line break.
        let inner = spans(in: text).filter { $0.style == style }
        let start = area.location
        var lineStart = start
        let lines = whole.substring(with: area).components(separatedBy: "\n").map { line -> String in
            let length = (line as NSString).length
            defer { lineStart += length + 1 }
            // Remove marks of the same style that are already in this line, so they do not pile up.
            let clean = NSMutableString(string: line)
            for mark in inner.flatMap({ [$0.opening, $0.closing] }).sorted(by: { $0.location > $1.location })
            where mark.location >= lineStart && NSMaxRange(mark) <= lineStart + length {
                clean.deleteCharacters(in: NSRange(location: mark.location - lineStart, length: mark.length))
            }
            return wrap(clean as String, in: style, atLineStart: lineStart == 0 || whole.substring(with: NSRange(location: lineStart - 1, length: 1)) == "\n")
        }
        let result = lines.joined(separator: "\n")
        let single = lines.count == 1
        return (Checklist.Edit(range: area, text: result),
                single ? NSRange(location: start + style.length, length: max(0, (result as NSString).length - 2 * style.length))
                       : NSRange(location: start, length: (result as NSString).length))
    }

    /// What Return does in a list of bullets: the next bullet, or the end of the list on an empty one.
    static func newLine(in text: String, at place: Int) -> Checklist.Edit? {
        guard let bullet = bullets(in: text).first(where: { place >= NSMaxRange($0.mark) && place <= NSMaxRange($0.line) }) else { return nil }
        let words = (text as NSString).substring(with: NSRange(location: NSMaxRange(bullet.mark), length: bullet.line.length - bullet.mark.length))
        if words.trimmingCharacters(in: .whitespaces).isEmpty { return Checklist.Edit(range: bullet.line, text: "") }
        return Checklist.Edit(range: NSRange(location: place, length: 0), text: "\n" + bulletMark)
    }

    // MARK: - Helpers

    private static func wrap(_ line: String, in style: Style, atLineStart: Bool) -> String {
        var head = ""
        var words = line
        if atLineStart {
            for mark in [Checklist.open, Checklist.done, bulletMark] where words.hasPrefix(mark) {
                head = mark
                words = String(words.dropFirst(mark.count))
                break
            }
        }
        let trimmed = words.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let range = words.range(of: trimmed) else { return line }
        return head + words[..<range.lowerBound] + style.mark + trimmed + style.mark + words[range.upperBound...]
    }

    /// Grows a selection to whole words and leaves out spaces and line breaks at its ends.
    private static func wholeWords(_ whole: NSString, _ range: NSRange) -> NSRange {
        let letters = CharacterSet.alphanumerics
        func isWord(_ place: Int) -> Bool {
            guard place >= 0, place < whole.length else { return false }
            let character = whole.substring(with: whole.rangeOfComposedCharacterSequence(at: place))
            return character.unicodeScalars.contains { letters.contains($0) }
        }
        func isSpace(_ place: Int) -> Bool {
            whole.substring(with: NSRange(location: place, length: 1)).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        var start = range.location
        var end = NSMaxRange(range)
        if range.length > 0 {
            while start < end, isSpace(start) { start += 1 }
            while end > start, isSpace(end - 1) { end -= 1 }
            if start == end { return NSRange(location: range.location, length: 0) }
        }
        if range.length == 0 || isWord(start) { while isWord(start - 1) { start -= 1 } }
        if range.length == 0 || isWord(end - 1) { while isWord(end) { end += 1 } }
        return NSRange(location: start, length: end - start)
    }
}

extension Note {
    /// The note as it reads, without formatting marks.
    var plainText: String { NoteMarkup.plain(text) }
}
