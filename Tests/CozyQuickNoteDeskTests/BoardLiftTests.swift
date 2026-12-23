import XCTest
@testable import CozyQuickNoteDesk

/// What brings the board forward, and what does not.
@MainActor
final class BoardLiftTests: XCTestCase {
    func testAskingForANoteLiftsTheBoard() {
        let navigation = AppNavigation()
        XCTAssertFalse(navigation.isBoardLifted)                // it rests when the room opens
        navigation.focusRequest = UUID()
        XCTAssertTrue(navigation.isBoardLifted)
        navigation.restBoard()
        navigation.focusRequest = nil                            // the note took the cursor: nothing more is asked
        XCTAssertFalse(navigation.isBoardLifted)
        navigation.tidy(.color)
        XCTAssertTrue(navigation.isBoardLifted)
    }

    func testShowingAnArchivedNoteLeavesTheBoardResting() {
        let navigation = AppNavigation()
        let note = Note(id: UUID(), text: "Done", color: .sage, design: .tapePad, isCompleted: true, createdAt: Date(), updatedAt: Date(),
                        positionX: 0.5, positionY: 0.5, tiltDegrees: 0, displayOrder: 0)
        navigation.reveal(note)
        XCTAssertFalse(navigation.isBoardLifted)
        XCTAssertEqual(navigation.tab, .archive)
    }
}
