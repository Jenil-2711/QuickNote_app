import Foundation
import CoreGraphics

/// How large a note is drawn on a board of a given size.
enum NoteMetrics {
    /// The bar with the buttons under each note.
    static let controlsHeight: CGFloat = 30
    static func controlsWidth(side: CGFloat) -> CGFloat { max(side * 0.9, 198) }

    /// The note's size when its text is short.
    static func restingSide(of note: Note, on board: CGSize) -> CGFloat {
        min(max(board.width * 0.17, 120), 180) * CGFloat(note.design.sizeScale)
    }

    /// The room a note takes around its middle, at its usual size: its paper (not the empty margin of the
    /// artwork), the button bar below it, and what the tilt adds.
    /// Without the bar when `paperOnly`.
    static func shape(side: CGFloat, design: NoteDesign, tilt: Double, paperOnly: Bool = false) -> CGRect {
        let middle = CGPoint(x: side / 2, y: (side + controlsHeight) / 2)
        let part = design.paperRect
        let paper = CGRect(x: part.minX * side - middle.x, y: part.minY * side - middle.y,
                           width: part.width * side, height: part.height * side)
        let width = controlsWidth(side: side)
        let bar = CGRect(x: -width / 2, y: side - middle.y, width: width, height: controlsHeight)

        // The smallest upright box around the tilted paper and bar.
        let angle = tilt * Double.pi / 180
        let cosine = CGFloat(cos(angle)), sine = CGFloat(sin(angle))
        var left = CGFloat.infinity, top = CGFloat.infinity
        var right = -CGFloat.infinity, bottom = -CGFloat.infinity
        for box in paperOnly ? [paper] : [paper, bar] {
            for x in [box.minX, box.maxX] {
                for y in [box.minY, box.maxY] {
                    let turnedX: CGFloat = x * cosine - y * sine
                    let turnedY: CGFloat = x * sine + y * cosine
                    left = min(left, turnedX)
                    right = max(right, turnedX)
                    top = min(top, turnedY)
                    bottom = max(bottom, turnedY)
                }
            }
        }
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}
