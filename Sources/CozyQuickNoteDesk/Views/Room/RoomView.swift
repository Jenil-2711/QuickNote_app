import AppKit
import SwiftUI

/// Everything that decides how the room looks.
struct RoomLook: Equatable {
    var light: RoomLight
    var lampGlow: Double
    var bulbsGlow: Double
    /// `steady` when nothing may move.
    var mode: LightMode
    var speed: Double
    var blurred: Bool
    /// Where things stand on the desk; nil while they are being arranged.
    var desk: DeskLayout? = .standard
    var lampFrame = RoomLayout.frame(of: .lamp)
    var shelf = ShelfContent.empty
    /// Nil while there is a wall behind the board.
    var window: WindowLook?
    /// The name on the sign of the kitten's house; nil when there is no kitten.
    var catName: String?
    /// The leaves and the small plants; nil when seasons are switched off.
    var season: Season?
    /// Only for the picture of the board.
    var background = BoardBackground.cork
    /// The candle may flicker.
    var candleMoves = false
    var style = RoomStyle.study
}

/// Shows the finished picture of the room, with a small glow over each bulb.
///
/// Built to use very little energy: the app paints only when the light changes. Movement is handed to
/// Core Animation, a few small layers at a low frame rate, and it stops whenever nobody is looking:
/// when the window is covered or minimised, another app is in front, or Low Power Mode is on.
struct RoomPicture: NSViewRepresentable {
    let look: RoomLook
    var part = RoomPart.room

    func makeNSView(context: Context) -> RoomNSView { RoomNSView(part: part) }
    func updateNSView(_ view: RoomNSView, context: Context) { view.look = look }
}

/// The board is a picture of its own, so that it can come forward. Its light changes together with the room.
enum RoomPart {
    case room, board
    /// Only the upper ends of the things on the desk, for in front of the resting board.
    case front
}

final class RoomNSView: NSView {
    private let part: RoomPart
    var look: RoomLook? {
        didSet { if look != oldValue { refresh() } }
    }
    /// For tests, where no window is in front.
    var movesEvenInBackground = false { didSet { updateMovement() } }
    private(set) var isMoving = false

    /// What the running movement was made for. While these stay the same, a new colour or a new light
    /// in the room fades in without touching the movement.
    private struct Movement: Equatable {
        var mode: LightMode
        var speed: Double
        var level: Double
    }
    private var movement: Movement?
    /// How many rounds the movement had made at `roundsAt`. It carries on from there when the speed or the
    /// brightness changes, instead of starting again.
    private(set) var rounds = 0.0
    private var roundsAt = CACurrentMediaTime()
    /// Seconds a change of light takes.
    private static let changeTime = 0.6

    /// The room without the string of lights; seen only while the lights blink.
    private let dark = CALayer()
    private let room = CALayer()
    private let lamp = CALayer()
    /// The candle in the lantern, and the light around its flame.
    private let candle = CALayer()
    private let candleGlow = CALayer()
    /// The brightness the running flicker was made for; 0 when it is still.
    private var flickerLevel = 0.0
    /// None on the board: the string of lights hangs in the room.
    private let bulbs: [CALayer]

    private let renderer = RoomRenderer()
    private static let queue = DispatchQueue(label: "room.painting", qos: .userInitiated)
    /// Counts requests, so that a picture that is no longer wanted is dropped.
    private var request = 0
    /// One picture is painted at a time; while you drag a slider, only the latest value is painted next.
    private var isPainting = false
    private var paintAgain = false
    private var flowTimer: Timer?
    private var flowStep = 0
    private var flowGlows: [CGImage] = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    /// Colour flow goes round the colour wheel in this many soft steps.
    static let flowSteps = 12
    /// Bulbs from one bright one to the next while the lights chase.
    private static let chaseLength = 8
    private static let frameRate = CAFrameRateRange(minimum: 6, maximum: 15, preferred: 10)

    init(frame: NSRect = .zero, part: RoomPart = .room) {
        self.part = part
        bulbs = part == .room ? FairyLightPoints.all.map { _ in CALayer() } : []
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        for picture in [dark, room] {
            picture.contentsGravity = .resizeAspectFill
            picture.minificationFilter = .trilinear
            picture.isOpaque = part != .front
            layer?.addSublayer(picture)
        }
        dark.isHidden = true
        layer?.addSublayer(lamp)
        if part == .room {
            for extra in [candle, candleGlow] {
                extra.isHidden = true
                layer?.addSublayer(extra)
            }
        }
        bulbs.forEach { layer?.addSublayer($0) }
        watchForAttention()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }       // a picture never catches clicks

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopMoving() } else { updateMovement() }
    }

    override func layout() {
        super.layout()
        withoutAnimation {
            dark.frame = bounds
            room.frame = bounds
            let geometry = RoomGeometry(size: bounds.size)
            for (i, bulb) in bulbs.enumerated() {
                let p = FairyLightPoints.all[i]
                place(bulb, at: geometry.point(fx: p.x, fy: p.y), radius: (20 + CGFloat(i % 3) * 5) * max(0.4, geometry.scale))
            }
            let foot = geometry.point(fx: Double(RoomLayout.candleFoot.x), fy: Double(RoomLayout.candleFoot.y)), unit = geometry.scale
            candle.frame = CGRect(x: foot.x - 20 * unit, y: foot.y - 100 * unit, width: 40 * unit, height: 100 * unit)
            place(candleGlow, at: CGPoint(x: foot.x, y: foot.y - 48 * unit), radius: 70 * unit)
        }
        if let look { placeLampGlow(for: look) }
    }

    /// The glow under the shade, wherever the lamp stands.
    private func placeLampGlow(for look: RoomLook) {
        let geometry = RoomGeometry(size: bounds.size)
        let frame = look.lampFrame
        let shade = geometry.point(fx: Double(frame.minX + RoomLayout.lampShade.x * frame.width),
                                   fy: Double(frame.minY + RoomLayout.lampShade.y * frame.height))
        withoutAnimation { place(lamp, at: shade, radius: 90 * geometry.scale) }
    }

    private func place(_ layer: CALayer, at center: CGPoint, radius: CGFloat) {
        layer.frame = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    // MARK: - Painting

    /// Runs on the painting queue.
    nonisolated private static func paint(_ part: RoomPart, _ light: RoomLight, _ look: RoomLook, with renderer: RoomRenderer) -> CGImage? {
        renderer.use(look.style)
        switch part {
        case .room:  return renderer.picture(light, desk: look.desk, shelf: look.shelf, window: look.window, catName: look.catName, season: look.season,
                                              lamp: look.lampFrame, blurred: look.blurred)
        case .board: return renderer.board(light, look.background, lamp: look.lampFrame)
        case .front: return renderer.thingsInFront(light, desk: look.desk, season: look.season, lamp: look.lampFrame)
        }
    }

    private func refresh() {
        guard let look else { return }
        request += 1
        if isPainting { paintAgain = true; return }
        isPainting = true
        let wanted = request
        let renderer = renderer, part = part
        var without = look.light
        without.bulbs = 0
        let blinks = look.mode.dimsRoom && look.light.bulbs > 0
        let flows = look.mode == .flow && look.light.bulbs > 0
        let step = flowStep
        var light = look.light
        if flows { light.bulbsColor = .wheel(Double(step) / Double(Self.flowSteps)) }      // stay at the colour of the moment

        Self.queue.async { [weak self] in
            let picture = Self.paint(part, light, look, with: renderer)
            let unlit = blinks ? Self.paint(part, without, look, with: renderer) : nil
            let lampGlow = renderer.glow(.lampGlow)
            let bulbGlow = renderer.glow(look.light.bulbsColor)
            let candlePicture = part == .room && look.light.candle > 0 && !look.blurred ? renderer.candle() : nil
            let candleGlow = candlePicture == nil ? nil : renderer.glow(LightColor(red: 1, green: 0.66, blue: 0.32))
            let flowGlows = flows ? (0..<Self.flowSteps).compactMap { renderer.glow(.wheel(Double($0) / Double(Self.flowSteps))) } : []
            DispatchQueue.main.async {
                guard let self else { return }
                self.isPainting = false
                if self.paintAgain { self.paintAgain = false; self.refresh() }
                self.flowGlows = flowGlows
                self.show(picture, on: self.room)
                self.show(unlit, on: self.dark)
                self.placeLampGlow(for: look)
                self.withoutAnimation {
                    self.dark.isHidden = unlit == nil
                    self.lamp.contents = lampGlow
                    self.candle.contents = candlePicture
                    self.candleGlow.contents = candleGlow
                    self.candle.isHidden = candlePicture == nil
                    self.candleGlow.isHidden = candlePicture == nil
                    self.candleGlow.opacity = Float(Self.candleLight * look.light.candle)
                    self.lamp.isHidden = look.blurred || part != .room
                    self.bulbs.forEach { $0.isHidden = look.blurred || !look.style.hasBulbs }
                }
                for (i, bulb) in self.bulbs.enumerated() {
                    self.show(flows ? self.flowGlow(step, for: i) : bulbGlow, on: bulb)
                }
                CATransaction.begin()
                CATransaction.setAnimationDuration(Self.changeTime)
                self.lamp.opacity = Float(0.7 * look.lampGlow)
                self.bulbs.forEach { $0.opacity = Float(0.85 * look.bulbsGlow) }
                CATransaction.commit()
                if wanted == self.request { self.updateMovement() }
            }
        }
    }

    /// Fades a layer over to a new picture; the very first one appears at once.
    private func show(_ image: CGImage?, on layer: CALayer) {
        if let image, layer.contents != nil {
            fade(layer, to: image, over: Self.changeTime)
        } else {
            withoutAnimation { layer.contents = image }
        }
    }

    private func flowGlow(_ step: Int, for bulb: Int) -> CGImage? {
        guard flowGlows.count == Self.flowSteps else { return nil }
        let ahead = Int(FairyLightPoints.all[bulb].x * 4)            // neighbours run a little ahead
        return flowGlows[(step + ahead) % Self.flowSteps]
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    // MARK: - Movement

    private func watchForAttention() {
        func watch(_ name: Notification.Name) {
            let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateMovement() }
            }
            observers.append((.default, token))
        }
        watch(NSWindow.didChangeOcclusionStateNotification)
        watch(NSApplication.didBecomeActiveNotification)
        watch(NSApplication.didResignActiveNotification)
        watch(.NSProcessInfoPowerStateDidChange)
    }

    deinit {
        flowTimer?.invalidate()
        for (center, token) in observers { center.removeObserver(token) }
    }

    private var someoneIsLooking: Bool {
        guard let window else { return false }
        if movesEvenInBackground { return true }
        return window.occlusionState.contains(.visible) && NSApp.isActive && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// Soft enough not to glare in a dark room.
    private static let candleLight = 0.42

    /// A slow, uneven flicker, only while someone is looking.
    private func updateCandle(_ look: RoomLook) {
        let wanted = look.candleMoves && look.light.candle > 0 && !candle.isHidden && someoneIsLooking
        let level = wanted ? look.light.candle : 0
        guard level != flickerLevel else { return }
        flickerLevel = level
        candleGlow.removeAnimation(forKey: "flicker")
        guard wanted else { return }
        let full = Self.candleLight * look.light.candle
        let values = [1, 0.86, 0.95, 0.80, 0.92, 0.84, 1].map { $0 * full }
        candleGlow.add(pattern(values, at: [0, 0.17, 0.31, 0.50, 0.66, 0.85, 1], period: 6), forKey: "flicker")
    }

    private func updateMovement() {
        guard let look else { return }
        updateCandle(look)
        let wanted = look.mode != .steady && !look.blurred && look.bulbsGlow > 0 && room.contents != nil && someoneIsLooking
        let next = wanted ? Movement(mode: look.mode, speed: look.speed, level: look.bulbsGlow) : nil
        guard next != movement else { return }
        stopMoving()
        if let next {
            movement = next
            startMoving(look)
        }
    }

    private func startMoving(_ look: RoomLook) {
        isMoving = true
        let period = look.mode.period(speed: look.speed)
        roundsAt = CACurrentMediaTime()
        let full = 0.85 * look.bulbsGlow
        switch look.mode {
        case .steady:
            break
        case .twinkle:
            for (i, bulb) in bulbs.enumerated() {
                let pace = 1 + Double(i % 5) * 0.2
                bulb.add(pulse(from: 0.2 * full, to: full, period: period / pace, phase: rounds * pace + Double(i) * 0.27), forKey: "light")
            }
        case .blink:
            room.add(pulse(from: 0.16, to: 1, period: period, phase: rounds), forKey: "light")
            bulbs.forEach { $0.add(pulse(from: 0.16 * full, to: full, period: period, phase: rounds), forKey: "light") }
        case .flash:
            // On for half the time, off for the other half, with a short soft edge.
            let times = [0, 0.45, 0.5, 0.95, 1]
            room.add(pattern([1, 1, 0, 0, 1], at: times, period: period, phase: rounds), forKey: "light")
            bulbs.forEach { $0.add(pattern([full, full, 0.05 * full, 0.05 * full, full], at: times, period: period, phase: rounds), forKey: "light") }
        case .chase:
            // Every eighth bulb shines brighter and larger than usual, with a short tail behind it; the
            // rest are almost out, so the light is clearly seen running along the string.
            let bright = min(1, 1.25 * look.bulbsGlow)
            let values = [1, 0.85, 0.28, 0.06, 0.02, 0.02, 1].map { $0 * bright }
            let sizes = [1.6, 1.5, 1.1, 0.9, 0.8, 0.8, 1.6]
            let times = [0, 0.10, 0.24, 0.38, 0.50, 0.90, 1]
            for (i, bulb) in bulbs.enumerated() {
                let phase = rounds + 1 - Double(i % Self.chaseLength) / Double(Self.chaseLength)
                bulb.add(pattern(values, at: times, period: period, phase: phase), forKey: "light")
                bulb.add(pattern(sizes, of: "transform.scale", at: times, period: period, phase: phase), forKey: "size")
            }
        case .flow:
            let step = period / Double(Self.flowSteps)
            nextFlowStep(over: step)
            let timer = Timer(timeInterval: step, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.nextFlowStep(over: step) }
            }
            timer.tolerance = step * 0.1
            RunLoop.main.add(timer, forMode: .common)
            flowTimer = timer
        }
    }

    private func stopMoving() {
        if let movement {
            rounds += (CACurrentMediaTime() - roundsAt) / movement.mode.period(speed: movement.speed)
        }
        movement = nil
        isMoving = false
        flowTimer?.invalidate()
        flowTimer = nil
        room.removeAnimation(forKey: "light")
        for bulb in bulbs {
            bulb.removeAnimation(forKey: "light")
            bulb.removeAnimation(forKey: "size")
        }
    }

    /// Up and down for ever. `phase` (in rounds) lets each bulb start somewhere else.
    private func pulse(from low: Double, to high: Double, period: Double, phase: Double) -> CAAnimation {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = low
        animation.toValue = high
        animation.duration = period / 2
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.timeOffset = period * phase.truncatingRemainder(dividingBy: 1)
        animation.preferredFrameRateRange = Self.frameRate
        return animation
    }

    /// Goes through `values` for ever, each reached at its share of the period.
    private func pattern(_ values: [Double], of property: String = "opacity", at times: [Double], period: Double, phase: Double = 0) -> CAAnimation {
        let animation = CAKeyframeAnimation(keyPath: property)
        animation.values = values
        animation.keyTimes = times.map { NSNumber(value: $0) }
        animation.duration = period
        animation.repeatCount = .infinity
        animation.timeOffset = period * phase.truncatingRemainder(dividingBy: 1)
        animation.preferredFrameRateRange = Self.frameRate
        return animation
    }

    /// Paints the room in the next colour and fades over to it.
    private func nextFlowStep(over seconds: Double) {
        guard let look, flowGlows.count == Self.flowSteps else { return }
        flowStep = (flowStep + 1) % Self.flowSteps
        let step = flowStep
        let wanted = request
        let renderer = renderer, part = part
        var light = look.light
        light.bulbsColor = .wheel(Double(step) / Double(Self.flowSteps))

        Self.queue.async { [weak self] in
            let picture = Self.paint(part, light, look, with: renderer)
            DispatchQueue.main.async {
                guard let self, wanted == self.request, self.isMoving, let picture else { return }
                self.fade(self.room, to: picture, over: seconds)
                for (i, bulb) in self.bulbs.enumerated() {
                    if let glow = self.flowGlow(step, for: i) { self.fade(bulb, to: glow, over: seconds) }
                }
            }
        }
    }

    private func fade(_ layer: CALayer, to image: CGImage, over seconds: Double) {
        let animation = CABasicAnimation(keyPath: "contents")
        animation.fromValue = layer.contents
        animation.toValue = image
        animation.duration = seconds
        animation.preferredFrameRateRange = Self.frameRate
        withoutAnimation { layer.contents = image }
        layer.add(animation, forKey: "picture")
    }
}
