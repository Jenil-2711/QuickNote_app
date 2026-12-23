import XCTest
@testable import CozyQuickNoteDesk

final class NoteMarkupTests: XCTestCase {

    /// Toggles a style on `words` and returns the text after it.
    private func toggle(_ style: NoteMarkup.Style, _ words: String, in text: String) -> String {
        NoteMarkup.toggle(style, in: text, selection: (text as NSString).range(of: words)).edit.applied(to: text)
    }

    func testBoldAndItalicGoOnAndOff() {
        XCTAssertEqual(toggle(.bold, "milk", in: "buy milk now 🍞"), "buy **milk** now 🍞")
        XCTAssertEqual(toggle(.bold, "milk", in: "buy **milk** now 🍞"), "buy milk now 🍞")
        XCTAssertEqual(toggle(.italic, "now", in: "buy milk now"), "buy milk _now_")
        XCTAssertEqual(toggle(.italic, "_now_", in: "buy milk _now_"), "buy milk now")
    }

    func testBothTogether() {
        let bold = toggle(.bold, "milk", in: "milk")
        let both = toggle(.italic, "milk", in: bold)
        XCTAssertEqual(both, "**_milk_**")
        XCTAssertEqual(Set(NoteMarkup.spans(in: both).map(\.style)), [.bold, .italic])
        XCTAssertEqual(toggle(.bold, "milk", in: both), "_milk_")
        XCTAssertEqual(NoteMarkup.plain(both), "milk")
        XCTAssertEqual(NoteMarkup.plain(toggle(.bold, "milk", in: "_milk_")), "milk")
    }

    func testPartOfAWordTakesTheWholeWordAndNoSelectionTakesTheWordAtTheCursor() {
        XCTAssertEqual(toggle(.bold, "il", in: "buy milk"), "buy **milk**")
        XCTAssertEqual(NoteMarkup.toggle(.bold, in: "buy milk", selection: NSRange(location: 6, length: 0)).edit.applied(to: "buy milk"), "buy **milk**")
        let empty = NoteMarkup.toggle(.bold, in: "", selection: NSRange(location: 0, length: 0))
        XCTAssertEqual(empty.edit.applied(to: ""), "****")
        XCTAssertEqual(empty.selection.location, 2)                 // the cursor stands between the marks
    }

    func testSpacesStayOutsideAndTheWordsStaySelected() {
        let text = "buy milk now"
        let result = NoteMarkup.toggle(.bold, in: text, selection: NSRange(location: 3, length: 6))
        let after = result.edit.applied(to: text)
        XCTAssertEqual(after, "buy **milk** now")
        XCTAssertEqual((after as NSString).substring(with: result.selection), "milk")
    }

    func testSeveralLinesEachGetTheirMarksAfterBoxAndBullet() {
        let text = "☐ milk\n- bread\n\nplain"
        XCTAssertEqual(NoteMarkup.toggle(.bold, in: text, selection: NSRange(location: 0, length: (text as NSString).length)).edit.applied(to: text),
                       "☐ **milk**\n- **bread**\n\n**plain**")
        XCTAssertEqual(toggle(.bold, "one **two** three", in: "one **two** three"), "**one two three**")
    }

    func testOrdinaryTextIsNotMistakenForFormatting() {
        for text in ["2*3*4", "a ** b ** c", "snake_case_name", "****", "* star", "5 * 4 * 3", "__init__", "** open", "p4ss_w*rd**x", "- - -"] {
            XCTAssertTrue(NoteMarkup.spans(in: text).isEmpty, text)
        }
        XCTAssertEqual(NoteMarkup.plain("snake_case_name and 2*3*4"), "snake_case_name and 2*3*4")
    }

    func testLinks() {
        let text = "see https://github.com/Jenil-2711/QuickNote_app, www.apple.com. and (https://en.wikipedia.org/wiki/Leaf_(plant))"
        XCTAssertEqual(NoteMarkup.links(in: text).map(\.url.absoluteString),
                       ["https://github.com/Jenil-2711/QuickNote_app", "https://www.apple.com", "https://en.wikipedia.org/wiki/Leaf_(plant)"])
        XCTAssertEqual(NoteMarkup.link(in: text, at: 6)?.host, "github.com")
        XCTAssertNil(NoteMarkup.link(in: text, at: 0))
    }

    func testOnlyWebAddressesAreLinks() {
        for text in ["file:///etc/passwd", "javascript:alert(1)", "me@www.example.com", "https://", "http://localhost", "www.", "hello.world"] {
            XCTAssertTrue(NoteMarkup.links(in: text).isEmpty, text)
        }
    }

    func testMarksInsideAnAddressAreLeftAlone() {
        let text = "https://a.com/_x_/y _really_"
        XCTAssertEqual(NoteMarkup.spans(in: text).count, 1)
        XCTAssertEqual(NoteMarkup.plain(text), "https://a.com/_x_/y really")
        XCTAssertEqual(NoteMarkup.plain("**https://a.com/x**"), "https://a.com/x")
    }

    func testBullets() {
        let text = "- milk\n- bread\nnot - this\n-nor this"
        XCTAssertEqual(NoteMarkup.bullets(in: text).count, 2)
        XCTAssertEqual(NoteMarkup.plain(text), "• milk\n• bread\nnot - this\n-nor this")
        XCTAssertEqual(NoteMarkup.newLine(in: "- milk", at: 6)?.applied(to: "- milk"), "- milk\n- ")
        XCTAssertEqual(NoteMarkup.newLine(in: "- milk\n- ", at: 9)?.applied(to: "- milk\n- "), "- milk\n")
        XCTAssertNil(NoteMarkup.newLine(in: "milk", at: 4))
    }

    func testAnyPlaceInAnyTextIsSafeAndNoWordIsEverLost() {
        for text in ["", "\n", "**", "****", "**a**", "_a_ **b**", "☐ a\n- b", "- ", "🍞 **🍞** _é_", "**_a_** b\n\nc"] {
            let length = (text as NSString).length
            let words = text.filter { !"*_".contains($0) }
            for place in -1...(length + 1) {
                _ = NoteMarkup.newLine(in: text, at: place)
                for size in 0...4 {
                    for style in NoteMarkup.Style.allCases {
                        let after = NoteMarkup.toggle(style, in: text, selection: NSRange(location: place, length: size)).edit.applied(to: text)
                        XCTAssertEqual(after.filter { !"*_".contains($0) }, words, "\(text) at \(place)+\(size)")
                    }
                }
            }
        }
    }
}
