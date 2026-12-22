import SwiftUI

/// A light colour as red, green and blue from 0 to 1.
struct LightColor: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double

    var color: Color { Color(red: red, green: green, blue: blue) }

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

    private static let hours: [(hour: Double, light: LightColor)] = [
        (0, night),
        (5, night),
        (6.5, LightColor(red: 0.74, green: 0.60, blue: 0.60)),       // dawn
        (8.5, day),
        (16.5, day),
        (18.5, LightColor(red: 0.86, green: 0.62, blue: 0.46)),      // sunset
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

    /// Lamps look weaker in daylight: 1 in the dark, about half at noon.
    static func lampStrength(in light: LightColor) -> Double {
        1 - 0.55 * light.brightness
    }
}

/// What decides how light it is in the room.
enum RoomTime: String, CaseIterable, Identifiable {
    case clock, day, night, system
    var id: String { rawValue }

    var label: String {
        switch self {
        case .clock:  return "Follow the time"
        case .day:    return "Always day"
        case .night:  return "Always night"
        case .system: return "Match macOS light or dark"
        }
    }

    func light(at date: Date, systemIsDark: Bool, calendar: Calendar = .current) -> LightColor {
        switch self {
        case .clock:  return Daylight.light(at: date, calendar: calendar)
        case .day:    return Daylight.day
        case .night:  return Daylight.night
        case .system: return systemIsDark ? Daylight.night : Daylight.day
        }
    }
}

/// How the string of lights behaves.
enum LightMode: String, CaseIterable, Identifiable {
    case twinkle, steady, blink, flow
    var id: String { rawValue }

    var label: String {
        switch self {
        case .twinkle: return "Twinkle"
        case .steady:  return "Steady"
        case .blink:   return "Slow blink"
        case .flow:    return "Colour flow"
        }
    }

    var usesSpeed: Bool { self != .steady }
    /// True when the light in the whole room changes, not only the bulbs.
    var changesRoom: Bool { self == .blink || self == .flow }

    /// Seconds for one round, from slow (speed 0) to quick (speed 1). A blink never takes less than
    /// 2.5 seconds: slow enough to be restful, and far from anything that flashes.
    func period(speed: Double) -> Double {
        let s = min(max(speed, 0), 1)
        switch self {
        case .twinkle: return 7 - 4.5 * s
        case .steady:  return 1
        case .blink:   return 9 - 6.5 * s
        case .flow:    return 90 - 75 * s
        }
    }

    /// Brightness of the light in the room, 0 to 1.
    func roomLevel(time: Double, speed: Double) -> Double {
        guard self == .blink else { return 1 }
        return 0.58 + 0.42 * sin(time / period(speed: speed) * 2 * .pi)
    }

    /// Brightness of one bulb, 0 to 1. Twinkling bulbs each keep their own pace.
    func bulbLevel(_ index: Int, time: Double, speed: Double) -> Double {
        guard self == .twinkle else { return roomLevel(time: time, speed: speed) }
        let pace = 1 + Double(index % 5) * 0.2
        return 0.6 + 0.4 * sin(time / period(speed: speed) * 2 * .pi * pace + Double(index) * 1.7)
    }

    /// The colour now. `offset` (0 to 1) lets neighbouring bulbs run a little ahead.
    func color(_ chosen: LightColor, time: Double, speed: Double, offset: Double = 0) -> LightColor {
        self == .flow ? .wheel(time / period(speed: speed) + offset) : chosen
    }
}

/// Everything you can switch in the room. Remembered between launches.
@MainActor
final class RoomLighting: ObservableObject {
    static let shared = RoomLighting()

    @Published var lampOn: Bool { didSet { defaults.set(lampOn, forKey: "room.lampOn") } }
    @Published var lampLevel: Double { didSet { defaults.set(lampLevel, forKey: "room.lampLevel") } }
    /// Keeps the name the old "Twinkling fairy lights" switch was saved under.
    @Published var lightsOn: Bool { didSet { defaults.set(lightsOn, forKey: "showDecorations") } }
    @Published var lightsLevel: Double { didSet { defaults.set(lightsLevel, forKey: "room.lightsLevel") } }
    @Published var lightsColor: LightColor {
        didSet { defaults.set(try? JSONEncoder().encode(lightsColor), forKey: "room.lightsColor") }
    }
    @Published var lightsMode: LightMode { didSet { defaults.set(lightsMode.rawValue, forKey: "room.lightsMode") } }
    @Published var lightsSpeed: Double { didSet { defaults.set(lightsSpeed, forKey: "room.lightsSpeed") } }
    @Published var time: RoomTime { didSet { defaults.set(time.rawValue, forKey: "room.time") } }
    /// The remote's panel is open.
    @Published var showRemote = false

    static let levels = 0.1...1.0

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func number(_ key: String, _ fallback: Double, in range: ClosedRange<Double>) -> Double {
            guard let saved = defaults.object(forKey: key) as? Double else { return fallback }
            return min(max(saved, range.lowerBound), range.upperBound)
        }
        lampOn = defaults.object(forKey: "room.lampOn") as? Bool ?? true
        lampLevel = number("room.lampLevel", 0.8, in: Self.levels)
        lightsOn = defaults.object(forKey: "showDecorations") as? Bool ?? true
        lightsLevel = number("room.lightsLevel", 0.8, in: Self.levels)
        lightsColor = defaults.data(forKey: "room.lightsColor")
            .flatMap { try? JSONDecoder().decode(LightColor.self, from: $0) } ?? .warmWhite
        lightsMode = LightMode(rawValue: defaults.string(forKey: "room.lightsMode") ?? "") ?? .twinkle
        lightsSpeed = number("room.lightsSpeed", 0.4, in: 0...1)
        time = RoomTime(rawValue: defaults.string(forKey: "room.time") ?? "") ?? .clock
    }
}
