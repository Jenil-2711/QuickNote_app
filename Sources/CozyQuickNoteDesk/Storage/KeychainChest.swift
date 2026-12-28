import Foundation
import Security

extension NotesSafe {
    static let shared = TestRun.isOn ? NotesSafe(chest: NoChest(), defaults: UserDefaults(suiteName: TestRun.folder.lastPathComponent) ?? .standard)
                                     : NotesSafe(chest: KeychainChest(), defaults: .standard)
}

/// While tests run: the Keychain is never asked.
private struct NoChest: KeyChest {
    func load() throws -> Data? { nil }
    func save(_ data: Data) throws { throw SafeProblem.keychain("not in tests") }
    func remove() {}
}

/// One entry in the login Keychain of this Mac. It does not go to iCloud, and macOS gives it only to this app.
struct KeychainChest: KeyChest {
    private let entry: [CFString: Any] = [kSecClass: kSecClassGenericPassword,
                                          kSecAttrService: "dev.cozy.QuickNoteDesk.notes",
                                          kSecAttrAccount: "key"]

    func load() throws -> Data? {
        var found: CFTypeRef?
        let question = entry.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        let status = SecItemCopyMatching(question as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw problem(status) }
        return found as? Data
    }

    func save(_ data: Data) throws {
        var status = SecItemUpdate(entry as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            let new = entry.merging([kSecValueData: data, kSecAttrLabel: "Cozy Quick-Note Desk: key for your notes", kSecAttrSynchronizable: false]) { $1 }
            status = SecItemAdd(new as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw problem(status) }
    }

    func remove() { SecItemDelete(entry as CFDictionary) }

    private func problem(_ status: OSStatus) -> SafeProblem {
        .keychain(SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)")
    }
}
