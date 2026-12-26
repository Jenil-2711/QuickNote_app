import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import CozyQuickNoteDesk

final class PictureSourceTests: XCTestCase {
    private var folder: URL!
    private let board = NSPasteboard.withUniqueName()

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("PictureSource-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        board.releaseGlobally()
        try? FileManager.default.removeItem(at: folder)
    }

    /// Clear on the left, red on the right.
    private func png(width: Int, height: Int) throws -> Data {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: width / 2, y: 0, width: width / 2, height: height))
        return try XCTUnwrap(NSBitmapImageRep(cgImage: XCTUnwrap(context.makeImage())).representation(using: .png, properties: [:]))
    }

    func testACopyKeepsItsShapeAndClearPartsBecomeWhite() throws {
        let store = PhotoStore(directory: folder, name: "Pictures")
        let picture = try store.addPicture(png(width: 3000, height: 1000))
        XCTAssertEqual(picture.aspect, 3, accuracy: 0.01)
        let image = try XCTUnwrap(store.image(picture.file))
        XCTAssertEqual(image.width, PhotoStore.longestNoteSide)
        let left = try XCTUnwrap(NSBitmapImageRep(cgImage: image).colorAt(x: 200, y: 300)?.usingColorSpace(.sRGB))
        XCTAssertGreaterThan(left.greenComponent, 0.95)
        XCTAssertEqual(store.image(picture.file, longestSide: 300)?.width, 300)
        XCTAssertThrowsError(try store.addPicture(Data("no picture".utf8)))
    }

    func testCopiedWordsStayWords() throws {
        let image = try png(width: 40, height: 40)
        func put(_ words: String?, _ withImage: Bool) {
            board.clearContents()
            if let words { board.setString(words, forType: .string) }
            if withImage { board.setData(image, forType: .png) }
        }
        put("buy milk", false)
        XCTAssertFalse(PictureSource.isForPasting(board))
        put("a table with words", true)                                              // copied in a spreadsheet
        XCTAssertFalse(PictureSource.isForPasting(board))
        put(nil, true)                                                               // a screenshot
        XCTAssertTrue(PictureSource.isForPasting(board))
        put("https://example.com/cat.png", true)                                     // a picture in a browser
        XCTAssertTrue(PictureSource.isForPasting(board))
    }

    func testOnlyPictureFilesAreTaken() throws {
        let picture = folder.appendingPathComponent("a.png"), text = folder.appendingPathComponent("a.txt")
        try png(width: 40, height: 40).write(to: picture)
        try Data("words".utf8).write(to: text)
        board.clearContents()
        board.writeObjects([text as NSURL])
        XCTAssertFalse(PictureSource.isIn(board))
        board.clearContents()
        board.writeObjects([picture as NSURL])
        XCTAssertTrue(PictureSource.isForPasting(board))
        guard case .file(let url)? = PictureSource.find(in: board) else { return XCTFail("no file") }
        XCTAssertEqual(url.lastPathComponent, "a.png")
    }
}
