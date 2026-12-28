import Foundation

/// Tests run on the Mac of somebody who uses the app. They may never see the real notes, and never ask for the real key.
enum TestRun {
    /// The app itself never contains XCTest.
    static let isOn = NSClassFromString("XCTestCase") != nil

    /// An empty folder in place of the one with the notes, new for each run.
    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("CozyQuickNoteDesk-tests-\(UUID().uuidString)", isDirectory: true)
}
