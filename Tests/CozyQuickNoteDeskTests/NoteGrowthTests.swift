import XCTest
@testable import CozyQuickNoteDesk

final class NoteGrowthTests: XCTestCase {
    func testAPictureMakesRoomForItself() {
        let empty = NoteGrowth.scale(text: "", design: .spiralBear, picture: 1.5, side: 150, fontSize: 15, maxScale: 2.2)
        XCTAssertEqual(empty, NotePicture.growth, accuracy: 0.001)
        let words = String(repeating: "some more words ", count: 8)
        XCTAssertGreaterThan(NoteGrowth.scale(text: words, design: .spiralBear, picture: 1, side: 150, fontSize: 15, maxScale: 2.2),
                             NoteGrowth.scale(text: words, design: .spiralBear, side: 150, fontSize: 15, maxScale: 2.2))
        XCTAssertEqual(NoteGrowth.scale(text: "", design: .spiralBear, picture: 1, side: 150, fontSize: 15, maxScale: 1.2), 1.2, accuracy: 0.001)
    }

    private let side: CGFloat = 150
    private let longText = String(repeating: "Remember to revise the operating systems chapter and push the project to GitHub. ", count: 4)

    func testShortTextDoesNotGrow() {
        let scale = NoteGrowth.scale(text: "Buy pens", design: .spiralBear, side: side, fontSize: 15, maxScale: 2)
        XCTAssertEqual(scale, 1, accuracy: 0.0001)
    }

    func testEmptyTextDoesNotGrow() {
        XCTAssertEqual(NoteGrowth.scale(text: "", design: .tapedBear, side: side, fontSize: 15, maxScale: 2), 1, accuracy: 0.0001)
    }

    func testLongTextGrowsButStaysWithinTheLimit() {
        let scale = NoteGrowth.scale(text: longText, design: .spiralBear, side: side, fontSize: 15, maxScale: 2)
        XCTAssertGreaterThan(scale, 1)
        XCTAssertLessThanOrEqual(scale, 2.0001)
    }

    func testMoreTextNeverMeansASmallerNote() {
        let medium = NoteGrowth.scale(text: String(longText.prefix(120)), design: .spiralBear, side: side, fontSize: 15, maxScale: 2.2)
        let large = NoteGrowth.scale(text: longText, design: .spiralBear, side: side, fontSize: 15, maxScale: 2.2)
        XCTAssertGreaterThanOrEqual(large, medium)
    }

    func testBiggerLettersNeedABiggerNote() {
        let small = NoteGrowth.scale(text: longText, design: .tornCupcake, side: side, fontSize: 13, maxScale: 2.2)
        let big = NoteGrowth.scale(text: longText, design: .tornCupcake, side: side, fontSize: 20, maxScale: 2.2)
        XCTAssertGreaterThanOrEqual(big, small)
    }

    func testNoGrowthAllowedMeansNoGrowth() {
        XCTAssertEqual(NoteGrowth.scale(text: longText, design: .spiralBear, side: side, fontSize: 15, maxScale: 1), 1, accuracy: 0.0001)
    }

    func testHugeTextStopsAtTheLimit() {
        let huge = String(repeating: longText, count: 6)
        XCTAssertEqual(NoteGrowth.scale(text: huge, design: .ringBinder, side: side, fontSize: 15, maxScale: 1.8), 1.8, accuracy: 0.06)
    }

    // MARK: - Words on the resting board

    func testShortWordsAreReadAtTheirUsualSize() {
        XCTAssertEqual(NoteGrowth.readingSize(text: "Buy pens", design: .spiralBear, side: 150, smallest: 12, largest: 15), 15, accuracy: 0.01)
    }

    func testAFullNoteKeepsTheSizeOfItsPaper() {
        let full = String(repeating: "many words on this paper ", count: 30)
        XCTAssertEqual(NoteGrowth.readingSize(text: full, design: .spiralBear, side: 136, smallest: 12, largest: 15), 12, accuracy: 0.01)
    }

    func testWordsNeverShrinkBelowTheirPaperOrGrowPastTheLimit() {
        for design in NoteDesign.allCases {
            for count in [0, 1, 4, 9, 20, 60] {
                let text = String(repeating: "thought ", count: count)
                let size = NoteGrowth.readingSize(text: text, design: design, side: 136, smallest: 12, largest: 15)
                XCTAssertTrue((12...15).contains(size), "\(design) \(count)")
            }
        }
        XCTAssertEqual(NoteGrowth.readingSize(text: "a", design: .spiralBear, side: 136, smallest: 15, largest: 12), 15)
    }
}
