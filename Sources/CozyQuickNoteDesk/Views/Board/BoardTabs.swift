import SwiftUI

/// Paper tabs that stand behind the upper edge of the board, one for each board.
struct BoardTabs: View {
    /// Height of the tab of the board in the room; the others are a little lower.
    let height: CGFloat
    /// How far they reach down behind the board.
    let tuck: CGFloat
    @EnvironmentObject private var manager: NoteManager
    @Environment(\.roomTone) private var tone

    var body: some View {
        HStack(alignment: .bottom, spacing: height * 0.12) {
            ForEach(manager.boards) { board in
                tab(board, isShown: board.id == manager.board.id)
            }
            if manager.noteBoards.count < NoteBoard.most {
                Button { AppNavigation.shared.boardEditor = .new([]) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: max(9, height * 0.34), weight: .bold))
                        .foregroundColor(Theme.ink)
                        .frame(width: height * 0.68, height: height * 0.68)
                        .background(Circle().fill(Theme.beige))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .padding(.leading, height * 0.1)
                .padding(.bottom, tuck + height * 0.08)
                .help("New board")
                .accessibilityLabel("New board")
            }
        }
        .colorMultiply(tone.color)
    }

    private func tab(_ board: NoteBoard, isShown: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: height * 0.2)
        return Button { AppNavigation.shared.showBoard(board.id) } label: {
            Text(board.name)
                .font(Theme.serif(max(10, height * 0.52)))
                .foregroundColor(Theme.ink.opacity(isShown ? 1 : 0.85))
                .lineLimit(1)
                .padding(.horizontal, height * 0.42)
                .frame(height: height * (isShown ? 1 : 0.82))
                .padding(.bottom, tuck)
                .background(shape.fill(board.color.color).overlay(shape.fill(Color.black.opacity(isShown ? 0 : 0.14))))
                .shadow(color: .black.opacity(0.3), radius: height * 0.08, x: 0, y: 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { BoardItems(board: board) }
        .help(board.name)
        .accessibilityLabel("\(board.name) board")
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}

/// What you can do with a board: on its tab, and in the Notes menu.
struct BoardItems: View {
    let board: NoteBoard
    @ObservedObject private var manager = NoteManager.shared

    var body: some View {
        Button("Rename…") { AppNavigation.shared.boardEditor = .change(board.id) }
        Menu("Colour") {
            ForEach(NoteColor.allCases) { color in
                Button(color.label) { manager.changeBoard(board.id, name: board.name, color: color) }
            }
        }
        Picker("Background", selection: Binding(get: { board.background }, set: { manager.changeBoard(board.id, name: board.name, color: board.color, background: $0) })) {
            ForEach(BoardBackground.allCases) { Text($0.label).tag($0) }
        }
        if manager.boards.count > 1 {
            Button("Move Left") { manager.moveBoard(board.id, by: -1) }
                .disabled(manager.boards.first?.id == board.id)
            Button("Move Right") { manager.moveBoard(board.id, by: 1) }
                .disabled(manager.boards.last?.id == board.id)
        }
        let others = manager.rooms.filter { $0.id != board.room && manager.noteBoards(in: $0.id).count < NoteBoard.most }
        if !others.isEmpty, !board.hasStrips, manager.noteBoards(in: board.room).count > 1 {
            Menu("Move to Room") { ForEach(others) { room in Button(room.name) { manager.moveBoard(board.id, toRoom: room.id) } } }
        }
        if manager.canDelete(board.id) {
            Divider()
            Button("Delete Board…") { AppNavigation.shared.boardToDelete = board }
        }
    }
}

/// Where a note can go in another room. From a locked one only its name is known.
@MainActor
enum OtherRooms {
    struct Place: Identifiable {
        let id: UUID
        let name: String
    }

    static func boards(in room: NoteRoom) -> [Place] {
        let boards = NoteManager.shared.noteBoards(in: room.id)
        if NotesLock.shared.isHidden(room.id) { return boards.prefix(1).map { Place(id: $0.id, name: "Its first board") } }
        return boards.map { Place(id: $0.id, name: $0.name) }
    }
}

/// "Move to Board", for one note or several.
struct MoveToBoardMenu<Name: View>: View {
    let ids: Set<UUID>
    @ViewBuilder let label: () -> Name
    @ObservedObject private var manager = NoteManager.shared

    var body: some View {
        Menu {
            ForEach(manager.noteBoards.filter { $0.id != manager.board.id }) { board in
                Button(board.name) { AppNavigation.shared.moveNotes(ids, to: board.id) }
            }
            ForEach(manager.rooms.filter { $0.id != manager.room.id }) { room in
                Menu(room.name) { ForEach(OtherRooms.boards(in: room)) { place in Button(place.name) { AppNavigation.shared.moveNotes(ids, to: place.id) } } }
            }
            if manager.noteBoards.count < NoteBoard.most {
                if manager.noteBoards.count > 1 { Divider() }
                Button("New Board…") { AppNavigation.shared.boardEditor = .new(ids) }
            }
        } label: { label() }
    }
}

/// Name, colour and background of a new board, or of one you have.
struct BoardEditorPanel: View {
    let editor: BoardEditor
    @ObservedObject private var manager = NoteManager.shared
    @State private var name = ""
    @State private var color = NoteColor.sage
    @State private var background = BoardBackground.cork
    @FocusState private var isNaming: Bool

    private var isNew: Bool { if case .new = editor { return true } else { return false } }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).contentShape(Rectangle()).onTapGesture { close() }
            VStack(alignment: .leading, spacing: 16) {
                Text(isNew ? "A new board" : "Your board").font(Theme.serif(20))

                TextField(isNew ? "Its name, for example College" : "Its name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.hand(16))
                    .focused($isNaming)
                    .onChange(of: name) { if $0.count > NoteBoard.longestName { name = String($0.prefix(NoteBoard.longestName)) } }
                    .onSubmit { save() }
                    .accessibilityLabel("Name of the board")

                HStack(spacing: 10) {
                    Text("Colour of the tab").font(Theme.serif(14, weight: .regular))
                    ForEach(NoteColor.allCases) { option in
                        let isChosen = color == option
                        Button { color = option } label: {
                            Circle()
                                .fill(option.color)
                                .overlay(Circle().strokeBorder(Theme.walnut.opacity(isChosen ? 0.9 : 0.3), lineWidth: isChosen ? 2.5 : 1))
                                .frame(width: 24, height: 24)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(option.label)
                        .accessibilityLabel(option.label)
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                }

                HStack(spacing: 8) {
                    ForEach(BoardBackground.allCases) { option in
                        BackgroundSample(background: option, isChosen: background == option) { background = option }
                    }
                }

                HStack(spacing: 10) {
                    Spacer()
                    Button("Cancel") { close() }.buttonStyle(CozyButtonStyle(kind: .plain)).keyboardShortcut(.cancelAction)
                    Button(isNew ? "Add board" : "Done") { save() }.buttonStyle(CozyButtonStyle(kind: .primary))
                }
            }
            .foregroundColor(Theme.ink)
            .padding(24)
            .frame(width: 420)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 16)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 16))
            .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 8)
        }
        .onAppear {
            if case .change(let id) = editor, let board = manager.boards.first(where: { $0.id == id }) {
                name = board.name
                color = board.color
                background = board.background
            } else {
                // A colour that no other board has yet.
                color = NoteColor.allCases.first { option in option != .cream && !manager.boards.contains { $0.color == option } } ?? .sage
            }
            DispatchQueue.main.async { isNaming = true }
        }
    }

    private func save() {
        switch editor {
        case .new(let notes):   AppNavigation.shared.addBoard(name: name, color: color, background: background, moving: notes)
        case .change(let id):   manager.changeBoard(id, name: name, color: color, background: background)
        }
        close()
    }

    private func close() { AppNavigation.shared.boardEditor = nil }
}

/// A small piece of a background to choose.
private struct BackgroundSample: View {
    let background: BoardBackground
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            Group {
                if let image = AppResources.image(background.picture) {
                    // Large enough that only the surface is seen, not the frame.
                    Image(nsImage: image).resizable().scaledToFill().scaleEffect(2.6)
                } else {
                    Theme.oak
                }
            }
            .frame(width: 55, height: 38)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.walnut.opacity(isChosen ? 0.95 : 0.3), lineWidth: isChosen ? 3 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(background.label)
        .accessibilityLabel(background.label)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// The panel for a board, and the question before one is deleted, over the whole room.
struct BoardQuestions: ViewModifier {
    @ObservedObject private var navigation = AppNavigation.shared

    func body(content: Content) -> some View {
        content
            .overlay { if let editor = navigation.boardEditor { BoardEditorPanel(editor: editor) } }
            .alert(title, isPresented: isAsking, presenting: navigation.boardToDelete) { board in
                Button("Keep it", role: .cancel) {}
                Button("Delete board", role: .destructive) { navigation.deleteBoard(board.id) }
            } message: { board in
                Text(Self.whatHappens(to: NoteManager.shared.activeNotes(on: board.id).count))
            }
    }

    private var title: String { "Delete the board “\(navigation.boardToDelete?.name ?? "")”?" }

    private var isAsking: Binding<Bool> {
        Binding(get: { navigation.boardToDelete != nil }, set: { if !$0 { navigation.boardToDelete = nil } })
    }

    static func whatHappens(to count: Int) -> String {
        if count == 0 { return "There are no notes on it. Finished notes stay in the Archive." }
        let notes = count == 1 ? "Its note goes to the Trash. You can bring it back" : "Its \(count) notes go to the Trash. You can bring them back"
        return notes + " for \(Note.trashDays) days, together with the board. Finished notes stay in the Archive."
    }
}

/// "Boards" in the Notes menu, for the keyboard.
struct BoardsMenu: View {
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var lock = NotesLock.shared

    var body: some View {
        // Their names are hidden with the notes.
        if !lock.isLocked { menu }
    }

    private var menu: some View {
        Menu("Boards") {
            ForEach(Array(manager.boards.enumerated()), id: \.element.id) { index, board in
                Toggle(board.name, isOn: Binding(get: { board.id == manager.board.id }, set: { _ in
                    AppNavigation.shared.showBoard(board.id)
                    MainWindowController.shared.show()
                }))
                .keyboardShortcut(KeyEquivalent(Character("\((index + 1) % 10)")), modifiers: [.command, .control])
            }
            Divider()
            Button("New Board…") {
                AppNavigation.shared.tab = .board
                MainWindowController.shared.show()
                AppNavigation.shared.boardEditor = .new([])
            }
            .disabled(manager.noteBoards.count >= NoteBoard.most)
            Menu("“\(manager.board.name)”") { BoardItems(board: manager.board) }
        }
    }
}
