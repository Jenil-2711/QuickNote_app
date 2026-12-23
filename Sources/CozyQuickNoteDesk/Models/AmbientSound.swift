import Foundation

/// What can be heard in the room.
enum AmbientSound: String, CaseIterable, Identifiable {
    case rain, window, fireplace, forest, sea, night
    /// Your own music, from your Mac.
    case music

    var id: String { rawValue }

    var label: String {
        switch self {
        case .rain: return "Rain"
        case .window: return "Rain on a window"
        case .fireplace: return "Fireplace"
        case .forest: return "Forest"
        case .sea: return "Sea"
        case .night: return "Night"
        case .music: return "My music"
        }
    }

    var icon: String {
        switch self {
        case .rain: return "cloud.rain"
        case .window: return "drop"
        case .fireplace: return "flame"
        case .forest: return "leaf"
        case .sea: return "water.waves"
        case .night: return "moon.stars"
        case .music: return "music.note"
        }
    }

    /// The sounds that come with the app: Resources/ambient_<name>.wav, made by scripts/generate_sounds.py.
    static let builtIn = allCases.filter { $0 != .music }
}

/// The songs you chose, in the order of their names. The app only plays them: they are never
/// copied, changed or sent anywhere.
struct MusicList: Equatable {
    private(set) var songs: [URL]

    static let kinds: Set<String> = ["mp3", "m4a", "aac", "wav", "aif", "aiff", "flac", "caf"]

    init(files: [URL]) {
        songs = Set(files)
            .filter { Self.kinds.contains($0.pathExtension.lowercased()) && !$0.lastPathComponent.hasPrefix(".") }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// The songs whose title or file name contains what was typed; all of them when nothing was typed.
    func matching(_ typed: String) -> [URL] {
        let query = typed.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return songs }
        return songs.filter {
            Self.title(of: $0).localizedStandardContains(query) || $0.lastPathComponent.localizedStandardContains(query)
        }
    }

    /// The song after (or before) `song`, going round. The first one when `song` is not in the list.
    func song(after song: URL?, step: Int = 1) -> URL? {
        guard !songs.isEmpty else { return nil }
        guard let song, let i = songs.firstIndex(of: song) else { return songs[0] }
        return songs[((i + step) % songs.count + songs.count) % songs.count]
    }

    /// The name of a file as a title: without its ending, underscores and signs of a converter.
    static func title(of song: URL) -> String {
        var name = song.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
        if let sign = name.range(of: #"\s*(MP3|M4A)?\s*\d{2,3}K$"#, options: [.regularExpression, .caseInsensitive]) { name.removeSubrange(sign) }
        name = name.split(separator: " ").joined(separator: " ")
        return name.isEmpty ? song.lastPathComponent : name
    }
}
