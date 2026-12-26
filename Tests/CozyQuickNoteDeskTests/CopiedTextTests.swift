import AppKit
import XCTest
@testable import CozyQuickNoteDesk

final class CopiedTextTests: XCTestCase {
    private let board = NSPasteboard.withUniqueName()

    override func tearDown() { board.releaseGlobally() }

    private func copy(_ types: [String: Any]) {
        board.clearContents()
        for (type, value) in types {
            if let text = value as? String { board.setString(text, forType: .init(type)) } else if let data = value as? Data { board.setData(data, forType: .init(type)) }
        }
    }

    func testWordsBringTheirPageFromSomeBrowsers() throws {
        copy(["public.utf8-plain-text": "The blades turn slowly.", "org.chromium.source-url": "https://example.org/wind-turbines"])
        XCTAssertEqual(CopiedText(from: board).clipping?.source?.line, "Wind turbines  ·  example.org")

        let archive = try PropertyListSerialization.data(fromPropertyList: ["WebMainResource": ["WebResourceURL": "https://example.net/library"]], format: .binary, options: 0)
        copy(["public.utf8-plain-text": "Bring your card.", "com.apple.webarchive": archive])
        XCTAssertEqual(CopiedText(from: board).clipping?.source?.site, "example.net")

        copy(["public.utf8-plain-text": "just words"])
        XCTAssertEqual(CopiedText(from: board).clipping?.kind, .snippet)
        XCTAssertNil(CopiedText(from: board).clipping?.source)
    }

    func testAnAddressIsALinkAndNothingIsNothing() {
        copy(["public.utf8-plain-text": "https://example.org/a-page", "public.url": "https://example.org/a-page", "public.url-name": "The page"])
        XCTAssertEqual(CopiedText(from: board).clipping?.kind, .link)
        XCTAssertEqual(CopiedText(from: board).clipping?.text, "The page")
        board.clearContents()
        XCTAssertNil(CopiedText(from: board).clipping)
    }

    func testPasswordsAreNotRead() {
        copy(["public.utf8-plain-text": "secret", "org.nspasteboard.ConcealedType": ""])
        XCTAssertTrue(CopiedText(from: board).isSecret)
        XCTAssertNil(CopiedText(from: board).text)
        XCTAssertNil(CopiedText(from: board).clipping)
    }
}
