import AppKit
import SwiftUI

/// Everything that decides how the kitten looks.
struct CatLook: Equatable {
    var cat: Cat
    var doing: CatCompanion.Doing
    var isDozing: Bool
    var rings: Int
    /// The light on the desk.
    var tone: LightColor
    /// Off with Reduce Motion.
    var moves: Bool
}

/// The kitten in the room, and the bell under its house.
///
/// Its pictures are painted once for each light. Breathing, blinking and walking are handed to Core
/// Animation, and stop while nobody is looking.
struct CatPicture: NSViewRepresentable {
    let look: CatLook

    func makeNSView(context: Context) -> CatNSView { CatNSView() }
    func updateNSView(_ view: CatNSView, context: Context) { view.look = look }
}

/// Paints the poses of a kitten with its bow.
enum CatPainter {
    static func poses(_ cat: Cat, tone: LightColor, only wanted: [CatPose] = CatPose.allCases) -> [CatPose: CGImage] {
        guard let sheet = AppResources.cgImage("cat_\(cat.coat.rawValue)") else { return [:] }
        let bow = cat.bow.color == nil ? nil : AppResources.cgImage("cat_bow")
        var pictures: [CatPose: CGImage] = [:]
        for pose in wanted {
            guard let body = sheet.cropping(to: pose.cell) else { continue }
            var layers = [(body, tone)]
            if let bow = bow?.cropping(to: pose.cell), let color = cat.bow.color { layers.append((bow, color.lit(by: tone))) }
            pictures[pose] = lit(layers, size: CatPose.size)
        }
        return pictures
    }

    static func bell(tone: LightColor) -> CGImage? {
        AppResources.cgImage("cat_bell").flatMap { lit([($0, tone)], size: CGSize(width: $0.width, height: $0.height)) }
    }

    /// Pictures on top of each other, each multiplied by its colour, on a clear background.
    private static func lit(_ layers: [(image: CGImage, color: LightColor)], size: CGSize) -> CGImage? {
        let all = CGRect(origin: .zero, size: size)
        func context() -> CGContext? {
            CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }
        guard let whole = context() else { return nil }
        for layer in layers {
            guard let one = context() else { return nil }
            one.draw(layer.image, in: all)
            one.setBlendMode(.multiply)
            one.setFillColor(layer.color.cgColor)
            one.fill(all)
            one.setBlendMode(.destinationIn)
            one.draw(layer.image, in: all)
            if let picture = one.makeImage() { whole.draw(picture, in: all) }
        }
        return whole.makeImage()
    }
}

final class CatNSView: NSView {
    var look: CatLook? {
        didSet { if look != oldValue { refresh(oldValue) } }
    }
    /// For tests, where no window is in front.
    var movesEvenInBackground = false { didSet { updateMovement() } }
    private(set) var isMoving = false

    /// Carries the kitten along its way and makes it smaller farther back.
    private let place = CALayer()
    /// The soft shadow where it stands.
    private let ground = CAGradientLayer()
    /// The kitten itself: it breathes, and is turned over when it walks to the right.
    private let body = CALayer()
    private let bell = CALayer()
    private var poses: [CatPose: CGImage] = [:]
    private var painted: (cat: Cat, tone: LightColor)?
    private var request = 0
    private var observers: [NSObjectProtocol] = []
    private static let queue = DispatchQueue(label: "room.cat", qos: .userInitiated)
    private static let calm = CAFrameRateRange(minimum: 6, maximum: 12, preferred: 8)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        ground.type = .radial
        ground.colors = [CGColor(gray: 0, alpha: 0.42), CGColor(gray: 0, alpha: 0)]
        ground.startPoint = CGPoint(x: 0.5, y: 0.5)
        ground.endPoint = CGPoint(x: 1, y: 1)
        body.anchorPoint = CGPoint(x: 0.5, y: CGFloat(CatPose.foot))
        body.minificationFilter = .trilinear
        bell.anchorPoint = CGPoint(x: 0.5, y: 1)
        layer?.addSublayer(bell)
        layer?.addSublayer(place)
        place.addSublayer(ground)
        place.addSublayer(body)
        for name in [NSWindow.didChangeOcclusionStateNotification, NSApplication.didBecomeActiveNotification,
                     NSApplication.didResignActiveNotification, .NSProcessInfoPowerStateDidChange] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateMovement() }
            })
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateMovement()
    }

    override func layout() {
        super.layout()
        show(softly: false)
    }

    // MARK: - Pictures

    private func refresh(_ old: CatLook?) {
        guard let look else { return }
        if let old, look.rings != old.rings { swingBell() }
        if painted?.cat.coat != look.cat.coat || painted?.cat.bow != look.cat.bow || painted?.tone != look.tone {
            request += 1
            let wanted = request
            Self.queue.async { [weak self] in
                let poses = CatPainter.poses(look.cat, tone: look.tone), bell = CatPainter.bell(tone: look.tone)
                DispatchQueue.main.async {
                    guard let self, wanted == self.request else { return }
                    self.poses = poses
                    self.painted = (look.cat, look.tone)
                    self.without { self.bell.contents = bell }
                    self.show(softly: false)
                }
            }
        } else {
            show(softly: true)
        }
    }

    /// This view counts y upward, as Core Animation does.
    private func point(_ spot: CatPlace.Spot, _ room: RoomGeometry) -> CGPoint {
        CGPoint(x: room.origin.x + spot.x * room.scale, y: bounds.height - room.origin.y - spot.y * room.scale)
    }

    private func show(softly: Bool) {
        guard let look, !poses.isEmpty, bounds.width > 0 else { return }
        let room = RoomGeometry(size: bounds.size), desk = CatPlace.desk
        let size = CGSize(width: CatPose.size.width * desk.size * room.scale, height: CatPose.size.height * desk.size * room.scale)
        var pose = CatPose.sit, spot = desk, isTurned = false
        switch look.doing {
        case .home:     (pose, spot) = (look.isDozing ? .doze : .peek, CatPlace.door)
        case .sitting:  (pose, spot) = (.sit, desk)
        case .happy:    (pose, spot) = (.happy, desk)
        case .sleeping: (pose, spot) = (.sleep, desk)
        case .coming:   (pose, spot, isTurned) = (.walk0, desk, true)
        case .going:    (pose, spot) = (.walk0, CatPlace.door)
        }
        place.removeAllAnimations()
        body.removeAllAnimations()
        isMoving = false
        if softly && !look.doing.isWalking {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.35
            body.add(fade, forKey: "fade")
        }
        without {
            body.bounds = CGRect(origin: .zero, size: size)
            body.position = .zero
            body.transform = CATransform3DMakeScale(isTurned ? -1 : 1, 1, 1)
            body.contents = poses[pose]
            ground.frame = CGRect(x: -size.width * 0.40, y: -size.height * 0.055, width: size.width * 0.80, height: size.height * 0.11)
            ground.isHidden = look.doing == .home
            place.position = point(spot, room)
            place.transform = CATransform3DMakeScale(spot.size / desk.size, spot.size / desk.size, 1)
            let area = CatPlace.bell
            bell.bounds = CGRect(x: 0, y: 0, width: area.width * room.scale, height: area.height * room.scale)
            bell.position = point(.init(x: area.midX, y: area.minY, size: 1), room)
        }
        switch look.doing {
        case .coming(let start): walk(CatPlace.wayOut, since: start, room)
        case .going(let start):  walk(CatPlace.wayHome, since: start, room)
        default: updateMovement()
        }
    }

    private func without(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    // MARK: - Movement

    private func walk(_ way: [CatPlace.Leg], since start: Date, _ room: RoomGeometry) {
        let seconds = CatPlace.seconds(way), passed = Date().timeIntervalSince(start)
        guard passed < seconds else { return }
        let count = max(2, Int(seconds * 24))
        let spots = (0...count).map { CatPlace.spot(on: way, after: seconds * Double($0) / Double(count)).spot }
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = spots.map { NSValue(point: point($0, room)) }
        let size = CAKeyframeAnimation(keyPath: "transform.scale")
        size.values = spots.map { $0.size / CatPlace.desk.size }
        let steps = CAKeyframeAnimation(keyPath: "contents")
        steps.values = CatPose.walk.compactMap { poses[$0] }
        steps.calculationMode = .discrete
        steps.duration = 0.66
        steps.repeatCount = .infinity
        for animation in [move, size] {
            animation.duration = seconds
            animation.beginTime = place.convertTime(CACurrentMediaTime(), from: nil) - passed
            animation.fillMode = .both
            animation.isRemovedOnCompletion = false
        }
        place.add(move, forKey: "move")
        place.add(size, forKey: "size")
        body.add(steps, forKey: "steps")
        isMoving = true
    }

    private var someoneIsLooking: Bool {
        guard let window else { return false }
        if movesEvenInBackground { return true }
        return window.occlusionState.contains(.visible) && NSApp.isActive && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// Breathing, and a blink now and then.
    private func updateMovement() {
        guard let look, !poses.isEmpty, !look.doing.isWalking else { return }
        let wanted = look.moves && someoneIsLooking
        guard wanted != isMoving else { return }
        isMoving = wanted
        body.removeAnimation(forKey: "breath")
        body.removeAnimation(forKey: "blink")
        guard wanted else { return }
        let breath = CABasicAnimation(keyPath: "transform.scale.y")
        breath.fromValue = 1
        breath.toValue = look.doing == .sleeping ? 1.022 : 1.012
        breath.duration = look.doing == .sleeping ? 2.3 : 1.7
        breath.autoreverses = true
        breath.repeatCount = .infinity
        breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        breath.preferredFrameRateRange = Self.calm
        body.add(breath, forKey: "breath")

        let isAwakeAtHome = look.doing == .home && !look.isDozing
        guard look.doing == .sitting || isAwakeAtHome,
              let open = poses[isAwakeAtHome ? .peek : .sit], let closed = poses[isAwakeAtHome ? .doze : .blink] else { return }
        let blink = CAKeyframeAnimation(keyPath: "contents")
        blink.values = [open, closed, open, closed, open]
        blink.keyTimes = [0, 0.38, 0.393, 0.80, 0.813, 1]          // twice in 13 seconds
        blink.calculationMode = .discrete
        blink.duration = 13
        blink.repeatCount = .infinity
        blink.preferredFrameRateRange = Self.calm
        body.add(blink, forKey: "blink")
    }

    private func swingBell() {
        guard look?.moves == true else { return }
        let swing = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        swing.values = [0, 0.30, -0.24, 0.17, -0.11, 0.05, 0]
        swing.duration = 1.4
        bell.add(swing, forKey: "swing")
    }
}
