import AppKit
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class RoomPaintingTests: XCTestCase {
    private let renderer = RoomRenderer()

    private func light(_ daylight: LightColor, lamp: Double = 0, bulbs: Double = 0, _ color: LightColor = .warmWhite) -> RoomLight {
        RoomLight(daylight: daylight, lamp: lamp, bulbs: bulbs, bulbsColor: color)
    }

    /// The average colour of part of a picture, given as fractions from the top left corner.
    private func average(_ image: CGImage?, _ area: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) throws -> LightColor {
        let image = try XCTUnwrap(image)
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let part = try XCTUnwrap(image.cropping(to: CGRect(x: area.minX * w, y: area.minY * h, width: area.width * w, height: area.height * h)))
        var pixels = [UInt8](repeating: 0, count: 32 * 32 * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.interpolationQuality = .high
        context.draw(part, in: CGRect(x: 0, y: 0, width: 32, height: 32))
        func mean(_ channel: Int) -> Double {
            Double(stride(from: channel, to: pixels.count, by: 4).reduce(0) { $0 + Int(pixels[$1]) }) / 1024 / 255
        }
        return LightColor(red: mean(0), green: mean(1), blue: mean(2))
    }

    func testNightIsDarkerThanDayAndTheLampHelps() throws {
        let day = try average(renderer.picture(light(Daylight.day), blurred: false)).brightness
        let night = try average(renderer.picture(light(Daylight.night), blurred: false)).brightness
        let lit = try average(renderer.picture(light(Daylight.night, lamp: 0.8), blurred: false)).brightness
        XCTAssertGreaterThan(day, night * 2)
        XCTAssertGreaterThan(lit, night)
    }

    func testAColouredLightReachesTheWallTheShelvesAndTheDesk() throws {
        let red = LightColor(red: 1, green: 0.2, blue: 0.2)
        let plain = renderer.picture(light(Daylight.night), blurred: false)
        let tinted = renderer.picture(light(Daylight.night, bulbs: 0.8, red), blurred: false)
        for area in [CGRect(x: 0.4, y: 0.15, width: 0.2, height: 0.04),        // wall
                     CGRect(x: 0.84, y: 0.2, width: 0.08, height: 0.08),       // books on a shelf
                     CGRect(x: 0.36, y: 0.95, width: 0.3, height: 0.04)] {     // desk
            let before = try average(plain, area), after = try average(tinted, area)
            XCTAssertGreaterThan(after.red / after.green, before.red / before.green, "\(area)")
        }
    }

    func testTheBoardIsLitLikeTheRoom() throws {
        let day = try average(renderer.board(light(LightColor(red: 1, green: 1, blue: 1))))
        let night = try average(renderer.board(light(LightColor(red: 0.3, green: 0.3, blue: 0.4))))
        XCTAssertGreaterThan(day.red, day.blue + 0.1)                       // brown cork, not the wall
        XCTAssertLessThan(night.brightness, day.brightness * 0.6)
        let picture = try XCTUnwrap(renderer.board(light(LightColor(red: 1, green: 1, blue: 1))))
        XCTAssertEqual(Double(picture.width) / Double(picture.height),
                       Double(RoomLayout.boardFrame.width * RoomLayout.imageSize.width / (RoomLayout.boardFrame.height * RoomLayout.imageSize.height)), accuracy: 0.01)
    }

    func testEveryBackgroundHasTheSameFrameAndDarkensWithTheRoom() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1)), night = light(LightColor(red: 0.3, green: 0.3, blue: 0.4))
        let surface = CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4), wood = CGRect(x: 0.2, y: 0.005, width: 0.6, height: 0.012)
        let cork = renderer.board(day)
        for background in BoardBackground.allCases {
            let picture = renderer.board(day, background)
            XCTAssertNotNil(AppResources.bundle.url(forResource: background.picture, withExtension: "jpg"), background.label)
            XCTAssertEqual(try average(picture, wood).brightness, try average(cork, wood).brightness, accuracy: 0.02, background.label)
            XCTAssertLessThan(try average(renderer.board(night, background), surface).brightness, try average(picture, surface).brightness * 0.6, background.label)
        }
        XCTAssertGreaterThan(try average(renderer.board(day, .white), surface).brightness, try average(cork, surface).brightness + 0.1)
        XCTAssertLessThan(try average(renderer.board(day, .chalk), surface).brightness, try average(cork, surface).brightness - 0.1)
        XCTAssertGreaterThan(try average(renderer.board(day, .felt), surface).green, try average(renderer.board(day, .felt), surface).red)
    }

    func testTheCushionAndTheLedgeComeWithTheKitten() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1)), sea = WindowLook(view: .sea, weather: .clear)
        let cushion = CatPlace.part(CatPlace.cushion.insetBy(dx: 60, dy: 40)), plank = CatPlace.part(CGRect(x: 1870, y: 903, width: 100, height: 8))
        var desk = DeskLayout.standard
        let without = renderer.picture(day, desk: desk, window: sea, blurred: false)
        desk.cushion = .blue
        let blue = renderer.picture(day, desk: desk, window: sea, catName: "Mo", blurred: false)
        desk.cushion = .pink
        let pink = renderer.picture(day, desk: desk, window: sea, catName: "Mo", blurred: false)
        XCTAssertGreaterThan(try average(blue, cushion).blue, try average(without, cushion).blue + 0.1)
        XCTAssertGreaterThan(try average(pink, cushion).red, try average(blue, cushion).red + 0.1)
        XCTAssertGreaterThan(try average(blue, plank).red, try average(blue, plank).blue + 0.1)              // wood in front of the sea
        XCTAssertLessThan(try average(without, plank).red, try average(without, plank).blue)
    }

    func testOnlyTheThingsStandInFrontOfTheBoard() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1))
        let picture = try XCTUnwrap(renderer.thingsInFront(day, desk: .standard))
        let front = RoomRenderer.front, pencils = RoomLayout.frame(of: .pencils)
        func part(_ area: CGRect) -> CGRect {
            CGRect(x: (area.minX - front.minX) / front.width, y: (area.minY - front.minY) / front.height,
                   width: area.width / front.width, height: area.height / front.height)
        }
        // Clear pixels count as black here.
        let beside = try average(picture, CGRect(x: 0.05, y: 0.1, width: 0.2, height: 0.3))
        XCTAssertEqual(beside.brightness, 0, accuracy: 0.01)
        let tips = try average(picture, part(CGRect(x: pencils.minX, y: pencils.minY + 0.01, width: pencils.width, height: 0.03)))
        XCTAssertGreaterThan(tips.brightness, 0.02)
    }

    func testTheViewIsSeenThroughTheWindowOnly() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1))
        let wall = renderer.picture(day, blurred: false)
        let sky = CGRect(x: 0.395, y: 0.115, width: 0.025, height: 0.03), books = RoomLayout.books[4].frame, desk = CGRect(x: 0.36, y: 0.95, width: 0.3, height: 0.04)
        for view in WindowView.drawn {
            let picture = renderer.picture(day, window: WindowLook(view: view, weather: .clear), blurred: false)
            // What you see there is the view itself: a blue sky, or a yellow house in the street.
            let seen = try average(picture, sky), above = CGFloat(RoomLayout.deskTop)
            let outside = try average(AppResources.cgImage("view_\(view.picture(in: .clear))_day"), CGRect(x: sky.minX, y: sky.minY / above, width: sky.width, height: sky.height / above))
            for (one, other) in [(seen.red, outside.red), (seen.green, outside.green), (seen.blue, outside.blue)] {
                XCTAssertEqual(one, other, accuracy: 0.06, view.rawValue)
            }
            for area in [books, desk] {
                XCTAssertEqual(try average(picture, area).brightness, try average(wall, area).brightness, accuracy: 0.03, view.rawValue)
            }
        }
    }

    func testAnotherWallIsSeenBehindTheThingsOnly() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1)), cream = renderer.picture(day, blurred: false)
        let wall = CGRect(x: 0.395, y: 0.17, width: 0.2, height: 0.1), books = RoomLayout.books[4].frame, desk = CGRect(x: 0.36, y: 0.95, width: 0.3, height: 0.04)
        for view in [WindowView.wood, .hexagons, .brick] {
            let picture = renderer.picture(day, window: WindowLook(view: view, weather: .clear), blurred: false)
            XCTAssertLessThan(try average(picture, wall).brightness, try average(cream, wall).brightness - 0.2, view.rawValue)
            for area in [books, desk] {
                XCTAssertEqual(try average(picture, area).brightness, try average(cream, area).brightness, accuracy: 0.03, view.rawValue)
            }
        }
    }

    func testTheHexagonsShineInTheColourOfTheLights() throws {
        let look = WindowLook(view: .hexagons, weather: .clear), wall = CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.5)
        var lit = light(Daylight.night, LightColor(red: 1, green: 0.1, blue: 0.1))
        let dark = try average(renderer.picture(lit, window: look, blurred: false), wall)
        lit.panels = 0.8
        let shining = try average(renderer.picture(lit, window: look, blurred: false), wall)
        XCTAssertGreaterThan(shining.red, dark.red + 0.03)
        XCTAssertEqual(shining.blue, dark.blue, accuracy: 0.03)
        XCTAssertLessThan(shining.brightness, 0.4)                          // calm in a dark room
    }

    func testTheHouseOfTheKittenIsPaintedWithItsName() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1)), house = CatPlace.part(CatPlace.house), sign = CatPlace.part(CatPlace.sign)
        let empty = renderer.picture(day, blurred: false)
        let blank = renderer.picture(day, catName: " ", blurred: false), short = renderer.picture(day, catName: "Mo", blurred: false)
        XCTAssertLessThan(try average(short, house).blue, try average(empty, house).blue - 0.1)                          // wood, no cream wall
        // Every name leaves ink on the sign, whether it is written large or small.
        for name in ["Mo", "Mochi", "Marshmallow"] {
            let written = renderer.picture(day, catName: name, blurred: false)
            XCTAssertLessThan(try average(written, sign).brightness, try average(blank, sign).brightness - 0.02, name)
        }
        let sky = CGRect(x: 0.4, y: 0.2, width: 0.2, height: 0.1)
        XCTAssertEqual(try average(short, sky).brightness, try average(empty, sky).brightness, accuracy: 0.005)
    }

    func testTheLeavesChangeWithTheSeason() throws {
        let day = light(LightColor(red: 1, green: 1, blue: 1)), ivy = CGRect(x: 0.86, y: 0.02, width: 0.12, height: 0.12), desk = CGRect(x: 0.36, y: 0.95, width: 0.3, height: 0.04)
        let plain = renderer.picture(day, blurred: false)
        XCTAssertGreaterThan(try average(plain, ivy).green, try average(plain, ivy).red)                                  // green leaves
        let autumn = try average(renderer.picture(day, season: .autumn, blurred: false), ivy)
        XCTAssertGreaterThan(autumn.red, autumn.green + 0.1)
        let winter = try average(renderer.picture(day, season: .winter, blurred: false), ivy)
        XCTAssertGreaterThan(winter.brightness, try average(plain, ivy).brightness + 0.02)                                // snow
        for season in Season.allCases {
            for window in [nil, WindowLook(view: .sea, weather: .clear), WindowLook(view: .brick, weather: .clear)] {
                let picture = renderer.picture(day, window: window, season: season, blurred: false)
                XCTAssertEqual(try average(picture, desk).brightness, try average(plain, desk).brightness, accuracy: 0.01, season.rawValue)
            }
            for name in ["room.jpg", "room_window.jpg", "room_open.jpg", "window_glass.png", "wall_free.png", "front_photo1.png", "front_photo2.png",
                         "front_books.png", "item_books.png"] {
                let file = "season_\(season.rawValue)_\(name)".split(separator: ".")
                XCTAssertNotNil(AppResources.bundle.url(forResource: String(file[0]), withExtension: String(file[1])), "\(season) \(name)")
            }
        }
    }

    func testSeasonsFollowTheCalendarUntilYouChoose() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "RoomSeasonTests-\(UUID().uuidString)"))
        let first = RoomSeason(defaults: defaults, outside: .winter)
        XCTAssertEqual(first.current, .winter)
        first.show(.autumn)
        XCTAssertEqual(RoomSeason(defaults: defaults, outside: .winter).current, .autumn)
        first.isOn = false
        XCTAssertNil(RoomSeason(defaults: defaults, outside: .winter).current)
        first.show(nil)
        XCTAssertEqual(RoomSeason(defaults: defaults, outside: .summer).current, .summer)
    }

    func testTheViewIsDarkAtNight() throws {
        let look = WindowLook(view: .sea, weather: .clear), sky = CGRect(x: 0.395, y: 0.115, width: 0.025, height: 0.03)
        let day = try average(renderer.picture(light(Daylight.day), window: look, blurred: false), sky).brightness
        let night = try average(renderer.picture(light(Daylight.night), window: look, blurred: false), sky).brightness
        XCTAssertLessThan(night, day * 0.35)
    }

    func testYourOwnPictureIsSeenOutside() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let store = PhotoStore(directory: folder)
        let name = try store.add(makePicture(LightColor(red: 1, green: 0, blue: 0), width: 900, height: 600), longestSide: 2400)
        let picture = RoomRenderer(photos: store).picture(light(LightColor(red: 1, green: 1, blue: 1)),
                                                          window: WindowLook(view: .own, weather: .clear, picture: name), blurred: false)
        let seen = try average(picture, CGRect(x: 0.395, y: 0.115, width: 0.025, height: 0.03))
        XCTAssertGreaterThan(seen.red, seen.blue + 0.5)
    }

    func testEveryViewAndEveryWeatherCanBePainted() throws {
        for view in WindowView.drawn {
            for weather in [Weather.clear, .snow] {
                for hour in ["day", "sunset", "night"] { XCTAssertNotNil(AppResources.cgImage("view_\(view.picture(in: weather))_\(hour)")) }
            }
        }
        for weather in Weather.allCases {
            for sheet in WeatherSheet.sheets(for: weather) {
                let picture = try XCTUnwrap(renderer.paint(sheet, Sky(in: Daylight.day)), weather.rawValue)
                XCTAssertGreaterThan(try average(picture).brightness, 0.0005, weather.rawValue)                          // not empty
            }
        }
        XCTAssertNotNil(renderer.candle())
    }

    func testTheCandleLightsItsShelf() throws {
        var lit = light(Daylight.night)
        lit.candle = 1
        let shelf = CGRect(x: 0.89, y: 0.46, width: 0.03, height: 0.03), far = CGRect(x: 0.05, y: 0.62, width: 0.02, height: 0.02)
        let dark = renderer.picture(light(Daylight.night), blurred: false), bright = renderer.picture(lit, blurred: false)
        XCTAssertGreaterThan(try average(bright, shelf).red, try average(dark, shelf).red + 0.03)
        XCTAssertEqual(try average(bright, far).red, try average(dark, far).red, accuracy: 0.02)
    }

    func testTheWeatherRestsWhenNobodyIsLooking() async throws {
        let look = WeatherLook(weather: .snow, sky: Sky(in: Daylight.day), desk: .standard, moves: true)
        let view = WeatherNSView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))                                    // not in any window
        view.look = look
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertFalse(view.isMoving)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false                     // never shown on screen
        window.contentView = view
        defer { window.close() }
        view.movesEvenInBackground = true
        XCTAssertTrue(view.isMoving)
        view.look?.moves = false
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertFalse(view.isMoving)
    }

    /// Like the lights: measured on GitHub only, because it has to show a window.
    func testFallingRainCostsTheAppAlmostNothing() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CI"] != nil, "measured on GitHub only")
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = WeatherNSView(frame: NSRect(x: 0, y: 0, width: 1200, height: 780))
        view.movesEvenInBackground = true
        window.contentView = view
        window.orderFrontRegardless()
        defer { window.close() }
        for weather in Weather.allCases where weather.canMove {
            view.look = WeatherLook(weather: weather, sky: Sky(in: Daylight.day), desk: .standard, moves: true)
            try await Task.sleep(nanoseconds: 2_000_000_000)
            let start = processorTime()
            try await Task.sleep(nanoseconds: 5_000_000_000)
            let share = (processorTime() - start) / 5
            print("ROOM \(weather.rawValue): \(String(format: "%.1f", share * 100))% of one core")
            XCTAssertLessThan(share, 0.10, weather.rawValue)
        }
    }

    func testDeskItemsStandTheRightWayUpInTheRightPlace() throws {
        // The mug is pink and the wooden desk around it is not: a flipped picture would fail here.
        let picture = renderer.picture(light(LightColor(red: 1, green: 1, blue: 1)), blurred: false)
        let mug = RoomLayout.frame(of: .mug)
        let body = try average(picture, CGRect(x: mug.minX + mug.width * 0.2, y: mug.midY, width: mug.width * 0.2, height: mug.height * 0.3))
        let desk = try average(picture, CGRect(x: 0.36, y: 0.96, width: 0.05, height: 0.03))
        XCTAssertGreaterThan(body.brightness, desk.brightness + 0.15)
    }

    func testTheLightMovesWithTheLamp() throws {
        let right = CGRect(x: 0.72, y: 0.93, width: 0.1, height: 0.05)
        var desk = DeskLayout()
        desk.move(.lamp, dx: 0.62, dy: 0.1)
        let night = light(Daylight.night, lamp: 0.8)
        let usual = try average(renderer.picture(night, blurred: false), right).brightness
        let moved = try average(renderer.picture(night, desk: desk, lamp: desk.frame(of: .lamp), blurred: false), right).brightness
        XCTAssertGreaterThan(moved, usual * 1.2)
    }

    /// A plain picture in one colour, as a file.
    private func makePicture(_ color: LightColor, width: Int, height: Int) throws -> URL {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-\(UUID().uuidString).png")
        try XCTUnwrap(NSBitmapImageRep(cgImage: XCTUnwrap(context.makeImage())).representation(using: .png, properties: [:])).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testAPhotoFillsItsFrameAndOnlyThat() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let store = PhotoStore(directory: folder)
        let blue = try store.add(makePicture(LightColor(red: 0, green: 0, blue: 1), width: 3000, height: 1000))
        XCTAssertEqual(store.image(blue)?.width, PhotoStore.longestSide)                  // a small copy

        let renderer = RoomRenderer(photos: store)
        let day = light(LightColor(red: 1, green: 1, blue: 1))
        for i in RoomLayout.photoFrames.indices {
            var shelf = ShelfContent()
            shelf.setPhoto(FramePhoto(file: blue), at: i)
            let frame = RoomLayout.photoFrames[i]
            let inside = CGRect(x: frame.middle.x - frame.size.width * 0.3, y: frame.middle.y - frame.size.height * 0.4,
                                width: frame.size.width * 0.5, height: frame.size.height * 0.8)
            let seen = try average(renderer.picture(day, shelf: shelf, blurred: false), inside)
            XCTAssertGreaterThan(seen.blue, seen.red + 0.5, "frame \(i)")
            let beside = CGRect(x: 0.4, y: 0.3, width: 0.2, height: 0.2)
            XCTAssertEqual(try average(renderer.picture(day, shelf: shelf, blurred: false), beside).brightness,
                           try average(renderer.picture(day, blurred: false), beside).brightness, accuracy: 0.005)
        }
        store.remove(blue)
        XCTAssertNil(store.image(blue))
    }

    func testAFileThatIsNoPictureIsRefused() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-\(UUID().uuidString).jpg")
        try Data("not a picture".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try PhotoStore(directory: FileManager.default.temporaryDirectory).add(url))
        XCTAssertNil(PhotoStore().image("../notes.json"))
    }

    func testATitleIsPaintedOnItsOwnBook() throws {
        var shelf = ShelfContent()
        shelf.setBook(ShelfBook(title: "Dune", status: .finished), at: 2)                 // a dark green spine, light letters
        let day = light(LightColor(red: 1, green: 1, blue: 1))
        let plain = renderer.picture(day, blurred: false), titled = renderer.picture(day, shelf: shelf, blurred: false)
        let named = RoomLayout.books[2].frame, other = RoomLayout.books[4].frame
        XCTAssertGreaterThan(try average(titled, named).brightness, try average(plain, named).brightness + 0.01)
        XCTAssertEqual(try average(titled, other).brightness, try average(plain, other).brightness, accuracy: 0.005)
    }

    func testTheListOfTitlesIsThere() {
        XCTAssertEqual(ShelfLibrary.titles.all.count, 1000)
        XCTAssertEqual(ShelfLibrary.titles.matches("atomic hab"), ["Atomic Habits"])
        XCTAssertFalse(ShelfLibrary.titles.all.contains { $0.count > ShelfBook.longestTitle })
    }

    func testAnItemPutAwayIsNotPainted() throws {
        var desk = DeskLayout()
        desk.putAway(.notebook)
        let day = light(LightColor(red: 1, green: 1, blue: 1))
        let place = RoomLayout.frame(of: .notebook).insetBy(dx: 0.03, dy: 0.02)
        let with = try average(renderer.picture(day, blurred: false), place).brightness
        let without = try average(renderer.picture(day, desk: desk, blurred: false), place).brightness
        let empty = try average(renderer.picture(day, desk: nil, blurred: false), place).brightness
        XCTAssertGreaterThan(with, without + 0.15)              // the pink notebook is lighter than the wood
        XCTAssertEqual(without, empty, accuracy: 0.01)
    }

    func testPaintingIsQuick() {
        _ = renderer.picture(light(Daylight.day), blurred: false)               // the first one also loads the pictures
        let start = Date()
        for i in 0..<5 { _ = renderer.picture(light(Daylight.night, lamp: 0.5, bulbs: Double(i) / 5), blurred: false) }
        let each = Date().timeIntervalSince(start) / 5
        print("ROOM painting: \(Int(each * 1000)) ms")
        XCTAssertLessThan(each, 0.5)
    }

    private func processorTime() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }

    /// How much of one processor core the app itself uses while the lights move. It has to show a window
    /// for half a minute, so it runs only on GitHub and never pops up on your own screen.
    func testMovingLightsCostTheAppAlmostNothing() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CI"] != nil, "measured on GitHub only")
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = RoomNSView(frame: NSRect(x: 0, y: 0, width: 1200, height: 780))
        view.movesEvenInBackground = true
        window.contentView = view
        window.orderFrontRegardless()
        defer { window.close() }

        for mode in LightMode.allCases {
            view.look = RoomLook(light: light(Daylight.night, lamp: 0.6, bulbs: 0.6), lampGlow: 0.8, bulbsGlow: 0.8,
                                 mode: mode, speed: 0.4, blurred: false)
            try await Task.sleep(nanoseconds: 2_000_000_000)                    // let the first picture appear
            XCTAssertEqual(view.isMoving, mode != .steady)
            let start = processorTime()
            try await Task.sleep(nanoseconds: 6_000_000_000)
            let share = (processorTime() - start) / 6
            print("ROOM \(mode.rawValue): \(String(format: "%.1f", share * 100))% of one core")
            XCTAssertLessThan(share, 0.10, mode.rawValue)
        }
    }

    func testANewColourDoesNotRestartTheMovement() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false                     // never shown on screen
        let view = RoomNSView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        view.movesEvenInBackground = true
        window.contentView = view
        defer { window.close() }
        func look(_ color: LightColor, speed: Double = 0.4) -> RoomLook {
            RoomLook(light: light(Daylight.night, bulbs: 0.6, color), lampGlow: 0, bulbsGlow: 0.8, mode: .chase, speed: speed, blurred: false)
        }
        view.look = look(.warmWhite)
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertTrue(view.isMoving)
        XCTAssertEqual(view.rounds, 0)

        view.look = look(LightColor(red: 0.3, green: 0.4, blue: 1))
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertTrue(view.isMoving)
        XCTAssertEqual(view.rounds, 0)                          // still the first, unbroken movement

        view.look = look(.warmWhite, speed: 0.9)
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertTrue(view.isMoving)
        XCTAssertGreaterThan(view.rounds, 0)                    // a new speed carries on from where it was
    }

    func testNothingMovesWhenNobodyIsLooking() async throws {
        let view = RoomNSView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))      // not in any window
        view.look = RoomLook(light: light(Daylight.night, bulbs: 0.6), lampGlow: 0, bulbsGlow: 0.8, mode: .twinkle, speed: 0.4, blurred: false)
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertFalse(view.isMoving)
    }
}
