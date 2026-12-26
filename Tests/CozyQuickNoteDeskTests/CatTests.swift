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

    private let seats: [CatSeat] = [.home, .desk, .cushion, .ledge]
    /// Where it lies at first, at both sides of the desk and in the middle.
    private let cushions = [160, 20, 1040, 2060].map { CGRect(x: $0, y: 1328, width: 330, height: 119) } + [CGRect(x: 1500, y: 1180, width: 330, height: 119)]

    private func spot(of seat: CatSeat, _ cushion: CGRect) -> CatPlace.Spot {
        switch seat {
        case .home: return CatPlace.door
        case .desk: return CatPlace.desk
        case .cushion: return CatPlace.on(cushion)
        case .ledge: return CatPlace.atWindow
        }
    }

    func testEveryWayLeadsFromSeatToSeat() {
        for cushion in cushions {
            for start in seats {
                for end in seats where end != start {
                    let way = CatPlace.way(from: start, to: end, cushion: cushion), name = "\(start) to \(end), \(cushion.minX)"
                    XCTAssertEqual(way.first?.from, spot(of: start, cushion), name)
                    XCTAssertEqual(way.last?.to, spot(of: end, cushion), name)
                    for (a, b) in zip(way, way.dropFirst()) { XCTAssertEqual(a.to, b.from, name) }
                    XCTAssertTrue((0.7...16.0).contains(CatPlace.seconds(way)), "\(name): \(CatPlace.seconds(way)) seconds")
                    XCTAssertEqual(CatPlace.spot(on: way, after: 1000).spot, way.last?.to)
                    for leg in way {                                  // always in the room, and on foot only on the desk
                        XCTAssertTrue((0...RoomLayout.imageSize.width).contains(leg.to.x), name)
                        if !leg.jumps { XCTAssertGreaterThan(min(leg.from.y, leg.to.y), CGFloat(RoomLayout.deskTop) * RoomLayout.imageSize.height, name) }
                    }
                }
            }
        }
        XCTAssertTrue(CatPlace.way(from: .desk, to: .desk).isEmpty)
    }

    func testItLooksWhereItGoes() {
        let there = CatPlace.way(from: .home, to: .ledge), back = CatPlace.way(from: .ledge, to: .home)
        XCTAssertTrue(there.filter { !$0.jumps }.allSatisfy(\.goesRight))
        XCTAssertFalse(back.filter { !$0.jumps }.contains(where: \.goesRight))
    }

    /// No jumps in the picture: every tenth of a second it is close to where it was.
    func testItMovesSmoothly() {
        for start in seats {
            for end in seats where end != start {
                let way = CatPlace.way(from: start, to: end)
                var last = CatPlace.spot(on: way, after: 0).spot
                for tenth in 1...180 {
                    let next = CatPlace.spot(on: way, after: Double(tenth) / 10).spot
                    XCTAssertLessThan(hypot(next.x - last.x, next.y - last.y), 75, "\(start) to \(end)")
                    XCTAssertLessThan(abs(next.size - last.size), 0.06)
                    last = next
                }
            }
        }
    }

    func testTheCushionBelongsToTheKitten() throws {
        XCTAssertFalse(DeskLayout.standard.visible.contains { $0.item == .cushion })
        var layout = DeskLayout.standard
        layout.cushion = .green
        XCTAssertTrue(layout.visible.contains { $0.item == .cushion })
        layout.putAway(.cushion)
        XCTAssertFalse(layout.visible.contains { $0.item == .cushion })
        XCTAssertEqual(layout.away, [.cushion])
        XCTAssertNil(try JSONDecoder().decode(DeskLayout.self, from: JSONEncoder().encode(layout)).cushion)
        layout.bringBack(.cushion)
        layout.move(.cushion, dx: 0.4, dy: 0)
        let place = CatPlace.inRoom(layout.frame(of: .cushion))
        XCTAssertEqual(place.minX, CatPlace.cushion.minX + 0.4 * RoomLayout.imageSize.width, accuracy: 0.5)
        let first = CatPlace.part(CatPlace.cushion), allowed = DeskLayout.allowed(first)       // its first place is allowed
        XCTAssertEqual(allowed.minX, first.minX, accuracy: 0.0001)
        XCTAssertEqual(allowed.minY, first.minY, accuracy: 0.0001)

        // A kitten from before there was a cushion.
        let old = Data("{\"coat\":\"silver\",\"bow\":\"red\",\"name\":\"Luna\"}".utf8)
        XCTAssertEqual(try JSONDecoder().decode(Cat.self, from: old).cushion, .pink)
        var cat = Cat(name: "Luna")
        cat.cushion = .grey
        XCTAssertEqual(try JSONDecoder().decode(Cat.self, from: JSONEncoder().encode(cat)).cushion, .grey)
    }

    /// The ledge is in the free piece of window: beside the resting board, and below the shelf.
    func testTheLedgeIsBesideTheBoard() {
        let board = RoomLayout.boardFrame, room = RoomLayout.imageSize
        let resting = (board.midX + board.width / 2 * BoardPlace.resting) * room.width
        XCTAssertGreaterThan(CatPlace.ledge.minX, resting)
        XCTAssertTrue(CatPlace.ledge.insetBy(dx: 40, dy: -20).contains(CGPoint(x: CatPlace.atWindow.x, y: CatPlace.atWindow.y)))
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
