import XCTest
@testable import CozyQuickNoteDesk

private final class TidyStore: NoteStoring {
    var saved: [Note] = []
    func load() throws -> [Note] { saved }
    func save(_ notes: [Note]) throws { saved = notes }
}

@MainActor
final class BoardTidyTests: XCTestCase {
    private let board = CGSize(width: 1000, height: 500)

    /// Random, but the same in every run.
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    /// Notes as they really are: any design, any tilt, from short to grown to their limit, and sized the way
    /// the app sizes them on that board.
    private func realNotes(_ count: Int, on board: CGSize, _ dice: inout Dice) -> [CGRect] {
        (0..<count).map { _ in
            let design = NoteDesign.allCases.randomElement(using: &dice)!
            let resting = min(max(board.width * 0.17, 120), 180) * CGFloat(design.sizeScale)
            let most = min(2.2, max(1, (board.height * 0.88 - NoteMetrics.controlsHeight) / resting))
            let grown = Bool.random(using: &dice) ? 1 : CGFloat.random(in: 1...most, using: &dice)
            return NoteMetrics.shape(side: resting * grown, design: design, tilt: Double.random(in: -4...4, using: &dice))
        }
    }

    /// Paper, button bar and tilt of each note, where they end up on the board.
    private func seen(_ shapes: [CGRect], _ result: BoardTidy.Arrangement, on board: CGSize) -> [CGRect] {
        zip(shapes, result.places).map { shape, place in
            shape.scaled(by: result.zoom).offsetBy(dx: place.x * board.width, dy: place.y * board.height)
        }
    }

    private func overlaps(_ all: [CGRect]) -> Int {
        var count = 0
        for i in all.indices { for j in all.indices where j > i {
            let common = all[i].intersection(all[j])
            if !common.isNull, common.width > 0.5, common.height > 0.5 { count += 1 }
        } }
        return count
    }

    /// The rule for every board: nothing covers anything and nothing hangs over the edge. Only when the notes
    /// have reached their smallest size may they overlap.
    func testAnyNotesOnAnyBoard() {
        var dice = Dice(state: 42)
        var overlapped = 0
        for round in 0..<600 {
            // From the smallest window to a very large screen.
            let width = CGFloat.random(in: 580...2200, using: &dice)
            let board = CGSize(width: width, height: width / 2)
            let count = Int.random(in: 1...30, using: &dice)
            let shapes = realNotes(count, on: board, &dice)
            let result = BoardTidy.arrange(shapes, on: board)
            let all = seen(shapes, result, on: board)

            XCTAssertEqual(result.places.count, count)
            XCTAssertTrue((BoardTidy.smallestZoom...1).contains(result.zoom))
            let edge = CGRect(origin: .zero, size: board).insetBy(dx: -0.5, dy: -0.5)
            XCTAssertTrue(all.allSatisfy(edge.contains), "round \(round): \(count) notes on \(Int(width)) points")
            if overlaps(all) > 0 {
                overlapped += 1
                XCTAssertEqual(result.zoom, BoardTidy.smallestZoom, "round \(round): \(count) notes on \(Int(width)) points overlap although they could be smaller")
            }
        }
        XCTAssertLessThan(overlapped, 12, "almost every board must work out")
        print("TIDY boards too full even at the smallest size: \(overlapped) of 600")
    }

    func testAsLongAsThereIsRoomNotesKeepTheirUsualSize() {
        var dice = Dice(state: 7)
        for count in 1...4 {
            for _ in 0..<50 {
                let board = CGSize(width: 1600, height: 800)
                XCTAssertEqual(BoardTidy.arrange(realNotes(count, on: board, &dice), on: board).zoom, 1)
            }
        }
    }

    func testTooManyNotesStayOnTheBoardAndEachCanStillBeSeen() {
        var dice = Dice(state: 3)
        let shapes = realNotes(150, on: board, &dice)
        let result = BoardTidy.arrange(shapes, on: board)
        XCTAssertEqual(result.zoom, BoardTidy.smallestZoom)
        let edge = CGRect(origin: .zero, size: board).insetBy(dx: -0.5, dy: -0.5)
        XCTAssertTrue(seen(shapes, result, on: board).allSatisfy(edge.contains))
        for (a, b) in zip(result.places, result.places.dropFirst()) {
            XCTAssertGreaterThan(hypot((a.x - b.x) * 1000, (a.y - b.y) * 500), 10)
        }
    }

    func testRowsReadFromLeftToRightAndDown() {
        let shapes = Array(repeating: CGRect(x: -80, y: -90, width: 160, height: 180), count: 9)
        let result = BoardTidy.arrange(shapes, on: board)
        for (a, b) in zip(result.places, result.places.dropFirst()) {
            XCTAssertTrue(abs(a.y - b.y) < 0.001 ? b.x > a.x : b.y > a.y)
        }
    }

    func testTheSameNotesAlwaysGetTheSamePlaces() {
        var dice = Dice(state: 11)
        let shapes = realNotes(14, on: board, &dice)
        XCTAssertEqual(BoardTidy.arrange(shapes, on: board), BoardTidy.arrange(shapes, on: board))
    }

    func testHugeNotesAndEmptyBoardsAreSafe() {
        XCTAssertTrue(BoardTidy.arrange([], on: board).places.isEmpty)
        XCTAssertTrue(BoardTidy.arrange([CGRect(x: -5, y: -5, width: 10, height: 10)], on: .zero).places.isEmpty)
        let place = BoardTidy.arrange([CGRect(x: -1500, y: -900, width: 3000, height: 1800)], on: board).places[0]
        XCTAssertTrue((0...2.0).contains(place.x) && (0...2.0).contains(place.y))
    }

    func testOrders() {
        func note(_ text: String, _ color: NoteColor, _ age: Double, important: Bool = false) -> Note {
            let when = Date(timeIntervalSince1970: 1_800_000_000 - age)
            return Note(id: UUID(), text: text, color: color, design: .tapePad, isCompleted: false, createdAt: when, updatedAt: when,
                        completedAt: nil, positionX: 0.5, positionY: 0.5, tiltDegrees: 1, displayOrder: 1, isImportant: important)
        }
        let notes = [note("old pink", .pink, 300), note("new sage", .sage, 100), note("newest pink", .pink, 10), note("star", .cream, 900, important: true)]
        XCTAssertEqual(TidyOrder.date.sorted(notes).map(\.text), ["newest pink", "new sage", "old pink", "star"])
        XCTAssertEqual(TidyOrder.color.sorted(notes).map(\.text), ["new sage", "newest pink", "old pink", "star"])
        XCTAssertEqual(TidyOrder.importance.sorted(notes).map(\.text), ["star", "newest pink", "new sage", "old pink"])
    }

    func testTidyingMovesOnlyBoardNotesAndUndoPutsEveryNoteBack() {
        let store = TidyStore()
        let manager = NoteManager(store: store, saveDelay: 60, defaults: UserDefaults(suiteName: "BoardTidyTests-\(UUID().uuidString)")!)
        for i in 0..<14 { manager.addNote(text: "note \(i)", color: .sage) }
        let done = manager.addNote(text: "done", color: .pink)
        manager.complete(id: done.id)
        let before = manager.notes

        manager.tidy(.date, on: board) { _ in CGRect(x: -100, y: -100, width: 200, height: 200) }
        XCTAssertEqual(manager.notes.first { $0.id == done.id }, before.first { $0.id == done.id })
        XCTAssertNotEqual(manager.notes.map(\.positionX), before.map(\.positionX))
        XCTAssertEqual(manager.notes.map(\.tiltDegrees), before.map(\.tiltDegrees))
        XCTAssertEqual(manager.notes.map(\.text), before.map(\.text))
        XCTAssertEqual(store.saved, manager.notes)                       // saved at once
        XCTAssertLessThan(manager.noteZoom, 1)                           // fourteen large notes: drawn smaller

        manager.updateText(id: before[0].id, text: "edited since")
        manager.undoLastStep()
        XCTAssertEqual(manager.notes.map(\.positionX), before.map(\.positionX))
        XCTAssertEqual(manager.notes.map(\.positionY), before.map(\.positionY))
        XCTAssertEqual(manager.notes.map(\.displayOrder), before.map(\.displayOrder))
        XCTAssertEqual(manager.noteZoom, 1)
        XCTAssertEqual(manager.notes[0].text, "edited since")
    }
}
