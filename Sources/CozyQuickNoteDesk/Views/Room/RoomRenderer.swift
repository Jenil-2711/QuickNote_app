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
}

/// Paints the room with its light into one finished picture. That takes a moment of work once, each
/// time the light changes; showing the result costs next to nothing.
/// Used from one background queue at a time.
final class RoomRenderer: @unchecked Sendable {
    static let size = RoomLayout.imageSize

    private let space = CGColorSpace(name: CGColorSpace.sRGB)!
    /// The evenly lit room with the things on the desk, painted once for each arrangement of the desk.
    private var unlit: (desk: DeskLayout?, shelf: ShelfContent, image: CGImage)?
    private let photos: PhotoStore

    init(photos: PhotoStore = PhotoStore()) { self.photos = photos }
    private lazy var unlitBoard = AppResources.cgImage("board")
    private lazy var maps: [String: CGImage] = ["ambient", "lamp", "bulbs"].reduce(into: [:]) {
        $0[$1] = AppResources.cgImage("light_\($1)")
    }

    /// - Parameters:
    ///   - desk: where things stand, or nil for an empty desk (while it is being arranged)
    ///   - lamp: where the lamp gives its light, as fractions of the room
    func picture(_ light: RoomLight, desk: DeskLayout? = .standard, shelf: ShelfContent = .empty, lamp: CGRect = RoomLayout.frame(of: .lamp), blurred: Bool) -> CGImage? {
        guard let unlit = unlitRoom(desk, shelf), let shine = paintLight(light, lamp: lamp) else { return nil }
        // Behind a panel the room is blurred, so a small picture is enough.
        let size = blurred ? CGSize(width: Self.size.width / 4, height: Self.size.height / 4) : Self.size
        guard let context = context(size) else { return nil }
        let all = CGRect(origin: .zero, size: size)
        context.interpolationQuality = .high
        context.draw(unlit, in: all)
        context.setBlendMode(.multiply)
        context.draw(shine, in: all)
        guard let sharp = context.makeImage() else { return nil }
        return blurred ? blur(sharp) : sharp
    }

    /// The cork board in the same light, as it falls on the board's usual place.
    func board(_ light: RoomLight, lamp: CGRect = RoomLayout.frame(of: .lamp)) -> CGImage? {
        guard let unlitBoard, let shine = paintLight(light, lamp: lamp) else { return nil }
        let part = RoomLayout.boardFrame, room = Self.size
        let size = CGSize(width: (part.width * room.width).rounded(), height: (part.height * room.height).rounded())
        guard let context = context(size) else { return nil }
        context.interpolationQuality = .high
        context.draw(unlitBoard, in: CGRect(origin: .zero, size: size))
        context.setBlendMode(.multiply)
        context.draw(shine, in: CGRect(x: -part.minX * room.width, y: -(1 - part.maxY) * room.height, width: room.width, height: room.height))
        return context.makeImage()
    }

    /// The strip of the room, at the back of the desk, where things can reach up in front of the resting board.
    static let front = CGRect(x: 0.20, y: 0.73, width: 0.60, height: 0.06)

    /// The things on the desk in that strip, lit like the room, on a clear background.
    func thingsInFront(_ light: RoomLight, desk: DeskLayout?, lamp: CGRect = RoomLayout.frame(of: .lamp)) -> CGImage? {
        let part = Self.front, room = Self.size
        let size = CGSize(width: (part.width * room.width).rounded(), height: (part.height * room.height).rounded())
        guard let desk, let things = context(size), let lit = context(size), let shine = paintLight(light, lamp: lamp) else { return nil }
        let all = CGRect(origin: .zero, size: size)
        /// The whole room, moved so that the strip fills the picture; y runs upward here.
        let whole = CGRect(x: -part.minX * room.width, y: -(1 - part.maxY) * room.height, width: room.width, height: room.height)
        for entry in desk.visible where entry.frame.intersects(part) {
            guard let image = AppResources.cgImage("item_\(entry.item.rawValue)") else { continue }
            let f = entry.frame
            things.draw(image, in: CGRect(x: whole.minX + f.minX * room.width, y: whole.minY + (1 - f.maxY) * room.height,
                                          width: f.width * room.width, height: f.height * room.height))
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

    private func unlitRoom(_ desk: DeskLayout?, _ shelf: ShelfContent) -> CGImage? {
        if let unlit, unlit.desk == desk, unlit.shelf == shelf { return unlit.image }
        guard let image = paintUnlit(desk, shelf) else { return nil }
        unlit = (desk, shelf, image)
        return image
    }

    private func paintUnlit(_ desk: DeskLayout?, _ shelf: ShelfContent) -> CGImage? {
        guard let context = context(Self.size) else { return nil }
        let all = CGRect(origin: .zero, size: Self.size)
        context.setFillColor(CGColor(srgbRed: 0.80, green: 0.66, blue: 0.50, alpha: 1))      // if the picture is missing
        context.fill(all)
        if let room = AppResources.cgImage("room") { context.draw(room, in: all) }
        paint(shelf, in: context)
        for entry in desk?.visible ?? [] {
            guard let image = AppResources.cgImage("item_\(entry.item.rawValue)") else { continue }
            let f = entry.frame
            context.draw(image, in: CGRect(x: f.minX * all.width, y: (1 - f.maxY) * all.height,      // y runs upward here
                                           width: f.width * all.width, height: f.height * all.height))
        }
        return context.makeImage()
    }

    // MARK: - Shelves

    /// Photos and titles, and then again what hangs in front of them.
    private func paint(_ shelf: ShelfContent, in context: CGContext) {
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
            if let front = AppResources.cgImage("front_photo\(i + 1)") { context.draw(front, in: area(frame.front)) }
        }

        guard shelf.books.contains(where: { $0 != nil }) else { return }
        for (i, spine) in RoomLayout.books.enumerated() {
            if let book = shelf.books[i] { paint(book, on: area(spine.frame), isLight: spine.isLight, in: context) }
        }
        if let front = AppResources.cgImage("front_books") { context.draw(front, in: area(RoomLayout.booksFront)) }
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
    private func paintLight(_ light: RoomLight, lamp: CGRect) -> CGImage? {
        let size = CGSize(width: Self.size.width / 4, height: Self.size.height / 4)
        let all = CGRect(origin: .zero, size: size)
        guard let sum = context(size) else { return nil }
        sum.setFillColor(light.daylight.cgColor)
        sum.fill(all)
        if let ambient = maps["ambient"] {
            sum.setBlendMode(.multiply)
            sum.draw(ambient, in: all)
        }
        sum.setBlendMode(.plusLighter)
        for (name, level, color) in [("lamp", light.lamp, LightColor.lampGlow), ("bulbs", light.bulbs, light.bulbsColor)]
        where level > 0 {
            guard let map = maps[name], let tinted = context(size) else { continue }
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
            sum.setAlpha(CGFloat(level))
            sum.draw(image, in: all)
        }
        return sum.makeImage()
    }

    private func blur(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let soft = input.clampedToExtent().applyingGaussianBlur(sigma: 4).cropped(to: input.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(soft, from: input.extent) ?? image
    }
}
