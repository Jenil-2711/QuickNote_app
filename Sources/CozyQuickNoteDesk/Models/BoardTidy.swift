import Foundation
import CoreGraphics

/// What decides the order of the notes when the board is tidied.
enum TidyOrder: String, CaseIterable, Identifiable {
    case color, date, importance
    var id: String { rawValue }

    var label: String {
        switch self {
        case .color:      return "By colour"
        case .date:       return "By date, newest first"
        case .importance: return "By importance"
        }
    }

    /// Always the same result for the same notes, so tidying twice changes nothing.
    func sorted(_ notes: [Note]) -> [Note] {
        func newer(_ a: Note, _ b: Note) -> Bool {
            a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id.uuidString < b.id.uuidString
        }
        let colors = NoteColor.allCases
        return notes.sorted { a, b in
            switch self {
            case .date:
                return newer(a, b)
            case .importance:
                return a.isImportant != b.isImportant ? a.isImportant : newer(a, b)
            case .color:
                let (x, y) = (colors.firstIndex(of: a.color) ?? 0, colors.firstIndex(of: b.color) ?? 0)
                return x != y ? x < y : newer(a, b)
            }
        }
    }
}

/// Arranges any number of notes of any size on a board of any size, so that nothing covers anything else.
///
/// Two ways are tried: neat rows in the given order, and columns that pair large notes with small ones. If
/// neither fits, all notes are drawn a little smaller, together, and only as much as needed.
enum BoardTidy {
    struct Arrangement: Equatable {
        /// The middle of each note, as fractions (0...1) of the board.
        var places: [CGPoint]
        /// How large the notes are drawn: 1 is their usual size.
        var zoom: CGFloat
    }

    /// Smaller than this, words can hardly be read. Only a board that is too full even then has overlaps.
    static let smallestZoom: CGFloat = 0.4
    /// Sizes are tried in whole steps of 2%, so that rounding can never add up.
    private static let steps = 50
    /// Rows keep the order better than columns, so they may cost this much size.
    private static let worthOfOrder: CGFloat = 0.06

    /// - Parameter shapes: the room each note takes at its usual size, measured from its middle, in points,
    ///   with its button bar and its tilt.
    static func arrange(_ shapes: [CGRect], on board: CGSize) -> Arrangement {
        guard !shapes.isEmpty, board.width > 0, board.height > 0 else { return Arrangement(places: [], zoom: 1) }
        let wide = 0.035 * board.height, narrow = 0.012 * board.height

        func boxes(_ zoom: CGFloat) -> [CGRect] { shapes.map { $0.scaled(by: zoom) } }

        // The usual size with comfortable spaces, if possible.
        let comfortable = rows(of: shapes.map(\.size), on: board, gap: wide)
        if comfortable.squeeze <= 1 { return Arrangement(places: place(shapes, in: comfortable.rows, on: board, gap: wide), zoom: 1) }

        // Notes that together cover more than the board cannot fit: no need to try such sizes.
        let area = shapes.reduce(CGFloat(0)) { $0 + $1.width * $1.height }
        let largest = min(1, (board.width * board.height / max(area, 1)).squareRoot())

        var columnsFit: Arrangement?
        for number in stride(from: steps, through: Int((smallestZoom * CGFloat(steps)).rounded()), by: -1) {
            let zoom = CGFloat(number) / CGFloat(steps)
            guard zoom <= largest + 0.02 else { continue }
            let boxes = boxes(zoom)
            let found = rows(of: boxes.map(\.size), on: board, gap: narrow)
            if found.squeeze <= 1 { return Arrangement(places: place(boxes, in: found.rows, on: board, gap: narrow), zoom: zoom) }
            if columnsFit == nil, let columns = columns(of: boxes.map(\.size), on: board, gap: narrow) {
                columnsFit = Arrangement(places: place(boxes, inColumns: columns, on: board, gap: narrow), zoom: zoom)
            }
            if let columnsFit, columnsFit.zoom - zoom >= worthOfOrder - 0.001 { return columnsFit }
        }
        if let columnsFit { return columnsFit }

        // Far too many notes: the smallest size, overlapping evenly.
        let smallest = boxes(smallestZoom)
        return Arrangement(places: place(smallest, in: rows(of: smallest.map(\.size), on: board, gap: narrow).rows, on: board, gap: narrow),
                           zoom: smallestZoom)
    }

    /// Tries every number of rows and keeps the one that needs the least squeezing (1 or less: all fit).
    private static func rows(of sizes: [CGSize], on board: CGSize, gap: CGFloat) -> (rows: [Range<Int>], squeeze: CGFloat) {
        let room = CGSize(width: board.width - 2 * gap, height: board.height - 2 * gap)
        var best: (rows: [Range<Int>], squeeze: CGFloat) = ([0..<sizes.count], .infinity)
        for count in 1...sizes.count {
            let rows = split(sizes.map { $0.width + gap }, into: count)
            let width = rows.map { row in sizes[row].reduce(-gap) { $0 + $1.width + gap } }.max() ?? 0
            let height = rows.reduce(-gap) { $0 + tallest(sizes[$1]) + gap }
            let squeeze = max(width / room.width, height / room.height)
            if squeeze < best.squeeze - 0.001 { best = (rows, squeeze) }
            if height > room.height * max(1, best.squeeze) { break }          // more rows only make it worse
        }
        return best
    }

    /// Fills columns with the tallest notes first, each into the column where it adds the least width.
    /// Nil when the notes do not fit without overlapping.
    private static func columns(of sizes: [CGSize], on board: CGSize, gap: CGFloat) -> [[Int]]? {
        let room = CGSize(width: board.width - 2 * gap, height: board.height - 2 * gap)
        let tallestFirst = sizes.indices.sorted { sizes[$0].height != sizes[$1].height ? sizes[$0].height > sizes[$1].height : $0 < $1 }
        for count in 1...sizes.count {
            var columns = Array(repeating: [Int](), count: count)
            var width = Array(repeating: CGFloat(0), count: count)
            var height = Array(repeating: -gap, count: count)
            var fits = true
            for note in tallestFirst {
                let size = sizes[note]
                func cost(_ column: Int) -> (CGFloat, Int) {
                    (max(0, size.width - width[column]), columns[column].map { abs($0 - note) }.min() ?? 0)
                }
                let open = columns.indices.filter { height[$0] + gap + size.height <= room.height + 0.01 }
                guard let best = open.min(by: { cost($0) < cost($1) }) else { fits = false; break }
                columns[best].append(note)
                width[best] = max(width[best], size.width)
                height[best] += gap + size.height
            }
            guard fits, width.reduce(-gap, { $0 + $1 + gap }) <= room.width + 0.01 else { continue }
            func middle(_ column: [Int]) -> Double { Double(column.reduce(0, +)) / Double(max(column.count, 1)) }
            return columns.filter { !$0.isEmpty }.map { $0.sorted() }.sorted { middle($0) < middle($1) }
        }
        return nil
    }

    private static func place(_ boxes: [CGRect], inColumns columns: [[Int]], on board: CGSize, gap: CGFloat) -> [CGPoint] {
        let widths = columns.map { column in column.map { boxes[$0].width }.max() ?? 0 }
        let lefts = positions(of: widths, in: board.width - 2 * gap, gap: gap)
        var result = Array(repeating: CGPoint.zero, count: boxes.count)
        for (index, column) in columns.enumerated() {
            let tops = positions(of: column.map { boxes[$0].height }, in: board.height - 2 * gap, gap: gap)
            for (top, note) in zip(tops, column) {
                let box = boxes[note]
                result[note] = CGPoint(x: (gap + lefts[index] + (widths[index] - box.width) / 2 - box.minX) / board.width,
                                       y: (gap + top - box.minY) / board.height)
            }
        }
        return result
    }

    private static func place(_ boxes: [CGRect], in rows: [Range<Int>], on board: CGSize, gap: CGFloat) -> [CGPoint] {
        let sizes = boxes.map(\.size)
        let heights = rows.map { tallest(sizes[$0]) }
        let tops = positions(of: heights, in: board.height - 2 * gap, gap: gap)
        var result: [CGPoint] = []
        for (index, row) in rows.enumerated() {
            let lefts = positions(of: sizes[row].map(\.width), in: board.width - 2 * gap, gap: gap)
            for (left, box) in zip(lefts, boxes[row]) {
                // The box is not centred on the middle of the note, so step back from its corner.
                result.append(CGPoint(x: (gap + left - box.minX) / board.width,
                                      y: (gap + tops[index] + (heights[index] - box.height) / 2 - box.minY) / board.height))
            }
        }
        return result
    }

    private static func tallest(_ sizes: ArraySlice<CGSize>) -> CGFloat { sizes.map(\.height).max() ?? 0 }

    /// Where each piece starts along a line: spread out a little when there is room (never more than three
    /// gaps apart) and centred, or overlapping evenly when there is not.
    private static func positions(of lengths: [CGFloat], in room: CGFloat, gap: CGFloat) -> [CGFloat] {
        let total = lengths.reduce(0, +)
        let spaces = CGFloat(lengths.count - 1)
        let space = spaces > 0 ? min((room - total) / spaces, 3 * gap) : 0
        var place = max(0, (room - total - space * spaces) / 2)
        return lengths.map { length in
            defer { place += length + space }
            return min(max(place, 0), max(0, room - length))
        }
    }

    /// Cuts a line of widths into `count` rows, in order, so that the widest row is as narrow as possible.
    private static func split(_ widths: [CGFloat], into count: Int) -> [Range<Int>] {
        let n = widths.count
        var sums: [CGFloat] = [0]
        for width in widths { sums.append(sums[sums.count - 1] + width) }
        // widest[r][i]: the best widest row when the first i notes stand in r rows
        var widest = Array(repeating: Array(repeating: CGFloat.infinity, count: n + 1), count: count + 1)
        var cut = Array(repeating: Array(repeating: 0, count: n + 1), count: count + 1)
        widest[0][0] = 0
        for r in 1...count where r <= n {
            for i in r...n {
                for start in (r - 1)..<i {
                    let value = max(widest[r - 1][start], sums[i] - sums[start])
                    if value < widest[r][i] { widest[r][i] = value; cut[r][i] = start }
                }
            }
        }
        var rows: [Range<Int>] = []
        var end = n
        for r in stride(from: count, to: 0, by: -1) {
            rows.append(cut[r][end]..<end)
            end = cut[r][end]
        }
        return rows.reversed()
    }
}

extension CGRect {
    /// Larger or smaller around the origin.
    func scaled(by factor: CGFloat) -> CGRect {
        CGRect(x: minX * factor, y: minY * factor, width: width * factor, height: height * factor)
    }
}
