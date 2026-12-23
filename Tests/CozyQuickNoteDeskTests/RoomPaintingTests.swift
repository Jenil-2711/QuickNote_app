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
