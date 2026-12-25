import AppKit
import UserNotifications

/// The small clock on the desk: a round of work, then a break. It never starts anything by itself.
@MainActor
final class FocusTimer: ObservableObject {
    static let shared = FocusTimer()

    /// Nil while the clock is not used.
    @Published private(set) var clock: FocusClock? { didSet { save(clock, "focus.clock") } }
    @Published private(set) var day: FocusDay { didSet { save(day, "focus.day") } }
    @Published var focusMinutes: Int { didSet { defaults.set(focusMinutes, forKey: "focus.minutes") } }
    @Published var breakMinutes: Int { didSet { defaults.set(breakMinutes, forKey: "focus.break") } }
    /// Two soft notes when the time is up.
    @Published var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "focus.sound") } }
    /// A silent notification when you are in another app.
    @Published var notifies: Bool { didSet { defaults.set(notifies, forKey: "focus.notifies") } }
    @Published var showPanel = false

    static let focusRange = 1...180, breakRange = 1...60
    static let presets = [15, 25, 45, 60]

    /// What happens when the time is up; replaced in tests.
    var announce: (FocusClock) -> Void = { _ in }
    private let defaults: UserDefaults
    private let now: () -> Date
    private var alarm: Timer?
    /// The end that was announced already.
    private var announcedEnd: Date?

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = { Date() }) {
        self.defaults = defaults
        self.now = now
        func minutes(_ key: String, _ usual: Int, _ range: ClosedRange<Int>) -> Int {
            min(max(defaults.object(forKey: key) as? Int ?? usual, range.lowerBound), range.upperBound)
        }
        func load<Value: Decodable>(_ key: String) -> Value? { defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) } }
        focusMinutes = minutes("focus.minutes", 25, Self.focusRange)
        breakMinutes = minutes("focus.break", 5, Self.breakRange)
        soundOn = defaults.object(forKey: "focus.sound") as? Bool ?? true
        notifies = defaults.bool(forKey: "focus.notifies")
        clock = load("focus.clock")
        day = load("focus.day") ?? FocusDay()
        // The time ran out while the app was not running: too late to say so.
        if let clock, clock.isOver(at: now()) { self.clock = nil }
        announce = { [weak self] in self?.tell($0) }
        setAlarm()
    }

    var roundsToday: Int { day.rounds(on: now()) }
    var isOver: Bool { clock?.isOver(at: now()) == true }

    // MARK: - What you can do

    func start(_ phase: FocusClock.Phase) {
        clock = FocusClock(phase, minutes: phase == .focus ? focusMinutes : breakMinutes, from: now())
        setAlarm()
    }

    /// Pause or go on.
    func togglePause() {
        guard var next = clock else { return }
        if next.isRunning { next.pause(at: now()) } else { next.resume(at: now()) }
        clock = next
        setAlarm()
    }

    func stop() {
        clock = nil
        setAlarm()
    }

    // MARK: - The end of a round

    private func setAlarm() {
        alarm?.invalidate()
        alarm = nil
        guard let end = clock?.endsAt, end > now() else { return }
        let timer = Timer(timeInterval: end.timeIntervalSince(now()), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        alarm = timer
    }

    /// Called at the end; also right when the Mac slept past it, or its clock was changed.
    func check() {
        guard let clock, let end = clock.endsAt, end != announcedEnd else { return }
        guard clock.isOver(at: now()) else { return setAlarm() }
        announcedEnd = end
        alarm = nil
        objectWillChange.send()                       // the face shows that the time is up
        if clock.phase == .focus { day.add(on: now()) }
        announce(clock)
    }

    private func tell(_ clock: FocusClock) {
        let words = clock.phase == .focus ? "Well done. Time for a break." : "The break is over."
        if soundOn { SoundEffects.shared.play(.chime, evenWhenOff: true) }
        AppNavigation.shared.tell(words)
        guard notifies, !NSApp.isActive, SystemReminders.isAvailable else { return }
        let content = UNMutableNotificationContent()
        content.title = clock.phase == .focus ? "Focus timer" : "Break"
        content.body = words
        content.userInfo = ["focusTimer": true]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "focusTimer", content: content, trigger: nil))
    }

    private func save<Value: Encodable>(_ value: Value?, _ key: String) {
        defaults.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}
