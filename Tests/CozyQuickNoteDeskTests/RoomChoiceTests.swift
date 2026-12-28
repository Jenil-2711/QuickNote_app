import AppKit
import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class RoomChoiceTests: XCTestCase {
    private func makeDefaults() throws -> UserDefaults { try XCTUnwrap(UserDefaults(suiteName: "RoomChoiceTests-\(UUID().uuidString)")) }

    func testEachRoomRemembersItsDesk() throws {
        let defaults = try makeDefaults(), desk = DeskArrangement(defaults: defaults), choice = RoomChoice(defaults: defaults, desk: desk)
        XCTAssertEqual(choice.style, .study)
        desk.putAway(.mug)
        choice.choose(.studio)
        XCTAssertEqual(desk.layout, .standard)
        desk.putAway(.plant)
        choice.choose(.study)
        XCTAssertTrue(desk.layout.isPutAway(.mug))
        XCTAssertFalse(desk.layout.isPutAway(.plant))
        choice.choose(.studio)

        // The next start.
        let again = DeskArrangement(defaults: defaults)
        XCTAssertTrue(again.layout.isPutAway(.plant))
        XCTAssertEqual(RoomChoice(defaults: defaults, desk: again).style, .studio)
    }

    /// Two rooms with the same look are still two rooms.
    func testEveryRoomHasItsOwnLightWallAndDesk() throws {
        let defaults = try makeDefaults(), desk = DeskArrangement(defaults: defaults), choice = RoomChoice(defaults: defaults, desk: desk)
        let light = RoomLighting(defaults: defaults), window = RoomWindow(defaults: defaults), first = NoteRoom.first.id, other = UUID()
        func enter(_ room: UUID) {
            choice.enter(room)
            light.enter(room)
            window.enter(room)
        }
        choice.choose(.studio)
        light.lightsColor = .sage
        light.lampOn = false
        window.choose(.stars)
        desk.putAway(.mug)
        enter(other)
        XCTAssertEqual(choice.style, .study)
        XCTAssertEqual(light.lightsColor, .warmWhite)
        XCTAssertTrue(light.lampOn)
        XCTAssertEqual(window.view, .wall)
        XCTAssertEqual(desk.layout, .standard)
        choice.choose(.studio)
        XCTAssertEqual(desk.layout, .standard)
        light.lampLevel = 0.3
        window.choose(.city)
        enter(first)
        XCTAssertEqual(choice.style, .studio)
        XCTAssertEqual(light.lightsColor, .sage)
        XCTAssertFalse(light.lampOn)
        XCTAssertEqual(light.lampLevel, 0.8)
        XCTAssertEqual(window.view, .stars)
        XCTAssertTrue(desk.layout.isPutAway(.mug))
        XCTAssertEqual(choice.style(of: other), .studio)

        // The next start, in the other room.
        defaults.set(other.uuidString, forKey: RoomKeys.shown)
        XCTAssertEqual(RoomLighting(defaults: defaults).lampLevel, 0.3)
        XCTAssertEqual(RoomWindow(defaults: defaults).view, .city)
        RoomKeys.forget(other, in: defaults)
        XCTAssertEqual(RoomWindow(defaults: defaults).view, .wall)
        defaults.removeObject(forKey: RoomKeys.shown)
        XCTAssertEqual(RoomWindow(defaults: defaults).view, .stars)
    }

    func testChangingTheRoomEndsArranging() throws {
        let defaults = try makeDefaults(), desk = DeskArrangement(defaults: defaults), choice = RoomChoice(defaults: defaults, desk: desk)
        desk.begin()
        choice.choose(.studio)
        XCTAssertFalse(desk.isEditing)
    }

    /// Every picture of the studio is as large as the one of the first room, or things would not fit.
    func testThePicturesOfTheStudioFit() throws {
        let names = ["room", "room_window", "room_open", "window_glass", "wall_free", "front_photo1", "front_photo2", "front_books", "cat_house", "cat_step", "cat_ledge"]
            + DeskItem.allCases.filter { $0 != .cushion && $0 != .lamp }.map { "item_\($0.rawValue)" }
        for prefix in RoomStyle.allCases.filter({ !$0.hasBulbs }).map(\.prefix) {
            for name in names {
                let first = try XCTUnwrap(AppResources.cgImage(name), name), second = try XCTUnwrap(AppResources.cgImage(prefix + name), prefix + name)
                XCTAssertEqual(first.width, second.width, prefix + name)
                XCTAssertEqual(first.height, second.height, prefix + name)
            }
            for name in ["led", "light_bulbs"] { XCTAssertNotNil(AppResources.cgImage(prefix + name), prefix + name) }
        }
        for style in RoomStyle.allCases { XCTAssertNotNil(AppResources.cgImage("small_\(style.rawValue)")) }
        for season in Season.allCases {
            for name in ["room", "room_window", "room_open", "window_glass", "wall_free", "front_photo1", "front_photo2", "front_books"] {
                XCTAssertNotNil(AppResources.cgImage("studio_season_\(season.rawValue)_\(name)"), "\(season) \(name)")
            }
        }
        for name in ["wall_stars", "wall_starsGlow", "view_skyline_day", "view_skyline_sunset", "view_skyline_night", "view_street_day", "view_street_sunset", "view_street_night"] { XCTAssertNotNil(AppResources.cgImage(name), name) }
    }

    func testAHighRiseGetsItsViewButYourOwnChoiceStays() throws {
        let defaults = try makeDefaults(), choice = RoomChoice(defaults: defaults, desk: DeskArrangement(defaults: defaults)), window = RoomWindow(defaults: defaults), other = UUID()
        choice.onView = { window.lookAgain() }
        choice.choose(.highrise)
        XCTAssertEqual(window.view, .skyline)
        window.choose(.sea)
        choice.choose(.study)
        choice.choose(.highrise)
        XCTAssertEqual(window.view, .sea)
        choice.choose(.highrise, for: other)               // a new room, before you go there
        XCTAssertEqual(window.view, .sea)
        window.enter(other)
        XCTAssertEqual(window.view, .skyline)
    }

    func testTheViewOfALookGoesWithIt() throws {
        let defaults = try makeDefaults(), choice = RoomChoice(defaults: defaults, desk: DeskArrangement(defaults: defaults)), window = RoomWindow(defaults: defaults)
        choice.onView = { window.lookAgain() }
        for style in RoomStyle.allCases + [.highrise, .study] {
            choice.choose(style)
            XCTAssertEqual(window.view, style.usualView, style.label)
        }
    }

    func testOnlyTheGlassOpensThePanelOfTheWindow() {
        let room = RoomGeometry(size: CGSize(width: 1200, height: 750)), wood = CGPoint(x: 420, y: 150), glass = CGPoint(x: 560, y: 100)
        XCTAssertTrue(room.isOnGlass(wood, in: .study))
        XCTAssertFalse(room.isOnGlass(wood, in: .attic))
        XCTAssertFalse(room.isOnGlass(CGPoint(x: 230, y: 300), in: .train), "a curtain")
        for style in RoomStyle.allCases {
            XCTAssertTrue(room.isOnGlass(glass, in: style), style.label)
            XCTAssertFalse(room.isOnGlass(CGPoint(x: 600, y: 700), in: style), "the desk")
        }
    }

    func testTheRoomsCanBeDrawn() {
        _ = NSApplication.shared
        for view in [AnyView(RoomsPanel()), AnyView(RoomsButton()), AnyView(RoomEditorPanel(editor: .new)), AnyView(RoomEditorPanel(editor: .change(NoteRoom.first.id)))] {
            let host = NSHostingView(rootView: view.frame(width: 900, height: 640))
            host.frame = NSRect(x: 0, y: 0, width: 900, height: 640)
            host.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(host.fittingSize.width, 0)
        }
        for view in [AnyView(RoomsPanel()), AnyView(RoomEditorPanel(editor: .new))] {
            XCTAssertLessThan(NSHostingView(rootView: view).fittingSize.height, 620, "it fits the smallest window")
        }
    }

    // MARK: - Painting

    /// The average colour of part of a picture, given as fractions from the top left corner.
    private func average(_ image: CGImage?, _ area: CGRect) throws -> LightColor {
        let image = try XCTUnwrap(image), w = CGFloat(image.width), h = CGFloat(image.height)
        let part = try XCTUnwrap(image.cropping(to: CGRect(x: area.minX * w, y: area.minY * h, width: area.width * w, height: area.height * h)))
        var pixels = [UInt8](repeating: 0, count: 32 * 32 * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.interpolationQuality = .high
        context.draw(part, in: CGRect(x: 0, y: 0, width: 32, height: 32))
        func mean(_ channel: Int) -> Double { Double(stride(from: channel, to: pixels.count, by: 4).reduce(0) { $0 + Int(pixels[$1]) }) / 1024 / 255 }
        return LightColor(red: mean(0), green: mean(1), blue: mean(2))
    }

    private func night(_ bulbs: Double, _ color: LightColor = .warmWhite, lamp: Double = 0) -> RoomLight {
        RoomLight(daylight: Daylight.night, lamp: lamp, bulbs: bulbs, bulbsColor: color)
    }

    func testTheStripsGiveTheRoomTheirColour() throws {
        let renderer = RoomRenderer()
        renderer.use(.studio)
        let wall = CGRect(x: 0.4, y: 0.05, width: 0.2, height: 0.05), strip = CGRect(x: 0.4, y: 0.0327, width: 0.2, height: 0.003)
        let off = try average(renderer.picture(night(0), blurred: false), wall)
        XCTAssertLessThan(off.brightness, 0.15)
        let warm = renderer.picture(night(0.68, lamp: 0.68), blurred: false)
        XCTAssertGreaterThan(try average(warm, wall).brightness, off.brightness * 1.8)
        for area in [wall, CGRect(x: 0.18, y: 0.70, width: 0.04, height: 0.05)] {       // also behind the lamp
            let light = try average(warm, area)
            XCTAssertGreaterThan(light.red, light.green)
            XCTAssertGreaterThan(light.green, light.blue)
        }
        let blue = renderer.picture(night(0.68, LightColor(red: 0.35, green: 0.48, blue: 1)), blurred: false)
        XCTAssertGreaterThan(try average(blue, wall).blue, try average(blue, wall).red * 1.8)
        XCTAssertGreaterThan(try average(blue, strip).brightness, try average(blue, wall).brightness * 1.5)
    }

    func testGoingBackPaintsTheFirstRoomAgain() throws {
        let renderer = RoomRenderer(), wall = CGRect(x: 0.4, y: 0.1, width: 0.2, height: 0.05), day = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite)
        let first = try average(renderer.picture(day, blurred: false), wall)
        renderer.use(.studio)
        XCTAssertLessThan(try average(renderer.picture(day, blurred: false), wall).brightness, first.brightness * 0.7)
        renderer.use(.study)
        XCTAssertEqual(try average(renderer.picture(day, blurred: false), wall).brightness, first.brightness, accuracy: 0.005)
    }

    func testTheBoardHasABlackFrameAndTheSameCork() throws {
        let light = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite), renderer = RoomRenderer()
        let frame = CGRect(x: 0.2, y: 0.008, width: 0.6, height: 0.018), cork = CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4)
        let first = renderer.board(light)
        renderer.use(.studio)
        let second = renderer.board(light)
        XCTAssertLessThan(try average(second, frame).brightness, try average(first, frame).brightness * 0.6)
        XCTAssertEqual(try average(second, cork).brightness, try average(first, cork).brightness, accuracy: 0.05)
    }

    func testTheHighRiseHasSteelAndTheCityBehindIt() throws {
        let renderer = RoomRenderer(), look = WindowLook(view: .skyline, weather: .clear)
        renderer.use(.highrise)
        let day = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite), sky = CGRect(x: 0.36, y: 0.07, width: 0.1, height: 0.06)
        let above = try average(renderer.picture(day, window: look, blurred: false), sky)
        XCTAssertGreaterThan(above.blue, above.red + 0.1)
        XCTAssertLessThan(try average(renderer.picture(night(0), window: look, blurred: false), sky).brightness, above.brightness * 0.4)
        let concrete = try average(renderer.picture(day, blurred: false), sky)
        XCTAssertEqual(concrete.red, concrete.blue, accuracy: 0.08)
        let frame = try average(renderer.board(day), CGRect(x: 0.2, y: 0.008, width: 0.6, height: 0.018))
        XCTAssertEqual(frame.red, frame.blue, accuracy: 0.08)
        let warm = try average(renderer.picture(night(0.68, lamp: 0.68), window: look, blurred: false), CGRect(x: 0.02, y: 0.70, width: 0.03, height: 0.05))
        XCTAssertGreaterThan(warm.red, warm.green)
    }

    func testTheLibraryIsWarmAndItsWindowOpensBetweenTheBooks() throws {
        let renderer = RoomRenderer(), books = CGRect(x: 0.36, y: 0.05, width: 0.12, height: 0.08)
        renderer.use(.library)
        let dark = try average(renderer.picture(night(0), blurred: false), books)
        let lit = try average(renderer.picture(night(0.68), blurred: false), books)
        XCTAssertGreaterThan(lit.brightness, dark.brightness * 1.3)
        XCTAssertGreaterThan(lit.red, lit.blue)
        let day = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite)
        let outside = try average(renderer.picture(day, window: WindowLook(view: .sea, weather: .clear), blurred: false), books)
        XCTAssertGreaterThan(outside.brightness, try average(renderer.picture(day, blurred: false), books).brightness * 1.5)
    }

    func testTheTrainKeepsItsWindowAndCurtains() throws {
        let renderer = RoomRenderer(), glass = CGRect(x: 0.36, y: 0.10, width: 0.12, height: 0.08), curtain = CGRect(x: 0.172, y: 0.12, width: 0.04, height: 0.1)
        renderer.use(.train)
        let day = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite)
        for look in [nil, WindowLook(view: .hills, weather: .clear), WindowLook(view: .stars, weather: .clear)] {
            let red = try average(renderer.picture(day, window: look, blurred: false), curtain)
            XCTAssertGreaterThan(red.red, red.green * 1.8)
        }
        let hills = try average(renderer.picture(day, window: WindowLook(view: .hills, weather: .clear), blurred: false), glass)
        let blind = try average(renderer.picture(day, blurred: false), glass)
        XCTAssertGreaterThan(hills.blue, blind.blue + 0.1)
        XCTAssertGreaterThan(blind.red, blind.blue)
    }

    func testTheAtticHasARoundWindowInAWoodenWall() throws {
        let renderer = RoomRenderer(), day = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite)
        let glass = CGRect(x: 0.51, y: 0.08, width: 0.04, height: 0.06), corner = CGRect(x: 0.40, y: 0.05, width: 0.012, height: 0.02)
        renderer.use(.attic)
        let open = renderer.picture(day, window: WindowLook(view: .sea, weather: .clear), blurred: false), closed = renderer.picture(day, blurred: false)
        XCTAssertGreaterThan(try average(open, glass).blue, try average(open, glass).red)
        XCTAssertGreaterThan(try average(closed, glass).red, try average(closed, glass).blue)
        // beside the round window there is wood, with every view
        XCTAssertEqual(try average(open, corner).red, try average(closed, corner).red, accuracy: 0.03)
        XCTAssertGreaterThan(try average(open, corner).red, try average(open, corner).blue)
    }

    func testTheCafeHasAStreetThatStaysQuietAtNight() throws {
        let renderer = RoomRenderer(), look = WindowLook(view: .street, weather: .clear), glass = CGRect(x: 0.20, y: 0.24, width: 0.18, height: 0.08)
        renderer.use(.cafe)
        let day = RoomLight(daylight: Daylight.day, lamp: 0, bulbs: 0, bulbsColor: .warmWhite)
        let bright = try average(renderer.picture(day, window: look, blurred: false), glass), late = try average(renderer.picture(night(0), window: look, blurred: false), glass)
        XCTAssertLessThan(late.brightness, bright.brightness * 0.6)
        XCTAssertLessThan(late.brightness, 0.35, "nothing glares at night")
        let linen = try average(renderer.picture(day, blurred: false), glass)
        XCTAssertGreaterThan(linen.red, linen.blue)
    }

    func testEveryViewHasItsSymbol() {
        for view in WindowView.allCases { XCTAssertNotNil(NSImage(systemSymbolName: view.icon, accessibilityDescription: nil), view.icon) }
    }

    func testStarsShineAtNightInBothRooms() throws {
        let renderer = RoomRenderer(), sky = CGRect(x: 0.25, y: 0.12, width: 0.15, height: 0.1)
        for style in RoomStyle.allCases {
            renderer.use(style)
            let stars = try average(renderer.picture(night(0), window: WindowLook(view: .stars, weather: .clear), blurred: false), sky)
            let bricks = try average(renderer.picture(night(0), window: WindowLook(view: .brick, weather: .clear), blurred: false), sky)
            XCTAssertGreaterThan(stars.blue, stars.red, style.label)
            XCTAssertNotEqual(stars.brightness, bricks.brightness, accuracy: 0.001)
            XCTAssertLessThan(stars.brightness, 0.35, "nothing glares at night")
        }
    }

    func testStripsHaveNoBulbs() throws {
        let view = RoomNSView(frame: NSRect(x: 0, y: 0, width: 1200, height: 750))
        view.look = RoomLook(light: night(0.6), lampGlow: 0, bulbsGlow: 0.8, mode: .steady, speed: 0.4, blurred: false, style: .studio)
        XCTAssertEqual(view.look?.style, .studio)
        XCTAssertFalse(view.isMoving)
    }
}
