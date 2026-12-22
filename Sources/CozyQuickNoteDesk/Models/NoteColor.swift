import SwiftUI

/// The six pastel paper colours.
enum NoteColor: String, Codable, CaseIterable, Identifiable {
    case yellow, sage, peach, lavender, pink, cream

    /// A colour this version does not know (written by a newer version) becomes yellow, so one
    /// unfamiliar colour never makes the whole notes file count as damaged.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = NoteColor(rawValue: raw) ?? .yellow
    }

    var id: String { rawValue }

    var label: String { rawValue.capitalized }

    var color: Color { light.color }

    var light: LightColor {
        switch self {
        case .yellow:   return LightColor(red: 1.00, green: 0.90, blue: 0.56)
        case .sage:     return LightColor(red: 0.74, green: 0.86, blue: 0.64)
        case .peach:    return LightColor(red: 1.00, green: 0.78, blue: 0.64)
        case .lavender: return LightColor(red: 0.80, green: 0.74, blue: 0.94)
        case .pink:     return LightColor(red: 0.97, green: 0.72, blue: 0.82)
        case .cream:    return LightColor(red: 0.99, green: 0.95, blue: 0.85)
        }
    }
}
