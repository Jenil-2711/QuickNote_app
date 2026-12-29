import XCTest

/// What the app promises about privacy, checked in its source: it never looks into other apps, never presses keys
/// for you, and uses the internet in one place only: the login, if you want one.
final class PrivacyTests: XCTestCase {
    func testTheAppDoesNotUseWhatItPromisesNotToUse() throws {
        let root = ProcessInfo.processInfo.environment["COZY_REPO"].map { URL(fileURLWithPath: $0) }
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let folder = root.appendingPathComponent("Sources")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: folder.path), "the source is not here")
        let forbidden = ["AXUIElement", "AXIsProcessTrusted", "CGEvent(", "CGEventTap", "addGlobalMonitorForEvents", "CGWindowListCreateImage", "NWConnection", "NSAppleScript"]
        let internet = ["GoogleLogin.swift"], ways = ["URLSession", "ASWebAuthenticationSession", "contentsOf: URL(string"]
        var count = 0
        for case let file as URL in FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)! where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in forbidden { XCTAssertFalse(text.contains(word), "\(word) in \(file.lastPathComponent)") }
            if !internet.contains(file.lastPathComponent) { for word in ways { XCTAssertFalse(text.contains(word), "\(word) in \(file.lastPathComponent)") } }
            count += 1
        }
        XCTAssertGreaterThan(count, 80)
    }
}
