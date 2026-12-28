import Foundation

/// Where the everyday key is kept: the Keychain of the Mac, or a stand-in for tests.
protocol KeyChest {
    /// Nil when there is no key.
    func load() throws -> Data?
    func save(_ data: Data) throws
    func remove()
}

/// Everything that writes or reads your words goes through here. While encryption is off, it passes files on as they are.
final class NotesSafe: @unchecked Sendable {
    /// Reminders look at it, too.
    static let onKey = "safe.on"

    private struct Contents: Codable, Equatable {
        var current: Vault.Stored
        /// The key from before, while files are being changed to a new one.
        var previous: Vault.Stored?
    }

    private let chest: KeyChest
    private let defaults: UserDefaults
    private let lock = NSRecursiveLock()
    private var vaults: [Vault] = []
    private var hasAsked = false

    init(chest: KeyChest, defaults: UserDefaults) {
        self.chest = chest
        self.defaults = defaults
    }

    private(set) var isOn: Bool {
        get { defaults.bool(forKey: Self.onKey) }
        set { defaults.set(newValue, forKey: Self.onKey) }
    }

    /// The key in use. The Keychain is asked once, and only when there is something encrypted.
    var vault: Vault? { lock.withLock { known().first } }

    private func known() -> [Vault] {
        if vaults.isEmpty, !hasAsked {
            hasAsked = true
            if let data = try? chest.load(), let contents = try? JSONDecoder().decode(Contents.self, from: data) {
                vaults = [contents.current, contents.previous].compactMap { $0 }.compactMap(Vault.init)
            }
        }
        return vaults
    }

    /// You said no to the Keychain, and try again.
    func askAgain() { lock.withLock { if vaults.isEmpty { hasAsked = false } } }

    // MARK: - Files

    func open(_ data: Data) throws -> Data {
        guard Vault.isSealed(data) else { return data }
        return try lock.withLock {
            for vault in known() {
                do {
                    let plain = try vault.open(data)
                    if !isOn { isOn = true }                  // the settings were lost, the notes were not
                    return plain
                } catch SafeProblem.wrongKey { continue }
            }
            throw SafeProblem.needsKey
        }
    }

    /// Never writes readable words while encryption is on: without the key it writes nothing.
    func seal(_ data: Data) throws -> Data {
        guard isOn else { return data }
        guard let vault else { throw SafeProblem.needsKey }
        return try vault.seal(data)
    }

    // MARK: - Switching

    /// Encrypts everything, or changes everything to a new key. The key is safe in the Keychain before the first file changes.
    func use(_ new: Vault, in directory: URL) throws {
        try lock.withLock {
            // If the Keychain does not answer now, nothing is changed: the key in it may be the only one there is.
            let before = isOn ? known() : [], beforeInChest = try chest.load()
            if isOn && before.isEmpty { throw SafeProblem.needsKey }
            try SafeMover(directory: directory).move(from: before, to: new) {
                do {
                    try store(new, previous: before.first)
                } catch {
                    if let beforeInChest { try? chest.save(beforeInChest) } else { chest.remove() }
                    throw error
                }
                (vaults, hasAsked, isOn) = ([new] + before.prefix(1), true, true)
            }
            try store(new, previous: nil)
            vaults = [new]
        }
    }

    /// Makes ordinary files of everything. The key goes last.
    func switchOff(in directory: URL) throws {
        try lock.withLock {
            guard isOn else { return }
            let keys = known()
            if keys.isEmpty { throw SafeProblem.needsKey }
            try SafeMover(directory: directory).move(from: keys, to: nil) {}
            isOn = false
            vaults = []
            chest.remove()
        }
    }

    /// Finishes what was interrupted, such as by a power cut, and encrypts files that were put there.
    func finish(in directory: URL) throws {
        try lock.withLock {
            guard isOn, let current = known().first else { return }
            try SafeMover(directory: directory).move(from: known(), to: current) {}
            if vaults.count > 1 {
                try store(current, previous: nil)
                vaults = [current]
            }
        }
    }

    /// Encrypted notes from another Mac, or a lost Keychain: the recovery key opens them, and this Mac keeps the key again.
    func recover(_ file: Data, with recovery: RecoveryKey) throws {
        try lock.withLock {
            let found = try Vault(file: file, recovery: recovery)
            _ = try found.open(file)
            (vaults, hasAsked, isOn) = ([found], true, true)
            try store(found, previous: nil)
        }
    }

    /// You begin again without the encrypted notes. Their key, if there is one, is not touched.
    func letGo() { lock.withLock { (vaults, hasAsked, isOn) = ([], true, false) } }

    private func store(_ vault: Vault, previous: Vault?) throws {
        let contents = Contents(current: vault.stored, previous: previous?.stored)
        try chest.save(JSONEncoder().encode(contents))
        guard let back = try chest.load(), try JSONDecoder().decode(Contents.self, from: back) == contents else {
            throw SafeProblem.keychain("it gave back something else")
        }
    }
}
