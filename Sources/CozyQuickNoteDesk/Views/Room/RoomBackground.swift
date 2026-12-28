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

    /// The cork board, resting or lifted, in window coordinates.
    func board(isLifted: Bool, hasTabs: Bool) -> BoardPlace {
        BoardPlace(isLifted: isLifted, usual: rect(RoomLayout.boardFrame), usualCork: rect(RoomLayout.board),
                   desk: point(fx: 0, fy: BoardPlace.standing).y, window: size, hasTabs: hasTabs)
    }

    /// The size of the cork for which notes are measured.
    var usualCork: CGSize { rect(RoomLayout.board).size }

    /// Whether a point is on the glass of the window, and not on the wall around it or the piece with the switches.
    func isOnGlass(_ point: CGPoint, in style: RoomStyle) -> Bool {
        rect(style.glass).contains(point) && !rect(RoomLayout.windowWall).contains(point)
    }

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

/// The study room behind everything, in the light of the moment. Because light is laid over the whole
/// picture, a colour chosen for the string of lights reflects from everything in the room.
/// Optionally dimmed and blurred (and then still) so panels can sit on top of it.
struct RoomBackground: View {
    var dim: Double = 0
    var isBlurred = false
    var part = RoomPart.room
    var board = BoardBackground.cork

    /// Whether something on the desk reaches up in front of the resting board.
    static func hasThingsInFront(_ desk: DeskLayout) -> Bool {
        desk.visible.contains { $0.frame.intersects(RoomRenderer.front) }
    }

    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var shelf = ShelfLibrary.shared
    @ObservedObject private var scene = RoomWindow.shared
    @ObservedObject private var companion = CatCompanion.shared
    @ObservedObject private var season = RoomSeason.shared
    @ObservedObject private var choice = RoomChoice.shared
    /// With "Reduce Motion" switched on in System Settings, the lights stay still.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.daylight) private var daylight

    var body: some View {
        RoomPicture(look: look, part: part)
            .overlay {
                if part == .room, !isBlurred, let window = scene.look, window.view.isWindow, !WeatherSheet.sheets(for: window.weather).isEmpty {
                    WeatherPicture(look: WeatherLook(weather: window.weather, sky: Sky(in: daylight),
                                                     desk: desk.isEditing ? nil : desk.shown, season: season.current, hasKitten: companion.cat != nil,
                                                     moves: scene.weatherMoves && !reduceMotion, style: choice.style))
                }
            }
            .overlay(Color.black.opacity(dim))
            .allowsHitTesting(false)
            .accessibilityHidden(true)        // a picture of a room: nothing to read out
    }

    private var look: RoomLook {
        let strength = Daylight.lampStrength(in: daylight)
        let lamp = lighting.lampOn && !desk.layout.isPutAway(.lamp) ? lighting.lampLevel : 0
        let bulbs = lighting.lightsOn ? lighting.lightsLevel : 0
        let mode = reduceMotion ? LightMode.steady : choice.style.mode(lighting.lightsMode)
        return RoomLook(
            light: RoomLight(daylight: daylight, lamp: lamp * strength, bulbs: bulbs * strength * mode.roomShare,
                             bulbsColor: lighting.lightsColor, candle: scene.candleOn ? strength : 0,
                             panels: scene.look?.view == .hexagons ? bulbs * strength : 0),
            lampGlow: lamp, bulbsGlow: bulbs,
            mode: mode,
            speed: lighting.lightsSpeed, blurred: isBlurred,
            // The board looks the same whatever stands around it.
            desk: part == .board ? .standard : desk.isEditing && !isBlurred ? nil : desk.shown,
            lampFrame: desk.layout.frame(of: .lamp),
            shelf: part == .room ? shelf.content : .empty,
            window: part == .room ? scene.look : nil,
            catName: part == .room ? companion.cat?.name : nil,
            season: part == .board ? nil : season.current,
            background: board,
            candleMoves: part == .room && !reduceMotion,
            style: choice.style
        )
    }
}
