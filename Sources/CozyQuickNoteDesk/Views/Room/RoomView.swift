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
}

/// Shows the finished picture of the room, with a small glow over each bulb.
///
/// Built to use very little energy: the app paints only when the light changes. Movement is handed to
/// Core Animation, a few small layers at a low frame rate, and it stops whenever nobody is looking:
/// when the window is covered or minimised, another app is in front, or Low Power Mode is on.
struct RoomPicture: NSViewRepresentable {
    let look: RoomLook

    func makeNSView(context: Context) -> RoomNSView { RoomNSView() }
    func updateNSView(_ view: RoomNSView, context: Context) { view.look = look }
}

final class RoomNSView: NSView {
    var look: RoomLook? {
        didSet { if look != oldValue { refresh() } }
    }
    /// For tests, where no window is in front.
    var movesEvenInBackground = false { didSet { updateMovement() } }
    private(set) var isMoving = false

    /// The room without the string of lights; seen only while the lights blink.
    private let dark = CALayer()
    private let room = CALayer()
    private let lamp = CALayer()
    private let bulbs = FairyLightPoints.all.map { _ in CALayer() }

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

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        for picture in [dark, room] {
            picture.contentsGravity = .resizeAspectFill
            picture.minificationFilter = .trilinear
            picture.isOpaque = true
            layer?.addSublayer(picture)
        }
        dark.isHidden = true
        layer?.addSublayer(lamp)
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
            place(lamp, at: geometry.point(fx: RoomLayout.lampShade.x, fy: RoomLayout.lampShade.y), radius: 90 * geometry.scale)
            for (i, bulb) in bulbs.enumerated() {
                let p = FairyLightPoints.all[i]
                place(bulb, at: geometry.point(fx: p.x, fy: p.y), radius: (20 + CGFloat(i % 3) * 5) * max(0.4, geometry.scale))
            }
        }
    }

    private func place(_ layer: CALayer, at center: CGPoint, radius: CGFloat) {
        layer.frame = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    // MARK: - Painting

    private func refresh() {
        guard let look else { return }
        request += 1
        if isPainting { paintAgain = true; return }
        isPainting = true
        let wanted = request
        let renderer = renderer
        var without = look.light
        without.bulbs = 0
        let blinks = look.mode.dimsRoom && look.light.bulbs > 0
        let flows = look.mode == .flow && look.light.bulbs > 0

        Self.queue.async { [weak self] in
            let picture = renderer.picture(look.light, blurred: look.blurred)
            let unlit = blinks ? renderer.picture(without, blurred: look.blurred) : nil
            let lampGlow = renderer.glow(.lampGlow)
            let bulbGlow = renderer.glow(look.light.bulbsColor)
            let flowGlows = flows ? (0..<Self.flowSteps).compactMap { renderer.glow(.wheel(Double($0) / Double(Self.flowSteps))) } : []
            DispatchQueue.main.async {
                guard let self else { return }
                self.isPainting = false
                if self.paintAgain { self.paintAgain = false; self.refresh() }
                self.flowGlows = flowGlows
                self.withoutAnimation {
                    self.room.contents = picture
                    self.dark.contents = unlit
                    self.dark.isHidden = unlit == nil
                    self.lamp.contents = lampGlow
                    self.lamp.opacity = Float(0.7 * look.lampGlow)
                    self.lamp.isHidden = look.lampGlow == 0 || look.blurred
                    for bulb in self.bulbs {
                        bulb.contents = bulbGlow
                        bulb.opacity = Float(0.85 * look.bulbsGlow)
                        bulb.isHidden = look.bulbsGlow == 0 || look.blurred
                    }
                }
                self.stopMoving()
                if wanted == self.request { self.updateMovement() }
            }
        }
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

    private func updateMovement() {
        guard let look else { return }
        let wanted = look.mode != .steady && !look.blurred && look.bulbsGlow > 0 && room.contents != nil && someoneIsLooking
        guard wanted != isMoving else { return }
        if wanted { startMoving(look) } else { stopMoving() }
    }

    private func startMoving(_ look: RoomLook) {
        isMoving = true
        let period = look.mode.period(speed: look.speed)
        let full = 0.85 * look.bulbsGlow
        switch look.mode {
        case .steady:
            break
        case .twinkle:
            for (i, bulb) in bulbs.enumerated() {
                let pace = 1 + Double(i % 5) * 0.2
                bulb.add(pulse(from: 0.2 * full, to: full, period: period / pace, phase: Double(i) * 0.27), forKey: "light")
            }
        case .blink:
            room.add(pulse(from: 0.16, to: 1, period: period, phase: 0), forKey: "light")
            bulbs.forEach { $0.add(pulse(from: 0.16 * full, to: full, period: period, phase: 0), forKey: "light") }
        case .flash:
            // On for half the time, off for the other half, with a short soft edge.
            let times = [0, 0.45, 0.5, 0.95, 1]
            room.add(pattern([1, 1, 0, 0, 1], at: times, period: period), forKey: "light")
            bulbs.forEach { $0.add(pattern([full, full, 0.05 * full, 0.05 * full, full], at: times, period: period), forKey: "light") }
        case .chase:
            // Every eighth bulb shines brighter and larger than usual, with a short tail behind it; the
            // rest are almost out, so the light is clearly seen running along the string.
            let bright = min(1, 1.25 * look.bulbsGlow)
            let values = [1, 0.85, 0.28, 0.06, 0.02, 0.02, 1].map { $0 * bright }
            let sizes = [1.6, 1.5, 1.1, 0.9, 0.8, 0.8, 1.6]
            let times = [0, 0.10, 0.24, 0.38, 0.50, 0.90, 1]
            for (i, bulb) in bulbs.enumerated() {
                let phase = 1 - Double(i % Self.chaseLength) / Double(Self.chaseLength)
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
        let renderer = renderer
        var light = look.light
        light.bulbsColor = .wheel(Double(step) / Double(Self.flowSteps))

        Self.queue.async { [weak self] in
            let picture = renderer.picture(light, blurred: false)
            DispatchQueue.main.async {
                guard let self, wanted == self.request, self.isMoving, let picture else { return }
                self.fade(self.room, to: picture, over: seconds)
                for (i, bulb) in self.bulbs.enumerated() {
                    let ahead = Int(FairyLightPoints.all[i].x * 4)            // neighbours run a little ahead
                    self.fade(bulb, to: self.flowGlows[(step + ahead) % Self.flowSteps], over: seconds)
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
        layer.add(animation, forKey: "light")
    }
}
