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
            // The smallest window is 620 high; the bar and the line at the bottom need some of it.
            let height = NSHostingView(rootView: LoginPanel(keeper: keeper, large: 109)).fittingSize.height
            XCTAssertGreaterThan(height, 200, page)
            XCTAssertLessThan(height, 510, page)
            let host = NSHostingView(rootView: LoginView(keeper: keeper))
            host.frame = NSRect(x: 0, y: 0, width: 920, height: 620)
            host.layoutSubtreeIfNeeded()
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

    func testTheSceneFollowsTheDay() throws {
        XCTAssertEqual(LoginScene.Hour(at: Daylight.day), .day)
        XCTAssertEqual(LoginScene.Hour(at: Daylight.sunset), .sunset)
        XCTAssertEqual(LoginScene.Hour(at: Daylight.night), .night)
        for hour in LoginScene.Hour.allCases {
            let image = try XCTUnwrap(AppResources.cgImage("login_\(hour.rawValue)"), hour.rawValue)
            XCTAssertEqual(CGSize(width: image.width, height: image.height), LoginLayout.size)
        }
        XCTAssertNotNil(AppResources.cgImage("login_leaf"))
        XCTAssertNotNil(AppResources.image("google_g"))
        // The kitten and the leaf are seen in every window, and the words never cover the leaf.
        for size in [CGSize(width: 920, height: 620), CGSize(width: 1200, height: 780), CGSize(width: 1728, height: 1050), CGSize(width: 1000, height: 1000)] {
            let place = LoginSceneView.place(in: size)
            XCTAssertGreaterThanOrEqual(place.maxX, size.width)
            XCTAssertLessThanOrEqual(place.minY, 0)
            XCTAssertGreaterThanOrEqual(place.maxY, size.height)
        }
    }

    /// The example from the standard (RFC 7636): only with real fingerprints does Google let anybody in.
    func testTheProofIsWhatGoogleExpects() {
        XCTAssertEqual(GoogleWords.Proof(secret: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk").fingerprint, "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    /// Tests run on a Mac with real notes, and perhaps with a real login.
    func testTestsNeverSignInOrSync() {
        SyncKeeper.shared.connect()
        XCTAssertEqual(SyncKeeper.shared.state, .off)
        XCTAssertFalse(AccountKeeper.shared.isAvailable)
        XCTAssertFalse(AccountKeeper.shared.isShown)
        XCTAssertFalse(SettingsPage.shown.contains(.account))
        for name in ["envelope", "sparkles", "arrow.right", "checkmark.seal", "person.crop.circle.badge.xmark"] { XCTAssertNotNil(NSImage(systemSymbolName: name, accessibilityDescription: nil), name) }
    }
}

@MainActor
final class RoomSyncTests: XCTestCase {
    func testTheLookOfARoomTravels() throws {
        let one = try XCTUnwrap(UserDefaults(suiteName: "RoomSyncTests-\(UUID().uuidString)")), two = try XCTUnwrap(UserDefaults(suiteName: "RoomSyncTests-\(UUID().uuidString)"))
        let rooms = [NoteRoom.first.id, UUID()]
        XCTAssertEqual(RoomSync.read(one, rooms: rooms), [:])          // a new Mac has nothing to say
        one.set("attic", forKey: RoomKeys.key("room.style", rooms[1]))
        one.set("night", forKey: RoomKeys.key("room.time", rooms[0]))
        one.set(try JSONEncoder().encode(LightColor.warmWhite), forKey: RoomKeys.key("room.lightsColor", rooms[1]))
        one.set("private", forKey: "leafDraft.text")
        let all = RoomSync.read(one, rooms: rooms)
        XCTAssertEqual(all.count, 3)
        XCTAssertEqual(RoomSync.write(all, two), Set(rooms))
        XCTAssertEqual(RoomSync.write(all, two), [])
        XCTAssertEqual(RoomSync.read(two, rooms: rooms), all)
        XCTAssertEqual(RoomChoice.saved(in: two, for: rooms[1]), .attic)
        // Nothing else can be written from outside.
        XCTAssertEqual(RoomSync.write(["safe.on|\(rooms[0].uuidString)": "sYES", "nonsense": "s"], two), [])
        XCTAssertNil(two.object(forKey: "safe.on"))
    }
}
