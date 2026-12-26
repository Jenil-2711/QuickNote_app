import XCTest
@testable import CozyQuickNoteDesk

final class BoardPlaceTests: XCTestCase {
    /// The room fills the window, as in RoomGeometry.
    private func places(_ window: CGSize, hasTabs: Bool = false) -> (usual: CGRect, resting: BoardPlace, lifted: BoardPlace) {
        let room = RoomLayout.imageSize
        let scale = max(window.width / room.width, window.height / room.height)
        func inWindow(_ part: CGRect) -> CGRect {
            CGRect(x: (window.width - room.width * scale) / 2 + part.minX * room.width * scale,
                   y: (window.height - room.height * scale) / 2 + part.minY * room.height * scale,
                   width: part.width * room.width * scale, height: part.height * room.height * scale)
        }
        let usual = inWindow(RoomLayout.boardFrame), cork = inWindow(RoomLayout.board)
        let desk = inWindow(CGRect(x: 0, y: BoardPlace.standing, width: 1, height: 0)).minY
        return (usual, BoardPlace(isLifted: false, usual: usual, usualCork: cork, desk: desk, window: window, hasTabs: hasTabs),
                BoardPlace(isLifted: true, usual: usual, usualCork: cork, desk: desk, window: window, hasTabs: hasTabs))
    }

    func testTheTabsAlwaysFitAboveTheBoard() {
        for window in [CGSize(width: 900, height: 568), CGSize(width: 1440, height: 850), CGSize(width: 2200, height: 700), CGSize(width: 1000, height: 1300)] {
            let with = places(window, hasTabs: true), without = places(window)
            for (place, plain) in [(with.resting, without.resting), (with.lifted, without.lifted)] {
                XCTAssertGreaterThan(place.tabs, 0)
                XCTAssertGreaterThanOrEqual(place.frame.minY - place.tabs, BoardPlace.margin - 0.01, "\(window)")
                XCTAssertLessThanOrEqual(place.frame.maxY, window.height - BoardPlace.margin + 0.01, "\(window)")
                XCTAssertLessThanOrEqual(place.scale, plain.scale)
                XCTAssertEqual(plain.tabs, 0)
            }
        }
        let usual = places(CGSize(width: 1440, height: 850), hasTabs: true), plain = places(CGSize(width: 1440, height: 850))
        XCTAssertEqual(usual.resting.frame, plain.resting.frame)          // in an ordinary window nothing moves
    }

    private func contains(_ outer: CGRect, _ inner: CGRect) -> Bool {
        inner.minX >= outer.minX - 0.01 && inner.minY >= outer.minY - 0.01 && inner.maxX <= outer.maxX + 0.01 && inner.maxY <= outer.maxY + 0.01
    }

    func testItRestsSmallerAndLiftsLargerThanUsual() {
        let (usual, resting, lifted) = places(CGSize(width: 1470, height: 900))
        XCTAssertEqual(resting.scale, 0.80, accuracy: 0.001)
        XCTAssertEqual(lifted.scale, 1.18, accuracy: 0.001)
        // Its bottom edge is on the desk, not on the wall above it.
        let scale = max(1470 / RoomLayout.imageSize.width, 900 / RoomLayout.imageSize.height)
        let deskTop = (900 - RoomLayout.imageSize.height * scale) / 2 + RoomLayout.deskTop * RoomLayout.imageSize.height * scale
        XCTAssertGreaterThan(resting.frame.maxY, deskTop + 2)
        XCTAssertLessThan(resting.frame.maxY, deskTop + 20)
        XCTAssertEqual(resting.frame.midX, usual.midX, accuracy: 0.01)
    }

    func testItIsAlwaysWhollyInTheWindow() {
        for width in stride(from: 900.0, through: 3800, by: 145) {
            for height in stride(from: 560.0, through: 2100, by: 110) {
                let window = CGRect(x: 0, y: 0, width: width, height: height)
                let (_, resting, lifted) = places(window.size)
                for place in [resting, lifted] {
                    XCTAssertTrue(contains(window, place.frame), "\(window.size) \(place.frame)")
                    XCTAssertTrue(contains(place.frame, place.cork), "\(window.size) \(place)")
                    XCTAssertEqual(place.cork.width / place.cork.height, CGFloat(RoomLayout.boardAspect), accuracy: 0.001)
                }
                XCTAssertGreaterThanOrEqual(lifted.scale, resting.scale)
                if (1.3...2.2).contains(width / height) {                       // the usual shapes of a window
                    XCTAssertGreaterThan(resting.scale, 0.75, "\(window.size)")     // large enough to read
                }
            }
        }
    }
}
