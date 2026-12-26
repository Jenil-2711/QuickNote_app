import Foundation
import CoreGraphics

/// The kitten you chose. Nil in the app means that you did not want one.
struct Cat: Codable, Equatable {
    enum Coat: String, Codable, CaseIterable, Identifiable {
        case cream, ginger, silver, snow, siamese, black, calico, tabby
        var id: String { rawValue }
        var label: String {
            switch self {
            case .cream:   return "Cream"
            case .ginger:  return "Ginger"
            case .silver:  return "Silver"
            case .snow:    return "Snow white"
            case .siamese: return "Siamese"
            case .black:   return "Black"
            case .calico:  return "Calico"
            case .tabby:   return "Brown tabby"
            }
        }
    }

    enum Bow: String, Codable, CaseIterable, Identifiable {
        case none, pink, red, orange, green, blue, lilac
        var id: String { rawValue }
        var label: String { self == .none ? "No bow" : rawValue.capitalized }
        /// The picture of the bow is white and is multiplied by this.
        var color: LightColor? {
            switch self {
            case .none:   return nil
            case .pink:   return LightColor(red: 0.98, green: 0.70, blue: 0.77)
            case .red:    return LightColor(red: 0.86, green: 0.30, blue: 0.30)
            case .orange: return LightColor(red: 0.95, green: 0.60, blue: 0.34)
            case .green:  return LightColor(red: 0.52, green: 0.68, blue: 0.48)
            case .blue:   return LightColor(red: 0.60, green: 0.74, blue: 0.91)
            case .lilac:  return LightColor(red: 0.76, green: 0.64, blue: 0.89)
            }
        }
    }

    var coat: Coat
    var bow: Bow
    private(set) var name: String
    /// Kittens from before there was a cushion have none here; it is pink then.
    private var cushionColor: CushionColor?
    var cushion: CushionColor {
        get { cushionColor ?? .pink }
        set { cushionColor = newValue }
    }

    static let longestName = 12
    static let usualName = "Mochi"

    init(coat: Coat = .cream, bow: Bow = .pink, name: String = "") {
        self.coat = coat
        self.bow = bow
        self.name = Self.tidy(name)
    }

    mutating func rename(_ new: String) { name = Self.tidy(new) }

    /// Short enough for the sign on the house, and never empty.
    static func tidy(_ name: String) -> String {
        let words = name.components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.controlCharacters)).filter { !$0.isEmpty }
        let short = String(words.joined(separator: " ").prefix(longestName)).trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? usualName : short
    }
}

/// The colours of the cushion on the desk. Its picture is nearly white and is multiplied by this.
enum CushionColor: String, Codable, CaseIterable, Identifiable {
    case pink, green, blue, cream, grey
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var light: LightColor {
        switch self {
        case .pink:  return LightColor(red: 0.94, green: 0.64, blue: 0.59)
        case .green: return LightColor(red: 0.63, green: 0.75, blue: 0.55)
        case .blue:  return LightColor(red: 0.55, green: 0.68, blue: 0.82)
        case .cream: return LightColor(red: 1.00, green: 0.94, blue: 0.79)
        case .grey:  return LightColor(red: 0.69, green: 0.67, blue: 0.66)
        }
    }
}

/// Where the kitten can be.
enum CatSeat: String {
    case home, desk, cushion, ledge
}

/// It meows once in every five or six times you pet it.
struct CatMood: Equatable {
    private var left: Int

    init(first: Int = Int.random(in: 5...6)) { left = first }

    /// True when it meows this time.
    mutating func pet(next: Int = Int.random(in: 5...6)) -> Bool {
        left -= 1
        guard left <= 0 else { return false }
        left = next
        return true
    }
}

/// Where the things of the kitten are, and the ways between them. Points of the room picture, counted from the top.
enum CatPlace {
    /// On the only piece of wall beside the window, so that it never covers the view.
    static let house = CGRect(x: 152, y: 838, width: 236, height: 164.5)
    static let step = CGRect(x: 298, y: 1086, width: 96, height: 33.5)
    static let bell = CGRect(x: 183, y: 998, width: 32, height: 37.8)
    /// The sign on the house for its name.
    static let sign = CGRect(x: 180, y: 917.5, width: 56, height: 19)
    /// The light switches make room for it.
    static let switches = CGRect(x: 14, y: 862, width: 126, height: 78)

    /// Where the cushion lies until you move it.
    static let cushion = CGRect(x: 160, y: 1328, width: 330, height: 119)
    /// Opposite the house, in the free piece of window beside the board, and the step on the way up.
    static let ledge = CGRect(x: 1856, y: 890, width: 250, height: 40)
    static let ledgeStep = CGRect(x: 1962, y: 1092, width: 88, height: 30.7)

    /// What is painted into the room when there is a kitten.
    static let furniture = [("cat_step", step), ("cat_house", house), ("cat_ledge", ledge), ("cat_step", ledgeStep)]

    /// As a fraction of the room, like everything in RoomLayout.
    static func part(_ area: CGRect) -> CGRect {
        let room = RoomLayout.imageSize
        return CGRect(x: area.minX / room.width, y: area.minY / room.height, width: area.width / room.width, height: area.height / room.height)
    }

    /// The other way round: an area of the room in points of its picture.
    static func inRoom(_ part: CGRect) -> CGRect {
        let room = RoomLayout.imageSize
        return CGRect(x: part.minX * room.width, y: part.minY * room.height, width: part.width * room.width, height: part.height * room.height)
    }

    /// The feet of the kitten, and its size: points of the room for one pixel of its picture.
    struct Spot: Equatable {
        var x: CGFloat
        var y: CGFloat
        var size: CGFloat
    }

    static let door = Spot(x: 292, y: 985, size: 0.36)
    static let onStep = Spot(x: 345, y: 1092, size: 0.44)
    static let landing = Spot(x: 446, y: 1300, size: 0.60)
    static let turn = Spot(x: 560, y: 1398, size: 0.67)
    static let desk = Spot(x: 1120, y: 1396, size: 0.67)
    static let belowLedge = Spot(x: 1890, y: 1410, size: 0.67)
    static let onLedgeStep = Spot(x: 2004, y: 1097, size: 0.60)
    static let atWindow = Spot(x: 1938, y: 896, size: 0.62)

    /// In the hollow of the cushion, wherever it lies.
    static func on(_ cushion: CGRect) -> Spot { Spot(x: cushion.midX, y: cushion.maxY - cushion.height * 0.36, size: 0.67) }

    /// On the desk beside the cushion, on the side of `x`, unless there is no room.
    static func beside(_ cushion: CGRect, towards x: CGFloat) -> Spot {
        let left = cushion.minX - 45, right = cushion.maxX + 45
        let isRight = (x >= cushion.midX && right < RoomLayout.imageSize.width - 70) || left < 70
        return Spot(x: isRight ? right : left, y: min(cushion.maxY - 4, 1460), size: 0.67)
    }

    /// One part of the way.
    struct Leg: Equatable {
        var from: Spot
        var to: Spot
        var jumps: Bool

        /// The pictures of its walk look to the left.
        var goesRight: Bool { to.x > from.x }

        var length: CGFloat { hypot(to.x - from.x, to.y - from.y) }
        /// A calm walk, with smaller steps where it looks smaller; a longer jump takes longer.
        var seconds: Double { jumps ? max(0.75, Double(length / 330)) : max(0.35, Double(length / (230 * (from.size + to.size) / 2 / 0.67))) }

        func spot(at share: Double) -> Spot {
            let t = CGFloat(min(max(share, 0), 1))
            func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * t }
            // Up and over in a jump: highest a little above the higher end.
            let lift = jumps ? 4 * t * (1 - t) * (24 + abs(to.y - from.y) * 0.18) : 0
            return Spot(x: between(from.x, to.x), y: between(from.y, to.y) - lift, size: between(from.size, to.size))
        }
    }

    /// The way from one seat to another: down to the desk, across it, and up again.
    static func way(from start: CatSeat, to end: CatSeat, cushion: CGRect = cushion) -> [Leg] {
        guard start != end else { return [] }
        /// From a seat down to the desk, one jump after another; the last place is on the desk.
        func down(_ seat: CatSeat, towards x: CGFloat) -> [Spot] {
            switch seat {
            case .home:    return [door, onStep, landing]
            case .desk:    return [desk]
            case .cushion: return [on(cushion), beside(cushion, towards: x)]
            case .ledge:   return [atWindow, onLedgeStep, belowLedge]
            }
        }
        func middle(_ seat: CatSeat) -> CGFloat {
            switch seat {
            case .home: return landing.x
            case .desk: return desk.x
            case .cushion: return cushion.midX
            case .ledge: return belowLedge.x
            }
        }
        let first = down(start, towards: middle(end)), last = Array(down(end, towards: middle(start)).reversed())
        var legs = zip(first, first.dropFirst()).map { Leg(from: $0, to: $1, jumps: true) }
        // Between its house and the right side it walks along the front of the desk.
        var floor = [first[first.count - 1], last[0]]
        if floor.contains(landing), max(floor[0].x, floor[1].x) > turn.x { floor.insert(turn, at: 1) }
        legs += zip(floor, floor.dropFirst()).filter { $0 != $1 }.map { Leg(from: $0, to: $1, jumps: false) }
        legs += zip(last, last.dropFirst()).map { Leg(from: $0, to: $1, jumps: true) }
        return legs
    }

    static func seconds(_ way: [Leg]) -> Double { way.reduce(0) { $0 + $1.seconds } }

    /// Where it is after some seconds, and whether it goes to the right.
    static func spot(on way: [Leg], after seconds: Double) -> (spot: Spot, goesRight: Bool) {
        var left = max(0, seconds)
        for leg in way {
            if left <= leg.seconds { return (leg.spot(at: left / leg.seconds), leg.goesRight) }
            left -= leg.seconds
        }
        return (way.last?.to ?? desk, way.last?.goesRight ?? false)
    }
}
