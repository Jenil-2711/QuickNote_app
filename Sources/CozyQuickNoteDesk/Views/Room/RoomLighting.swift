import SwiftUI

/// A light colour as red, green and blue from 0 to 1.
struct LightColor: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double

    var color: Color { Color(red: red, green: green, blue: blue) }
    var cgColor: CGColor { CGColor(srgbRed: red, green: green, blue: blue, alpha: 1) }

    /// Brightness as the eye sees it, 0 to 1.
    var brightness: Double { 0.21 * red + 0.72 * green + 0.07 * blue }

    func mixed(with other: LightColor, _ amount: Double) -> LightColor {
        LightColor(red: red + (other.red - red) * amount,
                   green: green + (other.green - green) * amount,
                   blue: blue + (other.blue - blue) * amount)
    }

    /// A full, slightly soft colour from the colour wheel; any number works for `hue`.
    static func wheel(_ hue: Double) -> LightColor {
        func channel(_ offset: Double) -> Double {
            let h = (hue + offset) - (hue + offset).rounded(.down)
            return 0.2 + 0.8 * min(max(abs(h * 6 - 3) - 1, 0), 1)
        }
        return LightColor(red: channel(0), green: channel(2.0 / 3), blue: channel(1.0 / 3))
    }

    /// This colour seen in the given light.
    func lit(by light: LightColor) -> LightColor {
        LightColor(red: red * light.red, green: green * light.green, blue: blue * light.blue)
    }

    static let sage = LightColor(red: 0.31, green: 0.42, blue: 0.27)
    static let terracotta = LightColor(red: 0.62, green: 0.29, blue: 0.19)
    static let cream = LightColor(red: 0.96, green: 0.92, blue: 0.84)
    static let ink = LightColor(red: 0.23, green: 0.15, blue: 0.09)
    /// The outline of a selected note: seen on cork, by day and by night.
    static let selection = LightColor(red: 0.62, green: 0.86, blue: 0.52)
    static let link = LightColor(red: 0.05, green: 0.20, blue: 0.52)
    static let white = LightColor(red: 1, green: 1, blue: 1)
    static let warmWhite = LightColor(red: 1.00, green: 0.86, blue: 0.58)
    static let lampGlow = LightColor(red: 1.00, green: 0.80, blue: 0.52)

    static let presets: [(name: String, color: LightColor)] = [
        ("Warm white", warmWhite),
        ("Cool white", LightColor(red: 0.92, green: 0.95, blue: 1.00)),
        ("Red", LightColor(red: 1.00, green: 0.24, blue: 0.20)),
        ("Orange", LightColor(red: 1.00, green: 0.55, blue: 0.18)),
        ("Green", LightColor(red: 0.35, green: 1.00, blue: 0.42)),
        ("Teal", LightColor(red: 0.25, green: 0.95, blue: 0.90)),
        ("Blue", LightColor(red: 0.35, green: 0.48, blue: 1.00)),
        ("Purple", LightColor(red: 0.68, green: 0.40, blue: 1.00)),
        ("Pink", LightColor(red: 1.00, green: 0.38, blue: 0.68))
    ]
}

/// The light that comes in from outside, by the hour.
enum Daylight {
    static let day = LightColor(red: 0.92, green: 0.90, blue: 0.86)
    static let night = LightColor(red: 0.30, green: 0.33, blue: 0.48)

    static let sunset = LightColor(red: 0.85, green: 0.65, blue: 0.52)

    private static let hours: [(hour: Double, light: LightColor)] = [
        (0, night),
        (5, night),
        (6.5, LightColor(red: 0.74, green: 0.60, blue: 0.60)),       // dawn
        (8.5, day),
        (16.5, day),
        (18.5, sunset),
        (20.5, night),
        (24, night)
    ]

    /// Changes smoothly through the day. `hour` runs from 0 to 24, with minutes as a fraction.
    static func light(atHour hour: Double) -> LightColor {
        let h = min(max(hour, 0), 24)
        for (before, after) in zip(hours, hours.dropFirst()) where h <= after.hour {
            return before.light.mixed(with: after.light, (h - before.hour) / (after.hour - before.hour))
        }
        return night
    }

    static func light(at date: Date, calendar: Calendar = .current) -> LightColor {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return light(atHour: Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60)
    }

    /// The light on the notes. They darken with the room but always stay lighter than the board
    /// around them; the lamp and the string of lights add a little of their own colour.
    static func tone(in light: LightColor, lamp: Double, bulbs: Double, bulbsColor: LightColor) -> LightColor {
        func channel(_ part: KeyPath<LightColor, Double>) -> Double {
            let share = min(light[keyPath: part] / day[keyPath: part], 1)
            let added = 0.05 * lamp * LightColor.lampGlow[keyPath: part] + 0.08 * bulbs * bulbsColor[keyPath: part]
            return min(1 - 0.6 * (1 - share) + added, 1)
        }
        return LightColor(red: channel(\.red), green: channel(\.green), blue: channel(\.blue))
    }

    /// About how light it is on the desk, for its things while they are separate pieces.
    static func onDesk(in light: LightColor, lamp: Double, bulbs: Double, bulbsColor: LightColor) -> LightColor {
        let strength = lampStrength(in: light)
        func channel(_ part: KeyPath<LightColor, Double>) -> Double {
            let added = 0.25 * lamp * LightColor.lampGlow[keyPath: part] + 0.22 * bulbs * bulbsColor[keyPath: part]
            return min(0.92 * light[keyPath: part] + strength * added, 1)
        }
        return LightColor(red: channel(\.red), green: channel(\.green), blue: channel(\.blue))
    }

    /// The ink on the notes in that light: it darkens faster than the paper, so words stay clear.
    static func ink(in tone: LightColor) -> LightColor {
        LightColor.ink.lit(by: tone).lit(by: tone).lit(by: tone)
    }

    /// A link on a note, darkening the same way.
    static func link(in tone: LightColor) -> LightColor {
        LightColor.link.lit(by: tone).lit(by: tone).lit(by: tone)
    }

    /// How much a panel or window is shaded, 0 to 0.3. More would make small text faint.
    static func shade(in tone: LightColor) -> Double {
        min(max(0, 1 - tone.brightness), 0.3)
    }
    static let shadeColor = LightColor(red: 0.05, green: 0.06, blue: 0.14)

    /// Lamps look weaker in daylight: 1 in the dark, about half at noon.
    static func lampStrength(in light: LightColor) -> Double {
        1 - 0.55 * light.brightness
    }
}

/// What decides how light it is in the room.
enum RoomTime: String, CaseIterable, Identifiable {
    case clock, day, sunset, night, system
    var id: String { rawValue }

    var label: String {
        switch self {
        case .clock:  return "Follow the time"
        case .day:    return "Always day"
        case .sunset: return "Always sunset"
        case .night:  return "Always night"
        case .system: return "Match macOS light or dark"
        }
    }

    func light(at date: Date, systemIsDark: Bool, calendar: Calendar = .current) -> LightColor {
        switch self {
        case .clock:  return Daylight.light(at: date, calendar: calendar)
        case .day:    return Daylight.day
        case .sunset: return Daylight.sunset
        case .night:  return Daylight.night
        case .system: return systemIsDark ? Daylight.night : Daylight.day
        }
    }
}

/// How the string of lights behaves.
enum LightMode: String, CaseIterable, Identifiable {
    /// `blink` is the soft one, named before `flash` existed; the names are saved, so they stay.
    case twinkle, steady, blink, flash, chase, flow
    var id: String { rawValue }

    var label: String {
        switch self {
        case .twinkle: return "Twinkle"
        case .steady:  return "Steady"
        case .blink:   return "Slow blink"
        case .flash:   return "Blink"
        case .chase:   return "Chase"
        case .flow:    return "Colour flow"
        }
    }

    var usesSpeed: Bool { self != .steady }

    /// The light in the whole room goes up and down, not only the bulbs.
    var dimsRoom: Bool { self == .blink || self == .flash }

    /// How much of the string's light falls on the room. While the lights chase, most bulbs are out:
    /// the wall behind them darkens too, or it would hide the movement.
    var roomShare: Double { self == .chase ? 0.4 : 1 }

    /// Never more than three flashes a second: faster can harm people who are sensitive to it.
    static let shortestFlash = 1.0 / 3

    /// Seconds for one round, from slow (speed 0) to quick (speed 1). A slow blink takes at least
    /// 2.5 seconds; even the quickest blink stays well below three flashes a second.
    func period(speed: Double) -> Double {
        let s = min(max(speed, 0), 1)
        switch self {
        case .twinkle: return 7 - 4.5 * s
        case .steady:  return 1
        case .blink:   return 9 - 6.5 * s
        case .flash:   return max(3 - 2.3 * s, Self.shortestFlash)
        case .chase:   return 4 - 2.8 * s
        case .flow:    return 90 - 75 * s
        }
    }
}

/// Everything you can switch in the room. Remembered between launches.
@MainActor
final class RoomLighting: ObservableObject {
    static let shared = RoomLighting()

    @Published var lampOn: Bool { didSet { defaults.set(lampOn, forKey: key("room.lampOn")) } }
    @Published var lampLevel: Double { didSet { defaults.set(lampLevel, forKey: key("room.lampLevel")) } }
    /// Keeps the name the old "Twinkling fairy lights" switch was saved under.
    @Published var lightsOn: Bool { didSet { defaults.set(lightsOn, forKey: key("showDecorations")) } }
    @Published var lightsLevel: Double { didSet { defaults.set(lightsLevel, forKey: key("room.lightsLevel")) } }
    @Published var lightsColor: LightColor {
        didSet { defaults.set(try? JSONEncoder().encode(lightsColor), forKey: key("room.lightsColor")) }
    }
    @Published var lightsMode: LightMode { didSet { defaults.set(lightsMode.rawValue, forKey: key("room.lightsMode")) } }
    @Published var lightsSpeed: Double { didSet { defaults.set(lightsSpeed, forKey: key("room.lightsSpeed")) } }
    @Published var time: RoomTime { didSet { defaults.set(time.rawValue, forKey: key("room.time")) } }
    /// The remote's panel is open.
    @Published var showRemote = false

    static let levels = 0.1...1.0

    private let defaults: UserDefaults
    /// Each room has its own light.
    private var room: UUID
    private func key(_ name: String) -> String { RoomKeys.key(name, room) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let room = RoomKeys.shown(in: defaults), saved = Saved(defaults, room)
        self.room = room
        (lampOn, lampLevel, lightsOn, lightsLevel) = (saved.lampOn, saved.lampLevel, saved.lightsOn, saved.lightsLevel)
        (lightsColor, lightsMode, lightsSpeed, time) = (saved.lightsColor, saved.lightsMode, saved.lightsSpeed, saved.time)
    }

    func enter(_ new: UUID) {
        guard new != room else { return }
        room = new
        showRemote = false
        lookAgain()
    }

    /// The settings of this room were changed on another Mac.
    func lookAgain() {
        let saved = Saved(defaults, room)
        (lampOn, lampLevel, lightsOn, lightsLevel) = (saved.lampOn, saved.lampLevel, saved.lightsOn, saved.lightsLevel)
        (lightsColor, lightsMode, lightsSpeed, time) = (saved.lightsColor, saved.lightsMode, saved.lightsSpeed, saved.time)
    }

    private struct Saved {
        let lampOn: Bool, lampLevel: Double, lightsOn: Bool, lightsLevel: Double
        let lightsColor: LightColor, lightsMode: LightMode, lightsSpeed: Double, time: RoomTime

        init(_ defaults: UserDefaults, _ room: UUID) {
            func key(_ name: String) -> String { RoomKeys.key(name, room) }
            func number(_ name: String, _ fallback: Double, in range: ClosedRange<Double>) -> Double {
                guard let saved = defaults.object(forKey: key(name)) as? Double else { return fallback }
                return min(max(saved, range.lowerBound), range.upperBound)
            }
            lampOn = defaults.object(forKey: key("room.lampOn")) as? Bool ?? true
            lampLevel = number("room.lampLevel", 0.8, in: 0.1...1.0)
            lightsOn = defaults.object(forKey: key("showDecorations")) as? Bool ?? true
            lightsLevel = number("room.lightsLevel", 0.8, in: 0.1...1.0)
            lightsColor = defaults.data(forKey: key("room.lightsColor")).flatMap { try? JSONDecoder().decode(LightColor.self, from: $0) } ?? .warmWhite
            lightsMode = LightMode(rawValue: defaults.string(forKey: key("room.lightsMode")) ?? "") ?? .twinkle
            lightsSpeed = number("room.lightsSpeed", 0.4, in: 0...1)
            time = RoomTime(rawValue: defaults.string(forKey: key("room.time")) ?? "") ?? .clock
        }
    }
}
