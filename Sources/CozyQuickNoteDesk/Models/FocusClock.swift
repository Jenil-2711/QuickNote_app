import Foundation

/// One round of work or one break. It remembers when it ends instead of counting, so it stays right while the
/// Mac sleeps, the room is closed or the app is started again.
struct FocusClock: Codable, Equatable {
    enum Phase: String, Codable { case focus, rest }

    let phase: Phase
    private(set) var endsAt: Date?
    /// What was left when it was paused.
    private var paused: TimeInterval

    init(_ phase: Phase, minutes: Int, from now: Date) {
        self.phase = phase
        paused = 0
        endsAt = now.addingTimeInterval(TimeInterval(minutes) * 60)
    }

    var isRunning: Bool { endsAt != nil }
    var isPaused: Bool { endsAt == nil && paused > 0 }

    func remaining(at now: Date) -> TimeInterval { max(0, endsAt.map { $0.timeIntervalSince(now) } ?? paused) }

    /// The time is up.
    func isOver(at now: Date) -> Bool { remaining(at: now) <= 0 }

    mutating func pause(at now: Date) {
        guard isRunning, !isOver(at: now) else { return }
        paused = remaining(at: now)
        endsAt = nil
    }

    mutating func resume(at now: Date) {
        guard isPaused else { return }
        endsAt = now.addingTimeInterval(paused)
        paused = 0
    }

    /// The coloured part of the clock's face: 60 minutes are the whole round.
    func share(at now: Date) -> Double { min(remaining(at: now) / 3600, 1) }

    /// "24 min left": calm words, without seconds.
    func words(at now: Date) -> String {
        let left = remaining(at: now)
        if left <= 0 { return phase == .focus ? "Time for a break" : "The break is over" }
        let minutes = Int((left / 60).rounded(.up))
        return minutes <= 1 ? "Less than a minute left" : "\(minutes) min left"
    }
}

/// How many rounds were finished today. It begins again each day; nothing older is kept.
struct FocusDay: Codable, Equatable {
    private var day: Date?
    private var count = 0

    func rounds(on now: Date, calendar: Calendar = .current) -> Int {
        day.map { calendar.isDate($0, inSameDayAs: now) } == true ? count : 0
    }

    mutating func add(on now: Date, calendar: Calendar = .current) {
        count = rounds(on: now, calendar: calendar) + 1
        day = now
    }
}
