import SwiftUI

/// The button at the upper left: which room you are in, and the way to the others.
struct RoomsButton: View {
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var navigation = AppNavigation.shared

    var body: some View {
        Button { navigation.showRooms = true } label: {
            HStack(spacing: 7) {
                Image(systemName: "door.left.hand.open").accessibilityHidden(true)
                Text(manager.room.name).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).accessibilityHidden(true)
            }
            .frame(height: 16)
        }
        .buttonStyle(CozyButtonStyle(kind: .primary))
        .fixedSize()
        .help("Your rooms: go to another one, or make a new one")
        .accessibilityLabel("Room: \(manager.room.name)")
        .popover(isPresented: $navigation.showRooms, arrowEdge: .bottom) { RoomsPanel() }
    }
}

/// All rooms with a small picture of each, and a new one.
struct RoomsPanel: View {
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var lock = NotesLock.shared
    @ObservedObject private var choice = RoomChoice.shared
    private let navigation = AppNavigation.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rooms").font(Theme.serif(18)).accessibilityAddTraits(.isHeader)
            ForEach(manager.rooms) { room in row(room) }
            if manager.rooms.count < NoteRoom.most {
                Button { navigation.showRooms = false; navigation.roomEditor = .new } label: {
                    Label("New room", systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(CozyButtonStyle(kind: .primary))
            }
            Text("Right-click a room to rename, change or delete it.")
                .font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9))
        }
        .foregroundColor(Theme.ink)
        .padding(16)
        .frame(width: 340)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
    }

    private func row(_ room: NoteRoom) -> some View {
        let isHere = room.id == manager.room.id, isHidden = lock.isHidden(room.id)
        return Button {
            navigation.showRooms = false
            navigation.enterRoom(room.id)
        } label: {
            HStack(spacing: 12) {
                SmallRoom(style: choice.style(of: room.id)).frame(width: 80, height: 50)
                VStack(alignment: .leading, spacing: 3) {
                    Text(room.name).font(Theme.serif(15)).lineLimit(1)
                    HStack(spacing: 8) {
                        Text(isHidden ? "Locked" : details(room)).font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9))
                        if isHere { Text("You are here").font(Theme.serif(12)).foregroundColor(LightColor.sage.color) }
                    }
                    .lineLimit(1)
                }
                Spacer(minLength: 0)
                if lock.hasLock(room.id) {
                    Image(systemName: isHidden ? "lock.fill" : "lock.open").foregroundColor(Theme.ink.opacity(0.75)).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 10).fill(isHere ? Theme.beige : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isHere ? Theme.sage : Theme.walnut.opacity(0.3), lineWidth: isHere ? 2.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { RoomItems(room: room) }
        .accessibilityLabel("\(room.name), \(isHidden ? "locked" : details(room))")
        .accessibilityAddTraits(isHere ? .isSelected : [])
    }

    private func details(_ room: NoteRoom) -> String {
        let boards = manager.boards(in: room.id).count, notes = manager.noteCount(in: room.id)
        return (boards == 1 ? "1 board" : "\(boards) boards") + "  ·  " + (notes == 1 ? "1 note" : "\(notes) notes")
    }
}

/// What you can do with a room.
struct RoomItems: View {
    let room: NoteRoom
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var lock = NotesLock.shared

    var body: some View {
        Button("Name and Look…") {
            AppNavigation.shared.showRooms = false
            AppNavigation.shared.roomEditor = .change(room.id)
        }
        if manager.canDeleteRoom(room.id) {
            Divider()
            // A locked room is opened first: nobody else can throw it away.
            Button("Delete Room…") {
                AppNavigation.shared.showRooms = false
                AppNavigation.shared.roomToDelete = room
            }
            .disabled(lock.isHidden(room.id))
        }
    }
}

/// A small picture of a look.
struct SmallRoom: View {
    let style: RoomStyle

    var body: some View {
        Group {
            if let image = AppResources.image("small_\(style.rawValue)") { Image(nsImage: image).resizable().scaledToFill() } else { Theme.beige }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }
}

/// The looks to choose from, side by side.
struct RoomLooks: View {
    let chosen: RoomStyle
    var inRow = 2
    let choose: (RoomStyle) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: inRow), spacing: 14) {
            ForEach(RoomStyle.allCases) { style in
                let isChosen = chosen == style
                Button { choose(style) } label: {
                    VStack(spacing: 7) {
                        SmallRoom(style: style)
                            .aspectRatio(1.6, contentMode: .fit)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(isChosen ? Theme.sage : Theme.walnut.opacity(0.35), lineWidth: isChosen ? 3 : 1))
                        Text(style.label).font(Theme.serif(14, weight: isChosen ? .semibold : .regular))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(style.label)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
    }
}

/// The name and the look of a new room, or of one you have.
struct RoomEditorPanel: View {
    let editor: RoomEditor
    @ObservedObject private var manager = NoteManager.shared
    @State private var name = ""
    @State private var style = RoomStyle.studio
    @State private var hasLock = false
    @State private var problem: String?
    @FocusState private var isNaming: Bool

    private var isNew: Bool { editor == .new }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).contentShape(Rectangle()).onTapGesture { close() }
            VStack(alignment: .leading, spacing: 16) {
                Text(isNew ? "A new room" : "Your room").font(Theme.serif(20)).accessibilityAddTraits(.isHeader)
                TextField(isNew ? "Its name, for example College" : "Its name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.hand(16))
                    .focused($isNaming)
                    .onChange(of: name) { if $0.count > NoteRoom.longestName { name = String($0.prefix(NoteRoom.longestName)) } }
                    .onSubmit(save)
                    .accessibilityLabel("Name of the room")
                RoomLooks(chosen: style, inRow: 4) { style = $0 }        // two rows: the panel fits the smallest window
                if isNew {
                    Toggle(isOn: $hasLock) { Text("Lock this room with Touch ID").frame(maxWidth: .infinity, alignment: .leading) }
                        .toggleStyle(.switch)
                        .tint(Theme.sage)
                    words("It begins with one empty board. Everything you have now stays in its room.")
                }
                if let problem { words(problem).foregroundColor(Theme.terracotta) }
                HStack {
                    Button("Cancel", action: close).buttonStyle(CozyButtonStyle(kind: .plain)).keyboardShortcut(.cancelAction)
                    Spacer()
                    Button(isNew ? "Make the room" : "Save", action: save).buttonStyle(CozyButtonStyle(kind: .primary))
                }
            }
            .font(Theme.serif(14, weight: .regular))
            .foregroundColor(Theme.ink)
            .padding(24)
            .frame(width: 560)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 16)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 16))
            .shadow(color: .black.opacity(0.4), radius: 14, x: 0, y: 8)
        }
        .onAppear {
            if case .change(let id) = editor, let room = manager.rooms.first(where: { $0.id == id }) {
                (name, style) = (room.name, RoomChoice.shared.style(of: id))
            }
            DispatchQueue.main.async { isNaming = true }
        }
    }

    private func words(_ text: String) -> some View { Text(text).font(Theme.hand(14)).fixedSize(horizontal: false, vertical: true) }

    private func save() {
        switch editor {
        case .new:
            guard let room = manager.addRoom(name: name) else { return problem = "The room could not be made. \(manager.warning ?? "")" }
            RoomChoice.shared.choose(style, for: room.id)
            close()
            AppNavigation.shared.enterRoom(room.id)
            // macOS asks who you are, as for every lock.
            if hasLock { Task { if let message = await NotesLock.shared.setOn(true) { AppNavigation.shared.tell("The room has no lock yet. " + message) } } }
        case .change(let id):
            manager.renameRoom(id, to: name)
            RoomChoice.shared.choose(style, for: id)
            close()
        }
    }

    private func close() { AppNavigation.shared.roomEditor = nil }
}

/// The panel for a room, and the question before one is deleted.
struct RoomQuestions: ViewModifier {
    @ObservedObject private var navigation = AppNavigation.shared

    func body(content: Content) -> some View {
        content
            .overlay { if let editor = navigation.roomEditor { RoomEditorPanel(editor: editor) } }
            .alert("Delete the room “\(navigation.roomToDelete?.name ?? "")”?", isPresented: isAsking, presenting: navigation.roomToDelete) { room in
                Button("Keep it", role: .cancel) {}
                Button("Delete room", role: .destructive) { navigation.deleteRoom(room.id) }
            } message: { room in
                Text("All its notes, also those in its Archive, move to the Trash for \(Note.trashDays) days. You see them there from every other room"
                     + (NotesLock.shared.hasLock(room.id) ? ", without a lock" : "") + ". The first note you restore brings the room back.")
            }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { navigation.roomToDelete != nil }, set: { if !$0 { navigation.roomToDelete = nil } })
    }
}
