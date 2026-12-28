import SwiftUI

enum LockAnswer {
    case yes, notMatched
    /// Touch ID wants the password after too many wrong fingers.
    case tooMany
    /// Cancelled, or macOS was busy with something else.
    case stopped
    /// This Mac user has neither Touch ID nor a password.
    case nothingToAsk
}

/// Asks who you are. The app gets only the answer, never a fingerprint or a password.
@MainActor
protocol LockKeeper: AnyObject {
    var hasTouchID: Bool { get }
    var hasPassword: Bool { get }
    /// Waits for a finger, without a window of macOS.
    func touch() async -> LockAnswer
    /// The window of macOS, for the password or a finger.
    func password(_ reason: String) async -> LockAnswer
    func stop()
}

/// Hides the notes until you show who you are. This is about eyes: the file with the notes is not encrypted by it.
@MainActor
final class NotesLock: ObservableObject {
    /// Reminders look at it, too.
    nonisolated static let onKey = "lock.on"
    /// The other rooms with a lock.
    nonisolated static let roomsKey = "lock.rooms"
    /// Deleted rooms that had a lock. They get it again when they come back.
    nonisolated static let goneKey = "lock.goneRooms"

    nonisolated static func isAnyOn(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: onKey) || !(defaults.stringArray(forKey: roomsKey) ?? []).isEmpty
    }

    /// The room you are in has a lock, and it is closed.
    @Published private(set) var isOn: Bool
    @Published private(set) var isLocked: Bool
    /// Rooms with a lock, and those of them you have opened.
    @Published private var withLock: Set<UUID>
    @Published private var opened: Set<UUID> = []
    private var room: UUID
    @Published private(set) var sign = LockSign.locked
    /// The curtains are closed at once: nobody is looking, or nobody should.
    private(set) var isSudden = true
    @Published var delay: LockDelay { didSet { defaults.set(delay.rawValue, forKey: "lock.minutes"); used(); watchTime() } }
    @Published var locksWithMac: Bool { didSet { defaults.set(locksWithMac, forKey: "lock.withMac") } }
    /// New notes may be written while the others are hidden.
    @Published var canWrite: Bool { didSet { defaults.set(canWrite, forKey: "lock.canWrite") } }

    /// Closes everything outside the board that shows notes.
    var onLock: () -> Void = {}
    /// Closes what shows notes of other rooms, while the one you are in stays open.
    var onOthers: () -> Void = {}
    var onSwitch: () -> Void = {}
    var showRoom: () -> Void = {}
    var isAppActive: () -> Bool = { true }

    private let keeper: LockKeeper
    private let defaults: UserDefaults
    private let now: () -> Date
    /// How long the curtains take; something you asked for waits for them.
    private let opening: TimeInterval
    /// How long "not matched" can be read.
    private let pause: TimeInterval
    private var lastUse: Date
    private var timer: Timer?
    private var wanted: (() -> Void)?
    private var curtainsAreShown = false
    private var macIsAway = false
    private var isAskingPassword = false
    /// Each time of listening has a number, so that a late answer to an earlier one counts for nothing.
    private var round = 0
    private var isListening = false

    init(keeper: LockKeeper, defaults: UserDefaults = .standard, opening: TimeInterval = 3, pause: TimeInterval = 1.8, now: @escaping () -> Date = { Date() }) {
        self.keeper = keeper
        self.defaults = defaults
        self.opening = opening
        self.pause = pause
        self.now = now
        let shown = RoomKeys.shown(in: defaults)
        var locks = Set((defaults.stringArray(forKey: Self.roomsKey) ?? []).compactMap(UUID.init))
        if defaults.bool(forKey: Self.onKey) { locks.insert(NoteRoom.first.id) }
        let on = locks.contains(shown)
        room = shown
        withLock = locks
        isOn = on
        isLocked = on                                      // always locked when the app starts
        delay = (defaults.object(forKey: "lock.minutes") as? Int).flatMap(LockDelay.init) ?? .tenMinutes
        locksWithMac = defaults.object(forKey: "lock.withMac") as? Bool ?? true
        canWrite = defaults.object(forKey: "lock.canWrite") as? Bool ?? true
        lastUse = now()
    }

    var hasTouchID: Bool { keeper.hasTouchID }

    // MARK: - Rooms

    func hasLock(_ room: UUID) -> Bool { withLock.contains(room) }
    /// Nothing of its notes may be seen, not even how many there are.
    func isHidden(_ room: UUID) -> Bool { withLock.contains(room) && !opened.contains(room) }
    var isAnyHidden: Bool { withLock.contains(where: isHidden) }
    var hasAnyLock: Bool { !withLock.isEmpty }
    var isAnyOpen: Bool { !withLock.isDisjoint(with: opened) }

    /// You go to another room. Its curtains are closed before anything in it can be seen.
    func enter(_ new: UUID) {
        guard new != room else { return }
        stopListening()
        room = new
        wanted = nil
        isSudden = true
        sign = .locked
        isOn = withLock.contains(new)
        isLocked = isHidden(new)
        if isLocked { onLock() }
        listen()
    }

    private var gone: Set<UUID> {
        get { Set((defaults.stringArray(forKey: Self.goneKey) ?? []).compactMap(UUID.init)) }
        set { defaults.set(newValue.map(\.uuidString).sorted(), forKey: Self.goneKey) }
    }

    /// A deleted room has no lock: its notes are in the Trash of every room.
    func roomsGone(_ rooms: Set<UUID>) {
        let known = withLock.intersection(rooms)
        guard !known.isEmpty else { return }
        gone.formUnion(known)
        withLock.subtract(known)
        save()
        if known.contains(room) { (isOn, isLocked) = (false, false) }
    }

    /// It comes back as it was. If you opened it a moment ago, it is still open.
    func roomsBack(_ rooms: Set<UUID>) {
        let known = gone.intersection(rooms)
        guard !known.isEmpty else { return }
        gone.subtract(known)
        withLock.formUnion(known)
        save()
        guard known.contains(room) else { return }
        isOn = true
        if isHidden(room), !isLocked { (isSudden, sign, isLocked) = (true, .locked, true); onLock() }
    }

    private func save() {
        defaults.set(withLock.contains(NoteRoom.first.id), forKey: Self.onKey)
        defaults.set(withLock.subtracting([NoteRoom.first.id]).map(\.uuidString).sorted(), forKey: Self.roomsKey)
    }

    // MARK: - Locking

    /// Closes all rooms that have a lock.
    func lock(suddenly: Bool = false) {
        let wasOpen = isAnyOpen
        if !opened.isEmpty { opened = [] }
        timer?.invalidate()
        guard isOn, !isLocked else {
            if wasOpen { onOthers() }
            return
        }
        wanted = nil
        isSudden = suddenly
        sign = .locked
        isLocked = true
        onLock()
    }

    /// You did something in the app.
    func used() { lastUse = now() }

    /// Locks if the time is over; otherwise looks again when it could be.
    func watchTime() {
        timer?.invalidate()
        guard !opened.isEmpty, let left = delay.remaining(since: lastUse, now: now()) else { return }
        if left <= 0 { return lock() }
        let next = Timer(timeInterval: left + 0.5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.watchTime() }
        }
        next.tolerance = 2
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    func roomClosed() {
        if delay == .immediately { lock(suddenly: true) }
    }

    /// The Mac sleeps, its screen locks, or another user takes over.
    func macWentAway() {
        macIsAway = true
        stopListening()
        if locksWithMac { lock(suddenly: true) }
    }

    func macIsBack() {
        macIsAway = false
        listen()
    }

    // MARK: - Opening

    /// Does this now, or once you have shown who you are.
    func whenOpen(_ action: @escaping () -> Void) {
        guard isLocked else { return action() }
        wanted = action
        showRoom()
    }

    func curtains(areShown: Bool) {
        curtainsAreShown = areShown
        areShown ? listen() : stopListening()
    }

    /// Waits for a finger, as long as the curtains can be seen and the app is in front.
    func listen() {
        guard isLocked, curtainsAreShown, !macIsAway, !isListening, !isAskingPassword, isAppActive() else { return }
        guard keeper.hasTouchID else { return sign = .usePassword }
        sign = .locked
        isListening = true
        round += 1
        let mine = round
        Task { @MainActor [weak self] in
            for _ in 0..<5 {
                guard let self, mine == self.round else { return }
                let answer = await self.keeper.touch()
                guard mine == self.round else { return }
                switch answer {
                case .yes:
                    return self.open()
                case .notMatched:
                    self.sign = .notMatched
                    try? await Task.sleep(nanoseconds: UInt64(self.pause * 1_000_000_000))
                    guard mine == self.round else { return }
                    self.sign = .locked
                case .tooMany, .nothingToAsk:
                    self.sign = .usePassword
                    self.isListening = false
                    return
                case .stopped:
                    self.isListening = false
                    return
                }
            }
            self?.sign = .usePassword
            self?.isListening = false
        }
    }

    func stopListening() {
        // The window for the password puts the app in the background for a moment.
        guard !isAskingPassword, isListening else { return }
        round += 1
        isListening = false
        keeper.stop()
    }

    func askPassword() async {
        guard isLocked, !isAskingPassword else { return }
        stopListening()
        isAskingPassword = true
        let asked = room
        let answer = await keeper.password("show your notes")
        isAskingPassword = false
        guard isLocked else { return }
        guard asked == room else { return listen() }       // the answer was for another room
        switch answer {
        case .yes, .nothingToAsk: open()                   // without any password there is nothing to protect them with
        default:                  listen()
        }
    }

    private func open() {
        round += 1
        isListening = false
        isSudden = false
        sign = .welcome
        opened.insert(room)
        isLocked = false
        used()
        watchTime()
        guard let action = wanted else { return }
        wanted = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: UInt64(self.opening * 1_000_000_000))
            if !self.isLocked { action() }
        }
    }

    // MARK: - Switching it on and off

    /// Both need your finger or password. Returns what went wrong, if anything did.
    func setOn(_ on: Bool) async -> String? {
        guard on != isOn, !isLocked else { return nil }
        if on && !keeper.hasPassword { return "Your user on this Mac has no password. Set one in System Settings first." }
        let asked = room
        let answer = await keeper.password(on ? "lock the notes in this room" : "stop locking the notes in this room")
        guard asked == room else { return "Nothing was changed." }
        switch answer {
        case .yes, .nothingToAsk:
            isOn = on
            if on { withLock.insert(room); opened.insert(room) } else { withLock.remove(room); opened.remove(room) }
            save()
            used()
            watchTime()
            onSwitch()
            return nil
        default:
            return "Nothing was changed."
        }
    }
}
