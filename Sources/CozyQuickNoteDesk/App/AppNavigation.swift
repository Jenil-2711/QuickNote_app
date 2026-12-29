import SwiftUI

enum RoomTab: String, CaseIterable, Identifiable {
    case board = "Board"
    case archive = "Archive"
    case trash = "Trash"
    var id: String { rawValue }
}

/// What the panel for a board is open for.
enum BoardEditor: Equatable {
    /// A new board, and the notes that move to it.
    case new(Set<UUID>)
    case change(UUID)
}

/// What the panel for a room is open for.
enum RoomEditor: Equatable {
    case new
    case change(UUID)
}

/// Shared state for the room window: the current tab, and a note to draw attention to
/// (used when you open a note from search).
@MainActor
final class AppNavigation: ObservableObject {
    static let shared = AppNavigation()

    @Published var tab: RoomTab = .board
    @Published var highlightedNoteID: UUID?
    /// The board note being written in: the one the keyboard moves.
    @Published var focusedNoteID: UUID?
    /// The board rests a little smaller, so that you see the room; lifted, it is large and in front.
    @Published private(set) var isBoardLifted = false

    func liftBoard() {
        if !isBoardLifted, !NotesLock.shared.isLocked { isBoardLifted = true }
    }

    func restBoard() {
        if isBoardLifted { isBoardLifted = false }
    }

    /// The panel for the window, the weather and the light is open.
    @Published var showWindowPanel = false

    func sayGoodbyeToTheKitten() {
        guard let name = CatCompanion.shared.cat?.name else { return }
        CatCompanion.shared.letGo()
        tell("Goodbye, \(name)! To have a kitten again, choose Room > Get a Kitten in the menu bar, or look in Settings.")
    }

    /// The list of rooms, its panel, and the room you are asked about before it is deleted.
    @Published var showRooms = false
    @Published var roomEditor: RoomEditor?
    @Published var roomToDelete: NoteRoom?

    /// Goes to another room. What was being written is finished first.
    func enterRoom(_ id: UUID) {
        guard id != NoteManager.shared.room.id else { return }
        leaveQuietly()
        NoteManager.shared.enter(id)
    }

    func deleteRoom(_ id: UUID) {
        guard !NotesLock.shared.isHidden(id) else { return }
        if NoteManager.shared.room.id == id { leaveQuietly() }
        NoteManager.shared.deleteRoom(id)
    }

    private func leaveQuietly() {
        finishWriting()
        DeskArrangement.shared.finish()
        tab = .board
        restBoard()
        (boardEditor, boardToDelete, largePicture, focusedNoteID) = (nil, nil, nil, nil)
        (showWindowPanel, highlightedNoteID) = (false, nil)
    }

    /// Something lies over the board that the keys belong to.
    var hasPanel: Bool { boardEditor != nil || roomEditor != nil || largePicture != nil || boardToDelete != nil || roomToDelete != nil || showWelcome || AccountKeeper.shared.isShown }

    /// Nothing waits for you when the window is opened again.
    func closePanels() {
        (boardEditor, roomEditor, largePicture, boardToDelete, roomToDelete) = (nil, nil, nil, nil, nil)
        (showRooms, showWindowPanel) = (false, false)
    }

    @Published var boardEditor: BoardEditor?
    /// The picture that is shown large.
    @Published var largePicture: NotePicture?
    /// The note on which a picture would land.
    @Published var pictureTarget: UUID?
    /// The board you are asked about before it is deleted.
    @Published var boardToDelete: NoteBoard?

    /// Changes to another of your boards. What was being written is finished first.
    func showBoard(_ id: UUID) {
        if let room = NoteManager.shared.allBoards.first(where: { $0.id == id && $0.deletedAt == nil })?.room { enterRoom(room) }
        if NotesLock.shared.isLocked { return NotesLock.shared.whenOpen { self.showBoard(id) } }
        tab = .board
        guard id != NoteManager.shared.board.id else { return }
        finishWriting()
        NoteManager.shared.show(id)
    }

    func moveNotes(_ ids: Set<UUID>, to board: UUID) {
        finishWriting()
        NoteManager.shared.move(ids: ids, to: board)
    }

    func deleteBoard(_ id: UUID) {
        finishWriting()
        NoteManager.shared.deleteBoard(id)
    }

    private func finishWriting() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        BoardSelection.shared.clear()
    }

    func addBoard(name: String, color: NoteColor, background: BoardBackground = .cork, moving notes: Set<UUID>) {
        finishWriting()
        let manager = NoteManager.shared, before = manager.board.id
        guard let new = manager.addBoard(name: name, color: color, background: background) else { return }
        tab = .board
        if notes.isEmpty { return }
        // You stay where you are; the notes go.
        manager.show(before)
        manager.move(ids: notes, to: new.id)
    }

    /// Asks a board note to take the cursor.
    @Published var focusRequest: UUID? {
        didSet { if focusRequest != nil { liftBoard() } }
    }
    /// Where in that note the cursor goes; nil leaves it where it was.
    var focusPlace: Int?

    /// Asks the board to tidy itself: only the board knows how large the notes are drawn.
    @Published var tidyRequest: TidyOrder?

    func tidy(_ order: TidyOrder) {
        if NotesLock.shared.isLocked { return }
        tab = .board
        liftBoard()
        tidyRequest = order
    }

    struct Message: Identifiable {
        let id = UUID()
        let text: String
    }
    /// Shown at the bottom of the room for a few seconds.
    @Published var message: Message?

    func tell(_ text: String) {
        message = text.isEmpty ? nil : Message(text: text)
    }

    /// Pins a blank note on the board.
    func addBlankNote() {
        // While the notes are locked you write on the leaf.
        if NotesLock.shared.isLocked { return LeafCaptureController.shared.show() }
        let note = NoteManager.shared.addNote(text: "", color: NoteColor.allCases.randomElement() ?? .yellow)
        showBoard(note.board)                 // not where it is when you look at links
        liftBoard()
    }

    /// Pins a ready-made note on the board and puts the cursor where the first words are missing.
    func addNote(from template: NoteTemplate) {
        if NotesLock.shared.isLocked { return NotesLock.shared.whenOpen { self.addNote(from: template) } }
        let note = NoteManager.shared.addNote(text: template.text, color: template.color, design: template.design)
        showBoard(note.board)
        focusPlace = NoteTemplate.writingPlace(in: template.text)
        focusRequest = note.id
    }
    /// The welcome tour shows the first time the room opens, and again on request.
    @Published var showWelcome = !Onboarding.isDone()

    func finishWelcome() {
        Onboarding.markDone()
        showWelcome = false
    }

    func replayWelcome() {
        showWelcome = true
    }

    /// Puts the cursor in the next (or previous) board note, in the order they were made.
    func focusNote(step: Int) {
        guard !NotesLock.shared.isLocked, !NoteManager.shared.board.hasStrips else { return }
        let notes = NoteManager.shared.activeNotes.sorted { $0.createdAt < $1.createdAt }
        guard !notes.isEmpty else { return }
        tab = .board
        let current = notes.firstIndex { $0.id == focusedNoteID }
        let next = current.map { ($0 + step + notes.count) % notes.count } ?? (step > 0 ? 0 : notes.count - 1)
        NoteManager.shared.bringToFront(id: notes[next].id)
        focusRequest = notes[next].id
    }

    /// The text box with the cursor, for the checklist items in the Notes menu.
    var focusedTextBox: NoteTextView? {
        tab == .board ? focusedNoteID.flatMap { NoteTextView.view(for: $0) } : nil
    }

    func nudgeFocusedNote(dx: Double, dy: Double) {
        guard tab == .board, let id = focusedNoteID else { return }
        NoteManager.shared.nudge(id: id, dx: dx, dy: dy)
    }

    /// Jumps to a note, on the board or in the Archive, and gives it a glowing outline for a few seconds.
    func reveal(_ note: Note) {
        if let room = NoteManager.shared.room(of: note), room.deletedAt == nil { enterRoom(room.id) }
        if NotesLock.shared.isLocked { return NotesLock.shared.whenOpen { self.reveal(note) } }
        tab = note.isCompleted ? .archive : .board
        highlightedNoteID = note.id
        if !note.isCompleted {
            showBoard(note.board)
            NoteManager.shared.bringToFront(id: note.id)
            liftBoard()
        }

        let id = note.id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if self.highlightedNoteID == id { self.highlightedNoteID = nil }
        }
    }
}
