import AppKit
import UniformTypeIdentifiers

/// The wall or the view, the weather and the candle you chose. Remembered between launches.
@MainActor
final class RoomWindow: ObservableObject {
    static let shared = RoomWindow()

    @Published private(set) var view: WindowView { didSet { defaults.set(view.rawValue, forKey: "window.view") } }
    @Published var weather: Weather { didSet { defaults.set(weather.rawValue, forKey: "window.weather") } }
    /// Off: rain and snow are seen, but stay still.
    @Published var weatherMoves: Bool { didSet { defaults.set(weatherMoves, forKey: "window.weatherMoves") } }
    @Published var candleOn: Bool { didSet { defaults.set(candleOn, forKey: "room.candleOn") } }
    @Published private(set) var picture: String? { didSet { defaults.set(picture, forKey: "window.picture") } }
    @Published private(set) var wallPicture: String? { didSet { defaults.set(wallPicture, forKey: "window.wallPicture") } }
    @Published private(set) var problem: String?

    let photos: PhotoStore
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, photos: PhotoStore = PhotoStore()) {
        self.defaults = defaults
        self.photos = photos
        view = WindowView(rawValue: defaults.string(forKey: "window.view") ?? "") ?? .wall
        weather = Weather(rawValue: defaults.string(forKey: "window.weather") ?? "") ?? .clear
        weatherMoves = defaults.object(forKey: "window.weatherMoves") as? Bool ?? true
        candleOn = defaults.bool(forKey: "room.candleOn")
        picture = defaults.string(forKey: "window.picture")
        wallPicture = defaults.string(forKey: "window.wallPicture")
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
