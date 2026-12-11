import XCTest
@testable import CozyQuickNoteDesk

private final class FakeReminders: ReminderScheduling {
    var scheduled: [UUID: Date] = [:]
    var scheduledText: [UUID: String] = [:]
    var cancelled: [UUID] = []
    var synced: [Note] = []
    func schedule(noteID: UUID, text: String, at date: Date) { scheduled[noteID] = date; scheduledText[noteID] = text }
    func cancel(noteID: UUID) { cancelled.append(noteID); scheduled[noteID] = nil }
    func syncAll(_ notes: [Note]) { synced = notes }
}

private final class MemoryNoteStore: NoteStoring {
    var saved: [Note] = []
    func load() throws -> [Note] { saved }
    func save(_ notes: [Note]) throws { saved = notes }
}

@MainActor
final class ReminderTests: XCTestCase {

    private func makeManager(_ store: MemoryNoteStore = MemoryNoteStore()) -> (NoteManager, FakeReminders, MemoryNoteStore) {
        let fake = FakeReminders()
        return (NoteManager(store: store, saveDelay: 60, reminders: fake), fake, store)
    }

    func testSettingAReminderSchedulesItAndSavesIt() {
        let (manager, fake, store) = makeManager()
        let note = manager.addNote(text: "call the bank", color: .sage)
        let when = Date().addingTimeInterval(3600)

        manager.setReminder(id: note.id, at: when)
        XCTAssertEqual(fake.scheduled[note.id], when)
        XCTAssertEqual(store.saved.first?.reminderDate, when)
    }

    func testATimeThatHasPassedIsIgnored() {
        let (manager, fake, _) = makeManager()
        let note = manager.addNote(text: "too late", color: .sage)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(-60))
        XCTAssertNil(manager.notes.first?.reminderDate)
        XCTAssertTrue(fake.scheduled.isEmpty)
    }

    func testClearingARemindercancelsIt() {
        let (manager, fake, _) = makeManager()
        let note = manager.addNote(text: "x", color: .peach)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(600))
        manager.clearReminder(id: note.id)
        XCTAssertNil(manager.notes.first?.reminderDate)
        XCTAssertTrue(fake.cancelled.contains(note.id))
    }

    func testFinishingANoteCancelsItsReminder() {
        let (manager, fake, _) = makeManager()
        let note = manager.addNote(text: "x", color: .peach)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(600))
        manager.complete(id: note.id)
        XCTAssertNil(manager.archivedNotes.first?.reminderDate)
        XCTAssertTrue(fake.cancelled.contains(note.id))
    }

    func testDeletingANoteCancelsItsReminder() {
        let (manager, fake, _) = makeManager()
        let note = manager.addNote(text: "x", color: .peach)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(600))
        manager.delete(id: note.id)
        XCTAssertTrue(fake.cancelled.contains(note.id))
    }

    func testEditingTheTextRefreshesTheNotification() {
        let (manager, fake, _) = makeManager()
        let note = manager.addNote(text: "old words", color: .lavender)
        manager.setReminder(id: note.id, at: Date().addingTimeInterval(600))
        manager.updateText(id: note.id, text: "new words")
        manager.saveNow()
        XCTAssertEqual(fake.scheduledText[note.id], "new words")
    }

    func testAtStartUpPastRemindersAreForgottenAndFutureOnesKept() {
        let store = MemoryNoteStore()
        let now = Date()
        func note(_ text: String, reminder: Date?) -> Note {
            Note(id: UUID(), text: text, color: .sage, design: .spiralBear, isCompleted: false,
                 createdAt: now, updatedAt: now, completedAt: nil, positionX: 0.5, positionY: 0.5,
                 tiltDegrees: 0, displayOrder: 1, isImportant: false, reminderDate: reminder)
        }
        store.saved = [note("past", reminder: now.addingTimeInterval(-300)),
                       note("future", reminder: now.addingTimeInterval(7200)),
                       note("none", reminder: nil)]
        let (manager, fake, _) = makeManager(store)

        manager.syncReminders()
        XCTAssertNil(manager.notes.first { $0.text == "past" }?.reminderDate)
        XCTAssertNotNil(manager.notes.first { $0.text == "future" }?.reminderDate)
        XCTAssertEqual(fake.synced.count, 3)
    }

    func testOlderFilesHaveNoReminderAndNewerOnesKeepIt() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        func json(_ extra: String) -> Data {
            Data("""
            {"id":"\(UUID().uuidString)","text":"t","color":"sage","shape":"tapePad","isCompleted":false,
            "createdAt":"2026-11-20T10:00:00Z","updatedAt":"2026-11-20T10:00:00Z",
            "positionX":0.4,"positionY":0.5,"tiltDegrees":1,"displayOrder":2\(extra)}
            """.utf8)
        }
        XCTAssertNil(try decoder.decode(Note.self, from: json("")).reminderDate)
        XCTAssertNotNil(try decoder.decode(Note.self, from: json(",\"reminderDate\":\"2026-12-24T09:00:00Z\"")).reminderDate)
    }

    // MARK: - The one-click choices

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: 0))!
    }

    func testPresetsOnAWednesdayMorning() {
        let calendar = utc
        let now = date(2, 10, in: calendar)                          // Wednesday 2 Dec 2026, 10:00
        let options = ReminderPresets.options(from: now, calendar: calendar)
        XCTAssertEqual(options.map(\.title), ["In 1 hour", "This evening, 6 pm", "Tomorrow, 9 am", "Next Monday, 9 am"])
        XCTAssertEqual(options[0].date, date(2, 11, in: calendar))
        XCTAssertEqual(options[1].date, date(2, 18, in: calendar))
        XCTAssertEqual(options[2].date, date(3, 9, in: calendar))
        XCTAssertEqual(options[3].date, date(7, 9, in: calendar))
    }

    func testThereIsNoEveningChoiceLateInTheDay() {
        let calendar = utc
        let now = date(2, 20, in: calendar)
        let titles = ReminderPresets.options(from: now, calendar: calendar).map(\.title)
        XCTAssertFalse(titles.contains("This evening, 6 pm"))
        XCTAssertTrue(titles.contains("Tomorrow, 9 am"))
    }
}
