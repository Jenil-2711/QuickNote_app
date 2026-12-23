import XCTest
@testable import CozyQuickNoteDesk

final class BoardPlaceTests: XCTestCase {
    /// The room fills the window, as in RoomGeometry.
    private func places(_ window: CGSize) -> (usual: CGRect, resting: BoardPlace, lifted: BoardPlace) {
        let room = RoomLayout.imageSize
        let scale = max(window.width / room.width, window.height / room.height)
        func inWindow(_ part: CGRect) -> CGRect {
            CGRect(x: (window.width - room.width * scale) / 2 + part.minX * room.width * scale,
                   y: (window.height - room.height * scale) / 2 + part.minY * room.height * scale,
                   width: part.width * room.width * scale, height: part.height * room.height * scale)
        }
        let usual = inWindow(RoomLayout.boardFrame), cork = inWindow(RoomLayout.board)
        return (usual, BoardPlace(isLifted: false, usual: usual, usualCork: cork, window: window),
                BoardPlace(isLifted: true, usual: usual, usualCork: cork, window: window))
    }

    private func contains(_ outer: CGRect, _ inner: CGRect) -> Bool {
        inner.minX >= outer.minX - 0.01 && inner.minY >= outer.minY - 0.01 && inner.maxX <= outer.maxX + 0.01 && inner.maxY <= outer.maxY + 0.01
    }

    func testItRestsSmallerAndLiftsLargerThanUsual() {
        let (usual, resting, lifted) = places(CGSize(width: 1470, height: 900))
        XCTAssertEqual(resting.scale, 0.70, accuracy: 0.001)
        XCTAssertEqual(lifted.scale, 1.18, accuracy: 0.001)
        XCTAssertEqual(resting.frame.maxY, usual.maxY, accuracy: 0.01)          // stands on the desk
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
                    XCTAssertGreaterThan(resting.scale, 0.65, "\(window.size)")     // large enough to read
                }
            }
        }
    }
}
