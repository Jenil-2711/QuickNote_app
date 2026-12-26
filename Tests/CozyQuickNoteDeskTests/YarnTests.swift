import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class YarnTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("YarnTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    private func manager() -> NoteManager {
        NoteManager(store: JSONNoteStore(directory: directory), saveDelay: 60, reminders: Quiet(),
                    defaults: UserDefaults(suiteName: directory.lastPathComponent)!)
    }

    private func end(_ note: Note, _ side: NoteSide = .left) -> Yarn.End { Yarn.End(note: note.id, side: side) }

    // MARK: - Tying

    func testYarnIsSavedAndTheOlderFileIsKept() throws {
        let first = manager()
        let a = first.addNote(text: "a", color: .sage), b = first.addNote(text: "b", color: .sage), c = first.addNote(text: "c", color: .sage)
        let before = try Data(contentsOf: directory.appendingPathComponent("notes.json"))
        first.tie(end(a, .right), to: end(b))
        first.tie(end(b, .right), to: end(c))
        XCTAssertEqual(first.shownYarns.count, 2)
        XCTAssertEqual(manager().shownYarns, first.shownYarns)
        let copies = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains("backup-") }
        XCTAssertEqual(copies.count, 1)
        XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(copies[0])), before)
    }

    func testYarnNeedsTwoNotesOnTheSameBoard() throws {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage)
        manager.tie(end(a), to: end(a, .right))
        manager.tie(end(a), to: Yarn.End(note: UUID(), side: .top))
        XCTAssertNotNil(manager.addBoard(name: "Other", color: .sage))
        let far = manager.addNote(text: "far", color: .sage)
        manager.tie(end(a), to: end(far))
        XCTAssertTrue(manager.yarns.isEmpty)
    }

    func testThereIsOneStringBetweenTwoNotes() {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage), b = manager.addNote(text: "b", color: .sage)
        manager.tie(end(a, .right), to: end(b, .left))
        manager.tie(end(b, .top), to: end(a, .top))                       // tied anew, at other points
        XCTAssertEqual(manager.yarns.count, 1)
        XCTAssertEqual(manager.yarns[0].from, end(b, .top))
        manager.undoLastStep()
        XCTAssertEqual(manager.yarns.map(\.from), [end(a, .right)])
    }

    func testTakingItOffCanBeUndone() {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage), b = manager.addNote(text: "b", color: .sage)
        manager.tie(end(a), to: end(b))
        let yarn = manager.yarns[0]
        manager.untie(yarn.id)
        XCTAssertTrue(manager.yarns.isEmpty)
        manager.undoLastStep()
        XCTAssertEqual(manager.yarns, [yarn])
    }

    // MARK: - Notes that leave

    func testYarnGoesAndComesBackWithItsNote() {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage), b = manager.addNote(text: "b", color: .sage)
        manager.tie(end(a), to: end(b))
        manager.moveToTrash(id: a.id)
        XCTAssertTrue(manager.shownYarns.isEmpty)
        manager.restoreFromTrash(id: a.id)
        XCTAssertEqual(manager.shownYarns.count, 1)
        manager.complete(id: b.id)
        XCTAssertTrue(manager.shownYarns.isEmpty)
        manager.restore(id: b.id)
        XCTAssertEqual(manager.shownYarns.count, 1)
        manager.moveToTrash(id: a.id)
        manager.emptyTrash()
        XCTAssertTrue(manager.yarns.isEmpty)                             // nothing is left of it
    }

    func testMovingToAnotherBoard() throws {
        let manager = manager()
        let a = manager.addNote(text: "a", color: .sage), b = manager.addNote(text: "b", color: .sage), c = manager.addNote(text: "c", color: .sage)
        manager.tie(end(a), to: end(b))
        manager.tie(end(b), to: end(c))
        let other = try XCTUnwrap(manager.addBoard(name: "Other", color: .pink))
        manager.move(ids: [a.id, b.id], to: other.id)
        XCTAssertEqual(manager.shownYarns.map(\.from.note), [a.id])       // both ends moved: it stays
        XCTAssertEqual(manager.yarns.count, 1)                            // only one end moved: it is gone
        manager.undoLastStep()
        XCTAssertEqual(manager.yarns.count, 2)
        XCTAssertEqual(manager.shownYarns.count, 2)
    }

    func testDamagedYarnDoesNotCondemnTheNotes() throws {
        let first = manager()
        let a = first.addNote(text: "a", color: .sage), b = first.addNote(text: "b", color: .sage)
        first.tie(end(a), to: end(b))
        let file = directory.appendingPathComponent("notes.json")
        let text = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\"side\"", with: "\"sied\"")
        try Data(text.utf8).write(to: file)
        let again = manager()
        XCTAssertNil(again.loadNotice)
        XCTAssertEqual(again.activeNotes.count, 2)
        XCTAssertTrue(again.yarns.isEmpty)
    }

    // MARK: - Shape

    private func shape(_ tilt: Double = 0, at x: CGFloat = 300, _ design: NoteDesign = .tapePad) -> NoteShape {
        NoteShape(id: UUID(), design: design, tilt: tilt, middle: CGPoint(x: x, y: 300), square: 200, bar: 30)
    }

    func testThePointsAreOnTheEdgesOfThePaper() {
        for design in NoteDesign.allCases {
            for tilt in [-4.0, 0, 4] {
                let note = shape(tilt, design)
                for side in NoteSide.allCases {
                    XCTAssertTrue(note.contains(note.point(side), margin: 0.5), "\(design) \(side)")
                    XCTAssertFalse(note.contains(note.point(side), margin: -2), "\(design) \(side)")
                }
                XCTAssertLessThan(note.point(.top).y, note.point(.bottom).y)
                XCTAssertLessThan(note.point(.left).x, note.point(.right).x)
            }
        }
        // As in StickyNoteView: the square lies above the bar, and both turn around their common middle.
        let paper = NoteDesign.tapePad.paperRect
        XCTAssertEqual(shape().point(.top).y, 300 - 115 + paper.minY * 200, accuracy: 0.001)
    }

    func testThePointsLeaveTheWordsAndTheButtonsAlone() {
        for design in NoteDesign.allCases {
            let square: CGFloat = 177, paper = design.paperRect, words = design.textRect
            for side in NoteSide.allCases {
                let point = CGPoint(x: (side == .left ? paper.minX : side == .right ? paper.maxX : paper.midX) * square + side.gripShift.width,
                                    y: (side == .top ? paper.minY : side == .bottom ? paper.maxY : paper.midY) * square + side.gripShift.height)
                let x = max(words.minX * square - point.x, 0, point.x - words.maxX * square), y = max(words.minY * square - point.y, 0, point.y - words.maxY * square)
                XCTAssertGreaterThan(hypot(x, y), NoteSide.grip - 0.5, "words, \(design) \(side)")
                XCTAssertLessThan(point.y + NoteSide.grip, square + 2.5, "buttons, \(design) \(side)")
            }
        }
    }

    func testANoteThatIsInTheFileTwiceIsNoProblem() throws {
        let first = manager()
        let a = first.addNote(text: "a", color: .sage), b = first.addNote(text: "b", color: .sage)
        first.tie(end(a), to: end(b))
        let store = JSONNoteStore(directory: directory)
        var file = try store.loadFile()
        file.notes.append(file.notes[0])
        try store.save(file)
        let second = manager()
        let other = try XCTUnwrap(second.addBoard(name: "Other", color: .pink))
        second.move(ids: [b.id], to: other.id)
        XCTAssertEqual(second.activeNotes(on: other.id).map(\.text), ["b"])
        XCTAssertTrue(second.yarns.isEmpty)
    }

    func testYarnIsTiedOnlyCloseToAPoint() {
        let a = shape(at: 200), b = shape(2, at: 600), all = [a, b]
        let goal = b.point(.left)
        XCTAssertEqual(NoteShape.end(near: CGPoint(x: goal.x - 15, y: goal.y + 10), in: all, except: a.id, within: 28), Yarn.End(note: b.id, side: .left))
        XCTAssertNil(NoteShape.end(near: CGPoint(x: goal.x - 40, y: goal.y), in: all, except: a.id, within: 28))
        XCTAssertNil(NoteShape.end(near: a.point(.right), in: all, except: a.id, within: 28))            // never to itself
    }

    func testYarnHangsDownAndIsFoundByTheMouse() {
        let curve = YarnCurve(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 400, y: 140), thickness: 5)
        XCTAssertGreaterThan(curve.middle.y, 130)
        XCTAssertLessThan(curve.distance(to: curve.middle), 0.5)
        XCTAssertLessThan(curve.distance(to: curve.point(0.13)), 0.5)
        XCTAssertGreaterThan(curve.distance(to: CGPoint(x: 250, y: 100)), 30)
        for t in stride(from: 0, through: 1, by: 0.05) { XCTAssertTrue(curve.bounds.contains(curve.point(CGFloat(t)))) }
        let still = YarnCurve(from: .zero, to: .zero, thickness: 5)
        XCTAssertTrue(still.points(every: 2).allSatisfy { $0.x.isFinite && $0.y.isFinite })
    }
}

private struct Quiet: ReminderScheduling {
    func schedule(noteID: UUID, text: String, at date: Date) {}
    func cancel(noteID: UUID) {}
    func syncAll(_ notes: [Note]) {}
}
