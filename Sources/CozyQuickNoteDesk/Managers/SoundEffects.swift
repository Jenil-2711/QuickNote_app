import AppKit

/// Plays the soft sounds of the room. Off until you switch them on in Settings.
@MainActor
final class SoundEffects: ObservableObject {
    static let shared = SoundEffects()

    @Published var isOn: Bool { didSet { defaults.set(isOn, forKey: "sounds.on") } }
    /// 0 to 1, on top of the volume of the Mac.
    @Published var volume: Double { didSet { defaults.set(volume, forKey: "sounds.volume") } }

    private let defaults: UserDefaults
    /// Loaded when first needed; a few kilobytes each.
    private var sounds: [SoundEffect: NSSound] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isOn = defaults.bool(forKey: "sounds.on")
        volume = min(max(defaults.object(forKey: "sounds.volume") as? Double ?? 0.5, 0), 1)
    }

    /// `evenWhenOff` is for the focus timer, which has a switch of its own.
    func play(_ effect: SoundEffect, evenWhenOff: Bool = false) {
        guard isOn || evenWhenOff, volume > 0, let sound = sound(effect) else { return }
        sound.stop()                       // the same sound again starts over instead of piling up
        sound.volume = Float(volume)
        sound.play()
    }

    func sound(_ effect: SoundEffect) -> NSSound? {
        if let known = sounds[effect] { return known }
        guard let url = AppResources.bundle.url(forResource: "sound_\(effect.rawValue)", withExtension: "wav"),
              let sound = NSSound(contentsOf: url, byReference: false) else { return nil }
        sounds[effect] = sound
        return sound
    }
}
