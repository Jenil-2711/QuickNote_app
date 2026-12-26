import AppKit
import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class SettingsTests: XCTestCase {
    /// Every page can be laid out, and the window keeps its size.
    func testEveryPageFitsTheWindow() {
        let pages = SettingsPages.shared, before = pages.current
        defer { pages.current = before }
        for page in SettingsPage.allCases where page != .sounds {               // that page looks for your music
            pages.current = page
            let host = NSHostingView(rootView: SettingsView())
            host.frame = NSRect(x: 0, y: 0, width: 780, height: 620)
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.fittingSize.width, 780, accuracy: 1, page.label)
            XCTAssertEqual(host.fittingSize.height, 620, accuracy: 1, page.label)
        }
    }

    func testEveryPageHasItsOwnNameAndIcon() {
        XCTAssertEqual(Set(SettingsPage.allCases.map(\.label)).count, SettingsPage.allCases.count)
        for page in SettingsPage.allCases {
            XCTAssertNotNil(NSImage(systemSymbolName: page.icon, accessibilityDescription: nil), page.icon)
        }
    }
}
