import Foundation

/// Which season the room shows: the one outside, one you chose, or none.
@MainActor
final class RoomSeason: ObservableObject {
    static let shared = RoomSeason()

    @Published var isOn: Bool { didSet { defaults.set(isOn, forKey: "season.on") } }
    /// Nil follows the calendar.
    @Published var choice: Season? { didSet { defaults.set(choice?.rawValue, forKey: "season.choice") } }
    /// The season outside.
    @Published private(set) var outside: Season

    private let defaults: UserDefaults
    private var observers: [NSObjectProtocol] = []

    init(defaults: UserDefaults = .standard, outside: Season = Season.now(Date())) {
        self.defaults = defaults
        self.outside = outside
        isOn = defaults.object(forKey: "season.on") as? Bool ?? true
        choice = defaults.string(forKey: "season.choice").flatMap(Season.init)
        // A new day, or a journey.
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.lookOutside() }
            })
        }
    }

    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }

    var current: Season? { isOn ? choice ?? outside : nil }

    /// Nil follows the calendar.
    func show(_ season: Season?) {
        choice = season
        isOn = true
    }

    private func lookOutside() {
        TimeZone.ReferenceType.resetSystemTimeZone()
        let new = Season.now(Date())
        if new != outside { outside = new }
    }
}
