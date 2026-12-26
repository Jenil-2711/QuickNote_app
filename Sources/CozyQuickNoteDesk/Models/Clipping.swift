import Foundation

/// The page a text or a link comes from.
struct NoteSource: Codable, Equatable {
    var title: String
    var address: String

    var url: URL? { URL(string: address) }

    /// The address without what everybody knows, for reading.
    var shortAddress: String {
        var text = address
        for start in ["https://", "http://", "www."] where text.lowercased().hasPrefix(start) { text.removeFirst(start.count) }
        while text.hasSuffix("/") { text.removeLast() }
        return text
    }

    var site: String { shortAddress.components(separatedBy: CharacterSet(charactersIn: "/?#")).first ?? "" }

    /// Only pages of the web: never a file on your Mac, or something that would start an app.
    init?(title: String?, address: String?) {
        guard let address = address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty,
              !address.contains(where: \.isWhitespace), let parts = URLComponents(string: address),
              ["http", "https"].contains(parts.scheme?.lowercased() ?? ""), let host = parts.host, !host.isEmpty else { return nil }
        self.address = address
        self.title = ""
        let name = (title ?? "").split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        self.title = name.isEmpty ? Self.name(in: parts) ?? site : String(name.prefix(200))
    }

    /// A name made of the address: ".../energy/wind-turbines.html" is "Wind turbines". Nil when it says nothing.
    private static func name(in parts: URLComponents) -> String? {
        guard var last = parts.path.split(separator: "/").last.map(String.init) else { return nil }
        if let dot = last.lastIndex(of: "."), last.distance(from: dot, to: last.endIndex) <= 6 { last = String(last[..<dot]) }
        let words = last.replacingOccurrences(of: "[-_+]+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        let letters = words.filter(\.isLetter).count, digits = words.filter(\.isNumber).count
        guard letters >= 3, letters > digits, words.count <= 90, words.lowercased() != "index" else { return nil }
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// "Wind turbines · example.org"
    var line: String { title == site ? shortAddress : "\(title)  ·  \(site)" }
}

/// What you copied: words, or the address of a page.
struct Clipping: Equatable {
    enum Kind: Equatable { case snippet, link }

    let kind: Kind
    let text: String
    let source: NoteSource?

    /// - Words are a snippet, with the page they come from if that is known.
    /// - An address is a link, and so is a page without words.
    init?(copied: String?, title: String?, address: String?) {
        let words = (copied ?? "").trimmingCharacters(in: .whitespacesAndNewlines), page = NoteSource(title: title, address: address)
        if words.isEmpty {
            guard let page else { return nil }
            (kind, text, source) = (.link, page.title, page)
        } else if let link = NoteSource(title: words == page?.address ? title : nil, address: words.lowercased().hasPrefix("www.") ? "https://" + words : words) {
            (kind, text, source) = (.link, link.title, link)
        } else {
            (kind, text, source) = (.snippet, words, page)
        }
    }

    var board: NoteBoard { kind == .link ? .links : .snippets }
}
