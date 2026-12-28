import SwiftUI

/// Menu items with keyboard shortcuts, so everything in the room can be reached without a mouse.
struct NotesCommands: Commands {
    private static let step = 0.03

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { SettingsWindowController.shared.show() }
                .keyboardShortcut(",", modifiers: .command)
        }
        CommandMenu("Notes") {
            Button("New Note") {
                if !NotesLock.shared.isLocked { MainWindowController.shared.show() }
                AppNavigation.shared.addBlankNote()
            }
            .keyboardShortcut("n", modifiers: .command)

            TemplateMenu()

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

            Button("Show Trash") {
                AppNavigation.shared.tab = .trash
                MainWindowController.shared.show()
            }
            .keyboardShortcut("3", modifiers: .command)

            BoardsMenu()

            Button("Select All Notes") {
                if NotesLock.shared.isLocked { return }
                AppNavigation.shared.tab = .board
                AppNavigation.shared.liftBoard()
                if !NoteManager.shared.board.hasStrips { BoardSelection.shared.set(Set(NoteManager.shared.activeNotes.map(\.id))) }
                MainWindowController.shared.show()
            }
            .keyboardShortcut("a", modifiers: [.command, .shift])

            Menu("Tidy the Board") {
                ForEach(TidyOrder.allCases) { order in
                    Button(order.label) {
                        AppNavigation.shared.tidy(order)
                        MainWindowController.shared.show()
                    }
                }
            }

            Button("Undo Last Change to Notes") { if !NotesLock.shared.isLocked { NoteManager.shared.undoLastStep() } }
                .keyboardShortcut("z", modifiers: [.command, .option])

            Divider()

            // These work on the note the cursor is in.
            Button("Next Note") { AppNavigation.shared.focusNote(step: 1) }
                .keyboardShortcut("]", modifiers: .command)
            Button("Previous Note") { AppNavigation.shared.focusNote(step: -1) }
                .keyboardShortcut("[", modifiers: .command)
            Button("Bold") { AppNavigation.shared.focusedTextBox?.toggle(.bold) }
                .keyboardShortcut("b", modifiers: .command)
            Button("Italic") { AppNavigation.shared.focusedTextBox?.toggle(.italic) }
                .keyboardShortcut("i", modifiers: .command)
            Button("Tick Box on This Line") { AppNavigation.shared.focusedTextBox?.toggleBoxOnThisLine() }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Tick or Untick This Line") { AppNavigation.shared.focusedTextBox?.tickThisLine() }
                .keyboardShortcut("k", modifiers: .command)
            Button("Move Note Left") { AppNavigation.shared.nudgeFocusedNote(dx: -Self.step, dy: 0) }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Button("Move Note Right") { AppNavigation.shared.nudgeFocusedNote(dx: Self.step, dy: 0) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            Button("Move Note Up") { AppNavigation.shared.nudgeFocusedNote(dx: 0, dy: -Self.step) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
            Button("Move Note Down") { AppNavigation.shared.nudgeFocusedNote(dx: 0, dy: Self.step) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])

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

            LockItems()

            Divider()

            Button("Welcome Tour") {
                AppNavigation.shared.replayWelcome()
                MainWindowController.shared.show()
            }
        }
    }
}

/// The lock, for the keyboard.
private struct LockItems: View {
    @ObservedObject private var lock = NotesLock.shared

    var body: some View {
        if lock.hasAnyLock {
            Button("Lock Now") { lock.lock() }
                .keyboardShortcut("l", modifiers: [.command, .control])
                .disabled(!lock.isAnyOpen)
        } else {
            Button("Lock My Notes…") { SettingsWindowController.shared.show(.notes) }
        }
    }
}

/// "New from Template" in the Notes menu, for the keyboard.
private struct TemplateMenu: View {
    @ObservedObject private var library = TemplateLibrary.shared
    @ObservedObject private var lock = NotesLock.shared

    var body: some View {
        Menu("New from Template") {
            ForEach(NoteTemplate.groups) { group in
                Menu(group.name) { buttons(group.templates) }
            }
            if !library.saved.isEmpty && !lock.isLocked {
                Menu("My Templates") { buttons(library.saved) }
            }
        }
    }

    private func buttons(_ templates: [NoteTemplate]) -> some View {
        ForEach(templates) { template in
            Button(template.name) {
                AppNavigation.shared.addNote(from: template)
                MainWindowController.shared.show()
            }
        }
    }
}
