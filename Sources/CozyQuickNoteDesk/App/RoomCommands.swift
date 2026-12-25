import SwiftUI

/// The Room menu: every light switch, for the keyboard.
struct RoomCommands: Commands {
    var body: some Commands {
        CommandMenu("Room") {
            Button("Lamp On or Off") { RoomLighting.shared.lampOn.toggle() }
                .keyboardShortcut("l", modifiers: .command)
            Button("Lights On or Off") { RoomLighting.shared.lightsOn.toggle() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            Button("Light Remote…") {
                AppNavigation.shared.tab = .board
                MainWindowController.shared.show()
                RoomLighting.shared.showRemote = true
            }
            .keyboardShortcut("l", modifiers: [.command, .option])

            EditRoomItems()
            Button("Lift or Lower the Board") {
                let navigation = AppNavigation.shared
                if navigation.isBoardLifted && navigation.tab == .board {
                    navigation.restBoard()
                } else {
                    navigation.tab = .board
                    MainWindowController.shared.show()
                    navigation.liftBoard()
                }
            }
            .keyboardShortcut("b", modifiers: [.command, .option])

            Divider()

            Menu("Behind the Board") {
                Section("Walls") {
                    ForEach(WindowView.walls) { view in Button(view.label) { RoomWindow.shared.choose(view) } }
                }
                Section("Window Views") {
                    ForEach(WindowView.windows) { view in Button(view.label) { RoomWindow.shared.choose(view) } }
                }
            }
            Menu("Weather") {
                ForEach(Weather.allCases) { weather in
                    Button(weather.label) { RoomWindow.shared.weather = weather }
                }
            }
            Button("Candle On or Off") { RoomWindow.shared.candleOn.toggle() }

            Divider()

            Button("Play or Pause Sound") { AmbientPlayer.shared.toggle() }
                .keyboardShortcut("p", modifiers: [.command, .option])
            Menu("Sound") {
                ForEach(AmbientSound.allCases) { sound in
                    Button(sound.label) { AmbientPlayer.shared.choose(sound) }
                }
            }
            Button("Next Song") { AmbientPlayer.shared.nextSong() }
            Button("Previous Song") { AmbientPlayer.shared.nextSong(-1) }

            Divider()

            ForEach(RoomTime.allCases) { time in
                Button(time.label) { RoomLighting.shared.time = time }
            }
        }
    }
}

/// The same as the buttons in the top bar while you arrange the desk.
private struct EditRoomItems: View {
    @ObservedObject private var desk = DeskArrangement.shared

    var body: some View {
        Button(desk.isEditing ? "Finish Arranging the Desk" : "Edit Room") {
            if desk.isEditing {
                desk.finish()
            } else {
                AppNavigation.shared.tab = .board
                MainWindowController.shared.show()
                desk.begin()
            }
        }
        .keyboardShortcut("e", modifiers: [.command, .option])
        Button("Cancel Arranging") { desk.cancel() }
            .disabled(!desk.isEditing)
        Button("Reset the Desk") { desk.reset() }
            .disabled(desk.layout == .standard)
    }
}
