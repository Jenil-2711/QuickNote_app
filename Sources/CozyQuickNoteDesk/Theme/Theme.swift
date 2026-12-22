import SwiftUI

/// The study room's palette and fonts: cream and beige paper, walnut and oak wood,
/// sage leaves, terracotta pots. Every screen uses these so the app feels like one place.
/// Text and icons keep a contrast of at least 4.5 to 1 on the paper: do not fade `ink` below 0.75.
enum Theme {
    static let cream      = Color(red: 0.96, green: 0.92, blue: 0.84)
    static let beige      = Color(red: 0.89, green: 0.82, blue: 0.69)
    static let walnut     = Color(red: 0.30, green: 0.19, blue: 0.11)
    static let oak        = Color(red: 0.62, green: 0.45, blue: 0.28)
    static let sage       = Color(red: 0.31, green: 0.42, blue: 0.27)
    static let terracotta = Color(red: 0.62, green: 0.29, blue: 0.19)
    /// The star of an important note.
    static let gold       = Color(red: 0.55, green: 0.36, blue: 0.02)
    static let ink        = Color(red: 0.23, green: 0.15, blue: 0.09)

    static func serif(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// Handwriting-style font (falls back to the system font if Noteworthy is missing).
    static func hand(_ size: CGFloat) -> Font {
        .custom("Noteworthy", size: size)
    }
}
