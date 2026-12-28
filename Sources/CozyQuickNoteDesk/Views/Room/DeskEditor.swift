import SwiftUI

/// Your arrangement of the desk, remembered between launches, and whether you are changing it.
@MainActor
final class DeskArrangement: ObservableObject {
    static let shared = DeskArrangement()

    enum Mode {
        case off
        case editing
        /// Just finished: the pieces stay for a moment, until the room is painted with them.
        case settling
    }

    @Published private(set) var layout: DeskLayout {
        didSet { if layout != oldValue, let data = try? JSONEncoder().encode(layout) { defaults.set(data, forKey: Self.key(style, room)) } }
    }
    @Published private(set) var mode = Mode.off
    var isEditing: Bool { mode == .editing }

    /// Each room has its own arrangement, one for each look; the first one keeps the name from when it was the only one.
    private static func key(_ style: RoomStyle, _ room: UUID) -> String { RoomKeys.key(style == .study ? "room.desk" : "room.desk.\(style.rawValue)", room) }
    private var style: RoomStyle
    private var room: UUID
    private let defaults: UserDefaults
    private var before = DeskLayout.standard

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let room = RoomKeys.shown(in: defaults), style = RoomChoice.saved(in: defaults, for: room)
        (self.room, self.style) = (room, style)
        layout = Self.saved(style, room, defaults)
    }

    private static func saved(_ style: RoomStyle, _ room: UUID, _ defaults: UserDefaults) -> DeskLayout {
        defaults.data(forKey: key(style, room)).flatMap { try? JSONDecoder().decode(DeskLayout.self, from: $0) } ?? .standard
    }

    /// You go to another room, or this one gets another look. What you were moving stays where it is now.
    func enter(_ room: UUID, _ style: RoomStyle) {
        mode = .off
        (self.room, self.style) = (room, style)
        layout = Self.saved(style, room, defaults)
    }

    func begin() {
        guard mode != .editing, !NotesLock.shared.isLocked else { return }
        before = layout
        mode = .editing
    }

    func finish() {
        guard mode == .editing else { return }
        mode = .settling
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            if self.mode == .settling { self.mode = .off }
        }
    }

    /// Back to how it was when you began.
    func cancel() {
        guard mode == .editing else { return }
        layout = before
        finish()
    }

    /// The window has closed: nothing left to settle.
    func stop() { mode = .off }

    func move(_ item: DeskItem, dx: CGFloat, dy: CGFloat) { layout.move(item, dx: dx, dy: dy) }
    func putAway(_ item: DeskItem) { layout.putAway(item) }
    func bringBack(_ item: DeskItem) { layout.bringBack(item) }
    func reset() { layout = .standard }

    /// With the cushion, if there is a kitten to lie on it.
    var shown: DeskLayout {
        var all = layout
        all.cushion = CatCompanion.shared.cat?.cushion
        return all
    }
}

extension DeskItem {
    var label: String {
        switch self {
        case .lamp: return "Lamp"
        case .pencils: return "Pencils"
        case .mug: return "Mug"
        case .books: return "Books"
        case .notebook: return "Notebook"
        case .pen: return "Pen"
        case .remote: return "Light remote"
        case .clock: return "Focus timer"
        case .plant: return "Plant"
        case .cushion: return "Cushion"
        }
    }
}

/// While you arrange the desk, its things are separate pieces that can be dragged and put away.
struct DeskPieces: View {
    let room: RoomGeometry
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var companion = CatCompanion.shared
    @ObservedObject private var choice = RoomChoice.shared
    @Environment(\.daylight) private var daylight

    var body: some View {
        let style = choice.style
        let tone = Daylight.onDesk(in: style.daylight(daylight), lamp: lighting.lampOn && !desk.layout.isPutAway(.lamp) ? lighting.lampLevel : 0,
                                   bulbs: lighting.lightsOn ? lighting.lightsLevel * style.lightsShare : 0, bulbsColor: style.lights(lighting.lightsColor))
            .lit(by: LightColor(red: style.exposure, green: style.exposure, blue: style.exposure))
        ZStack(alignment: .topLeading) {
            ForEach(desk.shown.visible, id: \.item) { entry in
                DeskPiece(item: entry.item, frame: room.rect(entry.frame), room: room, isEditing: desk.isEditing)
                    .colorMultiply(entry.item == .cushion ? (companion.cat?.cushion ?? .pink).light.lit(by: tone).color : tone.color)
            }
        }
        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
        .allowsHitTesting(desk.isEditing)
    }
}

private struct DeskPiece: View {
    let item: DeskItem
    let frame: CGRect
    let room: RoomGeometry
    let isEditing: Bool

    @State private var drag: CGSize = .zero
    @State private var isHovering = false

    var body: some View {
        Group {
            if let image = RoomChoice.shared.image("item_\(item.rawValue)", RoomSeason.shared.current) {
                // Taller in some seasons, but with the same foot.
                Image(nsImage: image).resizable()
                    .frame(width: frame.width, height: frame.width * image.size.height / max(1, image.size.width))
                    .frame(height: frame.height, alignment: .bottom)
            } else {
                Color.clear
            }
        }
        .frame(width: frame.width, height: frame.height)
        .overlay {
            if isEditing {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(LightColor.selection.color.opacity(isHovering ? 1 : 0.55), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2, coordinateSpace: .global)
                .onChanged { drag = $0.translation }
                .onEnded { value in
                    move(value.translation.width, value.translation.height)
                    drag = .zero
                }
        )
        .overlay(alignment: .topTrailing) {
            if isEditing {
                Button { DeskArrangement.shared.putAway(item) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Theme.cream)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Theme.terracotta))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: 7, y: -7)
                .help("Put away: \(item.label)")
                .accessibilityLabel("Put away the \(item.label.lowercased())")
            }
        }
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(item.label)
        .accessibilityAction(named: "Move left") { move(-30, 0) }
        .accessibilityAction(named: "Move right") { move(30, 0) }
        .accessibilityAction(named: "Move back") { move(0, -15) }
        .accessibilityAction(named: "Move to the front") { move(0, 15) }
        .offset(x: frame.minX + drag.width, y: frame.minY + drag.height)
    }

    private func move(_ x: CGFloat, _ y: CGFloat) {
        let whole = room.rect(CGRect(x: 0, y: 0, width: 1, height: 1))
        DeskArrangement.shared.move(item, dx: x / whole.width, dy: y / whole.height)
    }
}

/// What the wooden bar at the top shows while you arrange the desk: the things you put away, and how to finish.
struct DeskEditControls: View {
    @ObservedObject private var desk = DeskArrangement.shared

    var body: some View {
        HStack(spacing: 14) {
            Text(desk.shown.away.isEmpty ? "Drag things on the desk, or put them away with ✕" : "Put away, click to bring back:")
                .font(Theme.serif(13))
                .foregroundColor(Theme.cream)
                .lineLimit(1)

            HStack(spacing: 6) {
                ForEach(desk.shown.away, id: \.self) { item in
                    Button { desk.bringBack(item) } label: {
                        Group {
                            if let image = RoomChoice.shared.image("item_\(item.rawValue)") {
                                Image(nsImage: image).resizable().scaledToFit()
                            } else {
                                Text(item.label).font(Theme.serif(11)).foregroundColor(Theme.ink)
                            }
                        }
                        .frame(width: 34, height: 28)
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.cream))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Bring back: \(item.label)")
                    .accessibilityLabel("Bring back the \(item.label.lowercased())")
                }
            }

            Spacer(minLength: 0)

            Button("Reset") { desk.reset() }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .disabled(desk.layout == .standard)
                .opacity(desk.layout == .standard ? 0.5 : 1)
                .help("Put everything back to its first place")
            Button("Cancel") { desk.cancel() }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("Undo the changes you made just now")
            Button("Done") { desk.finish() }
                .buttonStyle(CozyButtonStyle(kind: .primary))
                .help("Keep this arrangement (Esc)")
        }
    }
}
