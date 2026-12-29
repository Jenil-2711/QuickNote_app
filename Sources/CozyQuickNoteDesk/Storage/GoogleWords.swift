import CryptoKit
import Foundation

/// What is said to Google and what it answers, without saying it: only addresses, forms and answers.
enum GoogleWords {
    /// Not a secret: everybody who has the app can read it. Empty means that there is no login yet.
    static let clientID = "573596508998-ftv4gve1gmgng8eil7ageepe75n17if6.apps.googleusercontent.com"
    /// Sends the code to a new email, and forgets it (the folder `server`).
    static let helper = "https://quicknoteapp-server.vercel.app"

    static var isReady: Bool { !clientID.isEmpty && !helper.isEmpty }

    /// Who you are, and one hidden folder that only this app can open. Nothing else of your Drive.
    static let folder = "https://www.googleapis.com/auth/drive.appdata"
    static let scopes = ["openid", "email", "profile", folder]

    /// The address with which Google comes back to the app: the client id, read backwards.
    static func scheme(for clientID: String) -> String { clientID.split(separator: ".").reversed().joined(separator: ".") }
    static func redirect(for clientID: String) -> String { scheme(for: clientID) + ":/login" }

    // MARK: - Signing in

    /// A new secret for each login. Only its fingerprint goes through the browser.
    struct Proof {
        let secret: String
        var fingerprint: String { GoogleWords.web(Data(SHA256.hash(data: Data(secret.utf8)))) }

        init(secret: String = GoogleWords.random()) { self.secret = secret }
    }

    static func random() -> String {
        var generator = SystemRandomNumberGenerator()
        return web(Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generator) }))
    }

    /// Base 64 as it is written in addresses.
    static func web(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    static func page(clientID: String, proof: Proof, state: String) -> URL? {
        var parts = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")
        parts?.queryItems = [URLQueryItem(name: "client_id", value: clientID), URLQueryItem(name: "redirect_uri", value: redirect(for: clientID)),
                             URLQueryItem(name: "response_type", value: "code"), URLQueryItem(name: "scope", value: scopes.joined(separator: " ")),
                             URLQueryItem(name: "code_challenge", value: proof.fingerprint), URLQueryItem(name: "code_challenge_method", value: "S256"),
                             URLQueryItem(name: "state", value: state), URLQueryItem(name: "prompt", value: "select_account")]
        return parts?.url
    }

    /// The code in the address with which Google came back. An answer to another question counts for nothing.
    static func code(in answer: URL, state: String) throws -> String {
        let items = URLComponents(url: answer, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state else { throw LoginProblem.other("The answer did not belong to this login. Please try again.") }
        if value("error") == "access_denied" { throw LoginProblem.cancelled }
        guard let code = value("code"), !code.isEmpty else { throw LoginProblem.other("Google did not let you in (\(value("error") ?? "no answer")).") }
        return code
    }

    static func form(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        func safe(_ text: String) -> String { text.addingPercentEncoding(withAllowedCharacters: allowed) ?? "" }
        return Data(fields.sorted { $0.key < $1.key }.map { "\(safe($0.key))=\(safe($0.value))" }.joined(separator: "&").utf8)
    }

    // MARK: - The hidden folder

    /// A file in the folder. Two files may have the same name there, so it is known by its id.
    struct File: Codable, Equatable { var id: String, name: String, modifiedTime: String? }
    struct Files: Decodable { var files: [File], nextPageToken: String? }

    static func list(after page: String? = nil) -> URL? {
        var parts = URLComponents(string: "https://www.googleapis.com/drive/v3/files")
        parts?.queryItems = [URLQueryItem(name: "spaces", value: "appDataFolder"), URLQueryItem(name: "pageSize", value: "1000"),
                             URLQueryItem(name: "fields", value: "nextPageToken,files(id,name,modifiedTime)")] + (page.map { [URLQueryItem(name: "pageToken", value: $0)] } ?? [])
        return parts?.url
    }

    static func file(_ id: String) -> URL? { URL(string: "https://www.googleapis.com/drive/v3/files/\(id)") }
    static func contents(of id: String) -> URL? { URL(string: "https://www.googleapis.com/drive/v3/files/\(id)?alt=media") }
    static func replace(_ id: String) -> URL? { URL(string: "https://www.googleapis.com/upload/drive/v3/files/\(id)?uploadType=media&fields=id,name,modifiedTime") }
    static let new = URL(string: "https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,modifiedTime")

    /// A new file: what it is called, and then what is in it.
    static func parcel(name: String, data: Data, boundary: String) -> Data {
        let about = (try? JSONEncoder().encode(About(name: name, parents: ["appDataFolder"]))) ?? Data()
        var parcel = Data("--\(boundary)\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n".utf8)
        parcel += about + Data("\r\n--\(boundary)\r\nContent-Type: application/octet-stream\r\n\r\n".utf8) + data + Data("\r\n--\(boundary)--\r\n".utf8)
        return parcel
    }
    private struct About: Encodable { var name: String, parents: [String] }

    /// The file that says that there is an account, and how you want to be called.
    static let accountFile = "account.json"
    struct Card: Codable, Equatable { var name: String }

    // MARK: - Answers

    /// Keys for a while, and the one that gets new ones.
    struct Keys: Decodable, Equatable {
        var access: String
        var refresh: String?
        var identity: String?
        var seconds: Int
        var scope: String?

        enum CodingKeys: String, CodingKey { case access = "access_token", refresh = "refresh_token", identity = "id_token", seconds = "expires_in", scope }
        /// On the page of Google the folder can be left out.
        var opensFolder: Bool { scope?.split(separator: " ").contains(Substring(GoogleWords.folder)) ?? false }
    }

    /// Who signed in. It came straight from Google over a safe connection, so its signature need not be checked here;
    /// the helper does check it.
    static func account(in identity: String) -> Account? {
        struct Person: Decodable { var sub: String, email: String, email_verified: Bool?, name: String?, given_name: String? }
        let parts = identity.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var text = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while text.count % 4 != 0 { text += "=" }
        guard let data = Data(base64Encoded: text), let person = try? JSONDecoder().decode(Person.self, from: data), person.email_verified != false else { return nil }
        return Account(id: person.sub, email: person.email, name: person.given_name ?? person.name ?? "")
    }
}
