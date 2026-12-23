import AppKit
import CoreImage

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
    private var unlit: (desk: DeskLayout?, image: CGImage)?
    private lazy var maps: [String: CGImage] = ["ambient", "lamp", "bulbs"].reduce(into: [:]) {
        $0[$1] = AppResources.cgImage("light_\($1)")
    }

    /// - Parameters:
    ///   - desk: where things stand, or nil for an empty desk (while it is being arranged)
    ///   - lamp: where the lamp gives its light, as fractions of the room
    func picture(_ light: RoomLight, desk: DeskLayout? = .standard, lamp: CGRect = RoomLayout.frame(of: .lamp), blurred: Bool) -> CGImage? {
        guard let unlit = unlitRoom(desk), let shine = paintLight(light, lamp: lamp) else { return nil }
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

    private func unlitRoom(_ desk: DeskLayout?) -> CGImage? {
        if let unlit, unlit.desk == desk { return unlit.image }
        guard let image = paintUnlit(desk) else { return nil }
        unlit = (desk, image)
        return image
    }

    private func paintUnlit(_ desk: DeskLayout?) -> CGImage? {
        guard let context = context(Self.size) else { return nil }
        let all = CGRect(origin: .zero, size: Self.size)
        context.setFillColor(CGColor(srgbRed: 0.80, green: 0.66, blue: 0.50, alpha: 1))      // if the picture is missing
        context.fill(all)
        if let room = AppResources.cgImage("room") { context.draw(room, in: all) }
        for entry in desk?.visible ?? [] {
            guard let image = AppResources.cgImage("item_\(entry.item.rawValue)") else { continue }
            let f = entry.frame
            context.draw(image, in: CGRect(x: f.minX * all.width, y: (1 - f.maxY) * all.height,      // y runs upward here
                                           width: f.width * all.width, height: f.height * all.height))
        }
        return context.makeImage()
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
