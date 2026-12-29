import SwiftUI

/// The study-room window: a walnut top bar over either the cork board or the archive.
struct RootView: View {
    @ObservedObject private var navigation = AppNavigation.shared
    @ObservedObject private var companion = CatCompanion.shared
    @ObservedObject private var lock = NotesLock.shared
    @ObservedObject private var keeper = AccountKeeper.shared
    @EnvironmentObject private var manager: NoteManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            TopBar(tab: $navigation.tab)
            Group {
                // Behind the lock there is only the room with its curtains.
                switch lock.isLocked ? .board : navigation.tab {
                case .board:   BoardView()
                case .archive: ArchiveView()
                case .trash:   TrashView()
                }
            }
        }
        .overlay(alignment: .bottom) { if !lock.isLocked { UndoToast() } }
        .overlay(alignment: .bottom) { MessageToast() }
        .overlay(alignment: .bottom) {
            if navigation.tab == .board && !navigation.showWelcome && !navigation.isBoardLifted { CatQuestion() }
        }
        .overlay { if companion.showChooser { CatChooser() } }
        .modifier(BoardQuestions())
        .modifier(RoomQuestions())
        .overlay { if let picture = navigation.largePicture { LargePicture(picture: picture) } }
        .overlay { if manager.needsKey { RecoveryPanel() } }
        .frame(minWidth: 920, minHeight: 620)
        .background(Theme.walnut)
        .overlay {
            if navigation.showWelcome {
                OnboardingView { navigation.finishWelcome() }
            }
        }
        .overlay { if keeper.isShown { LoginView(keeper: keeper) } }
        .modifier(InRoomLight())
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: navigation.showWelcome)
        .ignoresSafeArea(.container, edges: .top)     // the walnut bar sits under the transparent title bar
    }
}

/// A walnut plank across the top of the window, with paper tabs and a "New Note" button.
struct TopBar: View {
    @Binding var tab: RoomTab
    @EnvironmentObject private var manager: NoteManager
    @State private var showTemplates = false
    @State private var showTidy = false
    @State private var showSound = false
    @ObservedObject private var navigation = AppNavigation.shared
    @ObservedObject private var ambient = AmbientPlayer.shared
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var lock = NotesLock.shared
    @Environment(\.roomTone) private var tone

    var body: some View {
        HStack(spacing: 14) {
            Spacer().frame(width: 72)           // room for the window's traffic-light buttons
            RoomsButton()
                .modifier(OffWhileLocked(isOff: desk.isEditing))
            Image(systemName: "leaf.fill").foregroundColor(NoteColor.sage.color)
                .accessibilityHidden(true)
            Text(AppConstants.appName)
                .font(Theme.serif(15))
                .foregroundColor(Theme.cream)
                .lineLimit(1)
                .layoutPriority(-1)                 // the first to give way in a small window
            if desk.isEditing {
                DeskEditControls()
            } else {
                usualControls
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(WoodSurface())
        .colorMultiply(tone.color)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.black.opacity(0.45)).frame(height: 1)
        }
        .shadow(color: .black.opacity(0.45), radius: 6, x: 0, y: 3)
        .zIndex(1)
    }

    @ViewBuilder
    private var usualControls: some View {
            Spacer()
            HStack(spacing: 6) {
                ForEach(RoomTab.allCases) { item in
                    tabButton(item)
                }
            }
            .modifier(OffWhileLocked(isOff: lock.isLocked))
            Spacer()
            HStack(spacing: 8) {
                Button { navigation.showWindowPanel = true } label: {
                    Image(systemName: "cloud.sun").frame(height: 16)
                }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("Wall, window, weather and light")
                .accessibilityLabel("Wall, window, weather and light")
                .popover(isPresented: $navigation.showWindowPanel, arrowEdge: .bottom) { WindowPanel() }

                Button { showSound = true } label: {
                    Image(systemName: "music.note").frame(height: 16)
                }
                .buttonStyle(CozyButtonStyle(kind: ambient.isOn ? .primary : .plain))
                .help(ambient.isOn ? "Sound in the room: \(ambient.sound.label)" : "Sound in the room: off")
                .accessibilityLabel("Sound in the room")
                .popover(isPresented: $showSound, arrowEdge: .bottom) { SoundPanel() }

                Button {
                    tab = .board
                    BoardSelection.shared.clear()
                    desk.begin()
                } label: {
                    Image(systemName: "chair.lounge").frame(height: 16)
                }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("Edit room: arrange the things on the desk")
                .accessibilityLabel("Edit room")
                .modifier(OffWhileLocked(isOff: lock.isLocked))

                Button { showTidy = true } label: {
                    Label("Tidy", systemImage: "square.grid.2x2")
                }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .disabled(lock.isLocked || tab != .board || manager.board.hasStrips || manager.activeNotes.count < 2)
                .opacity(lock.isLocked || tab != .board || manager.board.hasStrips || manager.activeNotes.count < 2 ? 0.5 : 1)
                .help("Put the notes on the board in neat rows")
                .popover(isPresented: $showTidy, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tidy the board").font(Theme.serif(16)).foregroundColor(Theme.ink)
                        ForEach(TidyOrder.allCases) { order in
                            Button {
                                showTidy = false
                                AppNavigation.shared.tidy(order)
                            } label: {
                                Text(order.label).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CozyButtonStyle(kind: .plain))
                        }
                    }
                    .padding(16)
                    .frame(width: 230)
                    .background(PaperSurface())
                    .modifier(DimmedPanel(cornerRadius: 0))
                }

                Button {
                    AppNavigation.shared.addBlankNote()
                } label: {
                    Label("New Note", systemImage: "plus")
                }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("Pin a blank sticky note")
                .accessibilityLabel("New note")
                .modifier(OffWhileLocked(isOff: lock.isLocked && !lock.canWrite))

                Button { showTemplates = true } label: {
                    Image(systemName: "chevron.down").frame(height: 16)
                }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("New note from a template")
                .accessibilityLabel("New note from a template")
                .modifier(OffWhileLocked(isOff: lock.isLocked))
                .popover(isPresented: $showTemplates, arrowEdge: .bottom) {
                    TemplatePicker { template in
                        showTemplates = false
                        AppNavigation.shared.addNote(from: template)
                    }
                }

                Button { SettingsWindowController.shared.show() } label: {
                    Image(systemName: "gearshape").frame(height: 16)
                }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("Settings: everything you can change (⌘,)")
                .accessibilityLabel("Settings")
            }
    }

    private func tabButton(_ item: RoomTab) -> some View {
        let selected = tab == item && !lock.isLocked
        return Button { tab = item } label: {
            Text(item.rawValue)
                .font(Theme.serif(13))
                .foregroundColor(selected ? Theme.ink : Theme.cream.opacity(0.9))
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? Theme.cream : Color.black.opacity(0.18)))
                .overlay(Capsule().strokeBorder(Theme.cream.opacity(selected ? 0 : 0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.rawValue) tab")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct OffWhileLocked: ViewModifier {
    let isOff: Bool
    func body(content: Content) -> some View { content.disabled(isOff).opacity(isOff ? 0.5 : 1) }
}
