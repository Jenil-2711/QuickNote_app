import Foundation

/// What the notes are pinned to. The names are part of the files Resources/board_<name>.jpg, made by
/// scripts/generate_boards.py; cork is board.jpg.
enum BoardBackground: String, Codable, CaseIterable, Identifiable {
    case cork, darkCork, felt, chalk, linen, white

    /// One this version does not know becomes cork, so that it never makes the boards unreadable.
    init(from decoder: Decoder) throws {
        self = BoardBackground(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .cork
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .cork:     return "Cork"
        case .darkCork: return "Dark cork"
        case .felt:     return "Green felt"
        case .chalk:    return "Chalkboard"
        case .linen:    return "Linen"
        case .white:    return "White pinboard"
        }
    }

    var picture: String { self == .cork ? "board" : "board_\(rawValue)" }
}
