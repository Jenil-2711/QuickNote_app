import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class NoteTemplateTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("cozy-tests-\(UUID().uuidString)")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    private func note(_ text: String) -> Note {
        let now = Date()
        return Note(id: UUID(), text: text, color: .pink, design: .tapePad, isCompleted: false, createdAt: now, updatedAt: now,
                    completedAt: nil, positionX: 0.5, positionY: 0.5, tiltDegrees: 0, displayOrder: 1)
    }

    private func library() -> TemplateLibrary { TemplateLibrary(store: TemplateStore(directory: directory)) }

    func testThereAreSixteenDifferentTemplates() {
        let all = NoteTemplate.groups.flatMap(\.templates)
        XCTAssertEqual(all.count, 16)
        XCTAssertEqual(Set(all.map(\.id)).count, 16)
        XCTAssertEqual(Set(all.map(\.name)).count, 16)
    }

    func testEveryTemplateHasABoldTitleAndNoVisibleMarks() {
        for template in NoteTemplate.groups.flatMap(\.templates) {
            let title = NoteMarkup.spans(in: template.text).first
            XCTAssertEqual(title?.style, .bold, template.name)
            XCTAssertEqual(title?.whole.location, 0, template.name)
            XCTAssertFalse(NoteMarkup.plain(template.text).contains("*"), template.name)
            XCTAssertFalse(NoteMarkup.plain(template.text).contains("_"), template.name)
        }
    }

    func testNoTemplateShowsItsBoxesTwice() {
        for template in NoteTemplate.groups.flatMap(\.templates) {
            XCTAssertFalse([.bowChecklist, .scallopChecklist].contains(template.design), template.name)
        }
    }

    func testWritingStartsWhereTheFirstWordsAreMissing() {
        func before(_ text: String) -> String { (text as NSString).substring(to: NoteTemplate.writingPlace(in: text)) }
        XCTAssertEqual(before("**Shopping**\n☐ \n☐ "), "**Shopping**\n☐ ")
        XCTAssertEqual(before("**Exam:**\nDate:"), "**Exam:")
        XCTAssertEqual(before("**This week**\n☐ Goal 1"), "**This week**\n☐ Goal 1")
        XCTAssertEqual(before(""), "")
    }

    func testANoteBecomesATemplateWithEveryBoxUnticked() {
        let template = NoteTemplate(from: note("**Gym:**\n☑ Squats\n☐ Rows ☑"), taken: [])
        XCTAssertEqual(template.name, "Gym")
        XCTAssertEqual(template.text, "**Gym:**\n☐ Squats\n☐ Rows ☑")
        XCTAssertEqual(template.color, .pink)
        XCTAssertEqual(template.design, .tapePad)
    }

    func testNamesAreShortAndNeverTheSame() {
        XCTAssertEqual(NoteTemplate(from: note("Gym"), taken: ["gym", "Gym 2"]).name, "Gym 3")
        XCTAssertEqual(NoteTemplate(from: note("\n☐ \n- Milk"), taken: []).name, "Milk")
        XCTAssertLessThanOrEqual(NoteTemplate(from: note(String(repeating: "long ", count: 30)), taken: []).name.count, 31)
    }

    func testYourTemplatesAreRememberedAndCanBeRemoved() throws {
        let first = library()
        first.add(from: note("Gym\n☐ Squats"))
        first.add(from: note("Trip"))
        XCTAssertEqual(library().saved.map(\.name), ["Gym", "Trip"])
        first.remove(id: first.saved[0].id)
        XCTAssertEqual(library().saved.map(\.name), ["Trip"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["templates.json"])
    }

    func testAnEmptyNoteIsNotSaved() {
        let library = library()
        library.add(from: note("  \n"))
        XCTAssertTrue(library.saved.isEmpty)
    }

    func testADamagedFileIsKept() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{ broken".utf8).write(to: directory.appendingPathComponent("templates.json"))
        let library = library()
        library.add(from: note("Gym"))
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertEqual(names.count, 2)
        XCTAssertTrue(names.contains { $0.hasPrefix("templates.damaged-") })
        XCTAssertEqual(self.library().saved.map(\.name), ["Gym"])
    }
}
