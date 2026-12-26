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

    static let resting: CGFloat = 0.80
    static let lifted: CGFloat = 1.18
    /// Where the resting board stands, as a fraction of the room: a little in front of the wall.
    static let standing = RoomLayout.deskTop + 0.009
    /// Kept free between the board and the edge of the window.
    static let margin: CGFloat = 12
    /// The height of the tabs behind the upper edge, as a share of the width of the board.
    static let tabShare: CGFloat = 0.037
    /// How high they are; 0 when there are none.
    let tabs: CGFloat

    /// - Parameters:
    ///   - usual: the board with its frame at its usual size, in the window
    ///   - usualCork: the cork at that size
    ///   - desk: how far down the resting board stands on the desk
    ///   - hasTabs: there are several boards, and their tabs need room above this one
    init(isLifted: Bool, usual: CGRect, usualCork: CGRect, desk: CGFloat, window: CGSize, hasTabs: Bool = false) {
        let free = CGRect(origin: .zero, size: window).insetBy(dx: Self.margin, dy: Self.margin)
        let wanted = isLifted ? Self.lifted : Self.resting
        let usualTabs = hasTabs ? usual.width * Self.tabShare : 0
        let scale = max(0.05, min(wanted, free.width / usual.width, free.height / (usual.height + usualTabs)))     // always fits the window
        tabs = usualTabs * scale
        let size = CGSize(width: usual.width * scale, height: usual.height * scale)
        // Resting, it stands on the desk; lifted, it grows from its middle.
        let x = usual.midX - size.width / 2
        let y = isLifted ? usual.midY - size.height / 2 : desk - size.height
        frame = CGRect(x: min(max(x, free.minX), free.maxX - size.width), y: min(max(y, free.minY + tabs), free.maxY - size.height),
                       width: size.width, height: size.height)
        cork = CGRect(x: frame.minX + (usualCork.minX - usual.minX) * scale, y: frame.minY + (usualCork.minY - usual.minY) * scale,
                      width: usualCork.width * scale, height: usualCork.height * scale)
        self.scale = scale
    }
}
