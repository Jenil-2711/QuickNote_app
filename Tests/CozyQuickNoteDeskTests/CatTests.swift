import XCTest
@testable import CozyQuickNoteDesk

final class CatTests: XCTestCase {
    func testNamesFitTheSign() {
        XCTAssertEqual(Cat(name: "  Luna \n").name, "Luna")
        XCTAssertEqual(Cat(name: "").name, "Mochi")
        XCTAssertEqual(Cat(name: " \n ").name, "Mochi")
        XCTAssertLessThanOrEqual(Cat(name: "A very long name for a kitten").name.count, Cat.longestName)
        var cat = Cat(coat: .ginger, bow: .blue, name: "Luna")
        cat.rename("Leo")
        XCTAssertEqual(cat.name, "Leo")
    }

    func testItIsRemembered() throws {
        let cat = Cat(coat: .siamese, bow: .none, name: "Nala")
        XCTAssertEqual(try JSONDecoder().decode(Cat.self, from: JSONEncoder().encode(cat)), cat)
    }

    /// Once in every five or six times.
    func testItMeowsNowAndThen() {
        for first in 5...6 {
            var mood = CatMood(first: first)
            var gaps: [Int] = [], since = 0
            for _ in 0..<300 {
                since += 1
                if mood.pet() { gaps.append(since); since = 0 }
            }
            XCTAssertGreaterThan(gaps.count, 45)
            XCTAssertTrue(gaps.allSatisfy { (5...6).contains($0) })
        }
    }

    func testTheWayHomeIsTheSameWayBack() {
        XCTAssertEqual(CatPlace.wayOut.first?.from, CatPlace.door)
        XCTAssertEqual(CatPlace.wayOut.last?.to, CatPlace.desk)
        XCTAssertEqual(CatPlace.wayHome.first?.from, CatPlace.desk)
        XCTAssertEqual(CatPlace.wayHome.last?.to, CatPlace.door)
        for way in [CatPlace.wayOut, CatPlace.wayHome] {
            for (a, b) in zip(way, way.dropFirst()) { XCTAssertEqual(a.to, b.from) }
            XCTAssertTrue((2.0...9.0).contains(CatPlace.seconds(way)), "\(CatPlace.seconds(way)) seconds")
            XCTAssertEqual(CatPlace.spot(on: way, after: 0).spot, way[0].from)
            XCTAssertEqual(CatPlace.spot(on: way, after: 1000).spot, way.last?.to)
        }
    }

    /// No jumps in the picture: every tenth of a second it is close to where it was.
    func testItMovesSmoothly() {
        var last = CatPlace.spot(on: CatPlace.wayOut, after: 0).spot
        for tenth in 1...100 {
            let next = CatPlace.spot(on: CatPlace.wayOut, after: Double(tenth) / 10).spot
            XCTAssertLessThan(hypot(next.x - last.x, next.y - last.y), 75)
            XCTAssertLessThan(abs(next.size - last.size), 0.06)
            last = next
        }
    }

    /// The house hangs on the piece of wall beside the window: it never covers the view.
    func testTheHouseCoversNoView() {
        let wall = RoomLayout.windowWall, room = RoomLayout.imageSize
        for area in [CatPlace.house, CatPlace.step, CatPlace.bell, CatPlace.switches] {
            XCTAssertGreaterThanOrEqual(area.minX, 0)
            XCTAssertLessThanOrEqual(area.maxX, wall.maxX * room.width)
            XCTAssertGreaterThanOrEqual(area.minY, wall.minY * room.height)
            XCTAssertLessThanOrEqual(area.maxY, wall.maxY * room.height)
        }
        XCTAssertFalse(CatPlace.switches.intersects(CatPlace.house))
        XCTAssertTrue(CatPlace.house.contains(CGPoint(x: CatPlace.sign.midX, y: CatPlace.sign.midY)))
    }

    func testEveryPoseHasItsOwnPlaceOnTheSheet() {
        let cells = CatPose.allCases.map(\.cell)
        for (i, a) in cells.enumerated() { for b in cells[(i + 1)...] { XCTAssertFalse(a.insetBy(dx: 1, dy: 1).intersects(b.insetBy(dx: 1, dy: 1))) } }
    }
}
