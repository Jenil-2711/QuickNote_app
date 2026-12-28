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

            RoomsMenu()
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
            Menu("Season") {
                Button("Follow the Calendar") { RoomSeason.shared.show(nil) }
                ForEach(Season.allCases) { season in
                    Button(season.label) { RoomSeason.shared.show(season) }
                }
                Divider()
                Button("No Season") { RoomSeason.shared.isOn = false }
            }
            Button("Candle On or Off") { RoomWindow.shared.candleOn.toggle() }

            Divider()

            FocusItems()

            Divider()

            CatItems()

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

/// The rooms, with a tick at the one you are in, and the look of this one.
private struct RoomsMenu: View {
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var choice = RoomChoice.shared

    var body: some View {
        Menu("Rooms") {
            ForEach(Array(manager.rooms.enumerated()), id: \.element.id) { index, room in
                Toggle(room.name, isOn: Binding(get: { room.id == manager.room.id }, set: { _ in
                    AppNavigation.shared.enterRoom(room.id)
                    MainWindowController.shared.show()
                }))
                .keyboardShortcut(index < 9 ? KeyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.control, .option]) : nil)
            }
            Divider()
            Button("New Room…") {
                MainWindowController.shared.show()
                AppNavigation.shared.roomEditor = .new
            }
            .disabled(manager.rooms.count >= NoteRoom.most)
        }
        Menu("Look of This Room") {
            ForEach(RoomStyle.allCases) { style in
                Toggle(style.label, isOn: Binding(get: { choice.style == style }, set: { _ in choice.choose(style) }))
            }
        }
    }
}

/// The kitten, for the keyboard.
private struct CatItems: View {
    @ObservedObject private var companion = CatCompanion.shared

    var body: some View {
        if let cat = companion.cat {
            Button("Ring for \(cat.name)") {
                show()
                companion.ring(isStill: Self.isStill)
            }
            .keyboardShortcut("r", modifiers: [.command, .option])
            Button("Send \(cat.name) Home") { companion.goHome(isStill: Self.isStill) }
                .disabled(companion.doing == .home || companion.doing.isWalking)
            SeatItems(cat: cat, isStill: Self.isStill)
        }
        Button(companion.cat == nil ? "Get a Kitten…" : "Change the Kitten…") {
            show()
            companion.showChooser = true
        }
    }

    private static var isStill: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func show() {
        AppNavigation.shared.tab = .board
        MainWindowController.shared.show()
    }
}

/// The focus timer, also while its clock is put away.
private struct FocusItems: View {
    @ObservedObject private var timer = FocusTimer.shared

    var body: some View {
        Button("Start Focus Timer (\(timer.focusMinutes) min)") { timer.start(.focus) }
            .keyboardShortcut("t", modifiers: [.command, .option])
        Button(timer.clock?.isPaused == true ? "Go On with the Timer" : "Pause the Timer") { timer.togglePause() }
            .disabled(timer.clock == nil || timer.isOver)
        Button("Start a Break (\(timer.breakMinutes) min)") { timer.start(.rest) }
        Button("Stop the Timer") { timer.stop() }
            .disabled(timer.clock == nil)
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
