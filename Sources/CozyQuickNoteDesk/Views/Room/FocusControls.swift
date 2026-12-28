import SwiftUI

/// The face of the clock on the desk, over its picture. A click opens the panel.
struct FocusClockFace: View {
    /// The picture of the clock in the window.
    let frame: CGRect
    @ObservedObject var timer = FocusTimer.shared
    @ObservedObject private var lighting = RoomLighting.shared
    @Environment(\.daylight) private var daylight

    var body: some View {
        // The coloured part shrinks too slowly to see it move: a few times a minute is enough.
        TimelineView(.periodic(from: .now, by: timer.clock?.isRunning == true && !timer.isOver ? 15 : 3600)) { _ in
            let now = Date()
            Button { timer.showPanel = true } label: {
                // An overlay, because the glow is larger than the clock: it must not change the size of this
                // view, or everything on the face is moved.
                Color.clear
                    .frame(width: frame.width, height: frame.height)
                    .overlay(alignment: .topLeading) { if let clock = timer.clock { face(clock, at: now) } }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(timer.clock.map { $0.words(at: now) } ?? "Focus timer")
            .accessibilityLabel("Focus timer")
            .accessibilityValue(timer.clock.map { $0.words(at: now) } ?? "Off")
        }
        .popover(isPresented: $timer.showPanel, arrowEdge: .top) { FocusPanel() }
    }

    private func face(_ clock: FocusClock, at now: Date) -> some View {
        let radius = CGFloat(RoomLayout.clockRadius) * frame.width
        let middle = CGPoint(x: RoomLayout.clockFace.x * frame.width, y: RoomLayout.clockFace.y * frame.height)
        let tone = RoomChoice.shared.style.onDesk(in: daylight, lamp: lighting.lampOn && !DeskArrangement.shared.layout.isPutAway(.lamp) ? lighting.lampLevel : 0,
                                                  bulbs: lighting.lightsOn && lighting.lightsMode != .flow ? lighting.lightsLevel : 0, bulbsColor: lighting.lightsColor)
        let color = clock.phase == .focus ? LightColor(red: 0.49, green: 0.60, blue: 0.42) : LightColor(red: 0.45, green: 0.58, blue: 0.68)
        return ZStack {
            if clock.isOver(at: now) {
                // The time is up: a still, soft glow until you come back.
                Circle()
                    .fill(RadialGradient(colors: [LightColor.lampGlow.color.opacity(0.55), LightColor.lampGlow.color.opacity(0)],
                                         center: .center, startRadius: radius * 0.4, endRadius: radius * 2))
                    .frame(width: radius * 4, height: radius * 4)
            } else {
                Wedge(share: clock.share(at: now))
                    .fill(color.lit(by: tone).color.opacity(clock.isPaused ? 0.45 : 1))
                    .frame(width: radius * 1.74, height: radius * 1.74)
            }
            Circle().fill(LightColor(red: 0.33, green: 0.24, blue: 0.16).lit(by: tone).color).frame(width: radius * 0.18, height: radius * 0.18)
        }
        .frame(width: radius * 4, height: radius * 4)
        .offset(x: middle.x - radius * 2, y: middle.y - radius * 2)
        .allowsHitTesting(false)
    }
}

/// From twelve o'clock to the right, as far as time is left.
private struct Wedge: Shape {
    var share: Double

    func path(in rect: CGRect) -> Path {
        if share >= 1 { return Path(ellipseIn: rect) }
        var path = Path()
        let middle = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: middle)
        path.addArc(center: middle, radius: rect.width / 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * max(share, 0)), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// Start, pause and stop, and how long a round and a break take.
struct FocusPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Focus timer").font(Theme.serif(17)).foregroundColor(Theme.ink)
            FocusChoices()
        }
        .padding(18)
        .frame(width: 300)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
    }
}

/// What can be done with it, in the panel and in Settings.
struct FocusChoices: View {
    @ObservedObject private var timer = FocusTimer.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let clock = timer.clock {
                running(clock)
            } else {
                lengths
                Button("Start") { timer.start(.focus) }.buttonStyle(CozyButtonStyle(kind: .primary)).frame(maxWidth: .infinity)
            }

            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)

            Stepper("Break: \(timer.breakMinutes) min", value: $timer.breakMinutes, in: FocusTimer.breakRange)
            toggle("Soft sound at the end", $timer.soundOn)
            toggle("Silent notification in other apps", $timer.notifies)
            if timer.roundsToday > 0 {
                Text(timer.roundsToday == 1 ? "1 round today" : "\(timer.roundsToday) rounds today")
                    .font(Theme.hand(14)).foregroundColor(Theme.ink.opacity(0.9))
            }
        }
        .font(Theme.serif(13, weight: .regular))
        .foregroundColor(Theme.ink)
        .onChange(of: timer.notifies) { if $0 { Task { _ = await SystemReminders.shared.prepare() } } }
    }

    private var lengths: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ForEach(FocusTimer.presets, id: \.self) { minutes in
                    Button { timer.focusMinutes = minutes } label: {
                        Text("\(minutes)").font(Theme.serif(14)).frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(timer.focusMinutes == minutes ? Theme.beige : Theme.cream))
                            .overlay(RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Theme.walnut.opacity(timer.focusMinutes == minutes ? 0.8 : 0.3), lineWidth: timer.focusMinutes == minutes ? 2 : 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(minutes) minutes")
                    .accessibilityAddTraits(timer.focusMinutes == minutes ? .isSelected : [])
                }
            }
            Stepper("Focus: \(timer.focusMinutes) min", value: $timer.focusMinutes, in: FocusTimer.focusRange)
        }
    }

    private func running(_ clock: FocusClock) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = Date()
            VStack(spacing: 12) {
                Text(clock.phase == .focus ? "Focus" : "Break").font(Theme.hand(15))
                if clock.isOver(at: now) {
                    Text(clock.words(at: now)).font(Theme.serif(18))
                    HStack(spacing: 10) {
                        if clock.phase == .focus {
                            button("Start the break", .primary) { timer.start(.rest) }
                            button("Another round", .plain) { timer.start(.focus) }
                        } else {
                            button("Another round", .primary) { timer.start(.focus) }
                        }
                    }
                    button("Finish for now", .plain) { timer.stop() }
                } else {
                    Text(Self.digits(clock.remaining(at: now))).font(Theme.serif(30)).monospacedDigit()
                    if clock.isPaused { Text("Paused").font(Theme.hand(14)) }
                    HStack(spacing: 10) {
                        button(clock.isPaused ? "Go on" : "Pause", .primary) { timer.togglePause() }
                        button("Stop", .plain) { timer.stop() }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private static func digits(_ left: TimeInterval) -> String {
        let seconds = Int(left.rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func button(_ title: String, _ kind: CozyButtonStyle.Kind, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(CozyButtonStyle(kind: kind))
    }

    private func toggle(_ text: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(text).frame(maxWidth: .infinity, alignment: .leading) }.toggleStyle(.switch).tint(Theme.sage)
    }
}
