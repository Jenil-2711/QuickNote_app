import SwiftUI

/// The picture behind the login: morning, evening or night, as it is outside. The leaf floats slowly and a few sparks
/// rise from it; with "Reduce Motion", in Low Power Mode or behind another app everything is still.
struct LoginScene: NSViewRepresentable {
    enum Hour: String, CaseIterable {
        case day, sunset, night

        init(at light: LightColor) {
            let sky = Sky(in: light)
            self = sky.night > 0.5 ? .night : sky.sunset > 0.4 ? .sunset : .day
        }

        static var now: Hour { Hour(at: Daylight.light(at: Date())) }
    }

    let hour: Hour
    let moves: Bool

    func makeNSView(context: Context) -> LoginSceneView { LoginSceneView() }
    func updateNSView(_ view: LoginSceneView, context: Context) { view.show(hour, moves: moves) }
}

final class LoginSceneView: NSView {
    private let picture = CALayer(), leaf = CALayer(), sparks = CAEmitterLayer()
    private var hour: LoginScene.Hour?
    private var wantsMotion = false
    private var observers: [NSObjectProtocol] = []

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.backgroundColor = CGColor(srgbRed: 0.04, green: 0.05, blue: 0.09, alpha: 1)
        for part in [picture, leaf, sparks] { layer?.addSublayer(part) }
        leaf.contents = AppResources.cgImage("login_leaf")
        leaf.contentsGravity = .resizeAspect

        let spark = CAEmitterCell()
        spark.contents = Self.dot()
        spark.birthRate = 3
        spark.lifetime = 7
        spark.lifetimeRange = 2
        spark.velocity = 26
        spark.velocityRange = 10
        spark.emissionLongitude = .pi / 2
        spark.emissionRange = .pi / 5
        spark.scale = 0.16
        spark.scaleRange = 0.10
        spark.alphaSpeed = -0.14
        spark.color = CGColor(srgbRed: 1, green: 0.96, blue: 0.62, alpha: 0.95)
        sparks.emitterCells = [spark]
        sparks.emitterShape = .circle
        sparks.renderMode = .additive
        sparks.birthRate = 0
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification, NSWindow.didChangeOcclusionStateNotification, .NSProcessInfoPowerStateDidChange] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.move() }
            })
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not used") }
    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }

    /// The words lie on top and take the clicks.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ new: LoginScene.Hour, moves: Bool) {
        if hour != new {
            hour = new
            picture.contents = AppResources.cgImage("login_\(new.rawValue)")
        }
        wantsMotion = moves
        move()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        move()
    }

    /// The picture fills the window. Its left side is always seen: there sits the kitten.
    static func place(in size: CGSize) -> CGRect {
        let scale = max(size.width / LoginLayout.size.width, size.height / LoginLayout.size.height)
        let whole = CGSize(width: LoginLayout.size.width * scale, height: LoginLayout.size.height * scale)
        return CGRect(x: 0, y: (size.height - whole.height) / 2, width: whole.width, height: whole.height)
    }

    override func layout() {
        super.layout()
        let place = Self.place(in: bounds.size), scale = place.width / LoginLayout.size.width, spot = LoginLayout.leaf
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = place
        // y runs upward here
        let middle = CGPoint(x: place.minX + spot.midX * scale, y: place.maxY - spot.midY * scale)
        leaf.bounds = CGRect(x: 0, y: 0, width: spot.width * scale, height: spot.height * scale)
        leaf.position = middle
        sparks.frame = bounds
        sparks.emitterPosition = middle
        sparks.emitterSize = CGSize(width: spot.width * scale * 0.7, height: 1)
        CATransaction.commit()
    }

    private func move() {
        let isSeen = window?.occlusionState.contains(.visible) == true && NSApp.isActive && !ProcessInfo.processInfo.isLowPowerModeEnabled
        guard wantsMotion, isSeen else {
            leaf.removeAllAnimations()
            sparks.birthRate = 0
            return
        }
        guard leaf.animation(forKey: "float") == nil else { return }
        sparks.birthRate = 1
        for (name, path, size, seconds) in [("float", "transform.translation.y", 7.0, 4.5), ("turn", "transform.rotation.z", 0.022, 6.0)] {
            let animation = CABasicAnimation(keyPath: path)
            (animation.fromValue, animation.toValue) = (-size, size)
            (animation.duration, animation.autoreverses, animation.repeatCount) = (seconds, true, .infinity)
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            leaf.add(animation, forKey: name)
        }
    }

    /// A small soft light.
    private static func dot() -> CGImage? {
        let side = 32
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let light = CGGradient(colorsSpace: space, colors: [CGColor(gray: 1, alpha: 1), CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0)] as CFArray, locations: [0, 1]) else { return nil }
        let middle = CGPoint(x: side / 2, y: side / 2)
        context.drawRadialGradient(light, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(side / 2), options: [])
        return context.makeImage()
    }
}
