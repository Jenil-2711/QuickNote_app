import AppKit
import AuthenticationServices

/// The only place in the app that uses the internet, and only for people who sign in.
///
/// Google asks for the password on its own page; the app never sees it. What it gets is a key for one hidden folder in
/// the Drive of that person. It is kept in the Keychain of this Mac.
@MainActor
final class GoogleLogin: NSObject, LoginService, SyncPlace {
    static let shared = GoogleLogin()

    private let chest = KeychainChest(service: "dev.cozy.QuickNoteDesk.google", label: "Cozy Quick-Note Desk: your login with Google")
    /// Nothing of it is written to the disk.
    private let web = URLSession(configuration: .ephemeral)
    private var window: ASWebAuthenticationSession?
    private var keys: GoogleWords.Keys?
    private var keysEnd = Date.distantPast

    // MARK: - Signing in and out

    func signIn() async throws -> Account {
        let proof = GoogleWords.Proof(), state = GoogleWords.random(), id = GoogleWords.clientID
        guard let page = GoogleWords.page(clientID: id, proof: proof, state: state) else { throw LoginProblem.other("The page of Google could not be opened.") }
        let answer = try await open(page, scheme: GoogleWords.scheme(for: id))
        let code = try GoogleWords.code(in: answer, state: state)
        let new = try await askForKeys(["grant_type": "authorization_code", "code": code, "code_verifier": proof.secret, "redirect_uri": GoogleWords.redirect(for: id)])
        guard new.opensFolder else { throw LoginProblem.noDrive }
        guard let identity = new.identity, let person = GoogleWords.account(in: identity), let refresh = new.refresh else {
            throw LoginProblem.other("Google did not say who you are. Please try again.")
        }
        try chest.save(Data(refresh.utf8))
        return person
    }

    /// Forgets the key on this Mac. Your other Macs stay signed in.
    func signOut() async {
        chest.remove()
        (keys, keysEnd) = (nil, .distantPast)
    }

    private func open(_ page: URL, scheme: String) async throws -> URL {
        defer { window = nil }
        return try await withCheckedThrowingContinuation { waiting in
            let answer = Once(waiting)
            let window = ASWebAuthenticationSession(url: page, callbackURLScheme: scheme) { @Sendable url, problem in
                if let url { answer.resume(returning: url) } else if (problem as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                    answer.resume(throwing: LoginProblem.cancelled)
                } else {
                    answer.resume(throwing: LoginProblem.other(problem?.localizedDescription ?? "The page of Google was closed."))
                }
            }
            window.presentationContextProvider = self
            self.window = window
            // If it does not start, its answer above may never come, or come as well.
            if !window.canStart || !window.start() { answer.resume(throwing: LoginProblem.other("The page of Google could not be opened.")) }
        }
    }

    func deleteEverything() async throws {
        // The card goes last: as long as it is there, it can be tried again.
        let all = try await files()
        for file in all.filter({ $0.name != GoogleWords.accountFile }) + all.filter({ $0.name == GoogleWords.accountFile }) { try await delete(file.id) }
    }

    // MARK: - Keys

    private func askForKeys(_ fields: [String: String]) async throws -> GoogleWords.Keys {
        guard let url = URL(string: "https://oauth2.googleapis.com/token") else { throw LoginProblem.offline }
        var question = URLRequest(url: url)
        question.httpMethod = "POST"
        question.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        question.httpBody = GoogleWords.form(fields.merging(["client_id": GoogleWords.clientID]) { one, _ in one })
        let (data, status) = try await ask(question)
        guard status == 200, let new = try? JSONDecoder().decode(GoogleWords.Keys.self, from: data) else {
            throw LoginProblem.other(status == 400 || status == 401 ? "Your login has ended. Please log in again." : "Google gave no answer (\(status)). Please try again.")
        }
        (keys, keysEnd) = (new, Date().addingTimeInterval(TimeInterval(new.seconds - 60)))
        return new
    }

    /// Keys that still work. They are renewed about once an hour.
    private func workingKeys() async throws -> GoogleWords.Keys {
        if let keys, keysEnd > Date() { return keys }
        guard let saved = try chest.load() else { throw LoginProblem.other("Please log in again.") }
        return try await askForKeys(["grant_type": "refresh_token", "refresh_token": String(decoding: saved, as: UTF8.self)])
    }

    // MARK: - The code for a new email

    func sendCode() async throws -> String {
        struct Answer: Decodable { var ticket: String }
        let answer: Answer = try await askHelper("code", [:])
        return answer.ticket
    }

    func check(_ code: String, ticket: String) async throws -> Bool {
        struct Answer: Decodable { var answer: String }
        let answer: Answer = try await askHelper("check", ["code": code, "ticket": ticket])
        if answer.answer == "old" { throw LoginProblem.codeIsOld }
        return answer.answer == "yes"
    }

    private func askHelper<Answer: Decodable>(_ name: String, _ fields: [String: String]) async throws -> Answer {
        guard let url = URL(string: "\(GoogleWords.helper)/api/\(name)"), let identity = try await workingKeys().identity else { throw LoginProblem.mailbox }
        var question = URLRequest(url: url)
        question.httpMethod = "POST"
        question.setValue("application/json", forHTTPHeaderField: "Content-Type")
        question.httpBody = try JSONEncoder().encode(fields.merging(["identity": identity]) { one, _ in one })
        let (data, status) = try await ask(question)
        if status == 429 { throw LoginProblem.tooMany }
        guard status == 200, let answer = try? JSONDecoder().decode(Answer.self, from: data) else { throw LoginProblem.mailbox }
        return answer
    }

    // MARK: - The account in the hidden folder

    func nameInAccount() async throws -> String? {
        guard let file = try await files().first(where: { $0.name == GoogleWords.accountFile }) else { return nil }
        // An account whose card cannot be read is still an account.
        return (try? JSONDecoder().decode(GoogleWords.Card.self, from: try await read(file.id)))?.name ?? ""
    }

    func join(as name: String) async throws {
        let old = try await files().first { $0.name == GoogleWords.accountFile }
        try await write(try JSONEncoder().encode(GoogleWords.Card(name: name)), to: GoogleWords.accountFile, replacing: old?.id)
    }

    func files() async throws -> [GoogleWords.File] {
        var found: [GoogleWords.File] = [], page: String?
        repeat {
            let answer = try JSONDecoder().decode(GoogleWords.Files.self, from: try await drive(GoogleWords.list(after: page)))
            found += answer.files
            page = answer.nextPageToken
        } while page != nil
        return found
    }

    func read(_ id: String) async throws -> Data { try await drive(GoogleWords.contents(of: id)) }

    func write(_ data: Data, to name: String, replacing old: String?) async throws {
        if let old {
            _ = try await drive(GoogleWords.replace(old), "PATCH", data, "application/octet-stream")
        } else {
            let cut = "cozy-\(UUID().uuidString)"
            _ = try await drive(GoogleWords.new, "POST", GoogleWords.parcel(name: name, data: data, boundary: cut), "multipart/related; boundary=\(cut)")
        }
    }

    func delete(_ id: String) async throws { _ = try await drive(GoogleWords.file(id), "DELETE") }

    private func drive(_ url: URL?, _ method: String = "GET", _ body: Data? = nil, _ type: String? = nil) async throws -> Data {
        guard let url else { throw LoginProblem.offline }
        var question = URLRequest(url: url)
        question.httpMethod = method
        question.httpBody = body
        if let type { question.setValue(type, forHTTPHeaderField: "Content-Type") }
        question.setValue("Bearer \(try await workingKeys().access)", forHTTPHeaderField: "Authorization")
        let (data, status) = try await ask(question)
        switch status {
        case 200..<300: return data
        case 401: throw LoginProblem.other("Your login has ended. Please log in again.")
        case 403: throw LoginProblem.other("Google Drive did not allow this. It may be full, or busy. Please try again later.")
        default:  throw LoginProblem.other("Google Drive gave no answer (\(status)). Please try again.")
        }
    }

    private func ask(_ question: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, answer) = try await web.data(for: question)
            return (data, (answer as? HTTPURLResponse)?.statusCode ?? 0)
        } catch is URLError {
            throw LoginProblem.offline
        }
    }
}

/// The first answer counts.
private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: CheckedContinuation<URL, Error>?

    init(_ waiting: CheckedContinuation<URL, Error>) { self.waiting = waiting }

    private func take() -> CheckedContinuation<URL, Error>? {
        lock.lock()
        defer { lock.unlock() }
        defer { waiting = nil }
        return waiting
    }

    func resume(returning url: URL) { take()?.resume(returning: url) }
    func resume(throwing problem: Error) { take()?.resume(throwing: problem) }
}

extension GoogleLogin: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated { NSApp.keyWindow ?? NSApp.windows.first { $0.isVisible } ?? ASPresentationAnchor() }
    }
}
