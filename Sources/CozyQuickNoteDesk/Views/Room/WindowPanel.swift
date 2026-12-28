import SwiftUI

/// The panel for what is behind the board: a wall or a window, the weather, the light and the candle.
struct WindowPanel: View {
    var body: some View {
        WindowChoices()
            .padding(18)
            .frame(width: 420)
            .background(PaperSurface())
            .modifier(DimmedPanel(cornerRadius: 0))
    }
}

/// What can be chosen for it, in the panel and in Settings.
struct WindowChoices: View {
    /// Settings has the light in another place.
    var hasLight = true
    @ObservedObject private var scene = RoomWindow.shared
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var season = RoomSeason.shared
    @ObservedObject private var choice = RoomChoice.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            title("Walls")
            choices(WindowView.walls)
            if scene.view == .hexagons { small("The light behind the panels follows the LED switch and the light remote.") }
            title("Window views")
            choices(WindowView.windows)

            line

            title("Weather")
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Weather.allCases) { weather in
                    tile(weather.label, weather.icon, isChosen: scene.weather == weather) { scene.weather = weather }
                }
            }
            .disabled(!scene.hasWindow)
            .opacity(scene.hasWindow ? 1 : 0.45)
            toggle("The weather moves", $scene.weatherMoves)
                .disabled(reduceMotion || !scene.hasWindow)
            if reduceMotion { small("It stays still because Reduce Motion is on in System Settings.") }

            line

            if hasLight {
                Picker("Light", selection: $lighting.time) {
                    ForEach(RoomTime.allCases) { Text($0.label).tag($0) }
                }
            }
            toggle("Seasons in the room", $season.isOn)
            Picker("Season", selection: $season.choice) {
                Text("Follow the calendar (\(season.outside.label.lowercased()))").tag(Season?.none)
                Divider()
                ForEach(Season.allCases) { Label($0.label, systemImage: $0.icon).tag(Season?.some($0)) }
            }
            .disabled(!season.isOn)
            if !choice.style.hasSeasons { small("This room has no ivy, so it looks the same all year.") }
            toggle("Candle in the lantern", $scene.candleOn)

            if let problem = scene.problem {
                Text(problem).font(Theme.hand(13)).foregroundColor(Theme.terracotta).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(Theme.serif(13, weight: .regular))
        .foregroundColor(Theme.ink)
    }

    @ViewBuilder private func choices(_ views: [WindowView]) -> some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(views) { view in
                tile(view.label(in: choice.style), view.icon, isChosen: scene.view == view) { scene.choose(view) }
            }
        }
        if let own = views.first(where: \.isOwn), scene.view == own {
            Button("Another picture…") { scene.choosePicture(for: own) }.buttonStyle(CozyButtonStyle(kind: .plain))
        }
    }

    private var line: some View {
        Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)
    }

    private func title(_ text: String) -> some View {
        Text(text).font(Theme.serif(16))
    }

    private func small(_ text: String) -> some View {
        Text(text).font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
    }

    private func toggle(_ text: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(text).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch)
            .tint(Theme.sage)
    }

    private func tile(_ label: String, _ icon: String, isChosen: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 15)).frame(height: 18).accessibilityHidden(true)
                Text(label).font(Theme.serif(12, weight: .regular)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(isChosen ? Theme.beige : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.walnut.opacity(isChosen ? 0.8 : 0.3), lineWidth: isChosen ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
