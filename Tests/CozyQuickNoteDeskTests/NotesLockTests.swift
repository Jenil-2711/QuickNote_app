import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class NotesLockTests: XCTestCase {
    private var defaults: UserDefaults!
    private var keeper: FakeKeeper!
    private var time = Date(timeIntervalSince1970: 1_000_000)

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: "NotesLockTests-\(UUID().uuidString)"))
        keeper = FakeKeeper()
    }

    private func lock(on: Bool = true, delay: LockDelay = .tenMinutes) -> NotesLock {
        defaults.set(on, forKey: NotesLock.onKey)
        defaults.set(delay.rawValue, forKey: "lock.minutes")
        return NotesLock(keeper: keeper, defaults: defaults, opening: 0, pause: 0, now: { self.time })
    }

    private func wait(until isTrue: () -> Bool) async {
        for _ in 0..<400 where !isTrue() { try? await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertTrue(isTrue())
    }

    private func opened(_ delay: LockDelay = .tenMinutes) async -> NotesLock {
        let lock = lock(delay: delay)
        keeper.answers = [.yes]
        await lock.askPassword()
        XCTAssertFalse(lock.isLocked)
        return lock
    }

    func testItIsOffUntilYouWantIt() async {
        let lock = NotesLock(keeper: keeper, defaults: defaults)
        XCTAssertFalse(lock.isOn)
        lock.lock()
        lock.macWentAway()
        lock.roomClosed()
        XCTAssertFalse(lock.isLocked)
        XCTAssertEqual(lock.delay, .tenMinutes)
        XCTAssertTrue(lock.canWrite)
    }

    func testAFingerOpensIt() async {
        let lock = lock()
        XCTAssertTrue(lock.isLocked)                       // from the start
        keeper.answers = [.notMatched, .notMatched, .yes]
        lock.curtains(areShown: true)
        await wait { !lock.isLocked }
        XCTAssertEqual(lock.sign, .welcome)
        XCTAssertEqual(keeper.asked, 3)
    }

    func testTooManyWrongFingersNeedThePassword() async {
        let lock = lock()
        keeper.answers = [.notMatched, .tooMany]
        lock.curtains(areShown: true)
        await wait { lock.sign == .usePassword }
        XCTAssertTrue(lock.isLocked)
        keeper.answers = [.yes]
        await lock.askPassword()
        XCTAssertFalse(lock.isLocked)
    }

    func testWithoutTouchIDItAsksForThePassword() async {
        keeper.hasTouchID = false
        let lock = lock()
        lock.curtains(areShown: true)
        XCTAssertEqual(lock.sign, .usePassword)
        XCTAssertEqual(keeper.asked, 0)
        keeper.answers = [.stopped]
        await lock.askPassword()
        XCTAssertTrue(lock.isLocked)                       // cancelled
        keeper.answers = [.nothingToAsk]
        await lock.askPassword()
        XCTAssertFalse(lock.isLocked)                      // the password of the Mac was removed: never locked out
    }

    func testItWaitsForAFingerOnlyWhileYouCanSeeTheCurtains() async {
        let lock = lock()
        lock.isAppActive = { false }
        lock.curtains(areShown: true)
        XCTAssertEqual(keeper.asked, 0)
        lock.isAppActive = { true }
        lock.macWentAway()
        lock.listen()
        XCTAssertEqual(keeper.asked, 0)
        keeper.answers = []                                // no answer yet
        lock.macIsBack()
        await wait { self.keeper.asked == 1 }
        lock.curtains(areShown: false)
        XCTAssertEqual(keeper.stopped, 1)
        keeper.release(.yes)                               // an answer that comes too late
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertTrue(lock.isLocked)
    }

    func testItLocksAfterTheTimeYouChose() async {
        let lock = await opened(.fiveMinutes)
        time += 4 * 60
        lock.watchTime()
        XCTAssertFalse(lock.isLocked)
        lock.used()
        time += 4 * 60
        lock.watchTime()
        XCTAssertFalse(lock.isLocked)
        time += 61
        lock.watchTime()
        XCTAssertTrue(lock.isLocked)
    }

    func testImmediatelyMeansWhenTheRoomCloses() async {
        let lock = await opened(.immediately)
        time += 3600
        lock.watchTime()
        XCTAssertFalse(lock.isLocked)
        lock.roomClosed()
        XCTAssertTrue(lock.isLocked)
        let later = await opened(.tenMinutes)
        later.roomClosed()
        XCTAssertFalse(later.isLocked)
    }

    func testItLocksWithTheMacIfYouLike() async {
        let lock = await opened()
        var closed = 0
        lock.onLock = { closed += 1 }
        lock.locksWithMac = false
        lock.macWentAway()
        XCTAssertFalse(lock.isLocked)
        lock.locksWithMac = true
        lock.macWentAway()
        lock.macWentAway()
        XCTAssertTrue(lock.isLocked)
        XCTAssertEqual(closed, 1)
    }

    func testWhatYouAskedForHappensOnceItIsOpen() async {
        let lock = lock()
        var shown = 0, done = 0
        lock.showRoom = { shown += 1 }
        lock.whenOpen { done += 1 }
        XCTAssertEqual([shown, done], [1, 0])
        keeper.answers = [.yes]
        lock.curtains(areShown: true)
        await wait { done == 1 }
        lock.whenOpen { done += 1 }
        XCTAssertEqual([shown, done], [1, 2])
    }

    func testEachRoomHasItsOwnLock() async {
        let first = NoteRoom.first.id, privat = UUID(), college = UUID()
        defaults.set([privat.uuidString], forKey: NotesLock.roomsKey)
        let lock = lock(on: false)
        XCTAssertFalse(lock.isLocked)
        XCTAssertTrue(lock.isHidden(privat))
        XCTAssertFalse(lock.isHidden(college))
        XCTAssertTrue(NotesLock.isAnyOn(in: defaults))
        var closed = 0
        lock.onLock = { closed += 1 }
        lock.enter(privat)
        XCTAssertTrue(lock.isLocked)
        XCTAssertTrue(lock.isSudden)                       // no moment in which its notes are seen
        XCTAssertEqual(closed, 1)
        lock.enter(college)
        XCTAssertFalse(lock.isLocked)
        lock.enter(privat)
        keeper.answers = [.yes]
        await lock.askPassword()
        XCTAssertFalse(lock.isLocked)
        lock.enter(first)
        XCTAssertFalse(lock.isHidden(privat))              // open until the time is over
        time += 11 * 60
        lock.watchTime()
        XCTAssertTrue(lock.isHidden(privat))
        XCTAssertFalse(lock.isLocked)                      // you are in a room without a lock

        keeper.answers = [.yes]
        _ = await lock.setOn(true)
        XCTAssertTrue(defaults.bool(forKey: NotesLock.onKey))
        lock.roomsGone([privat])
        XCTAssertFalse(lock.hasLock(privat))
        let next = NotesLock(keeper: keeper, defaults: defaults)
        XCTAssertTrue(next.isLocked)
        XCTAssertFalse(next.hasLock(privat))
    }

    /// A finger that was asked for in one room does not open another one.
    func testADeletedRoomGetsItsLockBack() async {
        let privat = UUID()
        defaults.set([privat.uuidString], forKey: NotesLock.roomsKey)
        let lock = lock(on: false)
        lock.enter(privat)
        keeper.answers = [.yes]
        await lock.askPassword()
        lock.enter(NoteRoom.first.id)
        lock.roomsGone([privat])
        XCTAssertFalse(lock.hasLock(privat))
        lock.roomsBack([privat, UUID()])
        XCTAssertTrue(lock.hasLock(privat))
        XCTAssertFalse(lock.isHidden(privat), "you opened it a moment ago")
        lock.roomsGone([privat])
        lock.lock()
        lock.roomsBack([privat])
        XCTAssertTrue(lock.isHidden(privat))
        lock.roomsGone([privat])
        let later = self.lock(on: false)                   // after a restart
        XCTAssertFalse(later.hasLock(privat))
        later.roomsBack([privat])
        XCTAssertTrue(later.isHidden(privat))
    }

    func testOtherRoomsAreClosedFromARoomWithoutALock() async {
        let privat = UUID()
        defaults.set([privat.uuidString], forKey: NotesLock.roomsKey)
        let lock = lock(on: false)
        var others = 0
        lock.onOthers = { others += 1 }
        lock.enter(privat)
        keeper.answers = [.yes]
        await lock.askPassword()
        lock.enter(NoteRoom.first.id)
        XCTAssertTrue(lock.hasAnyLock)
        XCTAssertTrue(lock.isAnyOpen)
        time += 11 * 60
        lock.watchTime()
        XCTAssertEqual(others, 1)                          // the search window is closed
        XCTAssertFalse(lock.isAnyOpen)
        XCTAssertFalse(lock.isLocked)
        lock.lock()
        XCTAssertEqual(others, 1)
    }

    func testALateAnswerDoesNotOpenAnotherRoom() async {
        let privat = UUID()
        defaults.set([privat.uuidString], forKey: NotesLock.roomsKey)
        let lock = lock()
        lock.curtains(areShown: true)
        await wait { self.keeper.asked == 1 }
        lock.enter(privat)
        keeper.release(.yes)
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertTrue(lock.isLocked)
        XCTAssertTrue(lock.isHidden(NoteRoom.first.id))
    }

    func testSwitchingNeedsYou() async {
        let lock = lock(on: false)
        keeper.answers = [.stopped, .yes, .stopped, .yes]
        var message = await lock.setOn(true)
        XCTAssertNotNil(message)
        XCTAssertFalse(lock.isOn)
        message = await lock.setOn(true)
        XCTAssertNil(message)
        XCTAssertTrue(lock.isOn)
        XCTAssertFalse(lock.isLocked)
        XCTAssertTrue(NotesLock(keeper: keeper, defaults: defaults).isLocked)      // the next start
        _ = await lock.setOn(false)
        XCTAssertTrue(lock.isOn)
        _ = await lock.setOn(false)
        XCTAssertFalse(lock.isOn)
        keeper.hasPassword = false
        message = await lock.setOn(true)
        XCTAssertNotNil(message)
        XCTAssertFalse(lock.isOn)
    }

    // MARK: - The flip board

    func testWordsFitTheFlipBoard() {
        for sign in [LockSign.locked, .notMatched, .usePassword, .welcome] {
            XCTAssertLessThanOrEqual(sign.large.count, FlipBoard.largeTiles)
            XCTAssertLessThanOrEqual(sign.small.count, FlipBoard.smallTiles)
            XCTAssertTrue((sign.large + sign.small).allSatisfy(FlipBoard.letters.contains))
        }
        XCTAssertEqual(String(FlipBoard.line("open", tiles: 8)), "  OPEN  ")
        XCTAssertEqual(FlipBoard.line("OPEN", tiles: 3).count, 3)
    }

    func testEveryLetterTurnsAndThenRests() {
        let old = FlipBoard.line("NOT MATCHED", tiles: 18), new = FlipBoard.line("WELCOME", tiles: 18)
        for column in 0..<18 {
            func tile(_ time: Double) -> FlipBoard.Tile { FlipBoard.tile(from: old[column], to: new[column], column: column, line: 1, time: time) }
            XCTAssertEqual(tile(0).new, old[column])
            XCTAssertEqual(tile(FlipBoard.duration), .init(old: new[column], new: new[column], progress: 1))
            XCTAssertEqual(tile(.infinity).new, new[column])
            for time in stride(from: 0, to: 1.5, by: 0.01) { XCTAssertTrue((0...1).contains(tile(time).progress)) }
        }
    }
}

@MainActor
private final class FakeKeeper: LockKeeper {
    var hasTouchID = true, hasPassword = true
    var answers: [LockAnswer] = []
    private(set) var asked = 0, stopped = 0
    private var waiting: CheckedContinuation<LockAnswer, Never>?

    func touch() async -> LockAnswer {
        asked += 1
        if !answers.isEmpty { return answers.removeFirst() }
        return await withCheckedContinuation { waiting = $0 }
    }

    func password(_ reason: String) async -> LockAnswer { answers.isEmpty ? .stopped : answers.removeFirst() }
    func stop() { stopped += 1 }

    func release(_ answer: LockAnswer) {
        waiting?.resume(returning: answer)
        waiting = nil
    }
}
