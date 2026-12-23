import XCTest
@testable import CozyQuickNoteDesk

final class ShelfContentTests: XCTestCase {
    private let titles = BookTitles(["The Hobbit", "Dune", "Dune Messiah", "Sapiens", "A Tale of Two Cities", "Don Quixote",
                                     "The Hitchhiker's Guide to the Galaxy", "Les Miserables", "Children of Hurin", "Catch-22"])

    func testTitlesAreFoundWhileTyping() {
        XCTAssertEqual(titles.matches("hob"), ["The Hobbit"])
        XCTAssertEqual(titles.matches("the h"), ["The Hobbit", "The Hitchhiker's Guide to the Galaxy"])
        XCTAssertEqual(titles.matches("dune"), ["Dune", "Dune Messiah"])
        XCTAssertEqual(titles.matches("tale"), ["A Tale of Two Cities"])
        XCTAssertEqual(titles.matches("hitchhikers"), ["The Hitchhiker's Guide to the Galaxy"])
        XCTAssertEqual(titles.matches("misérables"), ["Les Miserables"])
        XCTAssertEqual(titles.matches("catch 22"), ["Catch-22"])
        XCTAssertTrue(titles.matches("  ").isEmpty)
        XCTAssertTrue(titles.matches("zzz").isEmpty)
    }

    func testBeginningsComeBeforeTheMiddleOfAWord() {
        let titles = BookTitles(["Smart Art", "Heart", "The Art of War", "Art"])
        XCTAssertEqual(titles.matches("art"), ["The Art of War", "Art", "Smart Art", "Heart"])
        XCTAssertEqual(titles.matches("art", limit: 2).count, 2)
    }

    func testAnExactTitleGetsItsProperSpelling() {
        XCTAssertEqual(titles.exact("the hobbit "), "The Hobbit")
        XCTAssertNil(titles.exact("hobbit"))
    }

    func testYourOwnTitlesAreTidiedUp() {
        XCTAssertEqual(ShelfBook(title: "  My   own\nbook ")?.title, "My own book")
        XCTAssertNil(ShelfBook(title: " \n "))
        XCTAssertEqual(ShelfBook(title: String(repeating: "x", count: 200))?.title.count, ShelfBook.longestTitle)
    }

    private func covers(_ outer: CGRect, _ inner: CGRect) -> Bool {
        outer.minX <= inner.minX + 0.01 && outer.minY <= inner.minY + 0.01 && outer.maxX >= inner.maxX - 0.01 && outer.maxY >= inner.maxY - 0.01
    }

    /// Any photo in any frame: never stretched, never a gap when it fills, never cut when it fits.
    func testPhotosAreNeverStretched() {
        let sizes: [CGSize] = [CGSize(width: 900, height: 600), CGSize(width: 600, height: 900), CGSize(width: 900, height: 90),
                               CGSize(width: 40, height: 900), CGSize(width: 1, height: 1)]
        for photo in sizes {
            for opening in [CGSize(width: 130, height: 176), CGSize(width: 300, height: 100)] {
                for zoom in [0.2, 1, 2.5, 9] {
                    for x in [-3.0, -1, 0, 0.4, 1] {
                        for y in [-1.0, 0, 2] {
                            let whole = CGRect(origin: .zero, size: opening)
                            let fill = FramePhoto(file: "a", fills: true, zoom: zoom, x: x, y: y).place(photo: photo, in: opening)
                            XCTAssertEqual(fill.width / fill.height, photo.width / photo.height, accuracy: 0.001 * photo.width / photo.height)
                            XCTAssertTrue(covers(fill, whole), "\(photo) \(opening) \(fill)")
                            let fit = FramePhoto(file: "a", fills: false, zoom: zoom, x: x, y: y).place(photo: photo, in: opening)
                            XCTAssertEqual(fit.width / fit.height, photo.width / photo.height, accuracy: 0.001 * photo.width / photo.height)
                            XCTAssertTrue(covers(whole, fit), "\(photo) \(opening) \(fit)")
                            XCTAssertEqual(fit.midX, opening.width / 2, accuracy: 0.01)
                        }
                    }
                }
            }
        }
    }

    func testThePhotoFollowsTheDrag() {
        let photo = CGSize(width: 900, height: 600), opening = CGSize(width: 130, height: 176)
        var framed = FramePhoto(file: "a", zoom: 2)
        let before = framed.place(photo: photo, in: opening)
        framed.drag(CGSize(width: 20, height: -15), photo: photo, in: opening)
        let after = framed.place(photo: photo, in: opening)
        XCTAssertEqual(after.minX - before.minX, 20, accuracy: 0.01)
        XCTAssertEqual(after.minY - before.minY, -15, accuracy: 0.01)
        framed.drag(CGSize(width: 9999, height: 9999), photo: photo, in: opening)
        XCTAssertEqual(framed.place(photo: photo, in: opening).minX, 0, accuracy: 0.01)
    }

    func testContentIsRememberedAndAlwaysFitsTheShelves() throws {
        var content = ShelfContent()
        content.setBook(ShelfBook(title: "Dune", status: .reading), at: 2)
        content.setPhoto(FramePhoto(file: "x.jpg", fills: false), at: 1)
        content.setBook(ShelfBook(title: "Nowhere"), at: 99)
        XCTAssertEqual(try JSONDecoder().decode(ShelfContent.self, from: JSONEncoder().encode(content)), content)

        let many = #"{"books":[{"title":"  a\n b ","status":"want"},null,null,null,null,null,null,null,{"title":"extra","status":"want"}]}"#
        let loaded = try JSONDecoder().decode(ShelfContent.self, from: Data(many.utf8))
        XCTAssertEqual(loaded.books.count, RoomLayout.books.count)
        XCTAssertEqual(loaded.photos.count, RoomLayout.photoFrames.count)
        XCTAssertEqual(loaded.books[0]?.title, "a b")
        XCTAssertEqual(try JSONDecoder().decode(ShelfContent.self, from: Data(#"{"books":5}"#.utf8)), .empty)
    }
}
