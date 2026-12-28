import AppKit
import UniformTypeIdentifiers

/// The wall or the view, the weather and the candle you chose. Remembered between launches.
@MainActor
final class RoomWindow: ObservableObject {
    static let shared = RoomWindow()

    @Published private(set) var view: WindowView { didSet { defaults.set(view.rawValue, forKey: key("window.view")) } }
    @Published var weather: Weather { didSet { defaults.set(weather.rawValue, forKey: key("window.weather")) } }
    /// Off: rain and snow are seen, but stay still.
    @Published var weatherMoves: Bool { didSet { defaults.set(weatherMoves, forKey: key("window.weatherMoves")) } }
    @Published var candleOn: Bool { didSet { defaults.set(candleOn, forKey: key("room.candleOn")) } }
    @Published private(set) var picture: String? { didSet { defaults.set(picture, forKey: key("window.picture")) } }
    @Published private(set) var wallPicture: String? { didSet { defaults.set(wallPicture, forKey: key("window.wallPicture")) } }
    @Published private(set) var problem: String?

    let photos: PhotoStore
    private let defaults: UserDefaults
    private var room: UUID
    private func key(_ name: String) -> String { RoomKeys.key(name, room) }

    init(defaults: UserDefaults = .standard, photos: PhotoStore = PhotoStore()) {
        self.defaults = defaults
        self.photos = photos
        let room = RoomKeys.shown(in: defaults), saved = Saved(defaults, room)
        self.room = room
        (view, weather, weatherMoves) = (saved.view, saved.weather, saved.weatherMoves)
        (candleOn, picture, wallPicture) = (saved.candleOn, saved.picture, saved.wallPicture)
    }

    /// Each room has its own wall or window.
    func enter(_ new: UUID) {
        guard new != room else { return }
        room = new
        problem = nil
        lookAgain()
    }

    /// The look of the room may have brought its own view.
    func lookAgain() {
        let saved = Saved(defaults, room)
        (view, weather, weatherMoves) = (saved.view, saved.weather, saved.weatherMoves)
        (candleOn, picture, wallPicture) = (saved.candleOn, saved.picture, saved.wallPicture)
    }

    private struct Saved {
        let view: WindowView, weather: Weather, weatherMoves: Bool, candleOn: Bool, picture: String?, wallPicture: String?

        init(_ defaults: UserDefaults, _ room: UUID) {
            func key(_ name: String) -> String { RoomKeys.key(name, room) }
            view = WindowView(rawValue: defaults.string(forKey: key("window.view")) ?? "") ?? .wall
            weather = Weather(rawValue: defaults.string(forKey: key("window.weather")) ?? "") ?? .clear
            weatherMoves = defaults.object(forKey: key("window.weatherMoves")) as? Bool ?? true
            candleOn = defaults.bool(forKey: key("room.candleOn"))
            picture = defaults.string(forKey: key("window.picture"))
            wallPicture = defaults.string(forKey: key("window.wallPicture"))
        }
    }

    /// Your picture for the wall or for the window.
    func ownPicture(for view: WindowView) -> String? { view == .ownWall ? wallPicture : view == .own ? picture : nil }

    /// Nil for the cream wall.
    var look: WindowLook? {
        if view == .wall || (view.isOwn && ownPicture(for: view) == nil) { return nil }
        return WindowLook(view: view, weather: view.isWindow ? weather : .clear, picture: ownPicture(for: view))
    }

    /// Whether you look out of a window.
    var hasWindow: Bool { look?.view.isWindow == true }

    func choose(_ new: WindowView) {
        problem = nil
        if new.isOwn && ownPicture(for: new) == nil {
            choosePicture(for: new)
        } else {
            view = new
        }
    }

    func choosePicture(for place: WindowView) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = (place == .ownWall ? "Choose the picture for the wall." : "Choose the picture to see through the window.")
            + " The app keeps its own copy, only on this Mac."
        panel.prompt = "Use This Picture"
        panel.begin { [weak self] answer in
            guard answer == .OK, let url = panel.url else { return }
            self?.usePicture(url, for: place)
        }
    }

    /// Puts a copy of a picture on the wall or behind the window. The copy that was there before is deleted; originals never are.
    func usePicture(_ original: URL, for place: WindowView) {
        do {
            let name = try photos.add(original, longestSide: 2400)
            let old = ownPicture(for: place)
            if place == .ownWall { wallPicture = name } else { picture = name }
            view = place
            problem = nil
            if let old { photos.remove(old) }
        } catch {
            problem = error.localizedDescription
            AppNavigation.shared.tell("The picture could not be used: \(error.localizedDescription)")
        }
    }
}
