import SwiftUI

/// The things in the room you can click: the desk lamp, the switchboard on the wall and the remote
/// on the desk. They sit exactly over their pictures.
struct RoomControls: View {
    let room: RoomGeometry
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var companion = CatCompanion.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            if !desk.layout.isPutAway(.lamp) {
                place(desk.layout.frame(of: .lamp)) {
                    Button { lighting.lampOn.toggle() } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        ForEach([1.0, 0.75, 0.5, 0.25], id: \.self) { level in
                            Button("\(Int(level * 100))% bright") {
                                lighting.lampLevel = level
                                lighting.lampOn = true
                            }
                        }
                    }
                    .help(lighting.lampOn ? "Switch the lamp off (right-click to dim)" : "Switch the lamp on")
                    .accessibilityLabel("Desk lamp")
                    .accessibilityValue(lighting.lampOn ? "On" : "Off")
                }
            }

            // Its face is drawn live, so not while the clock is a loose piece that can be dragged.
            if !desk.layout.isPutAway(.clock) && desk.mode == .off {
                place(desk.layout.frame(of: .clock)) { FocusClockFace(frame: room.rect(desk.layout.frame(of: .clock))) }
            }

            // With the remote put away, its panel (Room menu) opens from the switches.
            place(companion.cat == nil ? RoomLayout.switchboard : CatPlace.part(CatPlace.switches)) {
                Switchboard()
                    .popover(isPresented: Binding(get: { lighting.showRemote && desk.layout.isPutAway(.remote) },
                                                  set: { lighting.showRemote = $0 }), arrowEdge: .trailing) { LightRemote() }
            }

            if !desk.layout.isPutAway(.remote) {
                place(desk.layout.frame(of: .remote)) {
                    Button { lighting.showRemote = true } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Open the light remote")
                    .accessibilityLabel("Light remote")
                    .popover(isPresented: $lighting.showRemote, arrowEdge: .top) { LightRemote() }
                }
            }
        }
        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
    }

    /// Placed with .offset, so each control catches clicks only in its own area.
    private func place<Control: View>(_ area: CGRect, @ViewBuilder _ control: () -> Control) -> some View {
        let frame = room.rect(area)
        return control()
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
    }
}

/// A plate on the wall with one switch for the lamp and one for the string of lights.
struct Switchboard: View {
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var choice = RoomChoice.shared
    @Environment(\.roomTone) private var tone

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: geo.size.width * 0.08) {
                rocker("Lamp", isOn: $lighting.lampOn, size: geo.size)
                rocker("LED", isOn: $lighting.lightsOn, size: geo.size)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(RoundedRectangle(cornerRadius: 6).fill(isDark ? Color(white: 0.30) : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.walnut.opacity(0.45), lineWidth: 1))
            .colorMultiply(tone.color)
            .shadow(color: .black.opacity(0.4), radius: 3, x: 1, y: 3)
        }
    }

    /// A dark plate on the dark wall.
    private var isDark: Bool { choice.style.hasDarkWall }

    private func rocker(_ title: String, isOn: Binding<Bool>, size: CGSize) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            VStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(LinearGradient(colors: isOn.wrappedValue ? [Theme.beige, .white] : [.white, Theme.beige],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.walnut.opacity(0.5), lineWidth: 1))
                    .overlay(alignment: isOn.wrappedValue ? .top : .bottom) {
                        Circle()
                            .fill(isOn.wrappedValue ? Theme.sage : Theme.walnut.opacity(0.35))
                            .frame(width: 4, height: 4)
                            .padding(4)
                    }
                    .frame(width: size.width * 0.24, height: size.height * 0.56)
                Text(title)
                    .font(Theme.serif(max(8, size.height * 0.17)))
                    .foregroundColor(isDark ? Theme.cream : Theme.ink)
                    .lineLimit(1)
                    .fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(title): \(isOn.wrappedValue ? "on" : "off")")
        .accessibilityLabel(title == "LED" ? choice.style.lightsName : "Desk lamp")
        .accessibilityValue(isOn.wrappedValue ? "On" : "Off")
    }
}

/// The remote's panel: brightness, colour, mode and speed, and how light the room is.
struct LightRemote: View {
    var body: some View {
        LightChoices()
            .padding(18)
            .frame(width: 310)
            .background(PaperSurface())
            .modifier(DimmedPanel(cornerRadius: 0))
    }
}

/// What can be chosen for the light, on the remote and in Settings.
struct LightChoices: View {
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var choice = RoomChoice.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header("Desk lamp", isOn: $lighting.lampOn)
            level("Lamp brightness", $lighting.lampLevel).disabled(!lighting.lampOn)

            line

            header(choice.style.lightsName, isOn: $lighting.lightsOn)
            Group {
                level("Lights brightness", $lighting.lightsLevel)
                colors.disabled(lighting.lightsMode == .flow)
                    .opacity(lighting.lightsMode == .flow ? 0.4 : 1)

                Picker("Mode", selection: mode) {
                    ForEach(choice.style.modes) { Text($0.label).tag($0) }
                }
                HStack {
                    Text("Slow")
                    Slider(value: $lighting.lightsSpeed, in: 0...1).accessibilityLabel("Speed")
                    Text("Quick")
                }
                .disabled(!choice.style.mode(lighting.lightsMode).usesSpeed)
                if reduceMotion {
                    Text("The lights stay still because Reduce Motion is on in System Settings.")
                        .font(Theme.hand(13))
                        .foregroundColor(Theme.ink.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .disabled(!lighting.lightsOn)

            line

            Picker("Room", selection: $lighting.time) {
                ForEach(RoomTime.allCases) { Text($0.label).tag($0) }
            }
        }
        .font(Theme.serif(13, weight: .regular))
        .foregroundColor(Theme.ink)
    }

    /// What you chose for the bulbs is kept for when you come back to them.
    private var mode: Binding<LightMode> {
        Binding(get: { choice.style.mode(lighting.lightsMode) }, set: { lighting.lightsMode = $0 })
    }

    private var line: some View {
        Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)
    }

    private func header(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title).font(Theme.serif(16)).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .tint(Theme.sage)
    }

    private func level(_ title: String, _ value: Binding<Double>) -> some View {
        HStack {
            Image(systemName: "sun.min").accessibilityHidden(true)
            Slider(value: value, in: RoomLighting.levels).accessibilityLabel(title)
            Image(systemName: "sun.max").accessibilityHidden(true)
        }
    }

    private var colors: some View {
        HStack(spacing: 7) {
            ForEach(LightColor.presets, id: \.name) { preset in
                let chosen = lighting.lightsColor == preset.color
                Button { lighting.lightsColor = preset.color } label: {
                    Circle()
                        .fill(preset.color.color)
                        .overlay(Circle().strokeBorder(Theme.walnut.opacity(chosen ? 0.9 : 0.3), lineWidth: chosen ? 2.5 : 1))
                        .frame(width: 20, height: 20)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(preset.name)
                .accessibilityLabel(preset.name)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
            ColorPicker("Any colour", selection: customColor, supportsOpacity: false)
                .labelsHidden()
                .help("Any colour")
        }
    }

    private var customColor: Binding<Color> {
        Binding(
            get: { lighting.lightsColor.color },
            set: { picked in
                guard let rgb = NSColor(picked).usingColorSpace(.sRGB) else { return }
                lighting.lightsColor = LightColor(red: Double(rgb.redComponent), green: Double(rgb.greenComponent),
                                                  blue: Double(rgb.blueComponent))
            }
        )
    }
}
