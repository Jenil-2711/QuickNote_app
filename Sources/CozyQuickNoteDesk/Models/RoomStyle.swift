import Foundation

/// The rooms you can choose. Everything stands in the same place in each of them (RoomLayout), so all controls fit.
/// The names are saved, so they stay.
enum RoomStyle: String, CaseIterable, Identifiable {
    case study, studio

    var id: String { rawValue }

    var label: String {
        switch self {
        case .study:  return "Study"
        case .studio: return "Night studio"
        }
    }

    var hint: String {
        switch self {
        case .study:  return "Warm wood, ivy and a string of bulbs."
        case .studio: return "Dark slats, black oak and hidden light strips. They take the colour of the light remote."
        }
    }

    /// Resources/<prefix>room.jpg and so on; what a room does not have, it takes from the first one.
    var prefix: String { self == .study ? "" : rawValue + "_" }

    /// Names under which a picture may be found, the best one first.
    func names(_ picture: String, _ season: Season?) -> [String] {
        let inSeason = season.map { "season_\($0.rawValue)_\(picture)" }
        let own = [inSeason, picture].compactMap { $0 }
        return self == .study ? own : own.map { prefix + $0 } + [picture]
    }

    // MARK: - Light

    /// A string of bulbs, or strips behind the shelves.
    var hasBulbs: Bool { self == .study }

    /// The pictures of the studio are painted lighter, and all its light is taken back by this. So much light comes
    /// together there that one colour would reach its limit before the others, and warm light would turn green.
    var exposure: Double { hasBulbs ? 1 : 1 / 1.4 }

    /// The studio is darker at night.
    func daylight(_ light: LightColor) -> LightColor {
        guard !hasBulbs else { return light }
        let share = min(1, light.brightness / 0.90), dim = 0.80 + 0.20 * share
        return LightColor(red: light.red * dim, green: light.green * dim, blue: light.blue * dim * (0.85 + 0.15 * share))
    }

    /// Light strips have stronger colours than small bulbs.
    func lights(_ color: LightColor) -> LightColor {
        guard !hasBulbs else { return color }
        return LightColor(red: pow(color.red, 2.2), green: pow(color.green, 2.2), blue: pow(color.blue, 2.2))
    }

    var lampShare: Double { hasBulbs ? 1 : 0.65 }
    var lightsShare: Double { hasBulbs ? 1 : 1.3 }
    /// The strips also light the board and the notes, more than a string of small bulbs does.
    var boardShare: Double { hasBulbs ? 1 : 1.3 }
    var notesShare: Double { hasBulbs ? 1 : 3.4 }

    /// Single bulbs can twinkle and chase; a strip can only change as a whole.
    var modes: [LightMode] { hasBulbs ? LightMode.allCases : [.steady, .blink, .flash, .flow] }
    func mode(_ chosen: LightMode) -> LightMode { modes.contains(chosen) ? chosen : .steady }

    var lightsName: String { hasBulbs ? "String of lights" : "Light strips" }
}
