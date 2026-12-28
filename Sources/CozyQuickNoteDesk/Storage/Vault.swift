import CryptoKit
import Foundation

enum SafeProblem: LocalizedError, Equatable {
    /// The file is encrypted and this Mac does not have its key.
    case needsKey
    case wrongKey
    case damaged
    case keychain(String)
    case notVerified(String)

    var errorDescription: String? {
        switch self {
        case .needsKey:             return "it is encrypted, and its key is not on this Mac"
        case .wrongKey:             return "This is not the recovery key for these notes. Nothing was changed."
        case .damaged:              return "the encrypted file is damaged"
        case .keychain(let reason): return "The Keychain could not keep the key (\(reason)). Nothing was changed."
        case .notVerified(let name): return "The encrypted copy of “\(name)” did not match. Nothing was changed."
        }
    }
}

/// The key that you keep yourself: 26 random letters and digits, and two that show typing mistakes.
/// Letters that look like digits do not occur, and are understood when you type them.
struct RecoveryKey: Equatable, Sendable {
    static let partCount = 7, partLength = 4
    private static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")          // 5 bits each
    private static let randomCount = partCount * partLength - 2

    let letters: String

    private init(checked letters: String) { self.letters = letters }

    /// Made by the random generator of the system, on this Mac: 130 bits.
    static func random() -> RecoveryKey {
        var system = SystemRandomNumberGenerator()
        let first = String((0..<randomCount).map { _ in alphabet[Int.random(in: 0..<alphabet.count, using: &system)] })
        return RecoveryKey(checked: first + check(first))
    }

    /// What somebody typed, with or without spaces. Nil when it cannot be right.
    init?(_ typed: String) {
        var clean = ""
        for letter in typed.uppercased() where !letter.isWhitespace && letter != "-" {
            switch letter {
            case "O":      clean.append("0")
            case "I", "L": clean.append("1")
            default:
                guard Self.alphabet.contains(letter) else { return nil }
                clean.append(letter)
            }
        }
        guard clean.count == Self.partCount * Self.partLength else { return nil }
        guard Self.check(String(clean.prefix(Self.randomCount))) == String(clean.suffix(2)) else { return nil }
        letters = clean
    }

    /// Seven parts of four.
    var parts: [String] {
        let all = Array(letters)
        return stride(from: 0, to: all.count, by: Self.partLength).map { String(all[$0..<($0 + Self.partLength)]) }
    }

    var shown: String { parts.joined(separator: " ") }

    private static func check(_ first: String) -> String {
        let hash = Array(SHA256.hash(data: Data(first.utf8)))
        let bits = Int(hash[0]) << 8 | Int(hash[1])
        return String([alphabet[bits >> 11], alphabet[(bits >> 6) & 31]])
    }
}

/// The everyday key, and how the recovery key opens it.
///
/// Every encrypted file begins with the same few bytes: a name, a random salt, and the everyday key itself, encrypted
/// with the recovery key. So each file, also a single old backup, can be opened with the recovery key alone.
/// The rest is the contents, encrypted with the everyday key (AES-GCM, which also notices any change).
struct Vault: Equatable, Sendable {
    private static let magic = Data("COZYSAFE1\n".utf8)
    private static let saltLength = 16, wrappedLength = 60
    private static var headerLength: Int { magic.count + saltLength + wrappedLength }

    private let key: SymmetricKey
    let recovery: RecoveryKey
    let header: Data

    /// A new random everyday key, for a new random recovery key.
    static func new() throws -> Vault {
        let recovery = RecoveryKey.random(), key = SymmetricKey(size: .bits256)
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let wrapped = try AES.GCM.seal(key.withUnsafeBytes { Data($0) }, using: wrapping(recovery, salt), authenticating: magic).combined
        guard let wrapped, salt.count == saltLength, wrapped.count == wrappedLength else { throw SafeProblem.damaged }
        return Vault(key: key, recovery: recovery, header: magic + salt + wrapped)
    }

    private init(key: SymmetricKey, recovery: RecoveryKey, header: Data) {
        (self.key, self.recovery, self.header) = (key, recovery, header)
    }

    /// Opens the lid of an encrypted file with the recovery key.
    init(file: Data, recovery: RecoveryKey) throws {
        guard Self.isSealed(file), file.count >= Self.headerLength else { throw SafeProblem.damaged }
        let header = Data(file.prefix(Self.headerLength))
        let salt = Data(header.dropFirst(Self.magic.count).prefix(Self.saltLength)), wrapped = Data(header.suffix(Self.wrappedLength))
        guard let box = try? AES.GCM.SealedBox(combined: wrapped),
              let key = try? AES.GCM.open(box, using: Self.wrapping(recovery, salt), authenticating: Self.magic) else { throw SafeProblem.wrongKey }
        self.init(key: SymmetricKey(data: key), recovery: recovery, header: header)
    }

    private static func wrapping(_ recovery: RecoveryKey, _ salt: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(recovery.letters.utf8)), salt: salt,
                               info: Data("Cozy Quick-Note Desk recovery".utf8), outputByteCount: 32)
    }

    static func isSealed(_ data: Data) -> Bool { data.starts(with: magic) }

    func seal(_ plain: Data) throws -> Data {
        guard let sealed = try AES.GCM.seal(plain, using: key, authenticating: header).combined else { throw SafeProblem.damaged }
        return header + sealed
    }

    func open(_ file: Data) throws -> Data {
        guard Self.isSealed(file), file.count > Self.headerLength else { throw SafeProblem.damaged }
        let lid = Data(file.prefix(Self.headerLength))
        // A file from another time may have another everyday key; the recovery key can still fit.
        let vault = lid == header ? self : try Vault(file: file, recovery: recovery)
        guard let box = try? AES.GCM.SealedBox(combined: Data(file.dropFirst(Self.headerLength))),
              let plain = try? AES.GCM.open(box, using: vault.key, authenticating: lid) else { throw SafeProblem.damaged }
        return plain
    }

    // MARK: - For the Keychain

    struct Stored: Codable, Equatable {
        let key: Data
        let recovery: String
        let header: Data
    }

    var stored: Stored { Stored(key: key.withUnsafeBytes { Data($0) }, recovery: recovery.letters, header: header) }

    init?(_ stored: Stored) {
        guard let recovery = RecoveryKey(stored.recovery), stored.key.count == 32, stored.header.count == Self.headerLength else { return nil }
        self.init(key: SymmetricKey(data: stored.key), recovery: recovery, header: stored.header)
    }
}
