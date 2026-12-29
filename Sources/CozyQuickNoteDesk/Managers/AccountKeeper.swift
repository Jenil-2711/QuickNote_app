import Foundation
import SwiftUI

/// Who you are, if you signed in. Without an account the app works as it always did.
struct Account: Codable, Equatable {
    var id: String
    var email: String
    var name: String

    static let longestName = 20
}

/// What can go wrong on the way, in words for you.
enum LoginProblem: LocalizedError, Equatable {
    /// You closed the window of Google. That is not a problem to talk about.
    case cancelled
    case offline, noDrive, mailbox, tooMany, codeIsOld
    case other(String)

    var errorDescription: String? {
        switch self {
        case .cancelled: return nil
        case .offline:   return "There is no connection to the internet. Try again when there is one."
        case .noDrive:   return "One box was not ticked. Try again, and on Google's page tick the box about the app's own data in your Google Drive. Without it, your notes have no place to be kept."
        case .mailbox:   return "The code could not be sent now. Please try again later. Until then you can go on without an account."
        case .tooMany:   return "That was a little fast. Wait a minute, then try again."
        case .codeIsOld: return "This code is too old. Send a new one."
        case .other(let reason): return reason
        }
    }
}

/// Everything that needs the internet, so that the rest can be tested without it.
@MainActor
protocol LoginService: AnyObject {
    /// The page of Google, in the browser's own window.
    func signIn() async throws -> Account
    /// The name in the account of whoever just signed in; nil when there is none yet.
    func nameInAccount() async throws -> String?
    /// Sends a code to that email and gives back a ticket with which it can be checked.
    func sendCode() async throws -> String
    func check(_ code: String, ticket: String) async throws -> Bool
    /// Makes the account.
    func join(as name: String) async throws
    func signOut() async
    /// Everything the app keeps online for this person.
    func deleteEverything() async throws
}

/// The way through the login pages.
@MainActor
final class AccountKeeper: ObservableObject {
    enum Step: Equatable {
        case first
        case code(email: String)
        case name(email: String)
        case unknown(email: String)
    }

    static let codeLength = 6

    @Published private(set) var account: Account?
    @Published private(set) var step = Step.first
    @Published private(set) var isBusy = false
    @Published private(set) var problem: String?
    /// The login page is in front of the room until you choose something.
    @Published private(set) var isShown: Bool
    /// There is somewhere to sign in to.
    let isAvailable: Bool

    /// The last changes are saved online, and the notes leave this Mac. If that is not possible, you stay logged in.
    var beforeLogOut: @MainActor () async throws -> Void = {}
    /// Nothing may be sent any more while everything is deleted.
    var beforeDelete: @MainActor () -> Void = {}
    /// Somebody came in, or left.
    var onChange: @MainActor () -> Void = {}

    private let service: LoginService?
    private let defaults: UserDefaults
    private let now: () -> Date
    private var visitor: Account?
    private var ticket: String?
    private var lastCode: Date?
    private static let accountKey = "account.me", skippedKey = "account.skipped"

    init(service: LoginService?, defaults: UserDefaults = .standard, now: @escaping () -> Date = { Date() }) {
        self.service = service
        self.defaults = defaults
        self.now = now
        isAvailable = service != nil
        let known = defaults.data(forKey: Self.accountKey).flatMap { try? JSONDecoder().decode(Account.self, from: $0) }
        account = service == nil ? nil : known
        isShown = service != nil && known == nil && !defaults.bool(forKey: Self.skippedKey)
    }

    // MARK: - The first page

    func signUp() async {
        await work { service in
            let visitor = try await service.signIn()
            self.visitor = visitor
            // Whoever has an account already just comes in.
            if let name = try await service.nameInAccount() { return self.enter(visitor, name) }
            try await self.send(service)
        }
    }

    func logIn() async {
        await work { service in
            let visitor = try await service.signIn()
            self.visitor = visitor
            if let name = try await service.nameInAccount() { self.enter(visitor, name) } else { self.step = .unknown(email: visitor.email) }
        }
    }

    /// Without an account. The page does not come back by itself; it is in Settings.
    func goOnWithout() {
        guard !isBusy else { return }
        defaults.set(true, forKey: Self.skippedKey)
        (step, problem, isShown) = (.first, nil, false)
    }

    // MARK: - No account found

    func signUpWithThisEmail() async {
        guard visitor != nil else { return back() }
        await work { try await self.send($0) }
    }

    /// Back to the first page, as if nobody had signed in.
    func back() {
        guard !isBusy else { return }
        (step, problem, visitor, ticket, lastCode) = (.first, nil, nil, nil, nil)
        if let service { Task { await service.signOut() } }
    }

    // MARK: - The code

    func sendAgain() async {
        if let lastCode, now().timeIntervalSince(lastCode) < 60 { return problem = LoginProblem.tooMany.errorDescription }
        await work { try await self.send($0) }
    }

    private func send(_ service: LoginService) async throws {
        guard let visitor else { throw LoginProblem.cancelled }
        ticket = try await service.sendCode()
        lastCode = now()
        step = .code(email: visitor.email)
    }

    /// Only the digits count, so a code may be pasted with spaces.
    static func digits(_ typed: String) -> String { String(typed.filter { $0.isASCII && $0.isNumber }.prefix(codeLength)) }

    func check(_ typed: String) async {
        let code = Self.digits(typed)
        guard code.count == Self.codeLength, let ticket, let visitor else { return }
        await work { service in
            guard try await service.check(code, ticket: ticket) else { throw LoginProblem.other("This is not the code from the email. Look again, or send a new one.") }
            self.ticket = nil
            self.step = .name(email: visitor.email)
        }
    }

    // MARK: - The name

    /// The name that Google knows, to begin with.
    var suggestedName: String { Self.tidy(visitor?.name.split(separator: " ").first.map(String.init) ?? "") }

    static func tidy(_ name: String) -> String { String(name.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(Account.longestName)) }

    func finish(name: String) async {
        let name = Self.tidy(name)
        guard !name.isEmpty, case .name = step, let visitor else { return }
        await work { service in
            try await service.join(as: name)
            self.enter(visitor, name)
        }
    }

    private func enter(_ visitor: Account, _ name: String) {
        let me = Account(id: visitor.id, email: visitor.email, name: name)
        account = me
        defaults.set(try? JSONEncoder().encode(me), forKey: Self.accountKey)
        defaults.removeObject(forKey: Self.skippedKey)
        (step, self.visitor, ticket, isShown) = (.first, nil, nil, false)
        onChange()
    }

    // MARK: - Later

    /// From Settings: the first page again.
    func showLogin() {
        guard isAvailable, account == nil else { return }
        (step, problem, isShown) = (.first, nil, true)
    }

    func logOut() async {
        guard account != nil else { return }
        await work { service in
            try await self.beforeLogOut()
            await self.leave(service)
            (self.step, self.isShown) = (.first, true)
        }
    }

    /// Google wants to see you again. It must be the same person: these notes belong to nobody else.
    func logInAgain() async {
        guard let me = account else { return }
        await work { service in
            guard try await service.signIn().id == me.id else {
                await service.signOut()
                throw LoginProblem.other("This is another Google account. Please choose \(me.email).")
            }
            self.onChange()
        }
    }

    /// Your notes stay on this Mac; online nothing is left.
    func deleteAccount() async {
        guard account != nil else { return }
        await work { service in
            self.beforeDelete()
            do { try await service.deleteEverything() } catch { self.onChange(); throw error }
            await self.leave(service)
            self.defaults.set(true, forKey: Self.skippedKey)
        }
    }

    /// The account was deleted on another Mac. The notes stay here.
    func accountIsGone() async {
        guard account != nil, let service else { return }
        await leave(service)
        defaults.set(true, forKey: Self.skippedKey)
    }

    private func leave(_ service: LoginService) async {
        await service.signOut()
        account = nil
        defaults.removeObject(forKey: Self.accountKey)
        onChange()
    }

    /// One thing at a time, and every problem in words.
    private func work(_ job: @escaping @MainActor (LoginService) async throws -> Void) async {
        guard let service, !isBusy else { return }
        (isBusy, problem) = (true, nil)
        do { try await job(service) } catch {
            problem = (error as? LoginProblem).map(\.errorDescription) ?? error.localizedDescription
        }
        isBusy = false
    }
}
