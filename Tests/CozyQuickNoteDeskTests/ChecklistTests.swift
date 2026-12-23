import XCTest
@testable import CozyQuickNoteDesk

final class ChecklistTests: XCTestCase {

    private func boxes(_ text: String, _ selection: NSRange? = nil) -> String {
        Checklist.toggleBoxes(in: text, selection: selection).applied(to: text)
    }

    func testAWholeNoteBecomesAListAndGoesBackUnchanged() {
        let text = "milk\nbread 🍞\n\nbutter"
        XCTAssertEqual(boxes(text), "☐ milk\n☐ bread 🍞\n\n☐ butter")
        XCTAssertEqual(boxes(boxes(text)), text)
    }

    func testOnlyTheSelectedLinesGetBoxes() {
        let text = "Shopping\nmilk\nbread\nthen call mom"
        let selection = (text as NSString).range(of: "lk\nbr")
        XCTAssertEqual(boxes(text, selection), "Shopping\n☐ milk\n☐ bread\nthen call mom")
        XCTAssertEqual(boxes(text, NSRange(location: 0, length: 0)), "☐ Shopping\nmilk\nbread\nthen call mom")
        XCTAssertEqual(boxes(text, NSRange(location: 9, length: 5)), "Shopping\n☐ milk\nbread\nthen call mom")   // up to the line break
    }

    func testAMixedNoteIsCompletedAndKeepsItsTicks() {
        XCTAssertEqual(boxes("☑ milk\nbread"), "☑ milk\n☐ bread")
    }

    func testAnEmptyNoteStartsWithOneBox() {
        XCTAssertEqual(boxes(""), "☐ ")
    }

    func testTicking() {
        let text = "Shopping 🛒\n☐ milk\n☑ bread"
        let milk = (text as NSString).range(of: "milk").location
        XCTAssertEqual(Checklist.toggleTick(in: text, at: milk)?.applied(to: text), "Shopping 🛒\n☑ milk\n☑ bread")
        let bread = (text as NSString).range(of: "☑").location
        XCTAssertEqual(Checklist.toggleTick(in: text, at: bread)?.applied(to: text), "Shopping 🛒\n☐ milk\n☐ bread")
        XCTAssertNil(Checklist.toggleTick(in: text, at: 3))
        XCTAssertNil(Checklist.toggleTick(in: "", at: 0))
    }

    func testReturnContinuesTheListAndEndsItOnAnEmptyBox() {
        let text = "☑ milk"
        XCTAssertEqual(Checklist.newLine(in: text, at: 6)?.applied(to: text), "☑ milk\n☐ ")
        XCTAssertEqual(Checklist.newLine(in: text, at: 4)?.applied(to: text), "☑ mi\n☐ lk")
        let empty = "☐ milk\n☐ "
        XCTAssertEqual(Checklist.newLine(in: empty, at: 9)?.applied(to: empty), "☐ milk\n")
        XCTAssertNil(Checklist.newLine(in: "milk", at: 4))
        XCTAssertNil(Checklist.newLine(in: text, at: 0))          // before the box: an ordinary line break
    }

    func testBackspaceRemovesAWholeBox() {
        let text = "☐ milk\n☐ bread"
        XCTAssertEqual(Checklist.deleteBackward(in: text, at: 9)?.applied(to: text), "☐ milk\nbread")
        XCTAssertNil(Checklist.deleteBackward(in: text, at: 10))
        XCTAssertNil(Checklist.deleteBackward(in: text, at: 7))    // at the start of the line: joins the lines as usual
    }

    func testProgressAndReading() {
        XCTAssertNil(Checklist.progress(of: "just text\nwith a ☐ inside"))
        let progress = Checklist.progress(of: "List\n☐ a\n☑ b\n☑ c")
        XCTAssertEqual(progress?.done, 2)
        XCTAssertEqual(progress?.total, 3)
        XCTAssertEqual(Checklist.spoken("List\n☐ a\n☑ b"), "List\nto do: a\ndone: b")
    }

    func testAnyPlaceInAnyTextIsSafe() {
        for text in ["", "\n", "\n\n", "☐ ", "☑", "☐", "a\n", "🍞\n☐ 🍞\n", "☐ a\n\n☑ b"] {
            let length = (text as NSString).length
            for place in -2...(length + 2) {
                for edit in [Checklist.toggleTick(in: text, at: place), Checklist.newLine(in: text, at: place),
                             Checklist.deleteBackward(in: text, at: place)].compactMap({ $0 }) { _ = edit.applied(to: text) }
                for size in 0...3 { _ = boxes(text, NSRange(location: place, length: size)) }
            }
        }
    }
}
