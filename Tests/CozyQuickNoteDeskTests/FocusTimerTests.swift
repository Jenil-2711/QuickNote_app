import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class FocusTimerTests: XCTestCase {
    private var time = Date(timeIntervalSince1970: 1_800_000_000)
    private var announced: [FocusClock.Phase] = []

    private func makeTimer(_ defaults: UserDefaults) -> FocusTimer {
        let timer = FocusTimer(defaults: defaults, now: { [unowned self] in self.time })
        timer.announce = { [unowned self] in self.announced.append($0.phase) }        // no sound while testing
        return timer
    }

    private func makeDefaults() throws -> UserDefaults { try XCTUnwrap(UserDefaults(suiteName: "FocusTimerTests-\(UUID().uuidString)")) }

    func testARoundEndsOnceAndTheBreakWaitsForYou() throws {
        let timer = makeTimer(try makeDefaults())
        XCTAssertNil(timer.clock)
        timer.start(.focus)
        time += 24 * 60
        timer.check()
        XCTAssertTrue(announced.isEmpty)                          // too early
        time += 2 * 60
        timer.check()
        timer.check()                                             // said once only
        XCTAssertEqual(announced, [.focus])
        XCTAssertEqual(timer.roundsToday, 1)
        XCTAssertTrue(timer.isOver)
        XCTAssertEqual(timer.clock?.phase, .focus)                // the break does not start by itself
        timer.start(.rest)
        time += 6 * 60
        timer.check()
        XCTAssertEqual(announced, [.focus, .rest])
        XCTAssertEqual(timer.roundsToday, 1)                      // a break is no round
        timer.stop()
        XCTAssertNil(timer.clock)
    }

    func testItGoesOnAfterTheAppWasClosed() throws {
        let defaults = try makeDefaults()
        let first = makeTimer(defaults)
        first.focusMinutes = 45
        first.start(.focus)
        time += 600
        let second = makeTimer(defaults)
        XCTAssertEqual(second.focusMinutes, 45)
        XCTAssertEqual(second.clock?.remaining(at: time), 35 * 60)
        time += 7200
        XCTAssertNil(makeTimer(defaults).clock)                   // over long ago: nothing to announce
        XCTAssertTrue(announced.isEmpty)
    }

    /// The coloured part is on the face of the clock: looks at the pixels.
    func testTheTimeIsDrawnOnTheFace() throws {
        time = Date()                                             // the view reads the real clock
        let timer = makeTimer(try makeDefaults())
        timer.focusMinutes = 30                                   // the right half of the face
        timer.start(.focus)
        let size = CGSize(width: 264, height: 296)
        let host = NSHostingView(rootView: FocusClockFace(frame: CGRect(origin: .zero, size: size), timer: timer).frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false                       // never shown on screen
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let picture = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: picture)

        // Where anything is drawn, as fractions of the picture.
        var left = 1.0, right = 0.0, top = 1.0, bottom = 0.0
        for x in stride(from: 0, to: picture.pixelsWide, by: 2) {
            for y in stride(from: 0, to: picture.pixelsHigh, by: 2) {
                guard let color = picture.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), color.alphaComponent > 0.5,
                      color.greenComponent > color.blueComponent + 0.05, color.greenComponent > color.redComponent + 0.02 else { continue }
                let fx = Double(x) / Double(picture.pixelsWide), fy = Double(y) / Double(picture.pixelsHigh)
                left = min(left, fx); right = max(right, fx); top = min(top, fy); bottom = max(bottom, fy)
            }
        }
        try XCTSkipUnless(right > left, "this macOS does not draw the view without a screen")
        let face = RoomLayout.clockFace, radius = Double(RoomLayout.clockRadius)
        XCTAssertEqual(left, Double(face.x), accuracy: 0.04)      // begins in the middle
        XCTAssertEqual(right, Double(face.x) + radius * 0.87, accuracy: 0.04)
        XCTAssertEqual((top + bottom) / 2, Double(face.y), accuracy: 0.04)
    }

    func testTheSoundIsSoftAndOnUntilYouSwitchItOff() throws {
        let timer = makeTimer(try makeDefaults())
        XCTAssertTrue(timer.soundOn)
        XCTAssertFalse(timer.notifies)
        XCTAssertNotNil(SoundEffects.shared.sound(.chime))
    }
}
