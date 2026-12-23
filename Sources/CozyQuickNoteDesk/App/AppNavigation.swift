import SwiftUI

enum RoomTab: String, CaseIterable, Identifiable {
    case board = "Board"
    case archive = "Archive"
    case trash = "Trash"
    var id: String { rawValue }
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
        if !isBoardLifted { isBoardLifted = true }
    }

    func restBoard() {
        if isBoardLifted { isBoardLifted = false }
    }

    /// The panel for the window, the weather and the light is open.
    @Published var showWindowPanel = false

    /// Asks a board note to take the cursor.
    @Published var focusRequest: UUID? {
        didSet { if focusRequest != nil { liftBoard() } }
    }
    /// Where in that note the cursor goes; nil leaves it where it was.
    var focusPlace: Int?

    /// Asks the board to tidy itself: only the board knows how large the notes are drawn.
    @Published var tidyRequest: TidyOrder?

    func tidy(_ order: TidyOrder) {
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
        NoteManager.shared.addNote(text: "", color: NoteColor.allCases.randomElement() ?? .yellow)
        tab = .board
        liftBoard()
    }

    /// Pins a ready-made note on the board and puts the cursor where the first words are missing.
    func addNote(from template: NoteTemplate) {
        let note = NoteManager.shared.addNote(text: template.text, color: template.color, design: template.design)
        tab = .board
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
        tab = note.isCompleted ? .archive : .board
        highlightedNoteID = note.id
        if !note.isCompleted {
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
