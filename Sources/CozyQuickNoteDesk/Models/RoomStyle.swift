import Foundation
import CoreGraphics

/// The rooms you can choose. Everything stands in the same place in each of them (RoomLayout), so all controls fit.
/// The names are saved, so they stay.
enum RoomStyle: String, CaseIterable, Identifiable {
    case study, studio, highrise, library, train, attic, cafe

    var id: String { rawValue }

    var label: String {
        switch self {
        case .study:  return "Study"
        case .studio: return "Night studio"
        case .highrise: return "High-rise"
        case .library: return "Old library"
        case .train: return "Night train"
        case .attic: return "Attic"
        case .cafe: return "Café corner"
        }
    }

    var hint: String {
        switch self {
        case .study:  return "Warm wood, ivy and a string of bulbs."
        case .studio: return "Dark slats, black oak and hidden light strips. They take the colour of the light remote."
        case .highrise: return "Steel, pale stone and a window from floor to ceiling, with a whole city far below."
        case .library: return "Books up to the ceiling, mahogany and brass lights, as quiet as it sounds."
        case .train: return "Polished wood, brass and red curtains, with the land outside your window."
        case .attic: return "Sloping beams, a small round window and a string of lights below the roof."
        case .cafe: return "Brick, a green window with an awning, and three hanging lamps above your table."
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
    /// The attic has bulbs too, but its string is one light, like a strip.
    var hasBulbs: Bool { self == .study }

    /// How a room with light strips behaves; the first room is the measure for all others.
    private struct Light {
        /// The pictures are painted lighter, and all light is taken back by this. So much light comes together
        /// that one colour would reach its limit before the others, and warm light would turn green.
        var exposure = 1.0
        /// How much of the daylight is left at night, and how much of its blue.
        var night = 1.0, nightBlue = 1.0
        /// Light strips have stronger colours than small bulbs.
        var depth = 1.0
        /// The strips also light the board and the notes, more than a string of small bulbs does.
        var lamp = 1.0, lights = 1.0, board = 1.0, notes = 1.0
    }

    private var light: Light {
        switch self {
        case .study:    return Light()
        case .studio:   return Light(exposure: 1 / 1.4, night: 0.80, nightBlue: 0.85, depth: 2.2, lamp: 0.65, lights: 1.3, board: 1.3, notes: 3.4)
        case .highrise: return Light(exposure: 1 / 1.25, nightBlue: 0.90, depth: 1.6, lamp: 0.65, lights: 1.0, board: 1.2, notes: 3.0)
        case .library:  return Light(exposure: 1 / 1.25, night: 0.90, nightBlue: 0.80, depth: 1.4, lamp: 0.65, lights: 1.0, board: 1.2, notes: 3.0)
        case .train:    return Light(exposure: 1 / 1.25, night: 0.90, nightBlue: 0.85, depth: 1.4, lamp: 0.65, lights: 1.0, board: 1.2, notes: 3.0)
        case .attic, .cafe: return Light(exposure: 1 / 1.25, night: 0.90, nightBlue: 0.85, depth: 1.4, lamp: 0.65, lights: 1.0, board: 1.2, notes: 3.0)
        }
    }

    var exposure: Double { light.exposure }
    var lampShare: Double { light.lamp }
    var lightsShare: Double { light.lights }
    var boardShare: Double { light.board }
    var notesShare: Double { light.notes }

    func daylight(_ color: LightColor) -> LightColor {
        guard !hasBulbs else { return color }
        let share = min(1, color.brightness / 0.90), dim = light.night + (1 - light.night) * share
        return LightColor(red: color.red * dim, green: color.green * dim, blue: color.blue * dim * (light.nightBlue + (1 - light.nightBlue) * share))
    }

    func lights(_ color: LightColor) -> LightColor {
        guard !hasBulbs else { return color }
        return LightColor(red: pow(color.red, light.depth), green: pow(color.green, light.depth), blue: pow(color.blue, light.depth))
    }

    /// Beside a bright window, lamps and strips hardly show: 1 at night, about half at noon. Without this, all
    /// lights together with the evening sun would reach the limit.
    func lampsLeft(in daylight: LightColor) -> Double {
        hasBulbs ? 1 : 1 - 0.62 * min(max((daylight.brightness - Daylight.night.brightness) / (Daylight.day.brightness - Daylight.night.brightness), 0), 1)
    }

    /// Single bulbs can twinkle and chase; a strip can only change as a whole.
    var modes: [LightMode] { hasBulbs ? LightMode.allCases : [.steady, .blink, .flash, .flow] }
    func mode(_ chosen: LightMode) -> LightMode { modes.contains(chosen) ? chosen : .steady }

    var lightsName: String {
        switch self {
        case .study, .attic:     return "String of lights"
        case .studio, .highrise: return "Light strips"
        case .library:           return "Brass lights"
        case .train:             return "Wall lamps"
        case .cafe:              return "Hanging lamps"
        }
    }

    /// The light on one thing that is not part of the picture of the room, such as the kitten.
    func onDesk(in daylight: LightColor, lamp: Double, bulbs: Double, bulbsColor: LightColor) -> LightColor {
        let left = lampsLeft(in: daylight)
        return Daylight.onDesk(in: self.daylight(daylight), lamp: lamp * left, bulbs: bulbs * lightsShare * left, bulbsColor: lights(bulbsColor))
    }

    /// The same for a thing that is painted lighter, or stands among such things.
    func onDeskExposed(in daylight: LightColor, lamp: Double, bulbs: Double, bulbsColor: LightColor) -> LightColor {
        onDesk(in: daylight, lamp: lamp, bulbs: bulbs, bulbsColor: bulbsColor).lit(by: LightColor(red: exposure, green: exposure, blue: exposure))
    }

    /// The plate with the switches is dark where the wall behind it is.
    var hasDarkWall: Bool { self != .study && self != .highrise }

    /// Only rooms with ivy change with the season.
    var hasSeasons: Bool { self == .study || self == .studio }

    // MARK: - Window

    /// Where you can look out, as fractions of the picture of the room.
    var glass: CGRect {
        func part(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
            CGRect(x: x0 / 2400, y: y0 / 1500, width: (x1 - x0) / 2400, height: (y1 - y0) / 1500)
        }
        switch self {
        case .study, .studio, .highrise: return part(0, 0, 2400, 1165)
        case .library:                   return part(418, 34, 1982, 1165)
        case .train:                     return part(522, 114, 1880, 1090)
        case .attic:                     return part(994, 62, 1406, 474)
        case .cafe:                      return part(440, 84, 1960, 1106)
        }
    }

    /// The room's own wall.
    var wallName: String {
        switch self {
        case .study:    return WindowView.wall.label
        case .studio:   return "Dark slats"
        case .highrise: return "Concrete"
        case .library:  return "Bookshelves"
        case .train:    return "Blind down"
        case .attic:    return "Shutters closed"
        case .cafe:     return "Curtain drawn"
        }
    }

    /// What this room is made for: it begins with this view, and you can change it.
    var usualView: WindowView {
        switch self {
        case .highrise:                 return .skyline
        case .train:                    return .hills
        case .attic:                    return .mountains
        case .cafe:                     return .street
        case .study, .studio, .library: return .wall
        }
    }
}
