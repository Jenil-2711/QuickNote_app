import AppKit
import SwiftUI

/// Everything that decides how the moving weather looks.
struct WeatherLook: Equatable {
    var weather: Weather
    var sky: Sky
    /// The things on the desk stand in front of the window.
    var desk: DeskLayout?
    /// So do its leaves.
    var season: Season?
    /// And the ledge of the kitten.
    var hasKitten = false
    var moves: Bool
    var style = RoomStyle.study
}

/// Rain, snow, leaves or clouds behind the glass, over the finished picture of the room.
///
/// Each is one large still picture that Core Animation moves at a low frame rate. The app paints it once and
/// then does nothing. It holds still, and carries on from there, whenever nobody is looking.
struct WeatherPicture: NSViewRepresentable {
    let look: WeatherLook

    func makeNSView(context: Context) -> WeatherNSView { WeatherNSView() }
    func updateNSView(_ view: WeatherNSView, context: Context) { view.look = look }
}

final class WeatherNSView: NSView {
    var look: WeatherLook? {
        didSet { if look != oldValue { refresh() } }
    }
    /// For tests, where no window is in front.
    var movesEvenInBackground = false { didSet { updateMovement() } }
    private(set) var isMoving = false

    /// The wall above the desk; the free glass is its mask.
    private let stage = CALayer()
    private let glass = CALayer()
    private var sheets: [(sheet: WeatherSheet, turned: CALayer, layer: CALayer)] = []
    private let renderer = RoomRenderer()
    private static let queue = DispatchQueue(label: "room.weather", qos: .userInitiated)
    private var request = 0
    private var observers: [NSObjectProtocol] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(stage)
        stage.masksToBounds = true
        stage.mask = glass
        stage.speed = 0                                   // nothing moves until someone is looking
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
        place()
    }

    // MARK: - Painting

    private func refresh() {
        guard let look else { return }
        request += 1
        let wanted = request
        let renderer = renderer
        Self.queue.async { [weak self] in
            renderer.use(look.style)
            let free = renderer.freeGlass(look.desk, season: look.season, hasHouse: look.hasKitten)
            let painted = WeatherSheet.sheets(for: look.weather).map { ($0, renderer.paint($0, look.sky)) }
            DispatchQueue.main.async {
                guard let self, wanted == self.request else { return }
                Self.withoutAnimation { self.show(free, painted) }
                self.updateMovement()
            }
        }
    }

    private func show(_ free: CGImage?, _ painted: [(WeatherSheet, CGImage?)]) {
        glass.contents = free
        if sheets.map({ $0.sheet }) == painted.map({ $0.0 }) {
            // Only the light changed: the weather goes on where it is.
            for (i, entry) in painted.enumerated() { sheets[i].layer.contents = entry.1 }
            return
        }
        sheets.forEach { $0.turned.removeFromSuperlayer() }
        sheets = painted.map { sheet, picture in
            let turned = CALayer(), layer = CALayer()
            layer.contents = picture
            layer.opacity = Float(sheet.opacity)
            turned.addSublayer(layer)
            stage.addSublayer(turned)
            return (sheet, turned, layer)
        }
        place()
    }

    /// This view counts y upward, as Core Animation does.
    private func place() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let room = RoomGeometry(size: bounds.size)
        let scale = room.scale, wall = RoomRenderer.wall
        Self.withoutAnimation {
            stage.frame = CGRect(x: room.origin.x, y: bounds.height - room.origin.y - wall.height * scale,
                                 width: wall.width * scale, height: wall.height * scale)
            glass.frame = stage.bounds
            for (sheet, turned, layer) in sheets {
                let middle = CGPoint(x: stage.bounds.midX, y: stage.bounds.midY)
                turned.transform = CATransform3DIdentity
                let from: CGPoint, to: CGPoint
                if sheet.kind == .clouds {
                    turned.frame = stage.bounds
                    let size = CGSize(width: sheet.tile.width * 2 * scale, height: sheet.tile.height * scale)
                    layer.bounds = CGRect(origin: .zero, size: size)
                    let y = stage.bounds.height - size.height / 2
                    from = CGPoint(x: stage.bounds.width - size.width / 2, y: y)
                    to = CGPoint(x: size.width / 2, y: y)
                } else {
                    let cover = sheet.cover(wall)
                    turned.bounds = CGRect(x: 0, y: 0, width: cover.width * scale, height: cover.height * scale)
                    turned.position = middle
                    turned.transform = CATransform3DMakeRotation(sheet.angle * .pi / 180, 0, 0, 1)
                    let height = (cover.height + sheet.tile.height) * scale
                    layer.bounds = CGRect(x: 0, y: 0, width: turned.bounds.width, height: height)
                    from = CGPoint(x: turned.bounds.midX, y: height / 2)
                    to = CGPoint(x: turned.bounds.midX, y: height / 2 - sheet.tile.height * scale)
                }
                layer.position = from
                let fall = CABasicAnimation(keyPath: "position")
                fall.fromValue = NSValue(point: from)
                fall.toValue = NSValue(point: to)
                fall.duration = sheet.seconds
                fall.repeatCount = .infinity
                fall.isRemovedOnCompletion = false
                fall.preferredFrameRateRange = Self.frameRate(of: sheet.kind)
                layer.add(fall, forKey: "fall")
                if sheet.kind == .snow {
                    let sway = CABasicAnimation(keyPath: "transform.translation.x")
                    sway.fromValue = -14 * scale
                    sway.toValue = 14 * scale
                    sway.duration = 5 + Double(sheet.size)
                    sway.autoreverses = true
                    sway.repeatCount = .infinity
                    sway.isRemovedOnCompletion = false
                    sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    sway.preferredFrameRateRange = Self.frameRate(of: .snow)
                    layer.add(sway, forKey: "sway")
                }
            }
        }
    }

    private static func frameRate(of kind: WeatherSheet.Kind) -> CAFrameRateRange {
        switch kind {
        case .rain:   return CAFrameRateRange(minimum: 15, maximum: 30, preferred: 24)
        case .leaves: return CAFrameRateRange(minimum: 12, maximum: 24, preferred: 20)
        case .snow:   return CAFrameRateRange(minimum: 10, maximum: 20, preferred: 15)
        case .clouds: return CAFrameRateRange(minimum: 4, maximum: 10, preferred: 6)
        }
    }

    private static func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    // MARK: - Movement

    private var someoneIsLooking: Bool {
        guard let window else { return false }
        if movesEvenInBackground { return true }
        return window.occlusionState.contains(.visible) && NSApp.isActive && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// Stops the clock of the weather, or lets it run on from the same moment.
    private func updateMovement() {
        let wanted = look?.moves == true && !sheets.isEmpty && someoneIsLooking
        guard wanted != isMoving else { return }
        isMoving = wanted
        if wanted {
            let stopped = stage.timeOffset
            stage.speed = 1
            stage.timeOffset = 0
            stage.beginTime = 0
            stage.beginTime = stage.convertTime(CACurrentMediaTime(), from: nil) - stopped
        } else {
            let now = stage.convertTime(CACurrentMediaTime(), from: nil)
            stage.speed = 0
            stage.timeOffset = now
        }
    }
}
