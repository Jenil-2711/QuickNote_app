import AppKit
import SwiftUI

/// Everything that decides how the kitten looks.
struct CatLook: Equatable {
    var cat: Cat
    var doing: CatCompanion.Doing
    var seat = CatSeat.desk
    /// Where its cushion lies, in points of the room picture.
    var cushion = CatPlace.cushion
    /// The colour of its ball of yarn.
    var wool = Wool.red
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

    /// The furry ball of yarn it plays with.
    static func ball(_ wool: Wool, tone: LightColor) -> CGImage? { colored("cat_ball", wool.light.lit(by: tone)) }

    /// A picture that is nearly white, in a colour.
    static func colored(_ name: String, _ color: LightColor) -> CGImage? {
        AppResources.cgImage(name).flatMap { lit([($0, color)], size: CGSize(width: $0.width, height: $0.height)) }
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
    private let ball = CALayer()
    private var poses: [CatPose: CGImage] = [:]
    private var painted: (cat: Cat, tone: LightColor, wool: Wool)?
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
        place.addSublayer(ball)
        ball.isHidden = true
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
        if painted?.cat.coat != look.cat.coat || painted?.cat.bow != look.cat.bow || painted?.tone != look.tone || painted?.wool != look.wool {
            request += 1
            let wanted = request
            Self.queue.async { [weak self] in
                let poses = CatPainter.poses(look.cat, tone: look.tone), bell = CatPainter.bell(tone: look.tone)
                let ball = CatPainter.ball(look.wool, tone: look.tone)
                DispatchQueue.main.async {
                    guard let self, wanted == self.request else { return }
                    self.poses = poses
                    self.painted = (look.cat, look.tone, look.wool)
                    self.without {
                        self.bell.contents = bell
                        self.ball.contents = ball
                    }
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
        let pose = Self.pose(look)
        var spot: CatPlace.Spot
        switch look.seat {
        case .home:    spot = CatPlace.door
        case .desk:    spot = desk
        case .cushion: spot = CatPlace.on(look.cushion)
        case .ledge:   spot = CatPlace.atWindow
        }
        // The long poses are smaller on their sheet.
        if pose.isLong { spot.size /= CatPose.long }
        let isAtWindow = pose == .window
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
            body.anchorPoint = CGPoint(x: 0.5, y: CGFloat(isAtWindow ? CatPose.ledge : CatPose.foot))
            body.bounds = CGRect(origin: .zero, size: size)
            body.position = .zero
            body.transform = CATransform3DIdentity
            body.contents = poses[pose]
            ground.frame = CGRect(x: -size.width * 0.40, y: -size.height * 0.055, width: size.width * 0.80, height: size.height * 0.11)
            ground.isHidden = look.doing == .home || isAtWindow
            // Between its front paws.
            let pixel = size.width / CatPose.size.width, side = 88 * pixel
            ball.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            ball.position = CGPoint(x: 12 * pixel, y: 114 * pixel)
            ball.isHidden = look.doing != .playing && look.doing != .played
            place.position = point(spot, room)
            place.transform = CATransform3DMakeScale(spot.size / desk.size, spot.size / desk.size, 1)
            let area = CatPlace.bell
            bell.bounds = CGRect(x: 0, y: 0, width: area.width * room.scale, height: area.height * room.scale)
            bell.position = point(.init(x: area.midX, y: area.minY, size: 1), room)
        }
        switch look.doing {
        case .walking(let trip): walk(trip.way, since: trip.start, room)
        default: updateMovement()
        }
    }

    private static func pose(_ look: CatLook) -> CatPose {
        if look.doing.isWalking { return .walk0 }
        switch (look.seat, look.doing) {
        case (.home, _):             return look.isDozing ? .doze : .peek
        case (.ledge, _):            return .window
        case (.cushion, .sleeping):  return .flat
        case (.cushion, .happy):     return .lieHappy
        case (.cushion, .playing):   return .roll
        case (.cushion, .played):    return .rollHappy
        case (.cushion, _):          return .lie
        case (.desk, .sleeping):     return .sleep
        case (.desk, .sitting):      return .sit
        case (.desk, _):             return .happy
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
        let stops = (0...count).map { CatPlace.spot(on: way, after: seconds * Double($0) / Double(count)) }, spots = stops.map(\.spot)
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = spots.map { NSValue(point: point($0, room)) }
        let size = CAKeyframeAnimation(keyPath: "transform.scale")
        size.values = spots.map { $0.size / CatPlace.desk.size }
        let steps = CAKeyframeAnimation(keyPath: "contents")
        steps.values = CatPose.walk.compactMap { poses[$0] }
        steps.calculationMode = .discrete
        steps.duration = 0.66
        steps.repeatCount = .infinity
        // Turned over where it goes to the right.
        let turns = CAKeyframeAnimation(keyPath: "transform.scale.x")
        turns.values = stops.map { $0.goesRight ? -1 : 1 }
        turns.calculationMode = .discrete
        for animation in [move, size, turns] {
            animation.duration = seconds
            animation.beginTime = place.convertTime(CACurrentMediaTime(), from: nil) - passed
            animation.fillMode = .both
            animation.isRemovedOnCompletion = false
        }
        place.add(move, forKey: "move")
        place.add(size, forKey: "size")
        body.add(steps, forKey: "steps")
        body.add(turns, forKey: "turns")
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
        for key in ["blink", "play", "tail"] { body.removeAnimation(forKey: key) }
        ball.removeAnimation(forKey: "play")
        guard wanted else { return }
        if look.doing == .playing { return playWithTheBall() }
        if look.seat == .ledge { swayTail(isHappy: look.doing == .happy) }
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
        guard look.doing == .sitting || isAwakeAtHome else { return }
        let eyes: (open: CatPose, closed: CatPose) = isAwakeAtHome ? (.peek, .doze) : look.seat == .cushion ? (.lie, .lieBlink) : (.sit, .blink)
        guard let open = poses[eyes.open], let closed = poses[eyes.closed] else { return }
        let blink = CAKeyframeAnimation(keyPath: "contents")
        blink.values = [open, closed, open, closed, open]
        blink.keyTimes = [0, 0.38, 0.393, 0.80, 0.813, 1]          // twice in 13 seconds
        blink.calculationMode = .discrete
        blink.duration = 13
        blink.repeatCount = .infinity
        blink.preferredFrameRateRange = Self.calm
        body.add(blink, forKey: "blink")
    }

    /// Its paws and the ball go up and down in turn, and it rocks a little.
    private func playWithTheBall() {
        guard let one = poses[.roll], let other = poses[.reach] else { return }
        let paws = CAKeyframeAnimation(keyPath: "contents")
        paws.values = [one, other, one]
        paws.keyTimes = [0, 0.5, 1]                   // one picture melts into the other
        let rock = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        rock.values = [0, 0.030, 0, -0.022, 0]
        let play = CAAnimationGroup()
        play.animations = [paws, rock]
        paws.duration = 1.0
        paws.repeatCount = 2
        rock.duration = 2.0
        play.duration = 2.0
        play.repeatCount = .infinity
        play.preferredFrameRateRange = CAFrameRateRange(minimum: 12, maximum: 24, preferred: 20)
        body.add(play, forKey: "play")

        let toss = CAKeyframeAnimation(keyPath: "transform.translation.y")
        toss.values = [0, ball.bounds.height * 0.20, 0]
        toss.keyTimes = [0, 0.5, 1]
        toss.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeIn)]
        toss.duration = 1.0
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.byValue = Double.pi
        spin.duration = 2.0
        let bounce = CAAnimationGroup()
        toss.repeatCount = 2
        bounce.animations = [toss, spin]
        bounce.duration = 2.0
        bounce.repeatCount = .infinity
        bounce.preferredFrameRateRange = play.preferredFrameRateRange
        ball.add(bounce, forKey: "play")
    }

    /// Asleep, the tail moves a little now and then; when it is petted, it does so at once.
    private func swayTail(isHappy: Bool) {
        guard let still = poses[.window], let moved = poses[.windowTail] else { return }
        let sway = CAKeyframeAnimation(keyPath: "contents")
        sway.values = isHappy ? [still, moved, still, moved, still] : [still, still, moved, still]
        sway.keyTimes = isHappy ? [0, 0.25, 0.5, 0.75, 1] : [0, 0.74, 0.86, 1]
        sway.duration = isHappy ? 2.4 : 11
        sway.repeatCount = .infinity
        sway.preferredFrameRateRange = Self.calm
        body.add(sway, forKey: "tail")
    }

    private func swingBell() {
        guard look?.moves == true else { return }
        let swing = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        swing.values = [0, 0.30, -0.24, 0.17, -0.11, 0.05, 0]
        swing.duration = 1.4
        bell.add(swing, forKey: "swing")
    }
}
