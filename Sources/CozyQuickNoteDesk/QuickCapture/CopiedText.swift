import AppKit

/// What you copied last, read when you press your keys. No permission is needed for this, and nothing else in
/// other apps can be seen.
struct CopiedText: Equatable {
    var text: String?
    /// The page it was copied from: some browsers write that down when you copy.
    var title: String?
    var address: String?
    /// A password manager marks what must not be kept.
    var isSecret = false

    private static let secretTypes: Set<String> = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword"]

    init(from board: NSPasteboard) {
        let types = Set((board.types ?? []).map(\.rawValue))
        if !types.isDisjoint(with: Self.secretTypes) { isSecret = true; return }
        text = board.string(forType: .string)
        title = board.string(forType: .init("public.url-name"))
        address = board.string(forType: .init("org.chromium.source-url")) ?? Self.safariPage(board.data(forType: .init("com.apple.webarchive")))
            ?? board.string(forType: .init("public.url"))
        // Some browsers copy a link without words.
        if (text ?? "").isEmpty { text = board.string(forType: .init("public.url")) }
    }

    /// Safari copies a small archive along; it begins with the address of the page.
    private static func safariPage(_ data: Data?) -> String? {
        guard let data, let archive = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let page = archive["WebMainResource"] as? [String: Any] else { return nil }
        return page["WebResourceURL"] as? String
    }

    var clipping: Clipping? { isSecret ? nil : Clipping(copied: text, title: title, address: address) }
}
