import SwiftUI

/// The last thing that took notes away or changed several at once, and how those notes were before it.
struct UndoableStep: Identifiable {
    /// What undoing gives back. Everything else, such as words typed since then, stays as it is.
    enum Part { case state, places, look, board, picture, yarn }

    let id = UUID()
    let date = Date()
    let message: String
    let before: [Note]
    var part = Part.state
    /// How large the notes were drawn before, if that changed.
    var zoomBefore: Double?
    /// The board that was deleted, if that was the step.
    var deletedBoard: UUID?
    /// The room that was deleted, with the boards that went with it.
    var deletedRoom: UUID?
    var boardsBefore: [NoteBoard] = []
    /// Strings of yarn that this step took off, or tied instead.
    var yarnsOff: [Yarn] = []
    var yarnsOn: [Yarn] = []
}

/// The app's "brain": holds the notes while the app runs and decides when to save.
/// The board window and the quick-capture leaf both share this one instance.
@MainActor
final class NoteManager: ObservableObject {
    static let shared = NoteManager(backups: BackupStore())

    @Published private(set) var notes: [Note] = []
    /// Also the deleted ones, as long as a note could come back to them.
    @Published private(set) var allBoards: [NoteBoard] = [.home]
    /// Also the deleted ones, as long as a note could come back to them.
    @Published private(set) var allRooms: [NoteRoom] = [.first]
    @Published private var shownRoomID = NoteRoom.first.id
    /// Called before you see another room: its light, its desk and its lock come first.
    var onRoom: @MainActor (UUID) -> Void = { _ in }
    /// Rooms were deleted, or came back: their locks go and come with them.
    var onRoomsGone: @MainActor (Set<UUID>) -> Void = { _ in }
    var onRoomsBack: @MainActor (Set<UUID>) -> Void = { _ in }
    @Published private var shownBoardID: UUID?
    /// The board with notes you looked at last: there you return when "Links" or "Snippets" is empty.
    private var lastNoteBoardID: UUID?
    /// Also those tied to notes that are in the Archive or the Trash now.
    @Published private(set) var yarns: [Yarn] = []
    /// Shown on the board while saving fails; cleared by the next successful save.
    @Published var warning: String?
    /// A problem found while opening the notes file. It stays until you dismiss it, even when
    /// later saves succeed, so you cannot miss that earlier notes were set aside.
    @Published var loadNotice: String?
    /// Set while today's backup could not be made. Saving goes on regardless.
    @Published private(set) var backupProblem: String?
    /// What "Undo" would take back.
    @Published private(set) var lastStep: UndoableStep?
    /// How large all notes on the board are drawn; 1 is their usual size. Tidying a full board makes them
    /// smaller, and tidying it again when there is room makes them larger.
    /// It always belongs to the board in the room, in whatever way that board came there.
    private(set) var noteZoom: Double {
        get { zooms[board.id] ?? savedZoom(of: board.id) }
        set {
            zooms[board.id] = newValue
            defaults.set(newValue, forKey: Self.zoomKey(board.id))
        }
    }
    @Published private var zooms: [UUID: Double] = [:]
    private static let shownKey = "board.shown", lastNotesKey = "board.lastNotes"
    private static func zoomKey(_ board: UUID) -> String { "board.noteZoom" + (board == NoteBoard.home.id ? "" : ".\(board.uuidString)") }
    private let defaults: UserDefaults
    /// Plays a soft sound; set by the app, silent in tests.
    var play: @MainActor (SoundEffect) -> Void = { _ in }
    /// You ticked a note; the kitten is happy about it.
    var onDone: @MainActor () -> Void = {}

    /// Something was written to the disk, for whoever takes it to your other Macs.
    var onSaved: @MainActor () -> Void = {}
    /// You went back to a backup: what is missing now is meant to be gone.
    var onReplaced: @MainActor () -> Void = {}

    private let store: NoteStoring
    private let saveDelay: TimeInterval
    private let reminders: ReminderScheduling
    private let backups: BackupStore?
    private var pendingSave: Task<Void, Never>?
    private var reminderSweep: Task<Void, Never>?
    private var remindersNeedRefresh = false
    /// True while the notes file exists but could not be read; it is tried again before each save.
    private var earlierNotesMissing = false
    /// The notes are encrypted and this Mac does not have their key. Nothing is written until it is there.
    @Published private(set) var needsKey = false
    /// Notes that were just ticked and are still fading on the board.
    private var completing: Set<UUID> = []

    init(store: NoteStoring = JSONNoteStore(), saveDelay: TimeInterval = 0.5,
         reminders: ReminderScheduling = SystemReminders.shared, backups: BackupStore? = nil,
         defaults: UserDefaults = .standard) {
        self.store = store
        self.saveDelay = saveDelay
        self.reminders = reminders
        self.backups = backups
        self.defaults = defaults
        do {
            let file = try store.loadFile()
            notes = file.notes
            allBoards = file.boards
            yarns = file.yarns
            allRooms = file.rooms
        } catch {
            if case NoteStoreError.needsKey = error { (earlierNotesMissing, needsKey) = (true, true) } else { loadNotice = error.localizedDescription }
            if case NoteStoreError.unreadable = error { earlierNotesMissing = true }
        }
        let last = RoomKeys.shown(in: defaults)
        shownRoomID = rooms.contains { $0.id == last } ? last : NoteRoom.first.id
        (shownBoardID, lastNoteBoardID) = shownBoards(in: shownRoomID)
    }

    /// The board you saw last in a room, and the last one with notes.
    private func shownBoards(in room: UUID) -> (UUID?, UUID?) {
        (defaults.string(forKey: RoomKeys.key(Self.shownKey, room)).flatMap(UUID.init), defaults.string(forKey: RoomKeys.key(Self.lastNotesKey, room)).flatMap(UUID.init))
    }

    private func savedZoom(of board: UUID) -> Double {
        let zoom = defaults.object(forKey: Self.zoomKey(board)) as? Double ?? 1
        return min(max(zoom, Double(BoardTidy.smallestZoom)), 1)
    }

    // MARK: - Reading

    /// The boards you can choose from, in the order of their tabs. There is always one for notes. Those for links and
    /// snippets are only there while something is on them.
    var boards: [NoteBoard] { boards(in: shownRoomID) }

    func boards(in room: UUID) -> [NoteBoard] {
        allBoards.filter { board in
            board.room == room && board.deletedAt == nil && (!board.hasStrips || notes.contains { $0.board == board.id && !$0.isCompleted && $0.deletedAt == nil })
        }
    }

    /// The boards to which you can pin a note.
    var noteBoards: [NoteBoard] { noteBoards(in: shownRoomID) }
    func noteBoards(in room: UUID) -> [NoteBoard] { allBoards.filter { $0.room == room && $0.deletedAt == nil && !$0.hasStrips } }
    /// Those of all rooms that are there.
    var noteBoardsEverywhere: [NoteBoard] { rooms.flatMap { noteBoards(in: $0.id) } }

    /// Where a new note goes: the board in the room, or the one before it while you look at links.
    var noteBoard: NoteBoard { board.hasStrips ? noteBoards.first { $0.id == lastNoteBoardID } ?? noteBoards.first ?? .home : board }

    /// The board in the room.
    var board: NoteBoard {
        let boards = boards
        return boards.first { $0.id == shownBoardID } ?? boards.first { $0.id == lastNoteBoardID } ?? boards.first ?? .home
    }

    func board(of note: Note) -> NoteBoard? { allBoards.first { $0.id == note.board } }

    /// "College  ·  " for the cards in the Archive and the Trash; nothing while there is only one board.
    func boardPrefix(for note: Note) -> String {
        guard let board = board(of: note) else { return "" }
        let gone = allRooms.first { $0.id == board.room && $0.deletedAt != nil }.map { $0.name + "  ·  " } ?? ""
        return gone + (allBoards.filter { $0.room == board.room }.count > 1 ? board.name + "  ·  " : "")
    }

    /// The notes on the board in the room.
    var activeNotes: [Note] { activeNotes(on: board.id) }

    func activeNotes(on board: UUID) -> [Note] {
        notes.filter { $0.board == board && !$0.isCompleted && $0.deletedAt == nil }.sorted {
            ($0.isImportant ? 1 : 0, $0.displayOrder) < ($1.isImportant ? 1 : 0, $1.displayOrder)
        }
    }

    var archivedNotes: [Note] {
        let here = boardIDs { $0.room == shownRoomID }
        return notes.filter { $0.isCompleted && $0.deletedAt == nil && here.contains($0.board) }.sorted {
            ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
        }
    }

    private func boardIDs(where isWanted: (NoteBoard) -> Bool) -> Set<UUID> { Set(allBoards.filter(isWanted).map(\.id)) }

    /// Notes in the Trash of this room, last deleted first. What was in a deleted room is in the Trash of every room.
    var trashedNotes: [Note] {
        let gone = Set(allRooms.filter { $0.deletedAt != nil }.map(\.id)), here = boardIDs { $0.room == shownRoomID || gone.contains($0.room) }
        return notes.filter { $0.deletedAt != nil && here.contains($0.board) }.sorted {
            ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast)
        }
    }

    // MARK: - Changing notes

    /// Without a board, the note goes to the one in the room.
    @discardableResult
    func addNote(text: String, color: NoteColor, design: NoteDesign = NoteDesign.random(), on chosen: UUID? = nil,
                 picture: NotePicture? = nil, at place: CGPoint? = nil) -> Note {
        let target = noteBoardsEverywhere.first { $0.id == chosen }?.id ?? noteBoard.id
        if activeNotes(on: target).isEmpty { useUsualSize(on: target) }
        let spot = place.map(Self.withinReach) ?? freeSpot(on: target)
        let now = Date()
        var note = Note(
            id: UUID(), text: text, color: color, design: design,
            isCompleted: false, createdAt: now, updatedAt: now, completedAt: nil,
            positionX: spot.x, positionY: spot.y,
            tiltDegrees: Note.randomTilt(),
            displayOrder: nextDisplayOrder()
        )
        note.board = target
        note.picture = picture
        notes.append(note)
        saveNow()                      // adding is saved immediately
        play(.pin)
        return note
    }

    /// Adds a note only if it really reaches the disk. When it does not, the note is taken off the
    /// board again and false is returned, so the caller can keep the text where it was written.
    func addNoteIfSaved(text: String, color: NoteColor, on board: UUID? = nil, picture: NotePicture? = nil) -> Bool {
        let note = addNote(text: text, color: color, on: board, picture: picture)
        if warning == nil {
            if boards.contains(where: { $0.id == note.board }) { show(note.board) }      // you stay in your room
            return true
        }
        notes.removeAll { $0.id == note.id }
        return false
    }

    /// An empty board starts with notes of the usual size.
    private func useUsualSize(on target: UUID) {
        if target == board.id {
            if noteZoom != 1 { noteZoom = 1 }
        } else {
            zooms[target] = nil
            defaults.removeObject(forKey: Self.zoomKey(target))
        }
    }

    private func freeSpot(on board: UUID) -> CGPoint {
        NotePlacement.freeSpot(avoiding: activeNotes(on: board).map { CGPoint(x: $0.positionX, y: $0.positionY) })
    }

    func updateText(id: UUID, text: String) {
        guard let i = index(of: id), notes[i].text != text else { return }
        notes[i].text = text
        notes[i].updatedAt = Date()
        if notes[i].reminderDate != nil { remindersNeedRefresh = true }   // the notification shows the text
        scheduleSave()                 // edits are saved ~0.5 s after you stop typing
    }

    func updateColor(id: UUID, color: NoteColor) {
        guard let i = index(of: id), notes[i].color != color else { return }
        notes[i].color = color
        notes[i].updatedAt = Date()
        scheduleSave()
    }

    /// Pictures that "Undo" could bring back, or that are not yet saved.
    var picturesInUse: [String] { (notes + (lastStep?.before ?? [])).compactMap { $0.picture?.file } }

    /// Puts a picture on a note, instead of the one it has, or takes it off (nil).
    func setPicture(_ picture: NotePicture?, of id: UUID) {
        guard let i = index(of: id), notes[i].picture != picture else { return }
        let message = picture == nil ? "Picture removed." : notes[i].picture == nil ? "Picture added." : "Picture replaced."
        lastStep = UndoableStep(message: message, before: [notes[i]], part: .picture)
        notes[i].picture = picture
        notes[i].updatedAt = Date()
        saveNow()
    }

    func move(id: UUID, toX x: Double, y: Double) {
        guard let i = index(of: id) else { return }
        let place = Self.withinReach(CGPoint(x: x, y: y))
        notes[i].positionX = Double(place.x)
        notes[i].positionY = Double(place.y)
        notes[i].updatedAt = Date()
        scheduleSave()
    }

    /// Puts the notes on the board in neat rows. `shape` tells how much room a note
    /// takes at its usual size on a board of size `board`.
    func tidy(_ order: TidyOrder, on board: CGSize, shape: (Note) -> CGRect) {
        let sorted = order.sorted(activeNotes)
        let arranged = BoardTidy.arrange(sorted.map(shape), on: board)
        guard !sorted.isEmpty, arranged.places.count == sorted.count else { return }
        lastStep = UndoableStep(message: "The board is tidy.", before: sorted, part: .places, zoomBefore: noteZoom)
        noteZoom = Double(arranged.zoom)
        let front = maxDisplayOrder()
        for (step, (note, place)) in zip(sorted, arranged.places).enumerated() {
            guard let i = index(of: note.id) else { continue }
            notes[i].positionX = Double(place.x)
            notes[i].positionY = Double(place.y)
            notes[i].displayOrder = front + 1 + step          // later notes lie on top where they must overlap
        }
        saveNow()
    }

    /// Where the middle of a note may be put by hand.
    private static let reachX = 0.05...0.95
    private static let reachY = 0.08...0.84

    /// Always reachable on the cork.
    private static func withinReach(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(Double(point.x), reachX.lowerBound), reachX.upperBound), y: min(max(Double(point.y), reachY.lowerBound), reachY.upperBound))
    }

    /// Moves a note a small step (keyboard and VoiceOver), as fractions of the board.
    func nudge(id: UUID, dx: Double, dy: Double) {
        guard let i = index(of: id) else { return }
        move(id: id, toX: notes[i].positionX + dx, y: notes[i].positionY + dy)
    }

    func bringToFront(id: UUID) {
        guard let i = index(of: id), notes[i].displayOrder != maxDisplayOrder() else { return }
        notes[i].displayOrder = nextDisplayOrder()
        scheduleSave()
    }

    /// Marks a note as important (a star, and it stays in front of the others) or clears the mark.
    func toggleImportant(id: UUID) {
        guard let i = index(of: id) else { return }
        notes[i].isImportant.toggle()
        notes[i].updatedAt = Date()
        if notes[i].isImportant { notes[i].displayOrder = nextDisplayOrder() }
        saveNow()
    }

    /// Completes a note once its fade on the board is over. Quitting in between still completes it.
    func complete(id: UUID, afterFade seconds: TimeInterval) {
        completing.insert(id)
        play(.tick)
        onDone()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, self.completing.contains(id) else { return }
            self.complete(id: id)
        }
    }

    /// The last thing the app does: finish fading notes and save.
    func prepareToQuit() {
        for id in completing { complete(id: id) }
        saveNow()
    }

    /// Completing never deletes: the note moves into the archive with its original data.
    func complete(id: UUID) {
        completing.remove(id)
        guard let i = index(of: id), notes[i].deletedAt == nil else { return }
        lastStep = UndoableStep(message: "Note filed in the Archive.", before: [notes[i]])
        notes[i].isCompleted = true
        notes[i].completedAt = Date()
        if notes[i].reminderDate != nil {          // a finished note needs no reminder
            notes[i].reminderDate = nil
            reminders.cancel(noteID: id)
        }
        saveNow()
    }

    /// Pins an archived note back on the board, unchecked and editable again.
    func restore(id: UUID) {
        guard let i = index(of: id) else { return }
        bringBack(notes[i].board)
        let spot = freeSpot(on: notes[i].board)
        notes[i].isCompleted = false
        notes[i].completedAt = nil
        notes[i].positionX = spot.x
        notes[i].positionY = spot.y
        notes[i].displayOrder = nextDisplayOrder()
        saveNow()
    }

    // MARK: - Trash

    /// Deleting is never final at first: the note rests in the Trash for 30 days.
    func moveToTrash(id: UUID) {
        guard let i = index(of: id), notes[i].deletedAt == nil else { return }
        moveToTrash([notes[i]], message: "Note moved to the Trash.")
    }

    // MARK: - Yarn

    /// The strings between notes on the board in the room.
    var shownYarns: [Yarn] {
        guard !yarns.isEmpty else { return [] }
        let here = Set(activeNotes.map(\.id))
        return yarns.filter { here.contains($0.from.note) && here.contains($0.to.note) }
    }

    /// Ties two notes on the board together. Between two notes there is one string: tied again, it moves to the new points.
    func tie(_ from: Yarn.End, to: Yarn.End) {
        let here = Set(activeNotes.map(\.id)), new = Yarn(from: from, to: to)
        guard from.note != to.note, here.contains(from.note), here.contains(to.note) else { return }
        let old = yarns.filter { $0.joinsSameNotes(as: new) }
        if old.contains(where: { Set([$0.from, $0.to]) == Set([from, to]) }) { return }
        yarns.removeAll { $0.joinsSameNotes(as: new) }
        yarns.append(new)
        if !old.isEmpty { lastStep = UndoableStep(message: "The yarn is tied to other points.", before: [], part: .yarn, yarnsOff: old, yarnsOn: [new]) }
        play(.pin)
        saveNow()
    }

    func untie(_ id: UUID) {
        guard let yarn = yarns.first(where: { $0.id == id }) else { return }
        lastStep = UndoableStep(message: "The yarn is taken off.", before: [], part: .yarn, yarnsOff: [yarn])
        yarns.removeAll { $0.id == id }
        saveNow()
    }

    /// Yarn cannot reach from one board to another. Returns what was taken off.
    private func untieAcrossBoards() -> [Yarn] {
        let boards = Dictionary(notes.map { ($0.id, $0.board) }, uniquingKeysWith: { first, _ in first })
        let apart = yarns.filter { boards[$0.from.note] != boards[$0.to.note] }
        if !apart.isEmpty { yarns.removeAll { apart.contains($0) } }
        return apart
    }

    private func forgetLooseYarn() {
        let ids = Set(notes.map(\.id))
        if yarns.contains(where: { !ids.contains($0.from.note) || !ids.contains($0.to.note) }) {
            yarns.removeAll { !ids.contains($0.from.note) || !ids.contains($0.to.note) }
        }
    }

    // MARK: - Rooms

    /// The rooms you can go to, in the order they were made.
    var rooms: [NoteRoom] { allRooms.filter { $0.deletedAt == nil } }
    /// The one you are in.
    var room: NoteRoom { allRooms.first { $0.id == shownRoomID } ?? .first }
    func room(of note: Note) -> NoteRoom? { board(of: note).flatMap { board in allRooms.first { $0.id == board.room } } }
    func noteCount(in room: UUID) -> Int { boards(in: room).reduce(0) { $0 + activeNotes(on: $1.id).count } }

    func enter(_ id: UUID) {
        guard id != shownRoomID, rooms.contains(where: { $0.id == id }) else { return }
        onRoom(id)
        lastStep = nil                                     // "Undo" is about what you see
        defaults.set(id.uuidString, forKey: RoomKeys.shown)
        (shownBoardID, lastNoteBoardID) = shownBoards(in: id)
        shownRoomID = id
    }

    /// A new room with one empty board; nil when there are as many as fit, or when it could not be saved.
    @discardableResult
    func addRoom(name: String) -> NoteRoom? {
        guard rooms.count < NoteRoom.most else { return nil }
        let new = NoteRoom(name: NoteRoom.tidyName(name, instead: "Room \(rooms.count + 1)"))
        allRooms.append(new)
        allBoards.append(.home(in: new.id))
        saveNow()
        if warning != nil {
            allRooms.removeAll { $0.id == new.id }
            allBoards.removeAll { $0.room == new.id }
            return nil
        }
        return new
    }

    func renameRoom(_ id: UUID, to name: String) {
        guard let i = allRooms.firstIndex(where: { $0.id == id }) else { return }
        allRooms[i].name = NoteRoom.tidyName(name, instead: allRooms[i].name)
        saveNow()
    }

    /// The first room always stays: it is where everything goes that has no other place.
    func canDeleteRoom(_ id: UUID) -> Bool { id != NoteRoom.first.id && rooms.contains { $0.id == id } }

    /// All its notes go to the Trash, also those from its Archive. The first one that is restored brings the room back.
    func deleteRoom(_ id: UUID) {
        guard canDeleteRoom(id), let i = allRooms.firstIndex(where: { $0.id == id }) else { return }
        let ids = boardIDs { $0.room == id }, boardsBefore = allBoards.filter { $0.room == id }
        let chosen = notes.filter { ids.contains($0.board) && $0.deletedAt == nil }
        if shownRoomID == id { enter(NoteRoom.first.id) }
        let now = Date()
        allRooms[i].deletedAt = now
        onRoomsGone([id])
        for k in allBoards.indices where allBoards[k].room == id { allBoards[k].deletedAt = allBoards[k].deletedAt ?? now }
        let gone = chosen.isEmpty ? "" : " \(Self.count(chosen)) moved to the Trash."
        moveToTrash(chosen, message: "The room “\(allRooms[i].name)” is deleted.\(gone)", room: id, boardsBefore: boardsBefore)
    }

    /// Takes a board with everything on it to another room. The last board for notes stays.
    func moveBoard(_ id: UUID, toRoom room: UUID) {
        guard let i = allBoards.firstIndex(where: { $0.id == id }), !allBoards[i].hasStrips, allBoards[i].room != room, rooms.contains(where: { $0.id == room }),
              noteBoards(in: allBoards[i].room).count > 1, noteBoards(in: room).count < NoteBoard.most else { return }
        let order = boards
        if board.id == id, let place = order.firstIndex(where: { $0.id == id }) { show(order[place == 0 ? 1 : place - 1].id) }
        allBoards[i].room = room
        saveNow()
    }

    // MARK: - Boards

    /// A board of another room takes you there first.
    func show(_ id: UUID) {
        if let other = allBoards.first(where: { $0.id == id && $0.deletedAt == nil })?.room, other != shownRoomID { enter(other) }
        guard boards.contains(where: { $0.id == id }) else { return }
        if shownBoardID != id {
            shownBoardID = id
            defaults.set(id.uuidString, forKey: RoomKeys.key(Self.shownKey, shownRoomID))
        }
        if !board.hasStrips, board.id != lastNoteBoardID {
            lastNoteBoardID = board.id
            defaults.set(board.id.uuidString, forKey: RoomKeys.key(Self.lastNotesKey, shownRoomID))
        }
    }

    /// A new, empty board, which is then the one in the room; nil when there are as many as fit.
    @discardableResult
    func addBoard(name: String, color: NoteColor, background: BoardBackground = .cork) -> NoteBoard? {
        guard noteBoards.count < NoteBoard.most else { return nil }
        var new = NoteBoard(name: NoteBoard.tidyName(name, instead: "Board \(noteBoards.count + 1)"), color: color, background: background)
        new.room = shownRoomID
        allBoards.append(new)
        show(new.id)
        saveNow()
        return new
    }

    /// Without a background, it keeps the one it has.
    func changeBoard(_ id: UUID, name: String, color: NoteColor, background: BoardBackground? = nil) {
        guard let i = allBoards.firstIndex(where: { $0.id == id }) else { return }
        allBoards[i].name = NoteBoard.tidyName(name, instead: allBoards[i].name)
        allBoards[i].color = color
        if let background { allBoards[i].background = background }
        saveNow()
    }

    /// Moves a tab one place to the left (-1) or to the right (1).
    func moveBoard(_ id: UUID, by step: Int) {
        let order = boards.map(\.id)
        guard let place = order.firstIndex(of: id), order.indices.contains(place + step),
              let a = allBoards.firstIndex(where: { $0.id == id }), let b = allBoards.firstIndex(where: { $0.id == order[place + step] }) else { return }
        allBoards.swapAt(a, b)
        saveNow()
    }

    func canDelete(_ id: UUID) -> Bool {
        guard let board = boards.first(where: { $0.id == id }) else { return false }
        return board.hasStrips || noteBoards.count > 1
    }

    /// Pins what the shortcut found. Its board is made with the first one. The room stays at the board it shows,
    /// because you are in another app. False when it did not reach the disk; then nothing is left behind.
    func pin(_ clipping: Clipping) -> Bool {
        let notesBefore = notes, boardsBefore = allBoards, target = stripBoard(clipping.kind == .link ? .links : .snippets)
        if let i = allBoards.firstIndex(where: { $0.id == target.id }) { allBoards[i].deletedAt = nil } else { allBoards.append(target) }
        // The same page again is not a second strip: it comes to the top.
        if clipping.kind == .link { notes.removeAll { $0.board == target.id && $0.source?.address == clipping.source?.address && !$0.isCompleted && $0.deletedAt == nil } }
        let now = Date(), same = notesBefore.first { $0.board == target.id && !$0.isCompleted && $0.deletedAt == nil && $0.source?.site == clipping.source?.site && $0.source != nil }
        var note = Note(id: UUID(), text: clipping.text, color: same?.color ?? NoteColor.allCases.randomElement() ?? .sage, design: .tapePad,
                        isCompleted: false, createdAt: now, updatedAt: now, completedAt: nil, positionX: 0.5, positionY: 0.5, tiltDegrees: 0, displayOrder: nextDisplayOrder())
        note.board = target.id
        note.source = clipping.source
        notes.append(note)
        saveNow()
        if warning != nil {
            (notes, allBoards) = (notesBefore, boardsBefore)
            return false
        }
        play(.pin)
        return true
    }

    /// The board for links or snippets in this room, also when it is not there yet.
    func stripBoard(_ kind: NoteBoard.Strips) -> NoteBoard { allBoards.first { $0.room == shownRoomID && $0.kind == kind } ?? .new(kind, in: shownRoomID) }

    /// The strips on a board, newest first.
    func strips(on board: UUID) -> [Note] { activeNotes(on: board).sorted { $0.createdAt > $1.createdAt } }

    /// Its notes go to the Trash, and bring the board back when they are restored. The last board for notes stays.
    func deleteBoard(_ id: UUID) {
        let order = boards
        guard canDelete(id), let place = order.firstIndex(where: { $0.id == id }), let i = allBoards.firstIndex(where: { $0.id == id }) else { return }
        let chosen = activeNotes(on: id)
        if board.id == id, order.count > 1 { show(order[place == 0 ? 1 : place - 1].id) }
        allBoards[i].deletedAt = Date()
        let gone = chosen.isEmpty ? "" : " \(Self.count(chosen)) moved to the Trash."
        moveToTrash(chosen, message: "The board “\(order[place].name)” is deleted.\(gone)", with: id)
    }

    /// Notes from the board in the room, or any other, go to `target`. They keep their places where there is room.
    func move(ids: Set<UUID>, to target: UUID) {
        guard let name = noteBoardsEverywhere.first(where: { $0.id == target })?.name else { return }
        let chosen = notes.filter { ids.contains($0.id) && $0.source == nil && $0.board != target && !$0.isCompleted && $0.deletedAt == nil }
        guard !chosen.isEmpty else { return }
        lastStep = UndoableStep(message: "\(Self.count(chosen)) moved to “\(name)”.", before: chosen, part: .board)
        if activeNotes(on: target).isEmpty { useUsualSize(on: target) }
        let there = activeNotes(on: target)
        for note in chosen.sorted(by: { $0.displayOrder < $1.displayOrder }) {
            guard let i = index(of: note.id) else { continue }
            if there.contains(where: { abs($0.positionX - note.positionX) < 0.08 && abs($0.positionY - note.positionY) < 0.14 }) {
                let spot = freeSpot(on: target)
                notes[i].positionX = spot.x
                notes[i].positionY = spot.y
            }
            notes[i].board = target
            notes[i].displayOrder = nextDisplayOrder()
        }
        let off = untieAcrossBoards()
        lastStep?.yarnsOff = off
        saveNow()
    }

    /// A deleted board returns with the first note that comes back to it.
    private func bringBack(_ id: UUID) {
        guard let i = allBoards.firstIndex(where: { $0.id == id }) else { return }
        if allBoards[i].deletedAt != nil { allBoards[i].deletedAt = nil }
        if let room = allRooms.firstIndex(where: { $0.id == allBoards[i].room }), allRooms[room].deletedAt != nil { bringBackRoom(room) }
    }

    /// A deleted room returns with the first note that comes back to it, and always has a board for notes.
    private func bringBackRoom(_ i: Int) {
        allRooms[i].deletedAt = nil
        onRoomsBack([allRooms[i].id])
        guard noteBoards(in: allRooms[i].id).isEmpty else { return }
        if let first = allBoards.firstIndex(where: { $0.room == allRooms[i].id && !$0.hasStrips }) { allBoards[first].deletedAt = nil } else { allBoards.append(.home(in: allRooms[i].id)) }
    }

    /// Forgets deleted boards to which no note can come back any more.
    private func forgetEmptyBoards() {
        let needed = Set(notes.map(\.board) + [lastStep?.deletedBoard].compactMap { $0 } + (lastStep?.boardsBefore ?? []).map(\.id))
        if allBoards.contains(where: { $0.deletedAt != nil && !needed.contains($0.id) }) {
            allBoards.removeAll { $0.deletedAt != nil && !needed.contains($0.id) }
        }
        let used = Set(allBoards.map(\.room) + [lastStep?.deletedRoom].compactMap { $0 })
        for room in allRooms where room.deletedAt != nil && !used.contains(room.id) {
            allRooms.removeAll { $0.id == room.id }
            RoomKeys.forget(room.id, in: defaults)
        }
    }

    // MARK: - Several notes at once

    /// The notes on the board among `ids`.
    private func onBoard(_ ids: Set<UUID>) -> [Note] { activeNotes.filter { ids.contains($0.id) } }

    private static func count(_ notes: [Note]) -> String { notes.count == 1 ? "1 note" : "\(notes.count) notes" }

    func complete(ids: Set<UUID>) {
        let chosen = onBoard(ids)
        guard !chosen.isEmpty else { return }
        lastStep = UndoableStep(message: "\(Self.count(chosen)) filed in the Archive.", before: chosen)
        let now = Date()
        for note in chosen {
            guard let i = index(of: note.id) else { continue }
            completing.remove(note.id)
            notes[i].isCompleted = true
            notes[i].completedAt = now
            if notes[i].reminderDate != nil {
                notes[i].reminderDate = nil
                reminders.cancel(noteID: note.id)
            }
        }
        play(.tick)
        onDone()
        saveNow()
    }

    func moveToTrash(ids: Set<UUID>) {
        let chosen = onBoard(ids)
        guard !chosen.isEmpty else { return }
        moveToTrash(chosen, message: "\(Self.count(chosen)) moved to the Trash.")
    }

    func setColor(_ color: NoteColor, ids: Set<UUID>) {
        changeLook(of: ids, message: "changed to \(color.label.lowercased()).") { $0.color = color }
    }

    /// Marks them all as important, or clears the mark when they all have it already.
    func toggleImportant(ids: Set<UUID>) {
        let mark = !onBoard(ids).allSatisfy(\.isImportant)
        changeLook(of: ids, message: mark ? "marked as important." : "no longer important.") { $0.isImportant = mark }
    }

    private func changeLook(of ids: Set<UUID>, message: String, _ change: (inout Note) -> Void) {
        let chosen = onBoard(ids)
        guard !chosen.isEmpty else { return }
        lastStep = UndoableStep(message: "\(Self.count(chosen)) \(message)", before: chosen, part: .look)
        for note in chosen {
            guard let i = index(of: note.id) else { continue }
            change(&notes[i])
            notes[i].updatedAt = Date()
        }
        saveNow()
    }

    /// Moves notes together, as fractions of the board. They stop together at the edge, so their
    /// arrangement stays the same.
    func moveTogether(ids: Set<UUID>, dx: Double, dy: Double) {
        let chosen = onBoard(ids)
        guard !chosen.isEmpty else { return }
        func limited(_ step: Double, _ places: [Double], _ range: ClosedRange<Double>) -> Double {
            let least = min(0, range.lowerBound - (places.min() ?? 0)), most = max(0, range.upperBound - (places.max() ?? 0))
            return min(max(step, least), most)
        }
        let x = limited(dx, chosen.map(\.positionX), Self.reachX), y = limited(dy, chosen.map(\.positionY), Self.reachY)
        lastStep = UndoableStep(message: "\(Self.count(chosen)) moved.", before: chosen, part: .places)
        for note in chosen {
            guard let i = index(of: note.id) else { continue }
            notes[i].positionX += x
            notes[i].positionY += y
            notes[i].updatedAt = Date()
        }
        saveNow()
    }

    /// Moves every archived (completed) note to the Trash and returns how many there were.
    @discardableResult
    func moveArchiveToTrash() -> Int {
        let archived = archivedNotes
        guard !archived.isEmpty else { return 0 }
        moveToTrash(archived, message: archived.count == 1 ? "1 note moved to the Trash."
                                                           : "\(archived.count) notes moved to the Trash.")
        return archived.count
    }

    private func moveToTrash(_ chosen: [Note], message: String, with board: UUID? = nil, room: UUID? = nil, boardsBefore: [NoteBoard] = []) {
        lastStep = UndoableStep(message: message, before: chosen, deletedBoard: board, deletedRoom: room, boardsBefore: boardsBefore)
        let now = Date()
        play(.rustle)
        for note in chosen {
            guard let i = index(of: note.id) else { continue }
            completing.remove(note.id)
            notes[i].deletedAt = now
            if notes[i].reminderDate != nil { reminders.cancel(noteID: note.id) }   // the time is kept, for a restore
        }
        saveNow()
    }

    /// Puts a note back where it was: on the board, or in the Archive if it was finished.
    func restoreFromTrash(id: UUID) {
        guard let i = index(of: id), notes[i].deletedAt != nil else { return }
        notes[i].deletedAt = nil
        if !notes[i].isCompleted {
            notes[i].displayOrder = nextDisplayOrder()
            bringBack(notes[i].board)
        } else if let home = board(of: notes[i])?.room, let room = allRooms.firstIndex(where: { $0.id == home && $0.deletedAt != nil }) {
            bringBackRoom(room)                            // or it would be in an Archive that nobody can open
        }
        resumeReminder(at: i)
        saveNow()
        planReminderSweep()
    }

    func deleteForever(id: UUID) {
        reminders.cancel(noteID: id)
        notes.removeAll { $0.id == id && $0.deletedAt != nil }
        forgetStepIfNotesAreGone()
        forgetEmptyBoards()
        forgetLooseYarn()
        saveNow()
    }

    func emptyTrash() {
        let gone = Set(trashedNotes.map(\.id))
        notes.removeAll { gone.contains($0.id) }
        forgetStepIfNotesAreGone()
        forgetEmptyBoards()
        forgetLooseYarn()
        saveNow()
    }

    /// Lets go of notes whose 30 days are over.
    func removeExpiredTrash(now: Date = Date()) {
        guard notes.contains(where: { $0.isTrashOver(now: now) }) else { return }
        notes.removeAll { $0.isTrashOver(now: now) }
        forgetStepIfNotesAreGone()
        forgetEmptyBoards()
        forgetLooseYarn()
        saveNow()
    }

    // MARK: - Undo

    /// Takes back the last tick or delete. Anything written in those notes since then is kept.
    func undoLastStep() {
        guard let step = lastStep else { return }
        lastStep = nil
        // You see what comes back: first the board, then its notes.
        if let id = step.deletedRoom, let i = allRooms.firstIndex(where: { $0.id == id }) {
            allRooms[i].deletedAt = nil
            onRoomsBack([id])
            for board in step.boardsBefore { if let k = allBoards.firstIndex(where: { $0.id == board.id }) { allBoards[k].deletedAt = board.deletedAt } }
            enter(id)
        }
        let returning = step.before.first { !$0.isCompleted && $0.deletedAt == nil }
        if let id = step.deletedBoard ?? returning?.board {
            bringBack(id)
            show(id)
        }
        if let zoom = step.zoomBefore { noteZoom = zoom }
        for old in step.before {
            guard let i = index(of: old.id) else { continue }
            switch step.part {
            case .places:
                notes[i].positionX = old.positionX
                notes[i].positionY = old.positionY
                notes[i].displayOrder = old.displayOrder
            case .board:
                notes[i].board = old.board
                bringBack(old.board)
                notes[i].positionX = old.positionX
                notes[i].positionY = old.positionY
                notes[i].displayOrder = old.displayOrder
            case .yarn:
                break                                   // see below
            case .picture:
                notes[i].picture = old.picture
            case .look:
                notes[i].color = old.color
                notes[i].isImportant = old.isImportant
                notes[i].displayOrder = old.displayOrder
            case .state:
                notes[i].isCompleted = old.isCompleted
                if !old.isCompleted && old.deletedAt == nil { bringBack(notes[i].board) }
                notes[i].completedAt = old.completedAt
                notes[i].deletedAt = old.deletedAt
                notes[i].reminderDate = old.reminderDate
                resumeReminder(at: i)
            }
        }
        if !step.yarnsOff.isEmpty || !step.yarnsOn.isEmpty {
            let on = Set(step.yarnsOn.map(\.id))
            yarns.removeAll { on.contains($0.id) }
            yarns += step.yarnsOff.filter { old in !yarns.contains { $0.joinsSameNotes(as: old) } }
            forgetLooseYarn()
        }
        // "Links" and "Snippets" are there again only now.
        if let id = returning?.board { show(id) }
        saveNow()
        planReminderSweep()
    }

    private func forgetStepIfNotesAreGone() {
        if let step = lastStep, step.before.contains(where: { index(of: $0.id) == nil }) { lastStep = nil }
    }

    /// Schedules a returning note's reminder again, or forgets it if its time has passed.
    private func resumeReminder(at i: Int) {
        guard let date = notes[i].reminderDate else { return }
        if date > Date() && !notes[i].isCompleted {
            reminders.schedule(noteID: notes[i].id, text: notes[i].text, at: date)
        } else {
            notes[i].reminderDate = nil
        }
    }

    // MARK: - Backups

    func listBackups() -> [BackupStore.Backup] { backups?.list() ?? [] }

    func showBackups() {
        if let folder = backups?.folder { NSWorkspace.shared.open(folder) }
    }

    /// Replaces all notes with those in a backup. The notes as they are now are copied first; if that
    /// copy cannot be made, or the backup cannot be read, nothing changes.
    func restore(from backup: BackupStore.Backup) throws {
        guard let backups else { return }
        let restored = try backups.file(in: backup)
        let current = notes, currentBoards = allBoards, currentYarns = yarns, currentRooms = allRooms
        saveNow()                                       // so the copy holds the very latest text
        if let warning { throw RestoreError.notSaved(warning) }
        try backups.backUpBeforeRestore()
        completing = []
        // What was in the Trash then gets its 30 days again: it may be the very note you are looking for.
        let now = Date()
        notes = restored.notes.map { old in
            var note = old
            if note.isTrashOver(now: now) { note.deletedAt = now }
            return note
        }
        allBoards = restored.boards
        yarns = restored.yarns
        allRooms = restored.rooms
        saveNow()
        if let warning {
            notes = current
            allBoards = currentBoards
            yarns = currentYarns
            allRooms = currentRooms
            throw RestoreError.notSaved(warning)
        }
        lastStep = nil
        let live = Set(rooms.map(\.id))
        onRoomsGone(Set(currentRooms.map(\.id)).subtracting(live))
        onRoomsBack(live)
        if !rooms.contains(where: { $0.id == shownRoomID }) { enter(NoteRoom.first.id) }
        show(board.id)
        syncReminders()
        onReplaced()
    }

    // MARK: - Your other Macs

    /// Everything as it is now.
    var file: NotesFile { NotesFile(notes: notes, boards: allBoards, yarns: yarns, rooms: allRooms) }
    /// Notes that could not be read may not look like notes that are gone.
    var isWhole: Bool { !earlierNotesMissing && !needsKey }

    /// Takes over what comes from your other Macs. False if it could not be saved; it is shown, and tried again.
    func adopt(_ file: NotesFile, keepingCopy: Bool = false) throws -> Bool {
        if keepingCopy {
            saveNow()
            if let warning { throw RestoreError.notSaved(warning) }
            try backups?.backUpBeforeRestore()
        }
        let before = Set(rooms.map(\.id))
        completing = []
        (notes, allBoards, yarns, allRooms) = (file.notes, file.boards, file.yarns, file.rooms)
        lastStep = nil                                     // it knew the notes as they were
        let live = Set(rooms.map(\.id))
        onRoomsGone(before.subtracting(live))
        onRoomsBack(live)
        if !live.contains(shownRoomID) { enter(NoteRoom.first.id) }
        show(board.id)
        saveNow()
        syncReminders()
        return warning == nil
    }

    /// Notes that waited for a picture are drawn again.
    func pictureArrived() { notes = notes }

    enum RestoreError: LocalizedError {
        case notSaved(String)
        var errorDescription: String? {
            switch self { case .notSaved(let reason): return reason }
        }
    }

    /// Once a day, before the notes file changes for the first time.
    private func backUpToday() {
        guard let backups else { return }
        do {
            try backups.backUpIfNeeded()
            if backupProblem != nil { backupProblem = nil }
        } catch {
            backupProblem = "Today's backup could not be made (\(error.localizedDescription)). Your notes are still being saved."
        }
    }

    // MARK: - Saving

    private func scheduleSave() {
        pendingSave?.cancel()
        let delay = saveDelay
        pendingSave = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes right now. If it fails, the text stays in the app, a warning appears,
    /// and the next change tries again.
    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        // The board in the room may just have become empty and left. Then the one you see now is the chosen one,
        // so that the next link does not take you back there.
        if !earlierNotesMissing, let shownBoardID, !boards.contains(where: { $0.id == shownBoardID }) { show(board.id) }
        if earlierNotesMissing {
            recoverEarlierNotes()
            // Nothing new to keep: leave the unreadable file exactly where it is.
            if earlierNotesMissing && notes.isEmpty && allBoards == [.home] && allRooms == [.first] { return }
        }
        if !earlierNotesMissing { backUpToday() }
        if remindersNeedRefresh {
            remindersNeedRefresh = false
            for note in notes where note.deletedAt == nil {
                if let date = note.reminderDate { reminders.schedule(noteID: note.id, text: note.text, at: date) }
            }
        }
        do {
            try store.save(NotesFile(notes: notes, boards: allBoards, yarns: yarns, rooms: allRooms))
            earlierNotesMissing = false
            if warning != nil { warning = nil }
            onSaved()
        } catch {
            warning = "Couldn't save your notes (\(error.localizedDescription)). Your text is still here and will be saved again on your next change."
        }
    }

    /// The notes file could not be opened earlier. If it can be now, its notes come back
    /// alongside anything written in the meantime.
    private func recoverEarlierNotes() {
        do {
            let earlier = try store.loadFile()
            let known = Set(earlier.notes.map(\.id)), knownBoards = Set(earlier.boards.map(\.id))
            allBoards = earlier.boards + allBoards.filter { !knownBoards.contains($0.id) && $0 != .home }
            notes = earlier.notes + notes.filter { !known.contains($0.id) }
            let knownRooms = Set(earlier.rooms.map(\.id))
            allRooms = earlier.rooms + allRooms.filter { !knownRooms.contains($0.id) }
            let whole = NotesFile(notes: notes, boards: allBoards, rooms: allRooms)
            (allBoards, allRooms) = (whole.boards, whole.rooms)
            let last = RoomKeys.shown(in: defaults)
            if last != shownRoomID, rooms.contains(where: { $0.id == last }) { enter(last) }
            yarns = earlier.yarns + yarns.filter { yarn in !earlier.yarns.contains { $0.id == yarn.id } }
            show(board.id)
            earlierNotesMissing = false
            loadNotice = nil
            needsKey = false
            reminders.syncAll(notes)
            planReminderSweep()
        } catch NoteStoreError.needsKey {
            needsKey = true
        } catch NoteStoreError.unreadable {
            // Still closed; the store moves it aside before anything replaces it.
        } catch {
            earlierNotesMissing = false
            loadNotice = error.localizedDescription
        }
    }

    // MARK: - Encryption

    /// The key may be there now.
    func openAgain() {
        guard needsKey else { return }
        recoverEarlierNotes()
        if !needsKey, !notes.isEmpty { saveNow() }
    }

    func recover(with key: RecoveryKey) throws {
        guard let file = store as? JSONNoteStore else { return }
        try file.recover(with: key)
        openAgain()
    }

    /// Goes on without the encrypted notes, which are kept beside the new ones.
    func beginWithoutLockedNotes() throws {
        guard needsKey, let file = store as? JSONNoteStore else { return }
        try file.setLockedNotesAside()
        (needsKey, earlierNotesMissing, warning) = (false, false, nil)
        if !notes.isEmpty { saveNow() }
    }

    // MARK: - Reminders

    /// Sets (or moves) a reminder. Past times and finished notes are ignored.
    func setReminder(id: UUID, at date: Date) {
        guard let i = index(of: id), !notes[i].isCompleted, notes[i].deletedAt == nil, date > Date() else { return }
        notes[i].reminderDate = date
        notes[i].updatedAt = Date()
        reminders.schedule(noteID: id, text: notes[i].text, at: date)
        saveNow()
        planReminderSweep()
    }

    func clearReminder(id: UUID) {
        guard let i = index(of: id), notes[i].reminderDate != nil else { return }
        notes[i].reminderDate = nil
        reminders.cancel(noteID: id)
        saveNow()
        planReminderSweep()
    }

    /// Called at start-up: forgets reminders whose time has passed and makes the notification
    /// system match the notes that are left.
    func syncReminders() {
        // Without the notes, every scheduled notification would look stale and be removed.
        guard !earlierNotesMissing else { return }
        removeExpiredTrash()
        sweepExpiredReminders()
        reminders.syncAll(notes)
        planReminderSweep()
    }

    /// Removes reminders that are due, so a bell never stays lit for a time that has gone by.
    func sweepExpiredReminders() {
        let now = Date()
        var changed = false
        for i in notes.indices {
            if let date = notes[i].reminderDate, date <= now {
                notes[i].reminderDate = nil
                changed = true
            }
        }
        if changed { saveNow() }
    }

    /// One sleeping task waits for the next reminder time and then tidies up. It costs nothing while it waits.
    private func planReminderSweep() {
        reminderSweep?.cancel()
        guard let next = notes.compactMap({ $0.reminderDate }).min() else { return }
        let wait = max(1, next.timeIntervalSinceNow + 1)
        reminderSweep = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.sweepExpiredReminders()
            self?.planReminderSweep()
        }
    }

    // MARK: - Helpers

    private func index(of id: UUID) -> Int? {
        notes.firstIndex { $0.id == id }
    }

    private func maxDisplayOrder() -> Int {
        notes.map(\.displayOrder).max() ?? 0
    }

    private func nextDisplayOrder() -> Int {
        maxDisplayOrder() + 1
    }
}
