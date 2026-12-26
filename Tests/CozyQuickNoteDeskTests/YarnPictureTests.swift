import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class YarnPictureTests: XCTestCase {
    private let curve = YarnCurve(from: CGPoint(x: 40, y: 40), to: CGPoint(x: 260, y: 60), thickness: 8)

    private func color(of wool: Wool, at place: CGPoint, isLoose: Bool = false) throws -> NSColor {
        let picture = ZStack(alignment: .topLeading) {
            Color.white
            YarnPicture(from: curve.from, to: curve.to, thickness: curve.thickness, wool: wool, isLoose: isLoose)
        }
        .frame(width: 300, height: 200)
        let image = try XCTUnwrap(ImageRenderer(content: picture).cgImage)
        XCTAssertEqual(image.width, 300)
        return try XCTUnwrap(NSBitmapImageRep(cgImage: image).colorAt(x: Int(place.x), y: Int(place.y))?.usingColorSpace(.sRGB))
    }

    func testTheStringIsDrawnWhereTheMouseFindsIt() throws {
        for t in [0.2, 0.5, 0.8] {
            let red = try color(of: .red, at: curve.point(CGFloat(t)))
            XCTAssertGreaterThan(red.redComponent, red.greenComponent + 0.2, "\(t)")
        }
        let natural = try color(of: .natural, at: curve.middle)
        XCTAssertGreaterThan(natural.greenComponent, 0.4)
        XCTAssertGreaterThan(natural.redComponent, natural.blueComponent)
        XCTAssertGreaterThan(try color(of: .red, at: CGPoint(x: 150, y: 20)).greenComponent, 0.97)          // nothing beside it
    }

    func testTheChosenWoolIsRemembered() throws {
        let name = "YarnPictureTests-\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(YarnBasket(defaults: defaults).wool, .red)
        YarnBasket(defaults: defaults).wool = .natural
        XCTAssertEqual(YarnBasket(defaults: defaults).wool, .natural)
    }

    func testYarnFollowsTheMouseAndFindsItsPoint() {
        let basket = YarnBasket(defaults: UserDefaults())
        let a = NoteShape(id: UUID(), design: .tapePad, tilt: 0, middle: CGPoint(x: 200, y: 200), square: 200, bar: 30)
        let b = NoteShape(id: UUID(), design: .ringBinder, tilt: 3, middle: CGPoint(x: 600, y: 200), square: 200, bar: 30)
        basket.hover(a.middle, over: [a, b], [])
        XCTAssertEqual(basket.note, a.id)
        let start = Yarn.End(note: a.id, side: .right), goal = b.point(.left)
        basket.pull(from: start, to: CGPoint(x: 400, y: 200), over: [a, b])
        XCTAssertNil(basket.pull?.target)
        basket.pull(from: start, to: CGPoint(x: goal.x - 10, y: goal.y), over: [a, b])
        XCTAssertEqual(basket.pull?.target, Yarn.End(note: b.id, side: .left))
        basket.leave()
        XCTAssertNil(basket.pull)
        XCTAssertNil(basket.note)
    }
}
