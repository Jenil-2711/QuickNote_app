import Foundation

/// A ready-made note to start from. Once it is on the board it is an ordinary note.
struct NoteTemplate: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var text: String
    var color: NoteColor
    var design: NoteDesign

    struct Group: Identifiable {
        let name: String
        let templates: [NoteTemplate]
        var id: String { name }
    }

    /// The templates that come with the app. The designs with printed tick boxes are left out, because
    /// they would show every box twice.
    static let groups: [Group] = [
        Group(name: "Everyday", templates: [
            builtIn(1, "Shopping list", .sage, .ringBinder, "**Shopping**\n☐ \n☐ \n☐ "),
            builtIn(2, "To-do list", .yellow, .tapePad, "**To do**\n☐ \n☐ \n☐ "),
            builtIn(3, "Daily plan", .peach, .spiralTab, "**Today**\n☐ Most important:\n☐ \n☐ \n_Evening:_"),
            builtIn(4, "Weekly goals", .lavender, .tornCupcake, "**This week**\n☐ Goal 1\n☐ Goal 2\n☐ Goal 3"),
            builtIn(5, "Habit tracker", .pink, .ringBinder, "**Habit:**\n☐ Mon\n☐ Tue\n☐ Wed\n☐ Thu\n☐ Fri\n☐ Sat\n☐ Sun"),
            builtIn(6, "Packing list", .cream, .tornCupcake, "**Packing**\n☐ Clothes\n☐ Charger\n☐ Documents\n☐ Toiletries")
        ]),
        Group(name: "Study", templates: [
            builtIn(7, "Assignment", .yellow, .spiralTab, "**Assignment:**\nDue:\n☐ Research\n☐ First draft\n☐ Check and submit"),
            builtIn(8, "Exam plan", .peach, .ringBinder, "**Exam:**\nDate:\n☐ Chapter 1\n☐ Chapter 2\n☐ Past papers"),
            builtIn(9, "Lecture notes", .lavender, .tornCupcake, "**Lecture:**\n- Key idea\n- Example\n_Ask about:_"),
            builtIn(10, "Coding problem", .sage, .spiralTab, "**Problem:**\nLink:\n- Idea\n- Time and space\n☐ Solve again")
        ]),
        Group(name: "Work", templates: [
            builtIn(11, "Meeting notes", .cream, .tapePad, "**Meeting:**\nWith:\n- Decided\n☐ Next step"),
            builtIn(12, "Project plan", .pink, .ringBinder, "**Project:**\nGoal:\n☐ Step 1\n☐ Step 2\n_Done when:_"),
            builtIn(13, "Job application", .sage, .tornCupcake, "**Company:**\nRole:\n☐ CV\n☐ Applied\n☐ Follow up")
        ]),
        Group(name: "Ideas", templates: [
            builtIn(14, "Idea", .yellow, .tapePad, "**Idea:**\n- Why it helps\n- First step"),
            builtIn(15, "Pros and cons", .peach, .spiralBear, "**Choice:**\n_For_\n- \n_Against_\n- "),
            builtIn(16, "To watch or read", .lavender, .spiralTab, "**Watch or read**\n☐ \n☐ \n_Best so far:_")
        ])
    ]

    private static func builtIn(_ number: UInt8, _ name: String, _ color: NoteColor, _ design: NoteDesign, _ text: String) -> NoteTemplate {
        NoteTemplate(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, number)),
                     name: name, text: text, color: color, design: design)
    }

    // MARK: - Your own

    /// A template made from a note: the same words, colour and design, with every box unticked.
    /// It is named after its first line. `taken` are names that exist already.
    init(from note: Note, taken: [String]) {
        id = UUID()
        text = note.text.components(separatedBy: "\n")
            .map { $0.hasPrefix(Checklist.done) ? Checklist.open + $0.dropFirst(Checklist.markLength) : $0 }
            .joined(separator: "\n")
        color = note.color
        design = note.design
        let base = Self.name(for: note.text)
        var name = base
        var number = 2
        while taken.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            name = "\(base) \(number)"
            number += 1
        }
        self.name = name
    }

    init(id: UUID, name: String, text: String, color: NoteColor, design: NoteDesign) {
        self.id = id
        self.name = name
        self.text = text
        self.color = color
        self.design = design
    }

    private static func name(for text: String) -> String {
        let signs = CharacterSet(charactersIn: "☐☑•:-").union(.whitespaces)
        let first = NoteMarkup.plain(text).components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: signs) }
            .first { !$0.isEmpty } ?? "My template"
        return first.count > 30 ? first.prefix(30).trimmingCharacters(in: .whitespaces) + "…" : first
    }

    /// Where to start writing: after the first line that ends with a colon, or in the first empty box or
    /// bullet, whichever comes first; otherwise at the end.
    static func writingPlace(in text: String) -> Int {
        var start = 0
        for line in text.components(separatedBy: "\n") {
            let length = (line as NSString).length
            if [Checklist.open, NoteMarkup.bulletMark].contains(line) { return start + length }
            if NoteMarkup.plain(line).hasSuffix(":") {
                return start + (line as NSString).range(of: ":", options: .backwards).location + 1       // inside the bold
            }
            start += length + 1
        }
        return (text as NSString).length
    }
}
