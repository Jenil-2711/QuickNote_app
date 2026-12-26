import AppKit

/// How much bigger than its resting size a note must be so that its text fits without scrolling.
///
/// The whole note is scaled evenly (picture, stickers, writing area), so the artwork is never
/// stretched. The text keeps its size, so a bigger note simply has room for more lines.
enum NoteGrowth {
    private static var cache: [String: CGFloat] = [:]

    /// - Parameters:
    ///   - picture: the shape of the picture on the note, which takes room from the words
    ///   - side: the note's resting size (the square the artwork is drawn in)
    ///   - maxScale: the largest allowed growth; beyond it the text scrolls
    /// - Returns: 1 when the text already fits, otherwise the smallest scale (in steps of 0.05) that fits.
    static func scale(text: String, design: NoteDesign, picture: Double? = nil, side: CGFloat, fontSize: CGFloat, maxScale: CGFloat) -> CGFloat {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Short notes never need to grow; skip the measuring.
        let least = picture == nil ? 1 : max(1, min(NotePicture.growth, maxScale))
        guard maxScale > least, trimmed.count > 24 || trimmed.contains("\n") || (picture != nil && !trimmed.isEmpty) else { return least }

        let key = "\(design.rawValue)|\(picture ?? 0)|\(Int(side))|\(Int(fontSize))|\(Int(maxScale * 100))|\(text)"
        if let known = cache[key] { return known }

        let font = font(size: fontSize)
        let area = design.places(aspect: picture, hasWords: true).words
        var result = maxScale
        var candidate = least
        while candidate <= maxScale + 0.001 {
            let width = area.width * side * candidate - 14      // the text box keeps a little padding
            let height = area.height * side * candidate - 8
            if textHeight(text, font: font, width: width) * 1.06 <= height {
                result = candidate
                break
            }
            candidate += 0.05
        }

        if cache.count > 600 { cache.removeAll() }
        cache[key] = result
        return result
    }

    /// The size of the words on a note that is only read: as large as its paper has room for.
    ///
    /// - Parameters:
    ///   - side: the note as it is drawn now
    ///   - smallest: the size that belongs to the paper; the words fit at this size, or scroll
    ///   - largest: never larger than this
    static func readingSize(text: String, design: NoteDesign, picture: Double? = nil, side: CGFloat, smallest: CGFloat, largest: CGFloat) -> CGFloat {
        guard largest > smallest else { return smallest }
        let key = "read|\(design.rawValue)|\(picture ?? 0)|\(Int(side * 10))|\(Int(smallest * 100))|\(Int(largest * 100))|\(text)"
        if let known = cache[key] { return known }

        let area = design.places(aspect: picture, hasWords: true).words
        let width = area.width * side - 14, height = area.height * side - 8
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let longest = words.max { $0.count < $1.count } ?? ""
        var result = smallest
        var size = largest
        while size > smallest {
            let font = font(size: size)
            // No word may be broken in two, and all lines must be seen.
            if (longest as NSString).size(withAttributes: [.font: font]).width * 1.06 <= width,
               textHeight(text, font: font, width: width) * 1.06 <= height {
                result = size
                break
            }
            size -= 0.5
        }

        if cache.count > 600 { cache.removeAll() }
        cache[key] = result
        return result
    }

    // MARK: - Measuring

    /// The handwriting on the notes, also used to draw it.
    static func font(size: CGFloat) -> NSFont {
        NSFont(name: "Noteworthy-Light", size: size)
            ?? NSFont(name: "Noteworthy", size: size)
            ?? NSFont.systemFont(ofSize: size)
    }

    static func boldFont(size: CGFloat) -> NSFont {
        NSFont(name: "Noteworthy-Bold", size: size) ?? NSFont.boldSystemFont(ofSize: size)
    }

    private static func textHeight(_ text: String, font: NSFont, width: CGFloat) -> CGFloat {
        // A trailing new line still takes a line of space.
        let measured = text.hasSuffix("\n") ? text + " " : text
        let attributed = NSAttributedString(string: measured, attributes: [.font: font])
        let box = attributed.boundingRect(
            with: NSSize(width: max(20, width), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return ceil(box.height)
    }
}

extension NoteMetrics {
    /// Grows with its text, so long thoughts stay readable instead of scrolling inside a small note: up to
    /// about twice its size, but never taller than most of the board.
    static func side(of note: Note, on board: CGSize, fontSize: CGFloat) -> CGFloat {
        let resting = restingSide(of: note, on: board)
        let most = min(2.2, max(1, (board.height * 0.88 - controlsHeight) / resting))
        return resting * NoteGrowth.scale(text: note.text, design: note.design, picture: note.picture?.aspect, side: resting, fontSize: fontSize, maxScale: most)
    }
}
