import Foundation
import CoreGraphics

/// Where the cork board is in the window. It rests a little smaller, standing on the desk, so that you see
/// the room; lifted, it is larger than its usual size and in front of everything.
///
/// Notes keep their places as fractions of the cork, so only the scale of the whole board ever changes.
struct BoardPlace: Equatable {
    /// 1 is the usual size, for which notes and their words are measured.
    let scale: CGFloat
    /// The board with its wooden frame, in the window.
    let frame: CGRect
    /// The cork inside the frame.
    let cork: CGRect

    static let resting: CGFloat = 0.70
    static let lifted: CGFloat = 1.18
    /// Kept free between the board and the edge of the window.
    static let margin: CGFloat = 12

    /// - Parameters:
    ///   - usual: the board with its frame at its usual size, in the window
    ///   - usualCork: the cork at that size
    init(isLifted: Bool, usual: CGRect, usualCork: CGRect, window: CGSize) {
        let free = CGRect(origin: .zero, size: window).insetBy(dx: Self.margin, dy: Self.margin)
        let wanted = isLifted ? Self.lifted : Self.resting
        let scale = max(0.05, min(wanted, free.width / usual.width, free.height / usual.height))     // always fits the window
        let size = CGSize(width: usual.width * scale, height: usual.height * scale)
        // Resting, it stands where the usual board ends; lifted, it grows from its middle.
        let x = usual.midX - size.width / 2
        let y = isLifted ? usual.midY - size.height / 2 : usual.maxY - size.height
        frame = CGRect(x: min(max(x, free.minX), free.maxX - size.width), y: min(max(y, free.minY), free.maxY - size.height),
                       width: size.width, height: size.height)
        cork = CGRect(x: frame.minX + (usualCork.minX - usual.minX) * scale, y: frame.minY + (usualCork.minY - usual.minY) * scale,
                      width: usualCork.width * scale, height: usualCork.height * scale)
        self.scale = scale
    }
}
