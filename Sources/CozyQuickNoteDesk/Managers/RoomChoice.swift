import AppKit

/// What the room you are in looks like. Remembered between launches, for each room.
@MainActor
final class RoomChoice: ObservableObject {
    static let shared = RoomChoice(desk: .shared)
    nonisolated static let key = "room.style"

    @Published private(set) var style: RoomStyle
    private(set) var room: UUID

    /// The new look brought its own view with it.
    var onView: () -> Void = {}

    private let defaults: UserDefaults
    private let desk: DeskArrangement

    init(defaults: UserDefaults = .standard, desk: DeskArrangement) {
        self.defaults = defaults
        self.desk = desk
        let room = RoomKeys.shown(in: defaults)
        self.room = room
        style = Self.saved(in: defaults, for: room)
    }

    nonisolated static func saved(in defaults: UserDefaults, for room: UUID) -> RoomStyle {
        RoomStyle(rawValue: defaults.string(forKey: RoomKeys.key(key, room)) ?? "") ?? .study
    }

    func style(of other: UUID) -> RoomStyle { other == room ? style : Self.saved(in: defaults, for: other) }

    /// Another look, for the room you are in or for another one.
    func choose(_ new: RoomStyle, for other: UUID? = nil) {
        let target = other ?? room
        let old = style(of: target)
        guard old != new else { return }
        defaults.set(new.rawValue, forKey: RoomKeys.key(Self.key, target))
        // The view a look brought with it goes with it. What you chose yourself stays.
        let view = RoomKeys.key("window.view", target)
        if (defaults.string(forKey: view) ?? WindowView.wall.rawValue) == old.usualView.rawValue { defaults.set(new.usualView.rawValue, forKey: view) }
        guard target == room else { return objectWillChange.send() }          // the list of rooms shows it
        style = new
        desk.enter(room, new)
        onView()
    }

    func enter(_ new: UUID) {
        guard new != room else { return }
        room = new
        style = Self.saved(in: defaults, for: new)
        desk.enter(new, style)
    }

    /// A thing in this room, in this season.
    func image(_ name: String, _ season: Season? = nil) -> NSImage? {
        style.names(name, season).lazy.compactMap { AppResources.image($0) }.first
    }
}
