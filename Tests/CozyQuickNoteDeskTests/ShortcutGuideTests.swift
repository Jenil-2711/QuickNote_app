import XCTest
@testable import CozyQuickNoteDesk

final class ShortcutGuideTests: XCTestCase {
    private var listed: String { ShortcutGuide.groups.flatMap(\.entries).map(\.keys).joined(separator: " ") }

    /// The menus are read as text, so that a new shortcut cannot be forgotten in Settings.
    func testEveryShortcutOfTheMenusIsInTheList() throws {
        let root = ProcessInfo.processInfo.environment["COZY_REPO"].map { URL(fileURLWithPath: $0) }
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let folder = root.appendingPathComponent("Sources/CozyQuickNoteDesk/App")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: folder.path), "the source is not here")
        let found = try NSRegularExpression(pattern: #"keyboardShortcut\((?:"(.)"|\.(\w+)Arrow), modifiers: (\[[^\]]*\]|\.command)\)"#)
        var count = 0
        for file in ["NotesCommands.swift", "RoomCommands.swift"] {
            let text = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
            for match in found.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                func part(_ i: Int) -> String { Range(match.range(at: i), in: text).map { String(text[$0]) } ?? "" }
                let key = part(1).isEmpty ? ["left": "←", "right": "→", "up": "↑", "down": "↓"][part(2)] ?? "?" : part(1).uppercased()
                let modifiers = part(3)
                let shown = (modifiers.contains("control") ? "⌃" : "") + (modifiers.contains("option") ? "⌥" : "") + (modifiers.contains("shift") ? "⇧" : "") + "⌘" + key
                XCTAssertTrue(listed.components(separatedBy: " ").contains(shown), "\(shown) in \(file) is not in Settings")
                count += 1
            }
        }
        XCTAssertGreaterThan(count, 20)
    }

    func testNothingIsListedTwice() {
        let titles = ShortcutGuide.groups.flatMap(\.entries).map(\.title), keys = listed.components(separatedBy: " ").filter { $0 != "…" }
        XCTAssertEqual(Set(titles).count, titles.count)
        XCTAssertEqual(Set(keys).count, keys.count)
        let tips = RoomTip.groups.flatMap(\.tips).map(\.text)
        XCTAssertEqual(Set(tips).count, tips.count)
    }
}
