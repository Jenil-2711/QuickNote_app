import AppKit
import SwiftUI
import XCTest
@testable import CozyQuickNoteDesk

@MainActor
final class SafeViewsTests: XCTestCase {
    private var directory: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("SafeViewsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "SafeViewsTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    /// These tests run on a Mac with real notes in it.
    func testTestsNeverComeNearTheRealNotesOrTheirKey() throws {
        XCTAssertTrue(TestRun.isOn)
        let real = try XCTUnwrap(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first).path
        for place in [JSONNoteStore.defaultDirectory, BackupStore().folder, TemplateStore().fileURL, PhotoStore().folder, NotePictures.shared.store.folder] {
            XCTAssertFalse(place.path.hasPrefix(real), place.path)
        }
        XCTAssertEqual(NoteManager.shared.notes, [])
        XCTAssertFalse(NoteManager.shared.needsKey)
        XCTAssertFalse(NotesSafe.shared.isOn)
        XCTAssertNil(NotesSafe.shared.vault)
        XCTAssertThrowsError(try NotesSafe.shared.use(Vault.new(), in: directory))
        XCTAssertFalse(NotesSafe.shared.isOn)
    }

    func testTheUnfinishedLeafIsEncryptedToo() throws {
        let safe = NotesSafe(chest: MemoryChest(), defaults: defaults)
        XCTAssertTrue(LeafDraft.write("half a thought", safe, defaults))
        XCTAssertEqual(defaults.string(forKey: "leafDraft.text"), "half a thought")
        try safe.use(Vault.new(), in: directory)
        XCTAssertEqual(LeafDraft.read(safe, defaults), "half a thought")
        XCTAssertTrue(LeafDraft.write("a whole thought", safe, defaults))
        XCTAssertNil(defaults.string(forKey: "leafDraft.text"))
        XCTAssertNil(defaults.data(forKey: "leafDraft.sealed")?.range(of: Data("thought".utf8)))
        XCTAssertEqual(LeafDraft.read(safe, defaults), "a whole thought")
        let withoutKey = NotesSafe(chest: MemoryChest(), defaults: defaults)
        XCTAssertFalse(LeafDraft.write("other", withoutKey, defaults))
        XCTAssertEqual(LeafDraft.read(safe, defaults), "a whole thought")
    }

    func testPicturesOnNotesAreEncryptedAndCanBeShown() throws {
        let safe = NotesSafe(chest: MemoryChest(), defaults: defaults), store = PhotoStore(directory: directory, name: "Pictures", safe: safe)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 40, pixelsHigh: 20, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false,
                                                    isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let before = try store.addPicture(png)
        try safe.use(Vault.new(), in: directory)
        let after = try store.addPicture(png)
        for picture in [before, after] {
            XCTAssertTrue(Vault.isSealed(try Data(contentsOf: store.folder.appendingPathComponent(picture.file))))
            XCTAssertEqual(store.image(picture.file)?.width, 40)
            XCTAssertEqual(store.image(picture.file, longestSide: 10)?.width, 10)
            XCTAssertTrue(try store.data(picture.file).starts(with: [0xFF, 0xD8]))            // an ordinary JPEG
        }
    }

    func testRemindersOfEncryptedNotesHaveNoWords() {
        defaults.set(true, forKey: NotesSafe.onKey)
        XCTAssertFalse(SystemReminders.body(for: "call the bank", defaults: defaults).contains("bank"))
    }

    func testThePanelsCanBeDrawn() {
        _ = NSApplication.shared
        for view in [AnyView(RecoveryPanel()), AnyView(SafeChoices())] {
            let host = NSHostingView(rootView: view.frame(width: 900, height: 600))
            host.frame = NSRect(x: 0, y: 0, width: 900, height: 600)
            host.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(host.fittingSize.width, 0)
        }
    }
}

private final class MemoryChest: KeyChest {
    private var data: Data?
    func load() throws -> Data? { data }
    func save(_ new: Data) throws { data = new }
    func remove() { data = nil }
}
