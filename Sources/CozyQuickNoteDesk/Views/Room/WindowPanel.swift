import SwiftUI

/// The panel for what is behind the board: the wall or a window, the weather, the light and the candle.
struct WindowPanel: View {
    @ObservedObject private var scene = RoomWindow.shared
    @ObservedObject private var lighting = RoomLighting.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            title("Behind the board")
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(WindowView.allCases) { view in
                    tile(view.label, view.icon, isChosen: scene.view == view) { scene.choose(view) }
                }
            }
            if scene.picture != nil {
                Button("Another picture…") { scene.choosePicture() }.buttonStyle(CozyButtonStyle(kind: .plain))
            }

            line

            title("Weather")
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Weather.allCases) { weather in
                    tile(weather.label, weather.icon, isChosen: scene.weather == weather) { scene.weather = weather }
                }
            }
            .disabled(scene.view == .wall)
            .opacity(scene.view == .wall ? 0.45 : 1)
            toggle("The weather moves", $scene.weatherMoves)
                .disabled(reduceMotion || scene.view == .wall)
            if reduceMotion { small("It stays still because Reduce Motion is on in System Settings.") }

            line

            Picker("Light", selection: $lighting.time) {
                ForEach(RoomTime.allCases) { Text($0.label).tag($0) }
            }
            toggle("Candle in the lantern", $scene.candleOn)

            if let problem = scene.problem {
                Text(problem).font(Theme.hand(13)).foregroundColor(Theme.terracotta).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(Theme.serif(13, weight: .regular))
        .foregroundColor(Theme.ink)
        .padding(18)
        .frame(width: 340)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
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
