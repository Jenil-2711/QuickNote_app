import XCTest
@testable import CozyQuickNoteDesk

final class AccessibilityTests: XCTestCase {

    private func note(_ text: String, important: Bool = false, completed: Bool = false, color: NoteColor = .sage) -> Note {
        let now = Date()
        return Note(id: UUID(), text: text, color: color, design: .spiralBear, isCompleted: completed,
                    createdAt: now, updatedAt: now, completedAt: nil,
                    positionX: 0.5, positionY: 0.5, tiltDegrees: 0, displayOrder: 1, isImportant: important)
    }

    func testANoteIsReadOutAsItsTextAndColour() {
        XCTAssertEqual(note("Buy pens").accessibilitySummary, "Buy pens, Sage colour")
    }

    func testAChecklistIsReadInWords() {
        XCTAssertEqual(note("☐ milk\n☑ bread").accessibilitySummary, "to do: milk done: bread, Sage colour")
    }

    func testFormattingMarksAreNotReadOut() {
        XCTAssertEqual(note("**Pay** the _rent_").accessibilitySummary, "Pay the rent, Sage colour")
    }

    func testAnEmptyNoteSaysSo() {
        XCTAssertEqual(note("   ").accessibilitySummary, "empty note, Sage colour")
    }

    func testImportantAndArchivedNotesSayTheyAre() {
        let summary = note("Pay rent", important: true, completed: true, color: .peach).accessibilitySummary
        XCTAssertEqual(summary, "Pay rent, important, in the archive, Peach colour")
    }

    func testLineBreaksBecomeSpacesAndLongTextIsShortened() {
        let long = "line one\nline two " + String(repeating: "word ", count: 60)
        let summary = note(long).accessibilitySummary
        XCTAssertTrue(summary.hasPrefix("line one line two"))
        XCTAssertFalse(summary.contains("\n"))
        XCTAssertTrue(summary.contains("…"))
        XCTAssertLessThan(summary.count, 160)
    }
}
