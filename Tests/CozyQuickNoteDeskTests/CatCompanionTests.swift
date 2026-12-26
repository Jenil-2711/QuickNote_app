import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class CatCompanionTests: XCTestCase {
    private var played: [SoundEffect] = []

    private func make(_ defaults: UserDefaults) -> CatCompanion {
        let companion = CatCompanion(defaults: defaults)
        companion.play = { [unowned self] in self.played.append($0) }          // nothing is heard while testing
        return companion
    }

    private func makeDefaults() throws -> UserDefaults { try XCTUnwrap(UserDefaults(suiteName: "CatCompanionTests-\(UUID().uuidString)")) }

    func testItAsksOnceAndRespectsNo() throws {
        let defaults = try makeDefaults()
        let first = make(defaults)
        XCTAssertNil(first.cat)
        XCTAssertTrue(first.shouldAsk)
        first.answer(false)
        XCTAssertFalse(first.showChooser)
        XCTAssertFalse(make(defaults).shouldAsk)
        first.ring()                                              // there is nobody to ring for
        XCTAssertTrue(played.isEmpty)
    }

    func testRingPetAndHome() async throws {
        let defaults = try makeDefaults()
        let companion = make(defaults)
        companion.welcome(Cat(coat: .silver, name: "Luna"), isStill: true)
        XCTAssertEqual(companion.doing, .sitting)
        companion.pet()
        XCTAssertEqual(companion.doing, .happy)
        for _ in 0..<12 { companion.pet() }
        XCTAssertEqual(played.filter { $0 == .meow }.count, 2)
        companion.goHome(isStill: true)
        XCTAssertEqual(companion.doing, .home)
        companion.pet()                                           // not while it is at home
        XCTAssertEqual(companion.doing, .home)

        companion.ring()
        XCTAssertEqual(played.last, .bell)
        try await Task.sleep(nanoseconds: 1_300_000_000)
        XCTAssertTrue(companion.doing.isWalking)
        companion.goHome()                                        // it finishes its way first
        XCTAssertTrue(companion.doing.isWalking)
        XCTAssertEqual(make(defaults).cat?.name, "Luna")
        companion.letGo()
        XCTAssertNil(make(defaults).cat)
        XCTAssertEqual(make(defaults).remembered?.name, "Luna")          // it can come back as it was
    }

    func testCushionAndLedge() async throws {
        let defaults = try makeDefaults(), companion = make(defaults)
        companion.welcome(Cat(name: "Luna"), isStill: true)
        companion.go(to: .cushion, isStill: true)
        XCTAssertEqual(companion.seat, .cushion)
        XCTAssertEqual(companion.doing, .sitting)
        companion.pet()
        XCTAssertEqual(companion.doing, .playing)                  // only when you click it
        companion.noteDone()
        XCTAssertEqual(companion.doing, .playing)

        companion.go(to: .ledge, isStill: true)
        XCTAssertEqual(companion.doing, .sleeping)
        companion.noteDone()                                       // it sleeps on
        XCTAssertEqual(companion.doing, .sleeping)
        XCTAssertEqual(make(defaults).seat, .ledge)                // also after the app was closed

        companion.go(to: .cushion, isStill: true)
        companion.cushionIsGone()
        XCTAssertEqual(companion.seat, .desk)
        companion.noteDone()
        XCTAssertEqual(companion.doing, .happy)
        XCTAssertTrue(played.isEmpty)                              // happy without a sound

        companion.go(to: .ledge)
        XCTAssertTrue(companion.doing.isWalking)
        companion.go(to: .cushion)                                 // first it finishes its way
        XCTAssertEqual(companion.seat, .ledge)
        companion.letGo()
        XCTAssertEqual(companion.seat, .home)
    }

    func testAClickOnTheHouseSendsItHome() throws {
        let companion = make(try makeDefaults())
        companion.welcome(Cat(name: "Luna"), isStill: true)
        for seat in [CatSeat.desk, .cushion, .ledge] {
            companion.go(to: seat, isStill: true)
            companion.clickHouse(isStill: true)
            XCTAssertEqual(companion.seat, .home)
            XCTAssertFalse(companion.showChooser)
        }
        companion.go(to: .desk)
        companion.clickHouse()                                     // it is on its way: nothing happens
        XCTAssertFalse(companion.showChooser)
        companion.letGo()
        companion.welcome(Cat(name: "Luna"), isStill: true)
        companion.goHome(isStill: true)
        companion.clickHouse()                                     // it is at home: you can change it
        XCTAssertTrue(companion.showChooser)
    }

    func testAKittenFromBeforeStaysWhereItWas() throws {
        let defaults = try makeDefaults()
        defaults.set(try JSONEncoder().encode(Cat(name: "Luna")), forKey: "cat.kitten")
        defaults.set(true, forKey: "cat.onDesk")
        XCTAssertEqual(make(defaults).seat, .desk)
        XCTAssertEqual(make(defaults).doing, .sleeping)
    }

    func testEveryKittenCanBePainted() throws {
        for coat in Cat.Coat.allCases {
            let poses = CatPainter.poses(Cat(coat: coat, bow: .red), tone: .white)
            XCTAssertEqual(poses.count, CatPose.allCases.count, coat.rawValue)
        }
        XCTAssertNotNil(CatPainter.bell(tone: .white))
        for wool in Wool.allCases { XCTAssertNotNil(CatPainter.ball(wool, tone: .white)) }
        for color in CushionColor.allCases { XCTAssertNotNil(CatPainter.colored("item_cushion", color.light)) }
    }

    func testItRestsWhenNobodyIsLooking() async throws {
        let look = CatLook(cat: Cat(), doing: .sitting, isDozing: false, rings: 0, tone: .white, moves: true)
        let view = CatNSView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))          // not in any window
        view.look = look
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertFalse(view.isMoving)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false                       // never shown on screen
        window.contentView = view
        defer { window.close() }
        view.movesEvenInBackground = true
        XCTAssertTrue(view.isMoving)                              // breathing
        view.look?.moves = false
        XCTAssertFalse(view.isMoving)
    }
}
