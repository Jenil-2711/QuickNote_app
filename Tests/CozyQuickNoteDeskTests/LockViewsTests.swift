import LocalAuthentication
import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class LockViewsTests: XCTestCase {
    func testAnswersOfMacOS() {
        XCTAssertEqual(TouchKeeper.answer(to: LAError(.authenticationFailed)), .notMatched)
        XCTAssertEqual(TouchKeeper.answer(to: LAError(.biometryLockout)), .tooMany)
        XCTAssertEqual(TouchKeeper.answer(to: LAError(.passcodeNotSet)), .nothingToAsk)
        for code in [LAError.Code.userCancel, .systemCancel, .appCancel, .notInteractive] {
            XCTAssertEqual(TouchKeeper.answer(to: LAError(code)), .stopped)
        }
        XCTAssertEqual(TouchKeeper.answer(to: nil), .stopped)
    }

    func testRemindersKeepTheirWordsToThemselves() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "LockViewsTests-\(UUID().uuidString)"))
        XCTAssertEqual(SystemReminders.body(for: "call the bank", defaults: defaults), "call the bank")
        defaults.set(true, forKey: NotesLock.onKey)
        XCTAssertFalse(SystemReminders.body(for: "call the bank", defaults: defaults).contains("bank"))
    }

    func testTheCurtainsAreInTheApp() {
        for name in ["curtain_wide", "curtain_folded"] { XCTAssertNotNil(AppResources.image(name), name) }
    }

    func testTheCurtainsCanBeDrawn() {
        _ = NSApplication.shared
        let view = NSHostingView(rootView: Curtains(board: CGRect(x: 200, y: 200, width: 600, height: 320), areClosed: .constant(false)).frame(width: 1000, height: 640))
        view.frame = NSRect(x: 0, y: 0, width: 1000, height: 640)
        view.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(view.fittingSize.width, 0)
    }
}
