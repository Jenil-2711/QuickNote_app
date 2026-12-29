import AppKit
import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class LoginViewTests: XCTestCase {
    func testEveryPageCanBeDrawnAndFits() async throws {
        _ = NSApplication.shared
        let service = PretendLogin(delay: 0), defaults = try XCTUnwrap(UserDefaults(suiteName: "LoginViewTests-\(UUID().uuidString)"))
        let keeper = AccountKeeper(service: service, defaults: defaults)
        func look(_ page: String) {
            let height = NSHostingView(rootView: LoginView(keeper: keeper)).fittingSize.height
            XCTAssertGreaterThan(height, 200, page)
            XCTAssertLessThan(height, 620, page)
        }
        look("first")
        await keeper.logIn()
        look("unknown")
        await keeper.signUpWithThisEmail()
        look("code")
        await keeper.check("000000")
        look("wrong code")
        await keeper.check("123456")
        look("name")
        await keeper.finish(name: "Mia")
        for one in [keeper, AccountKeeper(service: nil, defaults: defaults)] {
            let host = NSHostingView(rootView: VStack { AccountSettings(keeper: one) }.frame(width: 500))
            XCTAssertGreaterThan(host.fittingSize.height, 30)
        }
    }

    /// The example from the standard (RFC 7636): only with real fingerprints does Google let anybody in.
    func testTheProofIsWhatGoogleExpects() {
        XCTAssertEqual(GoogleWords.Proof(secret: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk").fingerprint, "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    /// Nobody sees a login that leads nowhere.
    func testTheAppHasNoLoginYet() {
        XCTAssertFalse(AccountKeeper.shared.isAvailable)
        XCTAssertFalse(AccountKeeper.shared.isShown)
        XCTAssertFalse(SettingsPage.shown.contains(.account))
        for name in ["envelope.badge", "checkmark.seal", "person.crop.circle.badge.xmark"] { XCTAssertNotNil(NSImage(systemSymbolName: name, accessibilityDescription: nil), name) }
    }
}
