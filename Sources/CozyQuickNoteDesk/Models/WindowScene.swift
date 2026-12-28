import Foundation
import CoreGraphics

/// What is behind the board: a wall, or a large window with a view. The names are saved, so they stay.
enum WindowView: String, CaseIterable, Identifiable {
    /// The cream wall.
    case wall
    case wood, hexagons, brick, stars
    /// A picture from your Mac, hung as the wall and lit like the room.
    case ownWall
    case sea, mountains, hills, city, skyline, street
    /// A picture from your Mac, seen through the window.
    case own

    var id: String { rawValue }

    var label: String {
        switch self {
        case .wall:      return "Cream"
        case .wood:      return "Dark wood"
        case .hexagons:  return "Hexagons"
        case .brick:     return "Brick"
        case .stars:     return "Stars"
        case .ownWall:   return "My picture"
        case .sea:       return "Sea"
        case .mountains: return "Mountains"
        case .hills:     return "Hills"
        case .city:      return "City"
        case .skyline:   return "Skyline"
        case .street:    return "Street"
        case .own:       return "My picture"
        }
    }

    /// Each room has a wall of its own.
    func label(in room: RoomStyle) -> String { self == .wall ? room.wallName : label }

    var icon: String {
        switch self {
        case .wall:      return "square"
        case .wood:      return "rectangle.split.3x1"
        case .hexagons:  return "hexagon"
        case .brick:     return "square.grid.3x2"
        case .stars:     return "sparkles"
        case .ownWall:   return "photo"
        case .sea:       return "sailboat"
        case .mountains: return "mountain.2"
        case .hills:     return "tree"
        case .city:      return "building.2"
        case .skyline:   return "building.2.crop.circle"
        case .street:    return "signpost.right"
        case .own:       return "photo"
        }
    }

    static let drawn: [WindowView] = [.sea, .mountains, .hills, .city, .skyline, .street]
    static let windows = drawn + [.own]
    static let walls: [WindowView] = [.wall, .wood, .hexagons, .brick, .stars, .ownWall]

    /// Weather and the light outside belong to a window only.
    var isWindow: Bool { Self.windows.contains(self) }
    var isOwn: Bool { self == .own || self == .ownWall }

    /// Resources/view_<this>_day.jpg and so on, made by scripts/generate_views.py; the skyline by generate_highrise.py, the street by generate_cafe.py.
    func picture(in weather: Weather) -> String { self == .hills && weather == .snow ? "hillsSnow" : rawValue }
}

/// The weather outside. You choose it; nothing is looked up.
enum Weather: String, CaseIterable, Identifiable {
    case clear, cloudy, rain, storm, snow, fog, autumn

    var id: String { rawValue }

    var label: String {
        switch self {
        case .clear:  return "Clear"
        case .cloudy: return "Cloudy"
        case .rain:   return "Rain"
        case .storm:  return "Storm"
        case .snow:   return "Snow"
        case .fog:    return "Fog"
        case .autumn: return "Autumn wind"
        }
    }

    var icon: String {
        switch self {
        case .clear:  return "sun.max"
        case .cloudy: return "cloud"
        case .rain:   return "cloud.rain"
        case .storm:  return "cloud.heavyrain"
        case .snow:   return "snowflake"
        case .fog:    return "cloud.fog"
        case .autumn: return "wind"
        }
    }

    /// A thin colour over the whole view.
    var veil: (color: LightColor, strength: Double) {
        switch self {
        case .clear:  return (.white, 0)
        case .cloudy: return (LightColor(red: 0.60, green: 0.65, blue: 0.70), 0.28)
        case .rain:   return (LightColor(red: 0.42, green: 0.48, blue: 0.54), 0.45)
        case .storm:  return (LightColor(red: 0.25, green: 0.28, blue: 0.34), 0.58)
        case .snow:   return (LightColor(red: 0.80, green: 0.84, blue: 0.88), 0.28)
        case .fog:    return (LightColor(red: 0.80, green: 0.83, blue: 0.83), 0.66)
        case .autumn: return (LightColor(red: 0.88, green: 0.70, blue: 0.50), 0.10)
        }
    }

    /// How thick the clouds are, 0 to 1. Only on a cloudy day do they drift.
    var clouds: Double {
        switch self {
        case .cloudy: return 0.75
        case .rain:   return 0.45
        case .storm:  return 0.60
        case .snow:   return 0.35
        default:      return 0
        }
    }

    /// Nothing at all moves in clear weather and in fog.
    var canMove: Bool { self != .clear && self != .fog }
}

/// How much of the sunset and of the night is seen outside, worked out from the light in the room, so that
/// both always agree. The rest is day.
struct Sky: Equatable {
    var sunset: Double
    var night: Double

    init(in light: LightColor) {
        func share(_ value: Double) -> Double { (min(max(value, 0), 1) * 50).rounded() / 50 }       // no new picture for a tiny change
        sunset = share((light.red / max(light.green, 0.01) - 1.03) / 0.18)
        night = share((0.62 - light.brightness) / (0.62 - Daylight.night.brightness))
    }

    /// A daytime colour as it looks at this hour.
    func dimmed(_ color: LightColor) -> LightColor {
        color.lit(by: LightColor.white.mixed(with: LightColor(red: 1, green: 0.84, blue: 0.76), sunset)
            .mixed(with: LightColor(red: 0.24, green: 0.27, blue: 0.40), night))
    }
}

/// Everything that decides how the view or the wall looks.
struct WindowLook: Equatable {
    var view: WindowView
    var weather: Weather
    /// The name of your picture in the app's folder of photos.
    var picture: String?
}

/// One moving sheet of rain, snow or leaves. It is made of tiles that repeat, so that it can fall for ever.
struct WeatherSheet: Equatable {
    enum Kind { case rain, snow, leaves, clouds }
    var kind: Kind
    /// How many drops, flakes or leaves are on one tile, and how large they are.
    var count: Int
    var size: CGFloat
    /// The tile in points of the room picture. The sheet falls by the height of one tile, again and again.
    var tile: CGSize
    /// Points of the room picture in a second.
    var speed: CGFloat
    /// The direction it falls, in degrees from straight down toward the right.
    var angle: CGFloat
    var opacity: Double

    var seconds: Double { Double((kind == .clouds ? tile.width : tile.height) / speed) }

    /// The size the sheet needs to cover an area of this size in every position, without the tile it falls by.
    func cover(_ area: CGSize) -> CGSize {
        let turn = angle * .pi / 180
        let s = abs(sin(turn)), c = abs(cos(turn))
        return CGSize(width: area.width * c + area.height * s, height: area.width * s + area.height * c)
    }

    static func sheets(for weather: Weather) -> [WeatherSheet] {
        switch weather {
        case .clear, .fog:
            return []
        case .cloudy:
            return [.init(kind: .clouds, count: 1, size: 1, tile: CGSize(width: 2400, height: 620), speed: 7, angle: 0, opacity: 0.75)]
        case .rain:
            return [.init(kind: .rain, count: 260, size: 30, tile: CGSize(width: 800, height: 700), speed: 760, angle: -5, opacity: 0.55)]
        case .storm:
            return [.init(kind: .rain, count: 420, size: 44, tile: CGSize(width: 800, height: 800), speed: 1250, angle: -15, opacity: 0.6)]
        case .snow:
            return [.init(kind: .snow, count: 190, size: 1.9, tile: CGSize(width: 900, height: 700), speed: 30, angle: 4, opacity: 0.7),
                    .init(kind: .snow, count: 60, size: 3.8, tile: CGSize(width: 900, height: 800), speed: 52, angle: 8, opacity: 0.85)]
        case .autumn:
            return [.init(kind: .leaves, count: 11, size: 8, tile: CGSize(width: 900, height: 900), speed: 110, angle: 58, opacity: 0.95)]
        }
    }
}
