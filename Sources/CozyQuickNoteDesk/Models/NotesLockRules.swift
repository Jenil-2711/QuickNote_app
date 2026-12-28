import Foundation

/// When the notes lock by themselves.
enum LockDelay: Int, CaseIterable, Identifiable {
    case immediately = 0, oneMinute = 1, fiveMinutes = 5, tenMinutes = 10
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .immediately: return "Immediately"
        case .oneMinute:   return "1 minute"
        default:           return "\(rawValue) minutes"
        }
    }

    var hint: String {
        self == .immediately ? "Your notes lock when you close the room." : "Your notes lock when you have not used the app for \(label.lowercased())."
    }

    /// Seconds until the notes lock, or nil when time does not matter.
    func remaining(since lastUse: Date, now: Date) -> TimeInterval? {
        self == .immediately ? nil : max(0, lastUse.addingTimeInterval(Double(rawValue) * 60).timeIntervalSince(now))
    }
}

/// What the flip board in front of the curtains says.
enum LockSign: Equatable {
    case locked, notMatched, usePassword, welcome

    var large: String { self == .welcome ? "OPEN" : "LOCKED" }

    var small: String {
        switch self {
        case .locked:      return "TOUCH ID TO OPEN"
        case .notMatched:  return "NOT MATCHED"
        case .usePassword: return "USE PASSWORD"
        case .welcome:     return "WELCOME"
        }
    }
}

/// A flip board as in old railway stations: every letter turns over a few times until it is the right one.
enum FlipBoard {
    static let letters = Array(" ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    static let largeTiles = 8, smallTiles = 18
    /// Seconds for one turn, and how much later the next letter and the next line begin.
    static let turn = 0.11, nextLetter = 0.035, nextLine = 0.12
    private static let turnsBetween = 2

    struct Tile: Equatable {
        let old: Character
        let new: Character
        /// 0 shows the old letter, 1 the new one.
        let progress: Double
    }

    /// The words in the middle of a line.
    static func line(_ words: String, tiles: Int) -> [Character] {
        let shown = Array(words.uppercased().prefix(tiles)), before = (tiles - shown.count) / 2
        var line = [Character](repeating: " ", count: tiles)
        line.replaceSubrange(before..<(before + shown.count), with: shown)
        return line
    }

    /// One tile, some seconds after the words began to change.
    static func tile(from old: Character, to new: Character, column: Int, line: Int, time: Double) -> Tile {
        guard old != new else { return Tile(old: new, new: new, progress: 1) }
        let own = time - Double(column) * nextLetter - Double(line) * nextLine
        guard own > 0 else { return Tile(old: old, new: old, progress: 1) }
        guard own < Double(turnsBetween + 1) * turn else { return Tile(old: new, new: new, progress: 1) }
        var path: [Character] = [old]
        let start: Int = letters.firstIndex(of: old) ?? 0
        for number in 1...turnsBetween {
            let place: Int = start + number * 7 + column * 3
            path.append(letters[place % (letters.count - 1) + 1])
        }
        path.append(new)
        let step: Int = min(turnsBetween, Int(own / turn))
        return Tile(old: path[step], new: path[step + 1], progress: own / turn - Double(step))
    }

    /// After this many seconds every tile is still.
    static let duration: Double = {
        let turning = Double(turnsBetween + 1) * turn, waiting = Double(smallTiles) * nextLetter
        return turning + waiting + nextLine
    }()
}
