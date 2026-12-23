import SwiftUI

/// The last thing that took notes away or changed several at once, and how those notes were before it.
struct UndoableStep: Identifiable {
    /// What undoing gives back. Everything else, such as words typed since then, stays as it is.
    enum Part { case state, places, look }

    let id = UUID()
    let date = Date()
    let message: String
    let before: [Note]
    var part = Part.state
    /// How large the notes were drawn before, if that changed.
    var zoomBefore: Double?
}

/// The app's "brain": holds the notes while the app runs and decides when to save.
/// The board window and the quick-capture leaf both share this one instance.
@MainActor
final class NoteManager: ObservableObject {
    static let shared = NoteManager(backups: BackupStore())

    @Published private(set) var notes: [Note] = []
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
    @Published private(set) var noteZoom: Double {
        didSet { defaults.set(noteZoom, forKey: Self.zoomKey) }
    }
    private static let zoomKey = "board.noteZoom"
    private let defaults: UserDefaults
    /// Plays a soft sound; set by the app, silent in tests.
    var play: @MainActor (SoundEffect) -> Void = { _ in }

    private let store: NoteStoring
    private let saveDelay: TimeInterval
    private let reminders: ReminderScheduling
    private let backups: BackupStore?
    private var pendingSave: Task<Void, Never>?
    private var reminderSweep: Task<Void, Never>?
    private var remindersNeedRefresh = false
    /// True while the notes file exists but could not be read; it is tried again before each save.
    private var earlierNotesMissing = false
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
        let zoom = defaults.object(forKey: Self.zoomKey) as? Double ?? 1
        noteZoom = min(max(zoom, Double(BoardTidy.smallestZoom)), 1)
        do {
            notes = try store.load()
        } catch {
            loadNotice = error.localizedDescription
            if case NoteStoreError.unreadable = error { earlierNotesMissing = true }
        }
    }

    // MARK: - Reading

    var activeNotes: [Note] {
        notes.filter { !$0.isCompleted && $0.deletedAt == nil }.sorted {
            ($0.isImportant ? 1 : 0, $0.displayOrder) < ($1.isImportant ? 1 : 0, $1.displayOrder)
        }
    }

    var archivedNotes: [Note] {
        notes.filter { $0.isCompleted && $0.deletedAt == nil }.sorted {
            ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
        }
    }

    /// Notes in the Trash, last deleted first.
    var trashedNotes: [Note] {
        notes.filter { $0.deletedAt != nil }.sorted {
            ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast)
        }
    }

    // MARK: - Changing notes

    @discardableResult
    func addNote(text: String, color: NoteColor, design: NoteDesign = NoteDesign.random()) -> Note {
        if activeNotes.isEmpty && noteZoom != 1 { noteZoom = 1 }          // an empty board starts at the usual size
        let spot = NotePlacement.freeSpot(avoiding: activeNotes.map {
            CGPoint(x: $0.positionX, y: $0.positionY)
        })
        let now = Date()
        let note = Note(
            id: UUID(), text: text, color: color, design: design,
            isCompleted: false, createdAt: now, updatedAt: now, completedAt: nil,
            positionX: spot.x, positionY: spot.y,
            tiltDegrees: Note.randomTilt(),
            displayOrder: nextDisplayOrder()
        )
        notes.append(note)
        saveNow()                      // adding is saved immediately
        play(.pin)
        return note
    }

    /// Adds a note only if it really reaches the disk. When it does not, the note is taken off the
    /// board again and false is returned, so the caller can keep the text where it was written.
    func addNoteIfSaved(text: String, color: NoteColor) -> Bool {
        let note = addNote(text: text, color: color)
        if warning == nil { return true }
        notes.removeAll { $0.id == note.id }
        return false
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

    func move(id: UUID, toX x: Double, y: Double) {
        guard let i = index(of: id) else { return }
        notes[i].positionX = min(max(x, Self.reachX.lowerBound), Self.reachX.upperBound)      // always reachable on the cork
        notes[i].positionY = min(max(y, Self.reachY.lowerBound), Self.reachY.upperBound)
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
        let spot = NotePlacement.freeSpot(avoiding: activeNotes.map {
            CGPoint(x: $0.positionX, y: $0.positionY)
        })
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

    private func moveToTrash(_ chosen: [Note], message: String) {
        lastStep = UndoableStep(message: message, before: chosen)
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
        if !notes[i].isCompleted { notes[i].displayOrder = nextDisplayOrder() }
        resumeReminder(at: i)
        saveNow()
        planReminderSweep()
    }

    func deleteForever(id: UUID) {
        reminders.cancel(noteID: id)
        notes.removeAll { $0.id == id && $0.deletedAt != nil }
        forgetStepIfNotesAreGone()
        saveNow()
    }

    func emptyTrash() {
        notes.removeAll { $0.deletedAt != nil }
        forgetStepIfNotesAreGone()
        saveNow()
    }

    /// Lets go of notes whose 30 days are over.
    func removeExpiredTrash(now: Date = Date()) {
        guard notes.contains(where: { $0.isTrashOver(now: now) }) else { return }
        notes.removeAll { $0.isTrashOver(now: now) }
        forgetStepIfNotesAreGone()
        saveNow()
    }

    // MARK: - Undo

    /// Takes back the last tick or delete. Anything written in those notes since then is kept.
    func undoLastStep() {
        guard let step = lastStep else { return }
        lastStep = nil
        if let zoom = step.zoomBefore { noteZoom = zoom }
        for old in step.before {
            guard let i = index(of: old.id) else { continue }
            switch step.part {
            case .places:
                notes[i].positionX = old.positionX
                notes[i].positionY = old.positionY
                notes[i].displayOrder = old.displayOrder
            case .look:
                notes[i].color = old.color
                notes[i].isImportant = old.isImportant
                notes[i].displayOrder = old.displayOrder
            case .state:
                notes[i].isCompleted = old.isCompleted
                notes[i].completedAt = old.completedAt
                notes[i].deletedAt = old.deletedAt
                notes[i].reminderDate = old.reminderDate
                resumeReminder(at: i)
            }
        }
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
        let restored = try backups.notes(in: backup)
        let current = notes
        saveNow()                                       // so the copy holds the very latest text
        if let warning { throw RestoreError.notSaved(warning) }
        try backups.backUpBeforeRestore()
        completing = []
        notes = restored
        saveNow()
        if let warning {
            notes = current
            throw RestoreError.notSaved(warning)
        }
        lastStep = nil
        syncReminders()
    }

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
        if earlierNotesMissing {
            recoverEarlierNotes()
            // Nothing new to keep: leave the unreadable file exactly where it is.
            if earlierNotesMissing && notes.isEmpty { return }
        }
        if !earlierNotesMissing { backUpToday() }
        if remindersNeedRefresh {
            remindersNeedRefresh = false
            for note in notes where note.deletedAt == nil {
                if let date = note.reminderDate { reminders.schedule(noteID: note.id, text: note.text, at: date) }
            }
        }
        do {
            try store.save(notes)
            earlierNotesMissing = false
            if warning != nil { warning = nil }
        } catch {
            warning = "Couldn't save your notes (\(error.localizedDescription)). Your text is still here and will be saved again on your next change."
        }
    }

    /// The notes file could not be opened earlier. If it can be now, its notes come back
    /// alongside anything written in the meantime.
    private func recoverEarlierNotes() {
        do {
            let earlier = try store.load()
            let known = Set(earlier.map(\.id))
            notes = earlier + notes.filter { !known.contains($0.id) }
            earlierNotesMissing = false
            loadNotice = nil
            reminders.syncAll(notes)
            planReminderSweep()
        } catch NoteStoreError.unreadable {
            // Still closed; the store moves it aside before anything replaces it.
        } catch {
            earlierNotesMissing = false
            loadNotice = error.localizedDescription
        }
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
