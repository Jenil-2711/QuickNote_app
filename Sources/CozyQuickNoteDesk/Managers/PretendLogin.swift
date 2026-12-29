import Foundation

/// A login that only pretends, for the tests and for looking at the pages: nothing goes to the internet, and nothing is
/// kept. The code is always 123456.
@MainActor
final class PretendLogin: LoginService {
    nonisolated static var isWanted: Bool { ProcessInfo.processInfo.environment["COZY_TRY_LOGIN"] != nil }

    var email = "mia@example.com"
    var accounts: [String: String] = [:]
    var problem: LoginProblem?
    private(set) var asked = 0, sent = 0, checked = 0
    private let delay: UInt64

    init(delay: Double = 0.8) { self.delay = UInt64(delay * 1_000_000_000) }

    private func wait() async throws {
        if delay > 0 { try await Task.sleep(nanoseconds: delay) }
        if let problem { throw problem }
    }

    func signIn() async throws -> Account {
        asked += 1
        try await wait()
        return Account(id: email, email: email, name: "Mia Example")
    }

    func nameInAccount() async throws -> String? { accounts[email] }

    func sendCode() async throws -> String {
        try await wait()
        sent += 1
        return "ticket"
    }

    func check(_ code: String, ticket: String) async throws -> Bool {
        try await wait()
        checked += 1
        return code == "123456"
    }

    func join(as name: String) async throws {
        try await wait()
        accounts[email] = name
    }

    func signOut() async {}

    func deleteEverything() async throws {
        try await wait()
        accounts[email] = nil
    }
}
