import Foundation
import XCTest
@testable import CozyQuickNoteDesk

/// Several Macs with the same notes. Nothing here uses the internet.
final class SyncTests: XCTestCase {
    /// A Mac: what you see on it, and what it knows about the others.
    private struct Mac {
        let name: String
        var file = NotesFile(notes: [])
        var document = SyncDocument()
        var clock = 1_000_000

        mutating func write(replaced: Bool = false) {
            clock += 1
            SyncNotes.update(&document, with: file, by: name, now: Date(timeIntervalSince1970: TimeInterval(clock)), replaced: replaced)
        }

        /// Reads the file of another Mac, as it was when that one wrote it.
        mutating func read(_ other: SyncDocument) {
            write()
            document = document.merged(with: other)
            file = SyncNotes.file(from: document, over: file)
        }

        mutating func add(_ text: String, on board: UUID = NoteBoard.home.id) -> UUID {
            var note = Note(id: UUID(), text: text, color: .sage, design: .spiralBear, isCompleted: false, createdAt: Date(), updatedAt: Date(),
                            positionX: 0.5, positionY: 0.5, tiltDegrees: 1.5, displayOrder: file.notes.count)
            note.board = board
            file.notes.append(note)
            write()
            return note.id
        }

        mutating func change(_ id: UUID, _ change: (inout Note) -> Void) {
            guard let i = file.notes.firstIndex(where: { $0.id == id }) else { return }
            change(&file.notes[i])
            write()
        }

        func text(_ id: UUID) -> String? { file.notes.first { $0.id == id }?.text }
        var texts: [String] { file.notes.map(\.text).sorted() }
    }

    private func pair() -> (Mac, Mac) { (Mac(name: "a"), Mac(name: "b")) }

    private func talk(_ a: inout Mac, _ b: inout Mac) {
        for _ in 0..<2 { a.read(b.document); b.read(a.document) }
    }

    func testANewMacGetsEverything() {
        var (old, new) = pair()
        let note = old.add("hello")
        old.file.rooms[0].name = "Desk"
        old.file.rooms.append(NoteRoom(name: "College"))
        old.file = NotesFile(notes: old.file.notes, boards: old.file.boards, yarns: [], rooms: old.file.rooms)
        old.change(note) { $0.isImportant = true; $0.positionX = 0.123456789 }
        new.clock += 5_000                                 // it was set up later: its empty room must not win
        new.write()
        talk(&new, &old)
        XCTAssertEqual(new.file.notes.map(\.text), ["hello"])
        XCTAssertEqual(new.file.notes[0].positionX, 0.123456789)
        XCTAssertTrue(new.file.notes[0].isImportant)
        XCTAssertEqual(new.file.rooms.map(\.name), ["Desk", "College"])
        XCTAssertEqual(new.file.boards, old.file.boards)
        XCTAssertEqual(old.file.rooms.map(\.name), ["Desk", "College"])
    }

    func testNotesFromBeforeAreKeptOnBothSides() {
        var (a, b) = pair()
        _ = a.add("from a")
        _ = b.add("from b")
        talk(&a, &b)
        XCTAssertEqual(a.texts, ["from a", "from b"])
        XCTAssertEqual(b.texts, a.texts)
    }

    func testOneMovesANoteWhileTheOtherWritesInIt() {
        var (a, b) = pair()
        let note = a.add("milk")
        talk(&a, &b)
        a.change(note) { $0.text = "milk and bread" }
        b.change(note) { $0.positionX = 0.9; $0.color = .pink }
        talk(&a, &b)
        for mac in [a, b] {
            XCTAssertEqual(mac.file.notes.count, 1)
            XCTAssertEqual(mac.text(note), "milk and bread")
            XCTAssertEqual(mac.file.notes[0].positionX, 0.9)
            XCTAssertEqual(mac.file.notes[0].color, .pink)
        }
    }

    func testBothVersionsAreKeptWhenBothWrite() {
        var (a, b) = pair()
        let note = a.add("plan")
        talk(&a, &b)
        a.change(note) { $0.text = "plan for Monday" }
        b.clock += 60
        b.change(note) { $0.text = "plan for Friday" }
        talk(&a, &b)
        XCTAssertEqual(a.texts, ["plan for Friday", "plan for Monday"])
        XCTAssertEqual(a.text(note), "plan for Friday")    // the later one stays where it was
        XCTAssertEqual(Set(a.file.notes.map(\.id)), Set(b.file.notes.map(\.id)), "one copy, not one from each Mac")
        // The copy can be thrown away, and does not return.
        let copy = a.file.notes.first { $0.id != note }!.id
        a.change(copy) { $0.deletedAt = Date() }
        a.file.notes.removeAll { $0.id == copy }
        talk(&a, &b)
        XCTAssertEqual(b.texts, ["plan for Friday"])
    }

    func testNothingIsCopiedWhenNoWordsAreMissing() {
        var (a, b) = pair()
        let note = a.add("")
        talk(&a, &b)
        a.change(note) { $0.text = "tea" }
        b.clock += 9
        b.change(note) { $0.text = "tea and cake" }
        talk(&a, &b)
        XCTAssertEqual(a.texts, ["tea and cake"])
        XCTAssertEqual(b.texts, ["tea and cake"])
    }

    func testDeletingWorksButAnEditIsStronger() {
        var (a, b) = pair()
        let gone = a.add("old"), kept = a.add("busy")
        talk(&a, &b)
        for id in [gone, kept] { a.change(id) { $0.deletedAt = Date() } }
        a.file.notes = []                                  // the Trash is emptied
        a.write()
        b.change(kept) { $0.text = "still needed" }
        talk(&a, &b)
        XCTAssertEqual(a.texts, ["still needed"])
        XCTAssertEqual(b.texts, ["still needed"])
    }

    /// Moving a note many times does not make a deletion "know" words that were written meanwhile.
    func testADeletionKnowsOnlyWhatItSaw() {
        var (a, b) = pair()
        let note = a.add("old")
        for i in 0..<9 { a.change(note) { $0.positionX = Double(i) / 10 } }
        talk(&a, &b)
        b.change(note) { $0.deletedAt = Date() }
        b.file.notes = []
        b.write()
        a.change(note) { $0.text = "new words" }
        talk(&a, &b)
        XCTAssertEqual(b.texts, ["new words"])
        XCTAssertEqual(a.texts, ["new words"])
    }

    /// The worst that could happen: a file that could not be read must never empty the other Macs.
    func testMissingNotesAreNotDeletedNotes() {
        var (a, b) = pair()
        for i in 0..<5 { _ = a.add("note \(i)") }
        talk(&a, &b)
        a.file = NotesFile(notes: [])
        talk(&a, &b)
        XCTAssertEqual(b.file.notes.count, 5)
        XCTAssertEqual(a.texts, b.texts)
        // Only going back to a backup means it.
        a.file = NotesFile(notes: [a.file.notes[0]])
        a.write(replaced: true)
        talk(&a, &b)
        XCTAssertEqual(b.file.notes.count, 1)
    }

    func testAWrongClockLosesNothing() {
        var (a, b) = pair()
        b.clock = 5                                        // years behind
        let note = a.add("one")
        talk(&a, &b)
        b.change(note) { $0.text = "two" }
        talk(&a, &b)
        XCTAssertEqual(a.texts, ["two"])
        XCTAssertEqual(b.texts, ["two"])
    }

    func testBoardsKeepTheirOrder() {
        var (a, b) = pair()
        let one = NoteBoard(name: "One", color: .sage), two = NoteBoard(name: "Two", color: .pink)
        a.file.boards += [one, two]
        talk(&a, &b)
        b.file.boards = [two, .home, one]
        talk(&a, &b)
        XCTAssertEqual(a.file.boards.map(\.name), ["Two", "Home", "One"])
        a.file.boards.append(NoteBoard(name: "From a", color: .sage))
        b.file.boards.append(NoteBoard(name: "From b", color: .sage))
        talk(&a, &b)
        XCTAssertEqual(a.file.boards, b.file.boards)
        XCTAssertEqual(a.file.boards.count, 5)
    }

    func testOnceTheyAgreeNothingChangesAnyMore() {
        var (a, b) = pair()
        for i in 0..<4 { _ = a.add("a\(i)"); _ = b.add("b\(i)") }
        talk(&a, &b)
        let before = a.document
        talk(&a, &b)
        XCTAssertEqual(a.document, before)
        XCTAssertEqual(b.document, before)
        XCTAssertEqual(SyncNotes.file(from: a.document, over: a.file), a.file)
    }

    func testWhatANewerVersionWroteIsKept() {
        var (a, b) = pair()
        let note = a.add("x")
        a.document.items["sticker/1"] = SyncItem(parts: ["look": SyncPart(value: "?", version: SyncVersion(seen: ["a": 1], time: 1, by: "a"))])
        a.document.items["note/\(note.uuidString)"]?.parts["smell"] = SyncPart(value: "rose", version: SyncVersion(seen: ["a": 1], time: 1, by: "a"))
        talk(&a, &b)
        XCTAssertEqual(b.document.items["sticker/1"]?.parts["look"]?.value, "?")
        XCTAssertEqual(b.document.items["note/\(note.uuidString)"]?.parts["smell"]?.value, "rose")
    }

    /// Three Macs do anything at any time, and read old files of each other. In the end all are the same, and no words are
    /// missing that somebody did not replace or throw away on purpose.
    func testNoWordsAreEverLost() throws {
        for seed in 1...(ProcessInfo.processInfo.environment["COZY_SEEDS"].flatMap(Int.init) ?? 150) {
            var dice = Dice(state: UInt64(seed) &* 0x9E37_79B9_7F4A_7C15)
            var macs = ["a", "b", "c"].map { Mac(name: $0) }, published = macs.map(\.document)
            var written: Set<String> = [], replaced: Set<String> = [], count = 0
            for i in macs.indices { macs[i].clock += Int.random(in: -500...500, using: &dice) }
            func new() -> String { count += 1; written.insert("<\(count)>"); return "<\(count)>" }
            for _ in 0..<60 {
                let m = Int.random(in: 0..<3, using: &dice), note = macs[m].file.notes.randomElement(using: &dice)
                switch Int.random(in: 0..<14, using: &dice) {
                case 0, 1:
                    _ = macs[m].add(new(), on: macs[m].file.boards.randomElement(using: &dice)!.id)
                case 2, 3, 4:
                    guard let note else { continue }
                    replaced.insert(note.text)
                    let text = new()
                    macs[m].change(note.id) { $0.text = text }
                case 5:
                    guard let note else { continue }
                    let x = Double.random(in: 0...1, using: &dice)
                    macs[m].change(note.id) { $0.positionX = x }
                case 6:
                    guard let note else { continue }
                    macs[m].change(note.id) { $0.deletedAt = $0.deletedAt == nil ? Date(timeIntervalSince1970: 1_000) : nil }
                case 7:
                    replaced.formUnion(macs[m].file.notes.filter { $0.deletedAt != nil }.map(\.text))
                    macs[m].file.notes.removeAll { $0.deletedAt != nil }
                    macs[m].write()
                case 8:
                    macs[m].file.boards.append(NoteBoard(id: SyncDocument.stableID(for: new()), name: "B\(count)", color: .sage))
                    written.remove("<\(count)>")
                    macs[m].write()
                case 9:
                    macs[m].write()
                    published[m] = macs[m].document
                case 10:                                   // a board goes, first to the side and then for good
                    guard let i = macs[m].file.boards.indices.dropFirst().randomElement(using: &dice) else { continue }
                    let id = macs[m].file.boards[i].id
                    if macs[m].file.boards[i].deletedAt == nil {
                        macs[m].file.boards[i].deletedAt = Date(timeIntervalSince1970: 1_000)
                        for k in macs[m].file.notes.indices where macs[m].file.notes[k].board == id { macs[m].file.notes[k].deletedAt = Date(timeIntervalSince1970: 1_000) }
                    } else if !macs[m].file.notes.contains(where: { $0.board == id }) {
                        macs[m].file.boards.remove(at: i)
                    }
                    macs[m].write()
                default:
                    macs[m].read(published[Int.random(in: 0..<3, using: &dice)])
                }
            }
            for _ in 0..<3 {
                for m in macs.indices { macs[m].write(); published[m] = macs[m].document }
                for m in macs.indices { for file in published.shuffled(using: &dice) { macs[m].read(file) } }
            }
            let result = macs[0].file
            for mac in macs {
                XCTAssertEqual(mac.document, macs[0].document, "seed \(seed)")
                XCTAssertEqual(Set(mac.file.notes.map(\.id)), Set(result.notes.map(\.id)), "seed \(seed)")
                XCTAssertEqual(mac.texts, macs[0].texts, "seed \(seed)")
                XCTAssertEqual(mac.file.boards, result.boards, "seed \(seed)")
            }
            let missing = written.subtracting(replaced).subtracting(macs[0].texts)
            XCTAssertEqual(missing, [], "seed \(seed)")
        }
    }

    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return (state ^ (state >> 29)) &* 0xBF58_476D_1CE4_E5B9
        }
    }
}
