import Foundation
import CoreGraphics

/// The four sides of a note where yarn can be tied.
enum NoteSide: String, Codable, CaseIterable {
    case top, right, bottom, left

    /// The mouse takes hold of a point mostly beside the paper, so that the words next to the edge, and the
    /// buttons below the note, are clicked as always.
    static let grip: CGFloat = 10
    var gripShift: CGSize {
        switch self {
        case .top:    return CGSize(width: 0, height: -8)
        case .bottom: return CGSize(width: 0, height: 1.7)
        case .left:   return CGSize(width: -8, height: 0)
        case .right:  return CGSize(width: 8, height: 0)
        }
    }
}

/// A string of yarn between two notes.
struct Yarn: Identifiable, Codable, Equatable {
    struct End: Codable, Hashable {
        var note: UUID
        var side: NoteSide
    }
    var id = UUID()
    var from: End
    var to: End

    func isTied(to note: UUID) -> Bool { from.note == note || to.note == note }
    /// Whether both strings join the same two notes.
    func joinsSameNotes(as other: Yarn) -> Bool { Set([from.note, to.note]) == Set([other.from.note, other.to.note]) }
}

/// The wool of which all strings are made.
enum Wool: String, CaseIterable, Identifiable {
    case red, natural
    var id: String { rawValue }
    var label: String { self == .red ? "Red wool" : "Natural wool" }
    var light: LightColor {
        self == .red ? LightColor(red: 0.73, green: 0.17, blue: 0.18) : LightColor(red: 0.93, green: 0.84, blue: 0.68)
    }
}

/// How yarn hangs between two points; y runs downward.
struct YarnCurve: Equatable {
    var from: CGPoint
    var to: CGPoint
    var thickness: CGFloat

    private var length: CGFloat { hypot(to.x - from.x, to.y - from.y) }
    /// The point towards which it hangs.
    var control: CGPoint {
        let sag = min(length * 0.16, thickness * 13) + thickness * 0.9
        return CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2 + 2 * sag)
    }

    func point(_ t: CGFloat) -> CGPoint {
        let c = control, a = (1 - t) * (1 - t), b = 2 * t * (1 - t), d = t * t
        return CGPoint(x: a * from.x + b * c.x + d * to.x, y: a * from.y + b * c.y + d * to.y)
    }
    var middle: CGPoint { point(0.5) }

    /// Points along the string, close enough to draw it smoothly.
    func points(every step: CGFloat) -> [CGPoint] {
        let count = min(400, max(12, Int(length * 1.15 / max(1, step))))
        return (0...count).map { point(CGFloat($0) / CGFloat(count)) }
    }

    func distance(to place: CGPoint) -> CGFloat {
        let line = points(every: 8)
        return zip(line, line.dropFirst()).map { a, b in
            let dx = b.x - a.x, dy = b.y - a.y, square = dx * dx + dy * dy
            let t = square == 0 ? 0 : min(1, max(0, ((place.x - a.x) * dx + (place.y - a.y) * dy) / square))
            return hypot(place.x - a.x - t * dx, place.y - a.y - t * dy)
        }.min() ?? .infinity
    }

    /// Everything it covers, with its shadow and the tacks.
    var bounds: CGRect {
        let line = points(every: 8), xs = line.map(\.x), ys = line.map(\.y), room = thickness * 3
        guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return .zero }
        return CGRect(x: left - room, y: top - room, width: right - left + 2 * room, height: bottom - top + 2 * room)
    }
}

/// A note as it lies on the board: enough to find its paper and its four points.
struct NoteShape: Equatable {
    let id: UUID
    let design: NoteDesign
    let tilt: Double
    /// The middle of the note with its button bar.
    var middle: CGPoint
    /// The square in which the note is drawn, and the bar below it.
    let square: CGFloat
    let bar: CGFloat
    /// While the board moves, a note is drawn a little larger or smaller.
    var scale: CGFloat = 1
    var depth = 0.0

    func point(_ side: NoteSide) -> CGPoint {
        let paper = design.paperRect
        let x: CGFloat, y: CGFloat
        switch side {
        case .top:    (x, y) = (paper.midX, paper.minY)
        case .bottom: (x, y) = (paper.midX, paper.maxY)
        case .left:   (x, y) = (paper.minX, paper.midY)
        case .right:  (x, y) = (paper.maxX, paper.midY)
        }
        let dx = (x * square - square / 2) * scale, dy = (y * square - (square + bar) / 2) * scale
        let angle = CGFloat(tilt) * .pi / 180
        return CGPoint(x: middle.x + dx * cos(angle) - dy * sin(angle), y: middle.y + dx * sin(angle) + dy * cos(angle))
    }

    /// Whether a point is on the paper, or at most `margin` beside it.
    func contains(_ place: CGPoint, margin: CGFloat = 0) -> Bool {
        let angle = -CGFloat(tilt) * .pi / 180, dx = place.x - middle.x, dy = place.y - middle.y
        let x = (dx * cos(angle) - dy * sin(angle)) / scale + square / 2, y = (dx * sin(angle) + dy * cos(angle)) / scale + (square + bar) / 2
        let paper = design.paperRect
        return x >= paper.minX * square - margin && x <= paper.maxX * square + margin
            && y >= paper.minY * square - margin && y <= paper.maxY * square + margin
    }

    /// The point where yarn would be tied when it is let go at `place`.
    static func end(near place: CGPoint, in shapes: [NoteShape], except note: UUID, within reach: CGFloat) -> Yarn.End? {
        var best: (end: Yarn.End, distance: CGFloat)?
        for shape in shapes where shape.id != note {
            for side in NoteSide.allCases {
                let point = shape.point(side), distance = hypot(point.x - place.x, point.y - place.y)
                if distance <= reach && distance < best?.distance ?? .infinity { best = (Yarn.End(note: shape.id, side: side), distance) }
            }
        }
        return best?.end
    }
}
