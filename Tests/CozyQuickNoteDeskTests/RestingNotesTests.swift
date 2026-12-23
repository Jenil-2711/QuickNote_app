import XCTest
@testable import CozyQuickNoteDesk

final class RestingNotesTests: XCTestCase {
    private let board = CGSize(width: 760, height: 380)

    private func item(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, most: CGFloat = 1.6) -> RestingNotes.Item {
        .init(id: UUID(), paper: CGRect(x: -width / 2, y: -height / 2, width: width, height: height), middle: CGPoint(x: x, y: y), most: most)
    }

    private func paper(_ item: RestingNotes.Item, _ spot: RestingNotes.Spot) -> CGRect {
        CGRect(x: item.middle.x + spot.shift.width + item.paper.minX * spot.growth, y: item.middle.y + spot.shift.height + item.paper.minY * spot.growth,
               width: item.paper.width * spot.growth, height: item.paper.height * spot.growth)
    }

    private func cover(_ a: CGRect, _ b: CGRect, by least: CGFloat = 0.05) -> Bool {
        min(a.maxX, b.maxX) - max(a.minX, b.minX) > least && min(a.maxY, b.maxY) - max(a.minY, b.minY) > least
    }

    func testANoteWithRoomGetsItsUsualSize() throws {
        let one = item(100, 100, 90, 90)
        let spot = try XCTUnwrap(RestingNotes.arrange([one], on: board)[one.id])
        XCTAssertEqual(spot.growth, 1.6, accuracy: 0.001)
        XCTAssertEqual(spot.shift, .zero)
    }

    func testATidiedBoardIsEasierToRead() {
        // Two rows of five notes, as Tidy leaves them.
        let items = (0..<10).map { item(80 + CGFloat($0 % 5) * 150, $0 < 5 ? 95 : 285, 115, 125) }
        for spot in RestingNotes.arrange(items, on: board).values { XCTAssertGreaterThan(spot.growth, 1.2) }
    }

    /// Any notes on any board: nothing leaves the cork, shrinks, or newly covers another note.
    func testAnyNotes() {
        var random = SystemRandomNumberGenerator()
        for round in 0..<300 {
            let items = (0..<(1 + round % 24)).map { _ in
                item(.random(in: 0...board.width, using: &random), .random(in: 0...board.height, using: &random),
                     .random(in: 50...190, using: &random), .random(in: 50...190, using: &random), most: .random(in: 1...2, using: &random))
            }
            let spots = RestingNotes.arrange(items, on: board)
            XCTAssertEqual(spots.count, items.count)
            for (i, a) in items.enumerated() {
                let mine = spots[a.id]!
                XCTAssertTrue(mine.growth >= 1 && mine.growth <= a.most + 0.001)
                if mine.growth > 1 {
                    let place = paper(a, mine)
                    XCTAssertTrue(place.minX > 0 && place.minY > 0 && place.maxX < board.width && place.maxY < board.height, "\(place)")
                }
                for b in items[(i + 1)...] where !cover(paper(a, .init()), paper(b, .init()), by: 0) {
                    XCTAssertFalse(cover(paper(a, mine), paper(b, spots[b.id]!)), "round \(round)")
                }
            }
        }
    }

    func testNothingToArrange() {
        XCTAssertTrue(RestingNotes.arrange([], on: board).isEmpty)
        let one = item(100, 100, 90, 90)
        XCTAssertTrue(RestingNotes.arrange([one], on: .zero).isEmpty)
    }

    func testAFullBoardIsQuick() {
        let items = (0..<60).map { item(40 + CGFloat($0 % 12) * 62, 40 + CGFloat($0 / 12) * 72, 50, 58) }
        let start = Date()
        _ = RestingNotes.arrange(items, on: board)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
    }
}
