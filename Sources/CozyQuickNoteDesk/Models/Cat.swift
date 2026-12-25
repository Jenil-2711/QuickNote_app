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

/// Where the house hangs, and the way between it and the desk. Points of the room picture, counted from the top.
enum CatPlace {
    /// On the only piece of wall beside the window, so that it never covers the view.
    static let house = CGRect(x: 152, y: 838, width: 236, height: 164.5)
    static let step = CGRect(x: 298, y: 1086, width: 96, height: 33.5)
    static let bell = CGRect(x: 183, y: 998, width: 32, height: 37.8)
    /// The sign on the house for its name.
    static let sign = CGRect(x: 180, y: 917.5, width: 56, height: 19)
    /// The light switches make room for it.
    static let switches = CGRect(x: 14, y: 862, width: 126, height: 78)

    /// As a fraction of the room, like everything in RoomLayout.
    static func part(_ area: CGRect) -> CGRect {
        let room = RoomLayout.imageSize
        return CGRect(x: area.minX / room.width, y: area.minY / room.height, width: area.width / room.width, height: area.height / room.height)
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

    /// One part of the way.
    struct Leg: Equatable {
        var from: Spot
        var to: Spot
        var jumps: Bool

        var length: CGFloat { hypot(to.x - from.x, to.y - from.y) }
        /// A calm walk; smaller steps where it looks smaller.
        var seconds: Double { jumps ? 0.75 : max(0.35, Double(length / (230 * (from.size + to.size) / 2 / 0.67))) }

        func spot(at share: Double) -> Spot {
            let t = CGFloat(min(max(share, 0), 1))
            func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * t }
            // Up and over in a jump: highest a little above the higher end.
            let lift = jumps ? 4 * t * (1 - t) * (24 + abs(to.y - from.y) * 0.18) : 0
            return Spot(x: between(from.x, to.x), y: between(from.y, to.y) - lift, size: between(from.size, to.size))
        }
    }

    static let wayOut: [Leg] = [Leg(from: door, to: onStep, jumps: true), Leg(from: onStep, to: landing, jumps: true),
                                Leg(from: landing, to: turn, jumps: false), Leg(from: turn, to: desk, jumps: false)]
    static let wayHome: [Leg] = wayOut.reversed().map { Leg(from: $0.to, to: $0.from, jumps: $0.jumps) }

    static func seconds(_ way: [Leg]) -> Double { way.reduce(0) { $0 + $1.seconds } }

    /// Where it is after some seconds, and whether it is in the air.
    static func spot(on way: [Leg], after seconds: Double) -> (spot: Spot, jumps: Bool) {
        var left = max(0, seconds)
        for leg in way {
            if left <= leg.seconds { return (leg.spot(at: left / leg.seconds), leg.jumps) }
            left -= leg.seconds
        }
        return (way.last?.to ?? desk, false)
    }
}
