import Foundation
import CoreGraphics

/// Where the things on the desk stand, and which of them are put away.
/// Places are fractions (0...1) of the room image.
struct DeskLayout: Codable, Equatable {
    /// The middle of an item's foot. Only items that were moved are listed.
    private(set) var feet: [String: CGPoint] = [:]
    private(set) var putAway: Set<String> = []
    /// The colour of the kitten's cushion; nil when there is no kitten, and then no cushion either. It belongs to
    /// the kitten and is not saved here.
    var cushion: CushionColor?

    private enum CodingKeys: String, CodingKey { case feet, putAway }

    static let standard = DeskLayout()

    func isPutAway(_ item: DeskItem) -> Bool { putAway.contains(item.rawValue) }

    func frame(of item: DeskItem) -> CGRect {
        let usual = RoomLayout.frame(of: item)
        guard let foot = feet[item.rawValue] else { return usual }
        // Checked again here, so that even a damaged or older saved layout can never cover the board.
        return Self.allowed(CGRect(x: foot.x - usual.width / 2, y: foot.y - usual.height, width: usual.width, height: usual.height))
    }

    /// The items on the desk, farthest back first, so that nearer things are drawn in front.
    var visible: [(item: DeskItem, frame: CGRect)] {
        existing.filter { !isPutAway($0) }
            .map { ($0, frame(of: $0)) }
            .sorted { ($0.1.maxY, $0.0.rawValue) < ($1.1.maxY, $1.0.rawValue) }
    }

    var away: [DeskItem] { existing.filter(isPutAway) }

    private var existing: [DeskItem] { DeskItem.allCases.filter { $0 != .cushion || cushion != nil } }

    /// Moves an item by fractions of the room, to the nearest place where it may stand.
    mutating func move(_ item: DeskItem, dx: CGFloat, dy: CGFloat) {
        let frame = Self.allowed(frame(of: item).offsetBy(dx: dx, dy: dy))
        feet[item.rawValue] = CGPoint(x: frame.midX, y: frame.maxY)
    }

    mutating func putAway(_ item: DeskItem) { putAway.insert(item.rawValue) }
    mutating func bringBack(_ item: DeskItem) { putAway.remove(item.rawValue) }

    // MARK: - Where things may stand

    /// The foot stays on the desk, high enough to be seen in every shape of window.
    private static let lowest: CGFloat = 0.965
    private static var highest: CGFloat { CGFloat(RoomLayout.deskTop) + 0.02 }
    /// The board with its wooden frame.
    private static var board: CGRect { RoomLayout.board.insetBy(dx: -0.0135, dy: 0) }

    /// The nearest place where an item stands on the desk, inside the room, and does not cover the board.
    static func allowed(_ frame: CGRect) -> CGRect {
        let half = frame.width / 2
        let x = min(max(frame.midX.isFinite ? frame.midX : 0.5, half), 1 - half)
        let y = min(max(frame.maxY.isFinite ? frame.maxY : lowest, highest), lowest)

        func at(_ x: CGFloat, _ y: CGFloat) -> CGRect {
            CGRect(x: x - half, y: y - frame.height, width: frame.width, height: frame.height)
        }
        func isFree(_ place: CGRect) -> Bool {
            place.minY >= board.maxY || place.maxX <= board.minX || place.minX >= board.maxX
        }
        if isFree(at(x, y)) { return at(x, y) }

        // In front of the board: nearer to us, so that it ends below the board, or beside it.
        var choices: [CGRect] = []
        if board.maxY + frame.height <= lowest { choices.append(at(x, board.maxY + frame.height)) }
        if frame.width <= board.minX { choices.append(at(board.minX - half, y)) }
        if frame.width <= 1 - board.maxX { choices.append(at(board.maxX + half, y)) }
        func distance(_ place: CGRect) -> CGFloat { hypot((place.midX - x) * RoomLayout.imageSize.width, (place.maxY - y) * RoomLayout.imageSize.height) }
        return choices.min { distance($0) < distance($1) } ?? at(x, lowest)
    }
}
