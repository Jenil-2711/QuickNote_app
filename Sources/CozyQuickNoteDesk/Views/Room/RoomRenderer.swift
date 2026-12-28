import AppKit
import CoreImage
import CoreText

/// The light in the room at one moment. Two equal values give the same picture.
struct RoomLight: Equatable {
    var daylight: LightColor
    /// 0 when the lamp is off.
    var lamp: Double
    /// 0 when the string of lights is off.
    var bulbs: Double
    var bulbsColor: LightColor
    /// 0 when the candle is out.
    var candle: Double = 0
    /// The light behind a wall of hexagons, in the colour of the string of lights. It never blinks.
    var panels: Double = 0
}

/// Paints the room with its light into one finished picture. That takes a moment of work once, each
/// time the light changes; showing the result costs next to nothing.
/// Used from one background queue at a time.
final class RoomRenderer: @unchecked Sendable {
    static let size = RoomLayout.imageSize

    private let space = CGColorSpace(name: CGColorSpace.sRGB)!
    /// The evenly lit room with the things on the desk, painted once for each arrangement of the desk.
    private var unlit: (desk: DeskLayout?, shelf: ShelfContent, behind: WindowLook?, catName: String?, season: Season?, image: CGImage)?
    /// What is seen through the window, painted once for each view, weather and hour.
    private var outside: (look: WindowLook, sky: Sky, desk: DeskLayout?, season: Season?, hasHouse: Bool, image: CGImage)?
    private var freeAreas: [String: (desk: DeskLayout?, hasHouse: Bool, season: Season?, image: CGImage)] = [:]
    private let photos: PhotoStore
    private var style = RoomStyle.study

    /// Another room: nothing painted for the one before can be used.
    func use(_ new: RoomStyle) {
        guard new != style else { return }
        style = new
        (unlit, outside, freeAreas) = (nil, nil, [:])
        strips = new.hasBulbs ? nil : AppResources.cgImage(new.prefix + "light_bulbs")
    }

    init(photos: PhotoStore = PhotoStore()) { self.photos = photos }
    private var unlitBoard: (background: BoardBackground, image: CGImage)?
    private lazy var maps: [String: CGImage] = ["ambient", "lamp", "bulbs"].reduce(into: [:]) {
        $0[$1] = AppResources.cgImage("light_\($1)")
    }
    /// How far the light strips of this room reach.
    private var strips: CGImage?

    /// - Parameters:
    ///   - desk: where things stand, or nil for an empty desk (while it is being arranged)
    ///   - lamp: where the lamp gives its light, as fractions of the room
    func picture(_ light: RoomLight, desk: DeskLayout? = .standard, shelf: ShelfContent = .empty, window: WindowLook? = nil, catName: String? = nil, season: Season? = nil,
                 lamp: CGRect = RoomLayout.frame(of: .lamp), blurred: Bool) -> CGImage? {
        guard let unlit = unlitRoom(desk, shelf, window, catName, season), let shine = paintLight(light, lamp: lamp, inRoom: true) else { return nil }
        // Behind a panel the room is blurred, so a small picture is enough.
        let size = blurred ? CGSize(width: Self.size.width / 4, height: Self.size.height / 4) : Self.size
        guard let context = context(size) else { return nil }
        let all = CGRect(origin: .zero, size: size)
        context.interpolationQuality = .high
        context.draw(unlit, in: all)
        context.setBlendMode(.multiply)
        context.draw(shine, in: all)
        let height = size.height * Self.wall.height / Self.size.height
        let wall = CGRect(x: 0, y: size.height - height, width: size.width, height: height)
        let hasHouse = catName != nil
        context.setBlendMode(.plusLighter)
        if window?.view == .hexagons, light.panels > 0,
           let glow = paintGlow("wall_hexagonGlow", light.bulbsColor, 0.9 * light.panels, on: freeArea("wall_free", desk, hasHouse: hasHouse, season: season), scale: 0.5) {
            context.draw(glow, in: wall)
        }
        // The stars have a little light of their own, and more of it at night.
        if window?.view == .stars,
           let glow = paintGlow("wall_starsGlow", .white, 0.10 + 0.55 * Sky(in: light.daylight).night, on: freeArea("wall_free", desk, hasHouse: hasHouse, season: season)) {
            context.draw(glow, in: wall)
        }
        if let window, window.view.isWindow, let view = paintOutside(window, Sky(in: light.daylight), desk, season, hasHouse: hasHouse) {
            // The room is black where the glass is, so the view is simply added: it has its own light.
            context.draw(view, in: wall)
        }
        if !style.hasBulbs, light.bulbs > 0,
           let glow = paintGlow(style.prefix + "led", LightColor.white.mixed(with: style.lights(light.bulbsColor), 0.62), 0.82 * min(1, light.bulbs * 1.2),
                                on: freeArea(Self.everything, desk, hasHouse: hasHouse, season: nil)) {
            context.draw(glow, in: wall)
        }
        guard let sharp = context.makeImage() else { return nil }
        return blurred ? blur(sharp) : sharp
    }

    /// The board in the same light, as it falls on the board's usual place.
    func board(_ light: RoomLight, _ background: BoardBackground = .cork, lamp: CGRect = RoomLayout.frame(of: .lamp)) -> CGImage? {
        if unlitBoard?.background != background { unlitBoard = AppResources.cgImage(background.picture).map { (background: background, image: $0) } }
        guard let unlitBoard, let shine = paintLight(light, lamp: lamp, inRoom: false) else { return nil }
        let part = RoomLayout.boardFrame, room = Self.size
        let size = CGSize(width: (part.width * room.width).rounded(), height: (part.height * room.height).rounded())
        guard let context = context(size) else { return nil }
        context.interpolationQuality = .high
        context.draw(unlitBoard.image, in: CGRect(origin: .zero, size: size))
        // The same frame, in black oak, in steel or in mahogany.
        let coats: [(mode: CGBlendMode, grey: CGFloat, alpha: CGFloat)]
        switch style {
        case .study, .attic: coats = []
        case .studio:   coats = [(.saturation, 0.5, 1), (.multiply, 0.42, 1)]
        case .highrise: coats = [(.saturation, 0.5, 1), (.normal, 0.72, 0.5)]
        case .library:  coats = [(.multiply, 0.62, 1)]
        case .train:    coats = [(.multiply, 0.74, 1)]
        case .cafe:     coats = [(.multiply, 0.68, 1)]
        }
        if !coats.isEmpty {
            let all = CGRect(origin: .zero, size: size), edge = Self.frameWidth
            context.saveGState()
            context.addRect(all)
            context.addRect(all.insetBy(dx: edge, dy: edge))
            context.clip(using: .evenOdd)
            for coat in coats {
                context.setBlendMode(coat.mode)
                context.setFillColor(CGColor(srgbRed: coat.grey, green: coat.grey, blue: coat.grey, alpha: coat.alpha))
                context.fill(all)
            }
            context.restoreGState()
        }
        context.setBlendMode(.multiply)
        context.draw(shine, in: CGRect(x: -part.minX * room.width, y: -(1 - part.maxY) * room.height, width: room.width, height: room.height))
        return context.makeImage()
    }

    /// The wooden frame of the board, in points of the room picture.
    static let frameWidth = (RoomLayout.board.minX - RoomLayout.boardFrame.minX) * size.width

    /// The strip of the room, at the back of the desk, where things can reach up in front of the resting board.
    static let front = CGRect(x: 0.20, y: 0.73, width: 0.60, height: 0.06)

    /// The things on the desk in that strip, lit like the room, on a clear background.
    func thingsInFront(_ light: RoomLight, desk: DeskLayout?, season: Season? = nil, lamp: CGRect = RoomLayout.frame(of: .lamp)) -> CGImage? {
        let part = Self.front, room = Self.size
        let size = CGSize(width: (part.width * room.width).rounded(), height: (part.height * room.height).rounded())
        guard let desk, let things = context(size), let lit = context(size), let shine = paintLight(light, lamp: lamp, inRoom: true) else { return nil }
        let all = CGRect(origin: .zero, size: size)
        /// The whole room, moved so that the strip fills the picture; y runs upward here.
        let whole = CGRect(x: -part.minX * room.width, y: -(1 - part.maxY) * room.height, width: room.width, height: room.height)
        for entry in desk.visible {
            draw(entry.item, season, desk.cushion, in: entry.frame, of: things, whole: whole)
        }
        guard let shape = things.makeImage() else { return nil }
        lit.draw(shape, in: all)
        lit.setBlendMode(.multiply)
        lit.interpolationQuality = .high
        lit.draw(shine, in: whole)
        lit.setBlendMode(.destinationIn)             // light only on the things, not beside them
        lit.draw(shape, in: all)
        return lit.makeImage()
    }

    /// A soft round glow, bright in the middle and clear at the edge.
    func glow(_ color: LightColor) -> CGImage? {
        guard let context = context(CGSize(width: 64, height: 64)) else { return nil }
        let parts = [CGFloat(color.red), CGFloat(color.green), CGFloat(color.blue)]
        guard let gradient = CGGradient(colorSpace: space, colorComponents: parts + [1] + parts + [0],
                                        locations: [0, 1], count: 2) else { return nil }
        let middle = CGPoint(x: 32, y: 32)
        context.drawRadialGradient(gradient, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: 32, options: [])
        return context.makeImage()
    }

    // MARK: - Painting

    private func context(_ size: CGSize) -> CGContext? {
        CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    private func unlitRoom(_ desk: DeskLayout?, _ shelf: ShelfContent, _ look: WindowLook?, _ catName: String?, _ season: Season?) -> CGImage? {
        // The room is the same behind every window, whatever is seen through it.
        let behind = look?.view.isWindow == true ? WindowLook(view: .own, weather: .clear) : look
        if let unlit, unlit.desk == desk, unlit.shelf == shelf, unlit.behind == behind, unlit.catName == catName, unlit.season == season { return unlit.image }
        guard let image = paintUnlit(desk, shelf, behind, catName, season) else { return nil }
        unlit = (desk, shelf, behind, catName, season, image)
        return image
    }

    private func paintUnlit(_ desk: DeskLayout?, _ shelf: ShelfContent, _ behind: WindowLook?, _ catName: String?, _ season: Season?) -> CGImage? {
        guard let context = context(Self.size) else { return nil }
        let all = CGRect(origin: .zero, size: Self.size)
        context.setFillColor(CGColor(srgbRed: 0.80, green: 0.66, blue: 0.50, alpha: 1))      // if the picture is missing
        context.fill(all)
        let name = behind == nil ? "room" : behind?.view.isWindow == true ? "room_window" : "room_open"
        drawRoom(name, season, in: all, of: context)
        if let behind, !behind.view.isWindow, let wall = paintWall(behind, season) {
            // The room is black where the wall is missing, so the new one is simply added.
            context.setBlendMode(.plusLighter)
            context.draw(wall, in: CGRect(x: 0, y: all.height - Self.wall.height, width: all.width, height: Self.wall.height))
            context.setBlendMode(.normal)
        }
        paint(shelf, season, in: context)
        if let catName { paintHouse(of: catName, in: context) }
        for entry in desk?.visible ?? [] {
            draw(entry.item, season, desk?.cushion, in: entry.frame, of: context, whole: all)
        }
        return context.makeImage()
    }

    // MARK: - Seasons

    /// The picture as it is in this season, when it is different then.
    func picture(_ name: String, _ season: Season?) -> CGImage? {
        style.names(name, season).lazy.compactMap { AppResources.cgImage($0) }.first
    }

    /// A picture of the room with the leaves of the season: only its upper part changes.
    private func drawRoom(_ name: String, _ season: Season?, in area: CGRect, of context: CGContext) {
        if let room = picture(name, nil) { context.draw(room, in: area) }
        guard let season, let leaves = AppResources.cgImage("\(style.prefix)season_\(season.rawValue)_\(name)") else { return }
        let height = CGFloat(leaves.height) * area.width / CGFloat(leaves.width)
        let part = CGRect(x: area.minX, y: area.maxY - height, width: area.width, height: height)
        context.clear(part)
        context.draw(leaves, in: part)
    }

    /// A thing on the desk. In some seasons it is taller, but it stands in the same place.
    private func draw(_ item: DeskItem, _ season: Season?, _ cushion: CushionColor?, in frame: CGRect, of context: CGContext, whole: CGRect) {
        let name = "item_\(item.rawValue)"
        guard let image = picture(name, season) else { return }
        let width = frame.width * whole.width
        var height = frame.height * whole.height
        if season != nil, item == .books { height = width * CGFloat(image.height) / CGFloat(image.width) }
        // y runs upward here
        let area = CGRect(x: whole.minX + frame.minX * whole.width, y: whole.minY + (1 - frame.maxY) * whole.height, width: width, height: height)
        if item == .cushion {
            guard let cushion, let colored = CatPainter.colored("item_cushion", cushion.light) else { return }
            context.draw(colored, in: area)
        } else {
            context.draw(image, in: area)
        }
    }

    // MARK: - The window

    /// The part of the room above the desk, where the window is.
    static let wall = CGSize(width: size.width, height: (size.height * CGFloat(RoomLayout.deskTop)).rounded())

    /// White where the view is free: not behind posts, shelves, leaves or things on the desk.
    func freeGlass(_ desk: DeskLayout?, season: Season? = nil, hasHouse: Bool = false) -> CGImage? { freeArea("window_glass", desk, hasHouse: hasHouse, season: season) }

    /// Only things on the desk and the house of the kitten are in front.
    private static let everything = "everything"

    private func freeArea(_ name: String, _ desk: DeskLayout?, hasHouse: Bool = false, season: Season?) -> CGImage? {
        if let known = freeAreas[name], known.desk == desk, known.hasHouse == hasHouse, known.season == season { return known.image }
        guard let context = context(Self.wall) else { return nil }
        if name == Self.everything {
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(origin: .zero, size: Self.wall))
        } else {
            drawRoom(name, season, in: CGRect(origin: .zero, size: Self.wall), of: context)
        }
        context.setBlendMode(.destinationOut)
        let below = Self.size.height - Self.wall.height
        for (name, area) in hasHouse ? CatPlace.furniture : [] {
            guard let image = picture(name, nil) else { continue }
            context.draw(image, in: CGRect(x: area.minX, y: Self.wall.height - area.maxY, width: area.width, height: area.height))
        }
        let whole = CGRect(x: 0, y: -below, width: Self.size.width, height: Self.size.height)
        for entry in desk?.visible ?? [] {
            draw(entry.item, season, desk?.cushion, in: entry.frame, of: context, whole: whole)
        }
        guard let image = context.makeImage() else { return nil }
        freeAreas[name] = (desk, hasHouse, season, image)
        return image
    }

    /// Another wall, evenly lit, where nothing hangs in front of it.
    private func paintWall(_ look: WindowLook, _ season: Season?) -> CGImage? {
        guard let context = context(Self.wall), let free = freeArea("wall_free", nil, season: season) else { return nil }
        let all = CGRect(origin: .zero, size: Self.wall)
        context.interpolationQuality = .high
        if look.view == .ownWall {
            drawPhoto(look.picture, in: context)
        } else if let wall = AppResources.cgImage("wall_\(look.view.rawValue)") {
            context.draw(wall, in: all)
        }
        context.setBlendMode(.destinationIn)
        context.draw(free, in: all)
        return context.makeImage()
    }

    /// Something in or on the wall that shines by itself, in one colour. A soft light needs only half the size.
    private func paintGlow(_ name: String, _ color: LightColor, _ level: Double, on free: CGImage?, scale: CGFloat = 1) -> CGImage? {
        let size = CGSize(width: Self.wall.width * scale, height: (Self.wall.height * scale).rounded())
        guard let context = context(size), let glow = AppResources.cgImage(name), let free else { return nil }
        let all = CGRect(origin: .zero, size: size)
        context.draw(glow, in: all)
        context.setBlendMode(.multiply)
        context.setFillColor(LightColor(red: 0, green: 0, blue: 0).mixed(with: color, min(level, 1)).cgColor)
        context.fill(all)
        context.setBlendMode(.destinationIn)
        context.draw(free, in: all)
        return context.makeImage()
    }

    /// Your picture, filling the whole wall and never stretched.
    private func drawPhoto(_ name: String?, in context: CGContext) {
        guard let name, let photo = photos.image(name) else { return }
        let place = FramePhoto(file: name).place(photo: CGSize(width: photo.width, height: photo.height), in: Self.wall)
        context.draw(photo, in: CGRect(x: place.minX, y: Self.wall.height - place.maxY, width: place.width, height: place.height))
    }

    private func paintOutside(_ look: WindowLook, _ sky: Sky, _ desk: DeskLayout?, _ season: Season?, hasHouse: Bool) -> CGImage? {
        if let outside, outside.look == look, outside.sky == sky, outside.desk == desk, outside.season == season, outside.hasHouse == hasHouse { return outside.image }
        guard let context = context(Self.wall), let glass = freeGlass(desk, season: season, hasHouse: hasHouse) else { return nil }
        let all = CGRect(origin: .zero, size: Self.wall)
        context.interpolationQuality = .high
        if look.view == .own {
            drawPhoto(look.picture, in: context)
            context.setBlendMode(.multiply)
            context.setFillColor(sky.dimmed(.white).cgColor)
            context.fill(all)
            context.setBlendMode(.normal)
        } else {
            for (light, share) in [("day", 1), ("sunset", sky.sunset), ("night", sky.night)] where share > 0 {
                guard let view = AppResources.cgImage("view_\(look.view.picture(in: look.weather))_\(light)") else { continue }
                context.setAlpha(CGFloat(share))
                context.draw(view, in: all)
            }
        }
        let veil = look.weather.veil
        context.setAlpha(CGFloat(veil.strength))
        context.setFillColor(sky.dimmed(veil.color).cgColor)
        context.fill(all)
        if look.weather.clouds > 0, look.weather != .cloudy, let clouds = clouds(sky) {
            context.setAlpha(CGFloat(look.weather.clouds))
            context.draw(clouds, in: CGRect(x: 0, y: all.height - 620, width: all.width, height: 620))
        }
        context.setAlpha(1)
        context.setBlendMode(.destinationIn)
        context.draw(glass, in: all)
        guard let image = context.makeImage() else { return nil }
        outside = (look, sky, desk, season, hasHouse, image)
        return image
    }

    /// One round of the clouds, in the light of the hour.
    private func clouds(_ sky: Sky) -> CGImage? {
        guard let shape = AppResources.cgImage("weather_clouds"),
              let context = context(CGSize(width: shape.width, height: shape.height)) else { return nil }
        let all = CGRect(x: 0, y: 0, width: shape.width, height: shape.height)
        context.draw(shape, in: all)
        context.setBlendMode(.sourceAtop)
        context.setFillColor(sky.dimmed(LightColor(red: 0.86, green: 0.88, blue: 0.90)).cgColor)
        context.fill(all)
        return context.makeImage()
    }

    /// A sheet of weather, at half the size of the room picture: these are small, soft things.
    func paint(_ sheet: WeatherSheet, _ sky: Sky) -> CGImage? {
        if sheet.kind == .clouds {
            // Two rounds side by side, so that it can drift by one.
            guard let round = clouds(sky), let context = context(CGSize(width: sheet.tile.width, height: sheet.tile.height / 2)) else { return nil }
            for x in [0, sheet.tile.width / 2] {
                context.draw(round, in: CGRect(x: x, y: 0, width: sheet.tile.width / 2, height: sheet.tile.height / 2))
            }
            return context.makeImage()
        }
        let cover = sheet.cover(Self.wall)
        let size = CGSize(width: cover.width, height: cover.height + sheet.tile.height)
        guard let context = context(CGSize(width: (size.width / 2).rounded(), height: (size.height / 2).rounded())) else { return nil }
        context.scaleBy(x: 0.5, y: 0.5)
        context.setLineCap(.round)
        var random = Steady(seed: UInt64(sheet.count) * 7919 + 17)
        let leaf = [LightColor(red: 0.81, green: 0.42, blue: 0.17), LightColor(red: 0.75, green: 0.29, blue: 0.16), LightColor(red: 0.87, green: 0.65, blue: 0.27)]
        for i in 0..<sheet.count {
            let x = CGFloat.random(in: 0..<sheet.tile.width, using: &random), y = CGFloat.random(in: 0..<sheet.tile.height, using: &random)
            let large = CGFloat.random(in: 0.55...1.25, using: &random) * sheet.size
            let alpha = CGFloat.random(in: 0.45...1, using: &random), turn = CGFloat.random(in: 0...(.pi), using: &random)
            // The same drop on every tile, and one tile further out on each side.
            for tx in stride(from: x - sheet.tile.width, to: size.width + sheet.tile.width, by: sheet.tile.width) {
                for ty in stride(from: y - sheet.tile.height, to: size.height + sheet.tile.height, by: sheet.tile.height) {
                    switch sheet.kind {
                    case .rain:
                        context.setStrokeColor(sky.dimmed(LightColor(red: 0.86, green: 0.90, blue: 0.94)).cgColor.copy(alpha: alpha * 0.7) ?? .clear)
                        context.setLineWidth(2)
                        context.strokeLineSegments(between: [CGPoint(x: tx, y: ty), CGPoint(x: tx, y: ty + large)])
                    case .snow:
                        context.setFillColor(sky.dimmed(.white).mixed(with: .white, 0.25).cgColor.copy(alpha: alpha) ?? .clear)
                        context.fillEllipse(in: CGRect(x: tx - large, y: ty - large, width: large * 2, height: large * 2))
                    case .leaves:
                        context.saveGState()
                        context.translateBy(x: tx, y: ty)
                        context.rotate(by: turn)
                        context.setFillColor(sky.dimmed(leaf[i % leaf.count]).cgColor.copy(alpha: 0.92) ?? .clear)
                        context.beginPath()
                        context.move(to: CGPoint(x: -large * 1.6, y: 0))
                        context.addQuadCurve(to: CGPoint(x: large * 1.6, y: 0), control: CGPoint(x: 0, y: large * 1.3))
                        context.addQuadCurve(to: CGPoint(x: -large * 1.6, y: 0), control: CGPoint(x: 0, y: -large * 1.3))
                        context.fillPath()
                        context.restoreGState()
                    case .clouds:
                        break
                    }
                }
            }
        }
        return context.makeImage()
    }

    /// Random numbers that are the same every time, so the weather looks the same after each change of light.
    private struct Steady: RandomNumberGenerator {
        var seed: UInt64
        mutating func next() -> UInt64 {
            seed &+= 0x9E37_79B9_7F4A_7C15
            var z = seed
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// The candle in the lantern with its flame, 40 by 100 points of the room picture.
    func candle() -> CGImage? {
        guard let context = context(CGSize(width: 80, height: 200)) else { return nil }
        context.scaleBy(x: 2, y: 2)
        context.setFillColor(CGColor(srgbRed: 0.80, green: 0.72, blue: 0.58, alpha: 1))
        context.fill(CGRect(x: 13, y: 0, width: 14, height: 34))
        for (color, half, height) in [(CGColor(srgbRed: 0.92, green: 0.56, blue: 0.22, alpha: 0.95), CGFloat(6), CGFloat(30)),
                                      (CGColor(srgbRed: 1, green: 0.86, blue: 0.56, alpha: 1), 3, 17)] {
            context.setFillColor(color)
            context.beginPath()
            context.move(to: CGPoint(x: 20, y: 36 + height))
            context.addCurve(to: CGPoint(x: 20, y: 36), control1: CGPoint(x: 20 + half, y: 36 + height * 0.55), control2: CGPoint(x: 20 + half * 1.7, y: 36))
            context.addCurve(to: CGPoint(x: 20, y: 36 + height), control1: CGPoint(x: 20 - half * 1.7, y: 36), control2: CGPoint(x: 20 - half, y: 36 + height * 0.55))
            context.fillPath()
        }
        return context.makeImage()
    }

    // MARK: - The kitten's house

    private func paintHouse(of name: String, in context: CGContext) {
        func area(_ part: CGRect) -> CGRect { CGRect(x: part.minX, y: Self.size.height - part.maxY, width: part.width, height: part.height) }
        for (picture, place) in CatPlace.furniture {
            guard let image = self.picture(picture, nil) else { continue }
            context.saveGState()
            context.setShadow(offset: CGSize(width: 5, height: -7), blur: 12, color: CGColor(srgbRed: 0.08, green: 0.04, blue: 0.02, alpha: 0.55))
            context.draw(image, in: area(place))
            context.restoreGState()
        }
        // The name on the sign, as large as it fits.
        let sign = area(CatPlace.sign)
        var size: CGFloat = 15
        func line() -> CTLine {
            CTLineCreateWithAttributedString(NSAttributedString(string: name, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Georgia-Bold" as CFString, size, nil),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(srgbRed: 0.33, green: 0.22, blue: 0.14, alpha: 1)
            ]))
        }
        while size > 6, CTLineGetTypographicBounds(line(), nil, nil, nil) > Double(sign.width - 6) { size -= 0.5 }
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line(), &ascent, &descent, nil))
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: sign.midX - width / 2, y: sign.midY - (ascent - descent) / 2)
        CTLineDraw(line(), context)
    }

    // MARK: - Shelves

    /// Photos and titles, and then again what hangs in front of them.
    private func paint(_ shelf: ShelfContent, _ season: Season?, in context: CGContext) {
        let room = Self.size
        /// From fractions of the room, counted from the top, to this context, where y runs upward.
        func area(_ part: CGRect) -> CGRect {
            CGRect(x: part.minX * room.width, y: (1 - part.maxY) * room.height, width: part.width * room.width, height: part.height * room.height)
        }

        for (i, frame) in RoomLayout.photoFrames.enumerated() {
            guard let photo = shelf.photos[i], let image = photos.image(photo.file) else { continue }
            let opening = CGSize(width: frame.size.width * room.width, height: frame.size.height * room.height)
            context.saveGState()
            context.translateBy(x: frame.middle.x * room.width, y: (1 - frame.middle.y) * room.height)
            context.rotate(by: -CGFloat(frame.angle) * .pi / 180)
            context.translateBy(x: -opening.width / 2, y: -opening.height / 2)
            context.clip(to: CGRect(origin: .zero, size: opening))
            context.setFillColor(CGColor(srgbRed: 0.965, green: 0.94, blue: 0.885, alpha: 1))
            context.fill(CGRect(origin: .zero, size: opening))
            let place = photo.place(photo: CGSize(width: image.width, height: image.height), in: opening)
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: place.minX, y: opening.height - place.maxY, width: place.width, height: place.height))
            context.restoreGState()
            if let front = picture("front_photo\(i + 1)", season) { context.draw(front, in: area(frame.front)) }
        }

        guard shelf.books.contains(where: { $0 != nil }) else { return }
        for (i, spine) in RoomLayout.books.enumerated() {
            if let book = shelf.books[i] { paint(book, on: area(spine.frame), isLight: spine.isLight, in: context) }
        }
        if let front = picture("front_books", season) { context.draw(front, in: area(RoomLayout.booksFront)) }
    }

    private func paint(_ book: ShelfBook, on spine: CGRect, isLight: Bool, in context: CGContext) {
        let ink = isLight ? CGColor(srgbRed: 0.20, green: 0.13, blue: 0.08, alpha: 1) : CGColor(srgbRed: 0.97, green: 0.93, blue: 0.84, alpha: 1)
        // Free between the bands: room for the ribbon above and the seal below.
        let length = spine.height - 62
        func line(_ size: CGFloat) -> CTLine {
            let text = NSAttributedString(string: book.title, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Georgia-Bold" as CFString, size, nil),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink
            ])
            return CTLineCreateWithAttributedString(text)
        }
        var size: CGFloat = 20
        var title = line(size)
        while size > 13, CTLineGetTypographicBounds(title, nil, nil, nil) > Double(length) {
            size -= 1
            title = line(size)
        }
        if CTLineGetTypographicBounds(title, nil, nil, nil) > Double(length) {
            let dots = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Georgia-Bold" as CFString, size, nil),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink
            ]))
            title = CTLineCreateTruncatedLine(title, Double(length), .end, dots) ?? title
        }
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(title, &ascent, &descent, nil))

        context.saveGState()
        context.translateBy(x: spine.midX, y: spine.minY + 34 + length / 2)
        context.rotate(by: -.pi / 2)                       // read from top to bottom
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: -width / 2, y: -(ascent - descent) / 2)
        CTLineDraw(title, context)
        context.restoreGState()

        switch book.status {
        case .want:
            break
        case .reading:
            context.setFillColor(CGColor(srgbRed: 0.77, green: 0.25, blue: 0.20, alpha: 1))
            let top = spine.maxY + 7, left = spine.maxX - 13
            context.beginPath()
            context.addLines(between: [CGPoint(x: left, y: top), CGPoint(x: left + 8, y: top), CGPoint(x: left + 8, y: top - 33),
                                       CGPoint(x: left + 4, y: top - 27), CGPoint(x: left, y: top - 33)])
            context.closePath()
            context.fillPath()
        case .finished:
            let seal = CGRect(x: spine.midX - 7, y: spine.minY + 14, width: 14, height: 14)
            context.setFillColor(CGColor(srgbRed: 0.84, green: 0.64, blue: 0.24, alpha: 1))
            context.fillEllipse(in: seal)
            context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.setLineWidth(2)
            context.setLineCap(.round)
            context.strokeLineSegments(between: [CGPoint(x: seal.minX + 3.5, y: seal.midY), CGPoint(x: seal.minX + 6, y: seal.midY - 3),
                                                 CGPoint(x: seal.minX + 6, y: seal.midY - 3), CGPoint(x: seal.minX + 10.5, y: seal.midY + 3)])
        }
    }

    /// Daylight, plus the lamp, plus the string of lights. Light is soft, so this is a small picture.
    /// The board is the same in every room, so it has the light of the first one.
    private func paintLight(_ light: RoomLight, lamp: CGRect, inRoom: Bool) -> CGImage? {
        let exposure = inRoom ? style.exposure : 1, daylight = inRoom ? style.daylight(light.daylight) : light.daylight
        let black = LightColor(red: 0, green: 0, blue: 0), lampShare = inRoom ? style.lampShare : 1, isStrips = inRoom && !style.hasBulbs
        let left = style.lampsLeft(in: light.daylight)
        let size = CGSize(width: Self.size.width / 4, height: Self.size.height / 4)
        let all = CGRect(origin: .zero, size: size)
        guard let sum = context(size) else { return nil }
        sum.setFillColor(black.mixed(with: daylight, exposure).cgColor)
        sum.fill(all)
        if let ambient = maps["ambient"] {
            sum.setBlendMode(.multiply)
            sum.draw(ambient, in: all)
        }
        sum.setBlendMode(.plusLighter)
        for (name, level, color) in [("lamp", light.lamp * lampShare * left, LightColor.lampGlow),
                                     ("bulbs", min(1, light.bulbs * (inRoom ? style.lightsShare : style.boardShare) * left), isStrips ? style.lights(light.bulbsColor) : light.bulbsColor)]
        where level > 0 {
            guard let map = isStrips && name == "bulbs" ? strips : maps[name], let tinted = context(size) else { continue }
            if name == "lamp" {
                // This map is twice the size of the room; its middle follows the lamp.
                let middle = CGPoint(x: (lamp.minX + RoomLayout.lampLight.x * lamp.width) * size.width,
                                     y: (1 - lamp.minY - RoomLayout.lampLight.y * lamp.height) * size.height)      // y runs upward here
                tinted.draw(map, in: CGRect(x: middle.x - size.width, y: middle.y - size.height, width: size.width * 2, height: size.height * 2))
            } else {
                tinted.draw(map, in: all)
            }
            tinted.setBlendMode(.multiply)
            tinted.setFillColor(color.cgColor)
            tinted.fill(all)
            guard let image = tinted.makeImage() else { continue }
            sum.setAlpha(CGFloat(level * exposure))
            sum.draw(image, in: all)
        }
        if light.candle > 0, let glow = glow(LightColor(red: 1, green: 0.62, blue: 0.28)) {
            let middle = CGPoint(x: RoomLayout.candleFoot.x * size.width, y: (1 - RoomLayout.candleFoot.y + 0.03) * size.height)
            for (radius, level) in [(size.width * 0.09, 0.24), (size.width * 0.26, 0.20)] {      // near the lantern, and far
                sum.setAlpha(CGFloat(level * light.candle * exposure))
                sum.draw(glow, in: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2))
            }
        }
        return sum.makeImage()
    }

    private func blur(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let soft = input.clampedToExtent().applyingGaussianBlur(sigma: 4).cropped(to: input.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(soft, from: input.extent) ?? image
    }
}
