import SwiftUI

/// Menu items with keyboard shortcuts, so everything in the room can be reached without a mouse.
struct NotesCommands: Commands {
    var body: some Commands {
        CommandMenu("Notes") {
            Button("New Note") {
                NoteManager.shared.addNote(text: "", color: NoteColor.allCases.randomElement() ?? .yellow)
                AppNavigation.shared.tab = .board
                MainWindowController.shared.show()
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("Show Board") {
                AppNavigation.shared.tab = .board
                MainWindowController.shared.show()
            }
            .keyboardShortcut("1", modifiers: .command)

            Button("Show Archive") {
                AppNavigation.shared.tab = .archive
                MainWindowController.shared.show()
            }
            .keyboardShortcut("2", modifiers: .command)

            Divider()

            Button("Search Notes…") {
                SearchController.shared.show()
            }
            .keyboardShortcut("f", modifiers: .command)

            Button("Quick Capture…") {
                LeafCaptureController.shared.show()
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])

            Divider()

            Button("Welcome Tour") {
                AppNavigation.shared.replayWelcome()
                MainWindowController.shared.show()
            }
        }
    }
}
