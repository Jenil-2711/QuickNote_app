import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class DeskArrangementTests: XCTestCase {
    private func makeDefaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: "DeskArrangementTests-\(UUID().uuidString)"))
    }

    func testFinishingKeepsTheArrangementAndRemembersIt() async throws {
        let defaults = try makeDefaults()
        let desk = DeskArrangement(defaults: defaults)
        desk.begin()
        XCTAssertTrue(desk.isEditing)
        desk.move(.mug, dx: -0.2, dy: 0)
        desk.putAway(.pen)
        desk.finish()
        XCTAssertFalse(desk.isEditing)
        XCTAssertEqual(desk.mode, .settling)
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertEqual(desk.mode, .off)
        XCTAssertEqual(DeskArrangement(defaults: defaults).layout, desk.layout)
        XCTAssertEqual(desk.layout.away, [.pen])
    }

    func testCancelTakesBackOnlyTheChangesMadeJustNow() throws {
        let desk = DeskArrangement(defaults: try makeDefaults())
        desk.begin()
        desk.move(.mug, dx: -0.2, dy: 0)
        desk.finish()
        let kept = desk.layout
        desk.begin()
        desk.reset()
        desk.putAway(.lamp)
        desk.cancel()
        XCTAssertEqual(desk.layout, kept)
        XCTAssertFalse(desk.isEditing)
    }

    func testResetPutsEverythingBackAndGoesOnEditing() throws {
        let desk = DeskArrangement(defaults: try makeDefaults())
        desk.begin()
        desk.move(.plant, dx: -0.8, dy: 0)
        desk.putAway(.mug)
        desk.reset()
        XCTAssertEqual(desk.layout, .standard)
        XCTAssertTrue(desk.isEditing)
    }

    func testStartingAgainWhileThePiecesSettleWorks() async throws {
        let desk = DeskArrangement(defaults: try makeDefaults())
        desk.begin()
        desk.finish()
        desk.begin()
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertTrue(desk.isEditing)                 // the earlier finish must not end the new editing
    }
}
