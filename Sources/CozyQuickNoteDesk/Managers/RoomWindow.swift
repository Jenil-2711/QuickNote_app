import AppKit
import UniformTypeIdentifiers

/// The view, the weather and the candle you chose. Remembered between launches.
@MainActor
final class RoomWindow: ObservableObject {
    static let shared = RoomWindow()

    @Published private(set) var view: WindowView { didSet { defaults.set(view.rawValue, forKey: "window.view") } }
    @Published var weather: Weather { didSet { defaults.set(weather.rawValue, forKey: "window.weather") } }
    /// Off: rain and snow are seen, but stay still.
    @Published var weatherMoves: Bool { didSet { defaults.set(weatherMoves, forKey: "window.weatherMoves") } }
    @Published var candleOn: Bool { didSet { defaults.set(candleOn, forKey: "room.candleOn") } }
    @Published private(set) var picture: String? { didSet { defaults.set(picture, forKey: "window.picture") } }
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
    }

    /// Nil while there is a wall.
    var look: WindowLook? {
        if view == .wall || (view == .own && picture == nil) { return nil }
        return WindowLook(view: view, weather: weather, picture: view == .own ? picture : nil)
    }

    func choose(_ new: WindowView) {
        problem = nil
        if new == .own && picture == nil {
            choosePicture()
        } else {
            view = new
        }
    }

    func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = "Choose the picture to see through the window. The app keeps its own copy, only on this Mac."
        panel.prompt = "Use This Picture"
        panel.begin { [weak self] answer in
            guard answer == .OK, let url = panel.url else { return }
            self?.usePicture(url)
        }
    }

    /// Puts a copy of a picture behind the window. The copy that was there before is deleted; originals never are.
    func usePicture(_ original: URL) {
        do {
            let name = try photos.add(original, longestSide: 2400)
            let old = picture
            picture = name
            view = .own
            problem = nil
            if let old { photos.remove(old) }
        } catch {
            problem = error.localizedDescription
            AppNavigation.shared.tell("The picture could not be used: \(error.localizedDescription)")
        }
    }
}
