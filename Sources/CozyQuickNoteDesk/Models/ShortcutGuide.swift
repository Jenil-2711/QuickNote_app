import Foundation

/// Every key of the app, for the list in Settings. A test compares it with the menus.
enum ShortcutGuide {
    struct Entry: Identifiable, Equatable {
        let title: String
        let keys: String
        var id: String { title }
    }

    struct Group: Identifiable {
        let name: String
        let entries: [Entry]
        var id: String { name }
    }

    static let groups = [
        Group(name: "Notes", entries: [
            Entry(title: "New note", keys: "⌘N"),
            Entry(title: "Quick capture", keys: "⇧⌘N"),
            Entry(title: "Search notes", keys: "⌘F"),
            Entry(title: "Next note", keys: "⌘]"),
            Entry(title: "Previous note", keys: "⌘["),
            Entry(title: "Move the note", keys: "⌥⌘← ⌥⌘→ ⌥⌘↑ ⌥⌘↓"),
            Entry(title: "Select all notes", keys: "⇧⌘A"),
            Entry(title: "Move the selected notes to the Trash", keys: "⌫"),
            Entry(title: "Pin what is on the leaf", keys: "⌘↩"),
            Entry(title: "Undo the last change to notes", keys: "⌥⌘Z"),
            Entry(title: "Lock the notes now", keys: "⌃⌘L")]),
        Group(name: "While you write", entries: [
            Entry(title: "Bold", keys: "⌘B"),
            Entry(title: "Italic", keys: "⌘I"),
            Entry(title: "Tick box on this line", keys: "⇧⌘K"),
            Entry(title: "Tick or untick this line", keys: "⌘K"),
            Entry(title: "Leave the note, or close what is open", keys: "Esc")]),
        Group(name: "Boards", entries: [
            Entry(title: "Lift or lower the board", keys: "⌥⌘B"),
            Entry(title: "Go to a board", keys: "⌃⌘1 … ⌃⌘8"),
            Entry(title: "Go to a room", keys: "⌃⌥1 … ⌃⌥8"),
            Entry(title: "Board, Archive, Trash", keys: "⌘1 ⌘2 ⌘3")]),
        Group(name: "Room", entries: [
            Entry(title: "Lamp on or off", keys: "⌘L"),
            Entry(title: "String of lights on or off", keys: "⇧⌘L"),
            Entry(title: "Light remote", keys: "⌥⌘L"),
            Entry(title: "Edit room", keys: "⌥⌘E"),
            Entry(title: "Play or pause sound", keys: "⌥⌘P"),
            Entry(title: "Start the focus timer", keys: "⌥⌘T"),
            Entry(title: "Ring for the kitten", keys: "⌥⌘R"),
            Entry(title: "Settings", keys: "⌘,")])
    ]
}

/// What can be done with the mouse, in a few words, and where.
struct RoomTip: Identifiable, Equatable {
    /// Where a click on the tip takes you.
    enum Place: Equatable { case board, room, window, remote, editRoom, leaf, shortcuts }

    let text: String
    let place: Place
    var id: String { text }

    struct Group: Identifiable {
        let name: String
        let tips: [RoomTip]
        var id: String { name }
    }

    static let groups = [
        Group(name: "Notes", tips: [
            RoomTip(text: "Drag a note by its edge. Click its words to write.", place: .board),
            RoomTip(text: "Pull yarn from a point on the side of a note to another note.", place: .board),
            RoomTip(text: "Drop a picture on a note, or press ⌘V while you write.", place: .board),
            RoomTip(text: "Hold ⇧ and click, or draw a box, to select several notes.", place: .board),
            RoomTip(text: "Right-click a note to save it as a template or move it to another board.", place: .board),
            RoomTip(text: "⌘-click a web address to open it.", place: .board)]),
        Group(name: "Boards", tips: [
            RoomTip(text: "Click the board to lift it, and beside it to lower it.", place: .board),
            RoomTip(text: "Right-click the empty board for a new board, its background and the yarn.", place: .board),
            RoomTip(text: "Right-click a tab to rename, colour, move or delete a board.", place: .board),
            RoomTip(text: "Drop a picture on the empty board to make a new note of it.", place: .board)]),
        Group(name: "Room", tips: [
            RoomTip(text: "Click the green button at the upper left to go to another room or make a new one.", place: .room),
            RoomTip(text: "Click the lamp, the switches on the wall or the light remote.", place: .remote),
            RoomTip(text: "Click the window to change the view and the weather.", place: .window),
            RoomTip(text: "Click a photo frame or the books on the shelf to make them yours.", place: .room),
            RoomTip(text: "Click the small clock to start a focus round.", place: .room),
            RoomTip(text: "Drag the things on the desk where you like them.", place: .editRoom)]),
        Group(name: "Kitten", tips: [
            RoomTip(text: "Click the cushion, the ledge or the house, and it goes there.", place: .room),
            RoomTip(text: "Click the kitten to pet it. On its cushion, it plays.", place: .room),
            RoomTip(text: "Press and hold the kitten to send it home, and ring the bell to call it.", place: .room)]),
        Group(name: "From any app", tips: [
            RoomTip(text: "Write on the leaf. You can drop a picture on it, too.", place: .leaf),
            RoomTip(text: "Copy something, then pin it with your own keys: switch it on under “Shortcuts”.", place: .shortcuts)])
    ]
}
