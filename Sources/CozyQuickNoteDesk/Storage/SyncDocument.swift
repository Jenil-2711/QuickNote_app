import Foundation

/// Which change this is: how many changes of each Mac it has seen, and when it was made.
///
/// A change made after another one always has a later time, even if the clock of a Mac is wrong. So the latest one is
/// the same on every Mac, whatever is put together first.
struct SyncVersion: Codable, Equatable {
    var seen: [String: Int]
    var time: Int
    var by: String

    /// Something everybody has from the beginning: any change is newer.
    static let original = SyncVersion(seen: [:], time: 0, by: "")

    /// Whoever made this one knew the other.
    func covers(_ other: SyncVersion) -> Bool { other.seen.allSatisfy { (seen[$0.key] ?? 0) >= $0.value } }

    func joined(_ other: SyncVersion) -> SyncVersion {
        SyncVersion(seen: seen.merging(other.seen) { max($0, $1) }, time: max(time, other.time), by: by)
    }

    /// - Parameter count: how many changes this Mac has made to the whole thing. All parts count together: otherwise
    ///   whoever deletes it would seem to have seen a change of another part that was made meanwhile.
    func next(by mac: String, count: Int, now: Int) -> SyncVersion {
        var seen = seen
        seen[mac] = count + 1
        return SyncVersion(seen: seen, time: max(now, time + 1), by: mac)
    }
}

/// One part of a thing, such as the words of a note. Parts are independent: one Mac may move a note while the other writes in it.
struct SyncPart: Codable, Equatable {
    var value: String
    var version: SyncVersion

    private func isLater(than other: SyncPart) -> Bool {
        (version.time, version.by, value) > (other.version.time, other.version.by, other.value)
    }

    func merged(with other: SyncPart) -> SyncPart {
        var last = isLater(than: other) ? self : other
        last.version.seen = version.joined(other.version).seen
        return last
    }

    /// Both were made without knowing the other.
    func disagrees(with other: SyncPart) -> Bool {
        value != other.value && !version.covers(other.version) && !other.version.covers(version)
    }
}

/// A note, a board, a room or a string of yarn.
struct SyncItem: Codable, Equatable {
    var parts: [String: SyncPart] = [:]
    /// It was deleted for good. It stays gone unless it was changed on another Mac that did not know.
    var gone: SyncVersion?

    var isThere: Bool { !parts.isEmpty }

    /// Everything known about it.
    var version: SyncVersion { parts.values.map(\.version).reduce(gone ?? .original) { $0.joined($1) } }

    func merged(with other: SyncItem) -> SyncItem {
        var result = SyncItem(parts: parts.merging(other.parts) { $0.merged(with: $1) }, gone: nil)
        switch (gone, other.gone) {
        case let (one?, two?): result.gone = (one.time, one.by) > (two.time, two.by) ? one.joined(two) : two.joined(one)
        case let (one, two):   result.gone = one ?? two
        }
        if let gone = result.gone, result.parts.values.allSatisfy({ gone.covers($0.version) }) { result.parts = [:] }
        return result
    }
}

/// Everything one Mac knows. Each Mac writes only its own file and reads those of the others, so no Mac can overwrite
/// what another one wrote. Merging them gives the same result in any order.
struct SyncDocument: Codable, Equatable {
    /// A file with a higher number was written by a newer version of the app and is not touched.
    static let currentFormat = 1
    var format = currentFormat
    var items: [String: SyncItem] = [:]

    /// The part of which both versions are kept when two Macs changed it at the same time.
    static let precious = "text"

    // MARK: - What changed on this Mac

    /// Takes over what is on this Mac now.
    /// - Parameters:
    ///   - originals: things everybody begins with. Unchanged, they are older than everything else.
    ///   - mayGo: whether something that is missing now was really deleted. If not, it comes back.
    mutating func update(with things: [String: [String: String]], by mac: String, now: Date, originals: [String: [String: String]] = [:], mayGo: (String, SyncItem) -> Bool) {
        let now = Int(now.timeIntervalSince1970)
        for (id, parts) in things {
            var item = items[id] ?? SyncItem()
            let count = item.version.seen[mac] ?? 0
            for (name, value) in parts where item.parts[name]?.value != value {
                if item.parts[name] == nil, item.gone == nil, originals[id]?[name] == value {
                    item.parts[name] = SyncPart(value: value, version: .original)
                } else {
                    let known = (item.parts[name]?.version ?? .original).joined(item.gone ?? .original)
                    item.parts[name] = SyncPart(value: value, version: known.next(by: mac, count: count, now: now))
                }
            }
            items[id] = item
        }
        for (id, item) in items where item.isThere && things[id] == nil && mayGo(id, item) {
            items[id] = SyncItem(gone: item.version.next(by: mac, count: item.version.seen[mac] ?? 0, now: now))
        }
    }

    // MARK: - What changed on the others

    func merged(with other: SyncDocument) -> SyncDocument {
        var result = self
        result.format = max(format, other.format)
        var copies: [(String, SyncItem)] = []
        for (id, theirs) in other.items {
            guard let ours = items[id] else { result.items[id] = theirs; continue }
            let both = ours.merged(with: theirs)
            result.items[id] = both
            guard both.isThere, let one = ours.parts[Self.precious], let two = theirs.parts[Self.precious], one.disagrees(with: two) else { continue }
            let isOurs = both.parts[Self.precious]?.value == one.value
            if let copy = Self.copy(of: isOurs ? theirs : ours, id: id, beside: isOurs ? one : two) { copies.append(copy) }
        }
        for (id, copy) in copies { result.items[id] = result.items[id].map { $0.merged(with: copy) } ?? copy }
        return result
    }

    /// The version that did not win, as a thing of its own. Every Mac makes the same one, so there is only one of it,
    /// and it stays away once you delete it.
    private static func copy(of item: SyncItem, id: String, beside winner: SyncPart) -> (String, SyncItem)? {
        guard let words = item.parts[precious], !words.value.isEmpty, !winner.value.contains(words.value), let slash = id.firstIndex(of: "/") else { return nil }
        let name = "\(id)|\(words.version.time)|\(words.version.by)|\(words.value)"
        let parts = item.parts.mapValues { SyncPart(value: $0.value, version: words.version) }
        return (id[...slash] + stableID(for: name).uuidString, SyncItem(parts: parts))
    }

    /// The same id for the same name on every Mac.
    static func stableID(for name: String) -> UUID {
        func hash(_ start: UInt64) -> UInt64 { name.utf8.reduce(start) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 } }
        var bytes = withUnsafeBytes(of: hash(0xCBF2_9CE4_8422_2325).bigEndian, Array.init) + withUnsafeBytes(of: hash(0x9E37_79B9_7F4A_7C15).bigEndian, Array.init)
        bytes[6] = bytes[6] & 0x0F | 0x80
        bytes[8] = bytes[8] & 0x3F | 0x80
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }
}
