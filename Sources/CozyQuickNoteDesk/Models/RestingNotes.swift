import Foundation
import CoreGraphics

/// While the board rests, its notes grow into the free cork around them, so that they stay easy to read.
/// They may move a little to make room, and never cover each other more than you arranged them to.
/// This is only how they are shown: their saved places and sizes do not change.
enum RestingNotes {
    struct Item: Equatable {
        var id: UUID
        /// The paper around the middle of the note, as large as it would be without growing.
        var paper: CGRect
        var middle: CGPoint
        /// How much it may grow: up to its usual size.
        var most: CGFloat
    }

    struct Spot: Equatable {
        var growth: CGFloat = 1
        var shift: CGSize = .zero

        /// The same spot on a board drawn at another size.
        func moved(by factor: CGFloat) -> Spot {
            Spot(growth: growth, shift: CGSize(width: shift.width * factor, height: shift.height * factor))
        }
    }

    /// Kept free between two notes, and between a note and the wooden frame.
    static let gap: CGFloat = 6

    static func arrange(_ items: [Item], on board: CGSize) -> [UUID: Spot] {
        guard !items.isEmpty, board.width > 0, board.height > 0 else { return [:] }
        let start = items.map(\.middle)

        // Notes you laid over each other may stay that way.
        var together = Set<Int>()
        for i in items.indices {
            for j in items.indices where j > i && overlap(paper(items[i], 1, start[i]), paper(items[j], 1, start[j]), gap: 0) != nil {
                together.insert(i * items.count + j)
            }
        }

        // First all notes grow alike, as far as they can make room for each other…
        let limit = items.map(\.most).max() ?? 1
        var middles = start
        var growth = items.map { _ in CGFloat(1) }
        func attempt(_ size: CGFloat) -> Bool {
            let sizes = items.map { max(1, min(size, $0.most)) }
            guard let found = makeRoom(items, sizes, from: start, on: board, together: together) else { return false }
            middles = found
            growth = sizes
            return true
        }
        if limit > 1, !attempt(limit) {
            var low: CGFloat = 1, high = limit
            for _ in 0..<7 {
                let size = (low + high) / 2
                if attempt(size) { low = size } else { high = size }
            }
        }

        // …and then each one alone, into what is still free beside it.
        var growing = items.indices.filter { growth[$0] < items[$0].most }
        while !growing.isEmpty {
            growing = growing.filter { i in
                let size = min(growth[i] * 1.03, items[i].most)
                let middle = inside(items[i], size, middles[i], board)
                let place = paper(items[i], size, middle)
                guard fits(place, board) else { return false }
                for j in items.indices where j != i && !together.contains(min(i, j) * items.count + max(i, j)) {
                    if overlap(place, paper(items[j], growth[j], middles[j]), gap: gap) != nil { return false }
                }
                growth[i] = size
                middles[i] = middle
                return size < items[i].most
            }
        }

        var result: [UUID: Spot] = [:]
        for (i, item) in items.enumerated() {
            result[item.id] = Spot(growth: growth[i], shift: CGSize(width: middles[i].x - start[i].x, height: middles[i].y - start[i].y))
        }
        return result
    }

    /// Pushes notes of these sizes apart, or nil when there is not enough room.
    private static func makeRoom(_ items: [Item], _ sizes: [CGFloat], from start: [CGPoint], on board: CGSize, together: Set<Int>) -> [CGPoint]? {
        var middles = items.indices.map { inside(items[$0], sizes[$0], start[$0], board) }
        guard items.indices.allSatisfy({ fits(paper(items[$0], sizes[$0], middles[$0]), board) }) else { return nil }
        for _ in 0..<60 {
            var isFree = true
            for i in items.indices {
                for j in items.indices where j > i && !together.contains(i * items.count + j) {
                    let a = paper(items[i], sizes[i], middles[i]), b = paper(items[j], sizes[j], middles[j])
                    guard let push = overlap(a, b, gap: gap) else { continue }
                    isFree = false
                    if push.width < push.height {
                        let step = (push.width / 2 + 0.2) * (a.midX <= b.midX ? 1 : -1)
                        middles[i].x -= step
                        middles[j].x += step
                    } else {
                        let step = (push.height / 2 + 0.2) * (a.midY <= b.midY ? 1 : -1)
                        middles[i].y -= step
                        middles[j].y += step
                    }
                    middles[i] = inside(items[i], sizes[i], middles[i], board)
                    middles[j] = inside(items[j], sizes[j], middles[j], board)
                }
            }
            if isFree { return middles }
        }
        return nil
    }

    private static func paper(_ item: Item, _ size: CGFloat, _ middle: CGPoint) -> CGRect {
        CGRect(x: middle.x + item.paper.minX * size, y: middle.y + item.paper.minY * size,
               width: item.paper.width * size, height: item.paper.height * size)
    }

    /// How far two papers reach into each other, or nil.
    private static func overlap(_ a: CGRect, _ b: CGRect, gap: CGFloat) -> CGSize? {
        let x = min(a.maxX, b.maxX) - max(a.minX, b.minX) + gap
        let y = min(a.maxY, b.maxY) - max(a.minY, b.minY) + gap
        return x > 0.01 && y > 0.01 ? CGSize(width: x, height: y) : nil
    }

    private static func fits(_ paper: CGRect, _ board: CGSize) -> Bool {
        paper.width <= board.width - 2 * gap + 0.01 && paper.height <= board.height - 2 * gap + 0.01
    }

    /// The nearest middle for which the whole paper is on the cork.
    private static func inside(_ item: Item, _ size: CGFloat, _ middle: CGPoint, _ board: CGSize) -> CGPoint {
        let place = paper(item, size, middle)
        func move(_ low: CGFloat, _ high: CGFloat, _ end: CGFloat) -> CGFloat {
            if high - low > end - 2 * gap { return end / 2 - (low + high) / 2 }
            return low < gap ? gap - low : high > end - gap ? end - gap - high : 0
        }
        return CGPoint(x: middle.x + move(place.minX, place.maxX, board.width), y: middle.y + move(place.minY, place.maxY, board.height))
    }
}
