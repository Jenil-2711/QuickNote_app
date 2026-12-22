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

            Divider()

            ForEach(RoomTime.allCases) { time in
                Button(time.label) { RoomLighting.shared.time = time }
            }
        }
    }
}
