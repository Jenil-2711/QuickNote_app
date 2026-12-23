import AppKit
import AVFoundation
import MediaPlayer
import UniformTypeIdentifiers

/// Plays one ambient sound, or your own music, while the room is open: also when it is minimised or you
/// work in another app. It is silent when the app starts, fades in and out, and stops when you close the room.
@MainActor
final class AmbientPlayer: NSObject, ObservableObject {
    static let shared = AmbientPlayer()

    @Published private(set) var isOn = false
    @Published private(set) var sound: AmbientSound { didSet { defaults.set(sound.rawValue, forKey: "ambient.sound") } }
    /// 0 to 1, on top of the volume of the Mac.
    @Published var volume: Double {
        didSet {
            defaults.set(volume, forKey: "ambient.volume")
            if isAudible { player?.setVolume(Float(volume), fadeDuration: 0.1) }
        }
    }
    @Published private(set) var music = MusicList(files: [])
    @Published private(set) var song: URL?
    @Published private(set) var problem: String?

    /// Open includes minimised, hidden and behind other windows.
    private(set) var isRoomOpen = false
    var isAudible: Bool { isOn && isRoomOpen }

    private let defaults: UserDefaults
    private var player: AVAudioPlayer?
    private var playing: AmbientSound?
    private var isMusicLoaded = false
    /// Which way to go on when a song cannot be opened: 1 is forward, -1 is back.
    private var direction = 1
    private var hasMediaKeys = false
    private var rest: Task<Void, Never>?

    private static let fadeIn = 1.5, fadeOut = 0.7
    private static let musicKey = "ambient.music"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sound = AmbientSound(rawValue: defaults.string(forKey: "ambient.sound") ?? "") ?? .rain
        volume = min(max(defaults.object(forKey: "ambient.volume") as? Double ?? 0.5, 0), 1)
        super.init()
    }

    // MARK: - What you can do

    func toggle() {
        isOn.toggle()
        update()
    }

    func choose(_ new: AmbientSound) {
        problem = nil
        if new == .music {
            loadMusic()
            if music.songs.isEmpty {
                chooseMusic()
                return
            }
        }
        sound = new
        isOn = true
        update()
    }

    func nextSong(_ step: Int = 1) {
        guard sound == .music else { return }
        loadMusic()
        guard let next = music.song(after: song, step: step) else { return }
        play(next, going: step)
    }

    func play(_ chosen: URL, going step: Int = 1) {
        problem = nil
        direction = step
        song = chosen
        sound = .music
        playing = nil                       // opened again, also when it is the same song
        isOn = true
        update()
    }

    /// You choose songs or whole folders on your Mac. Only their places are remembered; the songs stay there.
    func chooseMusic() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio]
        panel.message = "Choose one song, several songs or a whole folder. They stay where they are."
        panel.prompt = "Use as My Music"
        panel.begin { [weak self] answer in
            guard answer == .OK else { return }
            self?.useMusic(panel.urls)
        }
    }

    func useMusic(_ places: [URL]) {
        let found = Self.songs(at: places)
        guard let first = found.songs.first else {
            problem = "No songs were found there. Songs in folders inside a folder are not included."
            return
        }
        defaults.set(places.compactMap { try? $0.bookmarkData(options: .minimalBookmark) }, forKey: Self.musicKey)   // still found after a move
        music = found
        isMusicLoaded = true
        play(first)
    }

    // MARK: - Where you are

    func roomMoved(open: Bool) {
        guard open != isRoomOpen else { return }
        isRoomOpen = open
        update()
    }

    // MARK: - Playing

    private func update() {
        defer { showOnMac() }
        rest?.cancel()
        rest = nil
        guard isAudible else {
            fadeOut(andForget: !isRoomOpen)
            return
        }
        if playing != sound || player == nil {
            leave(player)
            player = sound == .music ? nextPlayableSong() : loop(sound)
            playing = player == nil ? nil : sound
            player?.volume = 0
        }
        guard let player else {
            isOn = false
            return
        }
        player.play()
        player.setVolume(Float(volume), fadeDuration: Self.fadeIn)
    }

    private func loop(_ sound: AmbientSound) -> AVAudioPlayer? {
        guard let url = AppResources.bundle.url(forResource: "ambient_\(sound.rawValue)", withExtension: "wav"),
              let new = try? AVAudioPlayer(contentsOf: url) else {
            problem = "This sound could not be played."
            return nil
        }
        new.numberOfLoops = -1
        return new
    }

    /// The chosen song, or the next one that can be opened.
    private func nextPlayableSong() -> AVAudioPlayer? {
        loadMusic()
        let list = music
        var next = song ?? list.song(after: nil)
        for _ in list.songs {
            guard let candidate = next else { break }
            if let new = try? AVAudioPlayer(contentsOf: candidate) {
                new.delegate = self
                song = candidate
                return new
            }
            next = list.song(after: candidate, step: direction)
        }
        problem = list.songs.isEmpty ? "Your music was not found. Choose it again." : "None of the songs could be played."
        return nil
    }

    /// Lets a sound fade away on its own while the next one begins.
    private func leave(_ old: AVAudioPlayer?) {
        guard let old else { return }
        old.delegate = nil
        old.setVolume(0, fadeDuration: Self.fadeOut)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.fadeOut * 1_000_000_000))
            old.stop()
        }
    }

    private func fadeOut(andForget forget: Bool) {
        guard let player else { return }
        player.setVolume(0, fadeDuration: Self.fadeOut)
        rest = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.fadeOut * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            player.pause()                      // carries on from here when you come back
            if forget {
                self.player = nil
                self.playing = nil
            }
        }
    }

    // MARK: - Media keys

    /// Your music in Control Center, and for the play, next and previous keys of keyboards and headphones.
    /// Asked for only when your music plays for the first time, so other players keep the keys until then.
    private func showOnMac() {
        guard self === Self.shared else { return }
        let isMusic = sound == .music && isRoomOpen && player != nil
        if isMusic && isOn && !hasMediaKeys { takeMediaKeys() }
        guard hasMediaKeys else { return }

        let keys = MPRemoteCommandCenter.shared()
        for key in [keys.playCommand, keys.pauseCommand, keys.togglePlayPauseCommand] { key.isEnabled = isMusic }
        for key in [keys.nextTrackCommand, keys.previousTrackCommand] { key.isEnabled = isMusic && music.songs.count > 1 }

        let center = MPNowPlayingInfoCenter.default()
        guard isMusic, let song, let player else {
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }
        center.nowPlayingInfo = [MPMediaItemPropertyTitle: MusicList.title(of: song),
                                 MPMediaItemPropertyPlaybackDuration: player.duration,
                                 MPNowPlayingInfoPropertyElapsedPlaybackTime: player.currentTime,
                                 MPNowPlayingInfoPropertyPlaybackRate: isOn ? 1.0 : 0.0]
        center.playbackState = isOn ? .playing : .paused
    }

    private func takeMediaKeys() {
        hasMediaKeys = true
        func on(_ key: MPRemoteCommand, _ action: @escaping @MainActor (AmbientPlayer) -> Void) {
            key.addTarget { _ in
                Task { @MainActor in
                    let ambient = AmbientPlayer.shared
                    if ambient.isRoomOpen && ambient.sound == .music { action(ambient) }
                }
                return .success
            }
        }
        let keys = MPRemoteCommandCenter.shared()
        on(keys.playCommand) { if !$0.isOn { $0.toggle() } }
        on(keys.pauseCommand) { if $0.isOn { $0.toggle() } }
        on(keys.togglePlayPauseCommand) { $0.toggle() }
        on(keys.nextTrackCommand) { $0.nextSong(1) }
        on(keys.previousTrackCommand) { $0.nextSong(-1) }
    }

    // MARK: - Your music

    /// Reads the remembered places, once.
    func loadMusic() {
        guard !isMusicLoaded else { return }
        isMusicLoaded = true
        var isOld = false
        let places = (defaults.array(forKey: Self.musicKey) as? [Data] ?? []).compactMap {
            try? URL(resolvingBookmarkData: $0, options: [.withoutUI, .withoutMounting], bookmarkDataIsStale: &isOld)
        }
        music = Self.songs(at: places)
    }

    /// Single songs as they are, and the songs directly inside folders.
    private static func songs(at places: [URL]) -> MusicList {
        MusicList(files: places.flatMap { place -> [URL] in
            guard (try? place.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { return [place] }
            return (try? FileManager.default.contentsOfDirectory(at: place, includingPropertiesForKeys: nil)) ?? []
        })
    }
}

extension AmbientPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in AmbientPlayer.shared.nextSong() }
    }
}
