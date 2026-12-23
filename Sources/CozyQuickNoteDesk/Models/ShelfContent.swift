import Foundation
import CoreGraphics

/// A named book on the shelf.
struct ShelfBook: Codable, Equatable {
    enum Status: String, Codable, CaseIterable, Identifiable {
        case want, reading, finished
        var id: String { rawValue }
        var label: String {
            switch self {
            case .want: return "Want to read"
            case .reading: return "Reading"
            case .finished: return "Finished"
            }
        }
    }

    private(set) var title: String
    var status: Status

    static let longestTitle = 60

    /// Nil when there is no title left after tidying it up.
    init?(title: String, status: Status = .want) {
        let words = title.components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.controlCharacters)).filter { !$0.isEmpty }
        let tidy = String(words.joined(separator: " ").prefix(Self.longestTitle)).trimmingCharacters(in: .whitespaces)
        guard !tidy.isEmpty else { return nil }
        self.title = tidy
        self.status = status
    }
}

/// A photo in one of the picture frames.
struct FramePhoto: Codable, Equatable {
    /// Its name in the app's own folder of photos.
    var file: String
    /// True: fills the frame and may be cut at the edges. False: all of it is seen, with a cream border.
    var fills = true
    /// 1 or more; only when it fills the frame.
    var zoom = 1.0
    /// Which part is seen: 0 is the middle, -1 and 1 are the edges.
    var x = 0.0
    var y = 0.0

    static let zooms = 1.0...4.0

    /// Where the photo is drawn in an opening whose corner is at zero. It always keeps its proportions, and
    /// when it fills the frame it always covers all of it.
    func place(photo: CGSize, in opening: CGSize) -> CGRect {
        guard photo.width > 0, photo.height > 0 else { return .zero }
        let scale: CGFloat
        if fills {
            scale = max(opening.width / photo.width, opening.height / photo.height) * CGFloat(min(max(zoom, Self.zooms.lowerBound), Self.zooms.upperBound))
        } else {
            let border = 0.09 * min(opening.width, opening.height)
            scale = min((opening.width - 2 * border) / photo.width, (opening.height - 2 * border) / photo.height)
        }
        let size = CGSize(width: photo.width * scale, height: photo.height * scale)
        func start(_ whole: CGFloat, _ part: CGFloat, _ choice: Double) -> CGFloat {
            (whole - part) / 2 * (1 + (fills ? CGFloat(min(max(choice, -1), 1)) : 0))
        }
        return CGRect(x: start(opening.width, size.width, x), y: start(opening.height, size.height, y), width: size.width, height: size.height)
    }

    /// Moves the visible part by a drag of so many points in an opening of this size.
    mutating func drag(_ distance: CGSize, photo: CGSize, in opening: CGSize) {
        let place = place(photo: photo, in: opening)
        func moved(_ value: Double, _ distance: CGFloat, _ extra: CGFloat) -> Double {
            extra > 0.5 ? min(max(value - Double(distance / (extra / 2)), -1), 1) : 0
        }
        x = moved(x, distance.width, place.width - opening.width)
        y = moved(y, distance.height, place.height - opening.height)
    }
}

/// What you put on the shelves.
struct ShelfContent: Codable, Equatable {
    private(set) var books: [ShelfBook?]
    private(set) var photos: [FramePhoto?]

    static let empty = ShelfContent()

    init() {
        books = Array(repeating: nil, count: RoomLayout.books.count)
        photos = Array(repeating: nil, count: RoomLayout.photoFrames.count)
    }

    /// Saved content fits the shelves of this version, whatever is in the file.
    init(from decoder: Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        for (i, book) in ((try? values.decode([ShelfBook?].self, forKey: .books)) ?? []).enumerated() where books.indices.contains(i) {
            books[i] = book.flatMap { ShelfBook(title: $0.title, status: $0.status) }
        }
        for (i, photo) in ((try? values.decode([FramePhoto?].self, forKey: .photos)) ?? []).enumerated() where photos.indices.contains(i) {
            photos[i] = photo
        }
    }

    mutating func setBook(_ book: ShelfBook?, at index: Int) {
        if books.indices.contains(index) { books[index] = book }
    }

    mutating func setPhoto(_ photo: FramePhoto?, at index: Int) {
        if photos.indices.contains(index) { photos[index] = photo }
    }
}

/// The titles you can pick from: Resources/book_titles.txt, one on each line.
struct BookTitles {
    let all: [String]
    private let searchable: [String]

    init(_ titles: [String]) {
        all = titles
        searchable = titles.map(Self.simple)
    }

    /// Up to `limit` titles for what was typed: first those that begin with it (with or without "The" or
    /// "A"), then those with a word that begins with it, then the rest that contain it.
    func matches(_ typed: String, limit: Int = 6) -> [String] {
        let query = Self.simple(typed)
        guard !query.isEmpty else { return [] }
        var groups: [[String]] = [[], [], []]
        for (title, text) in zip(all, searchable) {
            guard let range = text.range(of: query) else { continue }
            if range.lowerBound == text.startIndex || Self.withoutArticle(text).hasPrefix(query) {
                groups[0].append(title)
            } else if text.contains(" " + query) {
                groups[1].append(title)
            } else {
                groups[2].append(title)
            }
        }
        return Array(groups.joined().prefix(limit))
    }

    /// The title as it is written in the list, when what was typed is exactly one of them.
    func exact(_ typed: String) -> String? {
        let query = Self.simple(typed)
        return searchable.firstIndex(of: query).map { all[$0] }
    }

    /// Without capitals, accents and punctuation, so "dont" finds "Don't".
    private static func simple(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
        let kept = folded.unicodeScalars.map { scalar -> String in
            if CharacterSet.alphanumerics.contains(scalar) { return String(scalar) }
            return "'’.,!?".unicodeScalars.contains(scalar) ? "" : " "
        }.joined()
        return kept.split(separator: " ").joined(separator: " ")
    }

    private static func withoutArticle(_ text: String) -> String {
        for article in ["the ", "a ", "an "] where text.hasPrefix(article) { return String(text.dropFirst(article.count)) }
        return text
    }
}
