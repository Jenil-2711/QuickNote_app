import SwiftUI

/// The app's "brain": holds the notes while the app runs and decides when to save.
/// The board window and the quick-capture leaf both share this one instance.
@MainActor
final class NoteManager: ObservableObject {
    static let shared = NoteManager()

    @Published private(set) var notes: [Note] = []
    /// Shown on the board while saving fails; cleared by the next successful save.
    @Published var warning: String?
    /// A problem found while opening the notes file. It stays until you dismiss it, even when
    /// later saves succeed, so you cannot miss that earlier notes were set aside.
    @Published var loadNotice: String?

    private let store: NoteStoring
    private let saveDelay: TimeInterval
    private let reminders: ReminderScheduling
    private var pendingSave: Task<Void, Never>?
    private var reminderSweep: Task<Void, Never>?
    private var remindersNeedRefresh = false
    /// True while the notes file exists but could not be read; it is tried again before each save.
    private var earlierNotesMissing = false
    /// Notes that were just ticked and are still fading on the board.
    private var completing: Set<UUID> = []

    init(store: NoteStoring = JSONNoteStore(), saveDelay: TimeInterval = 0.5,
         reminders: ReminderScheduling = SystemReminders.shared) {
        self.store = store
        self.saveDelay = saveDelay
        self.reminders = reminders
        do {
            notes = try store.load()
        } catch {
            loadNotice = error.localizedDescription
            if case NoteStoreError.unreadable = error { earlierNotesMissing = true }
        }
    }

    // MARK: - Reading

    var activeNotes: [Note] {
        notes.filter { !$0.isCompleted }.sorted {
            ($0.isImportant ? 1 : 0, $0.displayOrder) < ($1.isImportant ? 1 : 0, $1.displayOrder)
        }
    }

    var archivedNotes: [Note] {
        notes.filter { $0.isCompleted }.sorted {
            ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
        }
    }

    // MARK: - Changing notes

    @discardableResult
    func addNote(text: String, color: NoteColor, design: NoteDesign = NoteDesign.random()) -> Note {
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
        notes[i].positionX = min(max(x, 0.05), 0.95)      // always reachable on the cork
        notes[i].positionY = min(max(y, 0.08), 0.84)
        notes[i].updatedAt = Date()
        scheduleSave()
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
        guard let i = index(of: id) else { return }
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

    func delete(id: UUID) {
        reminders.cancel(noteID: id)
        notes.removeAll { $0.id == id }
        saveNow()                      // deleting is saved immediately
    }

    /// Permanently removes every archived (completed) note in one go and returns how many were removed.
    @discardableResult
    func deleteAllArchived() -> Int {
        let count = notes.filter { $0.isCompleted }.count
        guard count > 0 else { return 0 }
        notes.removeAll { $0.isCompleted }
        saveNow()
        return count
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
        if remindersNeedRefresh {
            remindersNeedRefresh = false
            for note in notes {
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
        guard let i = index(of: id), !notes[i].isCompleted, date > Date() else { return }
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
