import SwiftUI

/// Maps the room image onto the window using "fill" scaling, and finds where the cork board
/// ends up on screen so notes can be placed on it at any window size.
struct RoomGeometry {
    let size: CGSize

    var scale: CGFloat {
        max(size.width / RoomLayout.imageSize.width, size.height / RoomLayout.imageSize.height)
    }

    var origin: CGPoint {
        CGPoint(x: (size.width - RoomLayout.imageSize.width * scale) / 2,
                y: (size.height - RoomLayout.imageSize.height * scale) / 2)
    }

    /// The cork surface in window coordinates.
    var boardRect: CGRect { rect(RoomLayout.board) }

    /// An area given as fractions of the room image, in window coordinates.
    func rect(_ area: CGRect) -> CGRect {
        let corner = point(fx: area.minX, fy: area.minY)
        return CGRect(x: corner.x, y: corner.y,
                      width: area.width * RoomLayout.imageSize.width * scale,
                      height: area.height * RoomLayout.imageSize.height * scale)
    }

    /// A point given as fractions of the room image, in window coordinates.
    func point(fx: Double, fy: Double) -> CGPoint {
        let img = RoomLayout.imageSize
        return CGPoint(x: origin.x + CGFloat(fx) * img.width * scale,
                       y: origin.y + CGFloat(fy) * img.height * scale)
    }
}

/// The study room behind everything: the picture and the things on the desk, multiplied by the
/// light that falls on them, with the glow of the lights on top. Because light is laid over the whole
/// picture, a colour chosen for the string of lights reflects from everything in the room.
/// Optionally dimmed and blurred (and then still) so panels can sit on top of it.
struct RoomBackground: View {
    var dim: Double = 0
    var blur: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let room = RoomGeometry(size: geo.size)
            ZStack {
                ZStack {
                    RoomPicture(room: room)
                    RoomLight(isStill: blur > 0)
                        .blendMode(.multiply)
                }
                .compositingGroup()

                RoomGlow(room: room, isStill: blur > 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .compositingGroup()
            .blur(radius: blur)
            .overlay(Color.black.opacity(dim))
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)        // a picture of a room: nothing to read out
    }
}

/// The evenly lit room and the desk items, with no light effects.
private struct RoomPicture: View {
    let room: RoomGeometry

    var body: some View {
        ZStack {
            if let image = AppResources.image("room") {
                Image(nsImage: image).resizable().scaledToFill()
                    .frame(width: room.size.width, height: room.size.height)
                    .clipped()
            } else {
                LinearGradient(
                    colors: [Color(red: 0.93, green: 0.85, blue: 0.70), Color(red: 0.62, green: 0.44, blue: 0.28)],
                    startPoint: .top, endPoint: .bottom)
            }
            ForEach(RoomLayout.items, id: \.item) { entry in
                if let image = AppResources.image("item_\(entry.item.rawValue)") {
                    let frame = room.rect(entry.frame)
                    Image(nsImage: image).resizable()
                        .frame(width: frame.width, height: frame.height)
                        .position(x: frame.midX, y: frame.midY)
                }
            }
        }
    }
}

/// Runs its content with the current time: every frame while something moves, otherwise only when
/// something else changes.
private struct LightClock<Content: View>: View {
    let isMoving: Bool
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: !isMoving)) { timeline in
            content(isMoving ? timeline.date.timeIntervalSinceReferenceDate : 0)
        }
    }
}

/// How much light reaches each part of the room: daylight, plus the lamp, plus the string of lights.
private struct RoomLight: View {
    let isStill: Bool

    @ObservedObject private var lighting = RoomLighting.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var systemIsDark = Self.isDark(NSApp.effectiveAppearance)

    var body: some View {
        TimelineView(.everyMinute) { minute in
            let daylight = lighting.time.light(at: minute.date, systemIsDark: systemIsDark)
            let strength = Daylight.lampStrength(in: daylight)

            LightClock(isMoving: lighting.lightsOn && lighting.lightsMode.changesRoom && !reduceMotion && !isStill) { time in
                let mode = reduceMotion || isStill ? LightMode.steady : lighting.lightsMode
                ZStack {
                    map("ambient", daylight)
                    if lighting.lampOn {
                        map("lamp", .lampGlow)
                            .opacity(lighting.lampLevel * strength)
                            .blendMode(.plusLighter)
                    }
                    if lighting.lightsOn {
                        map("bulbs", mode.color(lighting.lightsColor, time: time, speed: lighting.lightsSpeed))
                            .opacity(lighting.lightsLevel * strength * mode.roomLevel(time: time, speed: lighting.lightsSpeed))
                            .blendMode(.plusLighter)
                    }
                }
                .compositingGroup()
            }
        }
        .onReceive(NSApp.publisher(for: \.effectiveAppearance)) { systemIsDark = Self.isDark($0) }
    }

    /// A light map (white where the light is bright, black where there is none) in one colour.
    private func map(_ name: String, _ color: LightColor) -> some View {
        GeometryReader { geo in
            if let image = AppResources.image("light_\(name)") {
                Image(nsImage: image).resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .colorMultiply(color.color)
            } else if name == "ambient" {
                color.color
            }
        }
    }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }
}

/// The lights themselves: a soft glow over each real bulb in the picture and under the lamp's shade.
private struct RoomGlow: View {
    let room: RoomGeometry
    let isStill: Bool

    @ObservedObject private var lighting = RoomLighting.shared
    /// With "Reduce Motion" switched on in System Settings, the lights stay still.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let quiet = reduceMotion || isStill
        LightClock(isMoving: lighting.lightsOn && lighting.lightsMode != .steady && !quiet) { time in
            Canvas { context, size in
                context.blendMode = .plusLighter
                if lighting.lampOn {
                    let shade = room.point(fx: RoomLayout.lampShade.x, fy: RoomLayout.lampShade.y)
                    glow(in: context, at: shade, radius: 90 * room.scale, .lampGlow, 0.7 * lighting.lampLevel)
                }
                guard lighting.lightsOn else { return }
                let mode = quiet ? LightMode.steady : lighting.lightsMode
                for (i, p) in FairyLightPoints.all.enumerated() {
                    let center = room.point(fx: p.x, fy: p.y)
                    guard center.x > -20, center.x < size.width + 20,
                          center.y > -20, center.y < size.height + 20 else { continue }
                    let color = mode.color(lighting.lightsColor, time: time, speed: lighting.lightsSpeed, offset: p.x * 0.3)
                    let level = mode.bulbLevel(i, time: time, speed: lighting.lightsSpeed) * lighting.lightsLevel
                    let radius = (20 + CGFloat(i % 3) * 5) * max(0.4, room.scale)
                    glow(in: context, at: center, radius: radius, color, 0.85 * level)
                }
            }
        }
    }

    private func glow(in context: GraphicsContext, at center: CGPoint, radius: CGFloat, _ color: LightColor, _ level: Double) {
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(Gradient(colors: [color.color.opacity(level), color.color.opacity(0)]),
                                  center: center, startRadius: 0, endRadius: radius)
        )
    }
}
