import XCTest
@testable import CozyQuickNoteDesk

final class DeskLayoutTests: XCTestCase {
    private let room = CGRect(x: 0, y: 0, width: 1, height: 1).insetBy(dx: -0.0001, dy: -0.0001)

    private func check(_ layout: DeskLayout, _ note: String) {
        for (item, frame) in layout.visible {
            XCTAssertTrue(room.contains(frame), "\(item) \(note)")
            let covered = frame.intersection(RoomLayout.board)
            XCTAssertTrue(covered.isNull || covered.width < 0.0001 || covered.height < 0.0001, "\(item) covers the board \(note)")
            XCTAssertGreaterThan(frame.maxY, CGFloat(RoomLayout.deskTop), "\(item) floats \(note)")
            XCTAssertEqual(frame.width, RoomLayout.frame(of: item).width, accuracy: 0.0001)
        }
    }

    func testTheStandardDeskIsUnchanged() {
        for item in DeskItem.allCases { XCTAssertEqual(DeskLayout.standard.frame(of: item), RoomLayout.frame(of: item)) }
        XCTAssertTrue(DeskLayout.standard.away.isEmpty)
        check(.standard, "at first")
    }

    /// Drag anything anywhere, again and again: it always ends on the desk and never in front of the board.
    func testAnyDragEndsInAnAllowedPlace() {
        var layout = DeskLayout()
        var state: UInt64 = 5
        func random() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(state >> 33) / CGFloat(UInt32.max >> 1)
        }
        for step in 0..<4000 {
            let item = DeskItem.allCases[Int(random() * (Double(DeskItem.allCases.count) - 0.001))]
            layout.move(item, dx: random() * 2.4 - 1.2, dy: random() * 2.4 - 1.2)
            if step % 8 == 0 { check(layout, "after \(step) drags") }
        }
    }

    func testASmallMoveOnTheFreeDeskIsExact() {
        var layout = DeskLayout()
        let before = layout.frame(of: .mug)
        layout.move(.mug, dx: -0.1, dy: 0.01)
        XCTAssertEqual(layout.frame(of: .mug).minX, before.minX - 0.1, accuracy: 0.0001)
        XCTAssertEqual(layout.frame(of: .mug).minY, before.minY + 0.01, accuracy: 0.0001)
    }

    func testPuttingAwayAndBringingBackKeepsThePlace() {
        var layout = DeskLayout()
        layout.move(.mug, dx: -0.2, dy: 0)
        let place = layout.frame(of: .mug)
        layout.putAway(.mug)
        XCTAssertEqual(layout.away, [.mug])
        XCTAssertFalse(layout.visible.contains { $0.item == .mug })
        layout.bringBack(.mug)
        XCTAssertEqual(layout.frame(of: .mug), place)
    }

    func testNearerThingsAreDrawnInFront() {
        var layout = DeskLayout()
        layout.move(.mug, dx: 0, dy: 0.5)
        let feet = layout.visible.map(\.frame.maxY)
        XCTAssertEqual(feet, feet.sorted())
    }

    func testTheLayoutIsRememberedAndBadDataDoesNoHarm() throws {
        var layout = DeskLayout()
        layout.move(.lamp, dx: 0.3, dy: 0)
        layout.putAway(.pen)
        let loaded = try JSONDecoder().decode(DeskLayout.self, from: JSONEncoder().encode(layout))
        XCTAssertEqual(loaded, layout)

        let strange = #"{"feet":{"mug":[9,-4],"plant":[0.5,0.5],"sofa":[0.1,0.9]},"putAway":["piano"]}"#
        check(try JSONDecoder().decode(DeskLayout.self, from: Data(strange.utf8)), "from a strange file")
    }
}
