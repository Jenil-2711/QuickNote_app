import Combine
import SwiftUI

private struct DaylightKey: EnvironmentKey { static let defaultValue = Daylight.day }
private struct RoomToneKey: EnvironmentKey { static let defaultValue = LightColor.white }

extension EnvironmentValues {
    /// The light coming in from outside, for the room itself.
    var daylight: LightColor {
        get { self[DaylightKey.self] }
        set { self[DaylightKey.self] = newValue }
    }

    /// What the notes, switches and panels in the room are multiplied by, so that nothing glows in
    /// a dark room. White by day.
    var roomTone: LightColor {
        get { self[RoomToneKey.self] }
        set { self[RoomToneKey.self] = newValue }
    }
}

/// Works out the light once for the whole window, so the room and everything in it always agree.
struct InRoomLight: ViewModifier {
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var choice = RoomChoice.shared
    @State private var systemIsDark = Self.isDark(NSApp.effectiveAppearance)
    @State private var now = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Every five minutes: each step of dawn and dusk is too small to notice, and the room is painted
    /// again only when the light really changed.
    private let clock = Timer.publish(every: 300, tolerance: 60, on: .main, in: .common).autoconnect()

    func body(content: Content) -> some View {
        let daylight = lighting.time.light(at: now, systemIsDark: systemIsDark)
        // Notes keep one calm tone while the lights change colour, so nothing you read flickers.
        let bulbs = lighting.lightsOn && lighting.lightsMode != .flow ? lighting.lightsLevel : 0
        let tone = Daylight.tone(in: daylight, lamp: lighting.lampOn && !desk.layout.isPutAway(.lamp) ? lighting.lampLevel : 0,
                                 bulbs: bulbs * choice.style.notesShare, bulbsColor: lighting.lightsColor)
        content
            .environment(\.daylight, daylight)
            .environment(\.roomTone, tone)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: tone)      // together with the room
            .onReceive(clock) { now = $0 }
            .onReceive(NSApp.publisher(for: \.effectiveAppearance)) { systemIsDark = Self.isDark($0) }
    }

    static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }
}

/// For windows outside the room (the leaf, search, Settings): dark when macOS is dark.
struct InSystemLight: ViewModifier {
    @State private var systemIsDark = InRoomLight.isDark(NSApp.effectiveAppearance)

    func body(content: Content) -> some View {
        content
            .environment(\.roomTone, systemIsDark ? Daylight.tone(in: Daylight.night, lamp: 0, bulbs: 0, bulbsColor: .white)
                                                  : .white)
            .onReceive(NSApp.publisher(for: \.effectiveAppearance)) { systemIsDark = InRoomLight.isDark($0) }
    }
}

/// Shades a panel with the room. A thin dark layer on top works over every kind of control.
struct DimmedPanel: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.roomTone) private var tone

    func body(content: Content) -> some View {
        content.overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Daylight.shadeColor.color.opacity(Daylight.shade(in: tone)))
                .allowsHitTesting(false)
        )
    }
}
