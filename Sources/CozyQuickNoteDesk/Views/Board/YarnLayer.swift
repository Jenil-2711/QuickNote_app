import SwiftUI

/// What the mouse does with yarn. Only the yarn itself watches this, so that the notes are not drawn again
/// with every movement.
@MainActor
final class YarnBasket: ObservableObject {
    static let shared = YarnBasket()

    struct Pull: Equatable {
        let from: Yarn.End
        var place: CGPoint
        /// Where it would be tied if you let go now.
        var target: Yarn.End?
    }

    /// The wool of all strings.
    @Published var wool: Wool { didSet { defaults.set(wool.rawValue, forKey: "yarn.wool") } }
    @Published private(set) var pull: Pull?
    /// The note whose points are shown, and the string that can be taken off.
    @Published private(set) var note: UUID?
    @Published private(set) var yarn: UUID?
    /// A note that is being dragged by itself.
    @Published var dragged: (note: UUID, by: CGSize)?

    /// How close to a point is close enough.
    static let reach: CGFloat = 28
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        wool = Wool(rawValue: defaults.string(forKey: "yarn.wool") ?? "") ?? .red
    }

    /// The mouse moves over the board without a button pressed; nil when it has left.
    func hover(_ place: CGPoint?, over shapes: [NoteShape], _ curves: [(id: UUID, curve: YarnCurve)]) {
        if pull != nil { pull = nil }
        guard let place else { return leave() }
        let under = shapes.filter { $0.contains(place, margin: 12) }.max { $0.depth < $1.depth }?.id
        if under != note { note = under }
        // The button on a string is wider than the string.
        var near: UUID?
        var least: CGFloat = 8
        for (id, curve) in curves {
            let button = hypot(place.x - curve.middle.x, place.y - curve.middle.y) - 9
            let distance = min(curve.distance(to: place), button)
            if distance < least { (near, least) = (id, distance) }
        }
        if near != yarn { yarn = near }
    }

    func leave() {
        if note != nil { note = nil }
        if yarn != nil { yarn = nil }
        if pull != nil { pull = nil }
    }

    func pull(from end: Yarn.End, to place: CGPoint, over shapes: [NoteShape]) {
        if yarn != nil { yarn = nil }
        pull = Pull(from: end, place: place, target: NoteShape.end(near: place, in: shapes, except: end.note, within: Self.reach))
    }

    /// Tied when it was let go at a point; otherwise the yarn is gone.
    func letGo() {
        if let pull, let target = pull.target { NoteManager.shared.tie(pull.from, to: target) }
        pull = nil
    }
}

/// Tells where the mouse is, and never takes a click: it lies behind everything, and says so itself.
/// (SwiftUI's own way of following the mouse made the whole room behind the board deaf to clicks.)
struct MouseWatcher: NSViewRepresentable {
    /// Nil when the mouse has left.
    let onMove: (CGPoint?) -> Void

    func makeNSView(context: Context) -> MouseWatcherView {
        let view = MouseWatcherView()
        view.onMove = onMove
        return view
    }

    func updateNSView(_ view: MouseWatcherView, context: Context) { view.onMove = onMove }
}

final class MouseWatcherView: NSView {
    var onMove: (CGPoint?) -> Void = { _ in }

    override var isFlipped: Bool { true }                       // as in SwiftUI, y runs downward
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    override func mouseMoved(with event: NSEvent) { onMove(convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) { onMove(nil) }
}

/// The yarn between the notes, and the points on the note under the mouse.
struct YarnLayer: View {
    let shapes: [NoteShape]
    let yarns: [Yarn]
    let thickness: CGFloat
    /// The board rests, or its things cannot be used now.
    let isStill: Bool

    @ObservedObject private var basket = YarnBasket.shared
    @ObservedObject private var selection = BoardSelection.shared
    @Environment(\.roomTone) private var tone

    var body: some View {
        let shapes = shapesNow
        ZStack(alignment: .topLeading) {
            ForEach(yarns) { yarn in
                if let curve = Self.curve(yarn, in: shapes, thickness) {
                    YarnPicture(from: curve.from, to: curve.to, thickness: thickness, wool: basket.wool)
                }
            }
            if !isStill {
                if let pull = basket.pull, let start = Self.point(pull.from, in: shapes) {
                    YarnPicture(from: start, to: pull.target.flatMap { Self.point($0, in: shapes) } ?? pull.place, thickness: thickness,
                                wool: basket.wool, isLoose: pull.target == nil)
                }
                points(shapes)
                removeButton(shapes)
            }
        }
        .colorMultiply(tone.color)
        .onChange(of: isStill) { if $0 { basket.leave() } }
    }

    /// With notes that are being dragged where they are now.
    private var shapesNow: [NoteShape] {
        let group = selection.drag
        guard group != .zero || basket.dragged != nil else { return shapes }
        return shapes.map { shape in
            var moved = shape
            let by = group != .zero && selection.contains(shape.id) ? group : basket.dragged?.note == shape.id ? basket.dragged?.by ?? .zero : .zero
            moved.middle = CGPoint(x: shape.middle.x + by.width, y: shape.middle.y + by.height)
            return moved
        }
    }

    private static func point(_ end: Yarn.End, in shapes: [NoteShape]) -> CGPoint? {
        shapes.first { $0.id == end.note }?.point(end.side)
    }

    static func curve(_ yarn: Yarn, in shapes: [NoteShape], _ thickness: CGFloat) -> YarnCurve? {
        guard let from = point(yarn.from, in: shapes), let to = point(yarn.to, in: shapes) else { return nil }
        return YarnCurve(from: from, to: to, thickness: thickness)
    }

    /// Points on the note under the mouse; while you pull, also on the notes nearby.
    @ViewBuilder
    private func points(_ shapes: [NoteShape]) -> some View {
        if basket.dragged == nil && selection.drag == .zero {
            ForEach(shapes.filter(showsPoints), id: \.id) { shape in
                ForEach(NoteSide.allCases, id: \.self) { side in
                    let end = Yarn.End(note: shape.id, side: side)
                    YarnPoint(side: side, isTarget: basket.pull?.target == end)
                        .gesture(
                            DragGesture(minimumDistance: 2, coordinateSpace: .named("board"))
                                .onChanged { basket.pull(from: end, to: $0.location, over: shapes) }
                                .onEnded { _ in basket.letGo() }
                        )
                        .position(shape.point(side))
                }
            }
        }
    }

    private func showsPoints(_ shape: NoteShape) -> Bool {
        guard let pull = basket.pull else { return basket.note == shape.id }
        // The first point stays, because the pull began there.
        return pull.from.note == shape.id || pull.target?.note == shape.id || shape.contains(pull.place, margin: 60)
    }

    @ViewBuilder
    private func removeButton(_ shapes: [NoteShape]) -> some View {
        if basket.pull == nil, basket.dragged == nil, let yarn = yarns.first(where: { $0.id == basket.yarn }),
           let curve = Self.curve(yarn, in: shapes, thickness) {
            Button { NoteManager.shared.untie(yarn.id) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Theme.cream)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Theme.walnut))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .contextMenu { WoolItems() }
            .help("Take the yarn off")
            .accessibilityLabel("Take the yarn off")
            .position(curve.middle)
        }
    }
}

/// One of the four points of a note.
private struct YarnPoint: View {
    let side: NoteSide
    let isTarget: Bool
    @State private var isHovering = false

    var body: some View {
        let isBright = isTarget || isHovering
        Circle()
            .fill(isBright ? Color(red: 1.0, green: 0.84, blue: 0.35) : Color(red: 1.0, green: 0.98, blue: 0.93).opacity(0.9))
            .overlay(Circle().strokeBorder(Theme.ink.opacity(0.75), lineWidth: 1.5))
            .frame(width: isBright ? 16 : 10, height: isBright ? 16 : 10)
            .offset(x: side.gripShift.width / 2, y: side.gripShift.height / 2)
            .frame(width: 40, height: 40)
            .contentShape(Circle().inset(by: 20 - NoteSide.grip).offset(side.gripShift))
            .onHover { isHovering = $0 }
            .help("Hold and pull to tie a string of yarn to another note")
            .accessibilityHidden(true)
    }
}

/// "Yarn" with the two kinds of wool.
struct WoolItems: View {
    @ObservedObject private var basket = YarnBasket.shared

    var body: some View {
        Picker("Yarn", selection: $basket.wool) {
            ForEach(Wool.allCases) { Text($0.label).tag($0) }
        }
    }
}

/// A twisted string of wool with its shadow, held by a brass tack at each end. It never moves by itself; when
/// the notes glide to other places, its ends glide along.
struct YarnPicture: View, Animatable {
    var from: CGPoint
    var to: CGPoint
    let thickness: CGFloat
    let wool: Wool
    /// The far end is still in your hand.
    var isLoose = false

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(from.x, from.y), AnimatablePair(to.x, to.y)) }
        set {
            from = CGPoint(x: newValue.first.first, y: newValue.first.second)
            to = CGPoint(x: newValue.second.first, y: newValue.second.second)
        }
    }

    var body: some View {
        let curve = YarnCurve(from: from, to: to, thickness: thickness), box = curve.bounds
        Canvas { context, _ in
            context.translateBy(x: -box.minX, y: -box.minY)
            draw(curve, in: context)
        }
        .frame(width: box.width, height: box.height)
        .offset(x: box.minX, y: box.minY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ curve: YarnCurve, in context: GraphicsContext) {
        let w = curve.thickness
        var line = Path()
        line.move(to: curve.from)
        line.addQuadCurve(to: curve.to, control: curve.control)

        context.drawLayer { shadow in
            shadow.addFilter(.blur(radius: w * 0.4))
            shadow.translateBy(x: w * 0.4, y: w)
            shadow.stroke(line, with: .color(.black.opacity(0.42)), style: StrokeStyle(lineWidth: w, lineCap: .round))
        }
        context.stroke(line, with: .color(shade(0.62)), style: StrokeStyle(lineWidth: w, lineCap: .round))
        context.stroke(line, with: .color(shade(0.95)), style: StrokeStyle(lineWidth: w * 0.74, lineCap: .round))

        // The twist: short light and dark strokes across the string.
        var light = Path(), dark = Path()
        let dots = curve.points(every: w * 0.75), reach = w * 0.45
        for (a, b) in zip(dots, dots.dropFirst()) {
            let along = atan2(b.y - a.y, b.x - a.x), across = along + 1.05
            let step = CGSize(width: cos(across) * reach, height: sin(across) * reach)
            light.move(to: CGPoint(x: a.x - step.width, y: a.y - step.height))
            light.addLine(to: CGPoint(x: a.x + step.width, y: a.y + step.height))
            let next = CGPoint(x: a.x + cos(along) * w * 0.29, y: a.y + sin(along) * w * 0.29)
            dark.move(to: CGPoint(x: next.x - step.width, y: next.y - step.height))
            dark.addLine(to: CGPoint(x: next.x + step.width, y: next.y + step.height))
        }
        context.stroke(light, with: .color(shade(1.28)), lineWidth: w * 0.24)
        context.stroke(dark, with: .color(shade(0.68)), lineWidth: w * 0.17)

        for end in isLoose ? [curve.from] : [curve.from, curve.to] { tack(at: end, size: w * 1.15, in: context) }
    }

    private func tack(at middle: CGPoint, size: CGFloat, in context: GraphicsContext) {
        func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
            context.fill(Path(ellipseIn: CGRect(x: middle.x + x * size - radius * size, y: middle.y + y * size - radius * size,
                                                width: 2 * radius * size, height: 2 * radius * size)), with: .color(color))
        }
        circle(0.18, 0.36, 1, .black.opacity(0.35))
        circle(0, 0, 1, Color(red: 0.59, green: 0.44, blue: 0.23))
        circle(-0.12, -0.17, 0.75, Color(red: 0.84, green: 0.67, blue: 0.38))
        circle(-0.3, -0.37, 0.27, Color(red: 0.99, green: 0.91, blue: 0.73))
    }

    private func shade(_ amount: Double) -> Color {
        let c = wool.light
        return Color(red: min(1, c.red * amount), green: min(1, c.green * amount), blue: min(1, c.blue * amount))
    }
}
