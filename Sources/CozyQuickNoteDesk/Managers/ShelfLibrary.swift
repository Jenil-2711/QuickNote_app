import SwiftUI

/// The named books and the photos on the shelves, remembered between launches.
@MainActor
final class ShelfLibrary: ObservableObject {
    static let shared = ShelfLibrary()

    @Published private(set) var content: ShelfContent {
        didSet { if content != oldValue, let data = try? JSONEncoder().encode(content) { defaults.set(data, forKey: Self.key) } }
    }
    let photos: PhotoStore

    private static let key = "room.shelf"
    private let defaults: UserDefaults

    /// Read when a book is opened for the first time.
    static let titles: BookTitles = {
        guard let url = AppResources.bundle.url(forResource: "book_titles", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return BookTitles([]) }
        return BookTitles(text.split(separator: "\n").map(String.init))
    }()

    init(defaults: UserDefaults = .standard, photos: PhotoStore = PhotoStore()) {
        self.defaults = defaults
        self.photos = photos
        content = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ShelfContent.self, from: $0) } ?? .empty
    }

    func setBook(_ book: ShelfBook?, at index: Int) { content.setBook(book, at: index) }

    /// Puts a copy of a picture into a frame. The copy that was there before is deleted; originals never are.
    func setPhoto(from original: URL, at index: Int) throws {
        guard content.photos.indices.contains(index) else { return }
        let name = try photos.add(original)
        let old = content.photos[index]
        content.setPhoto(FramePhoto(file: name, fills: old?.fills ?? true), at: index)
        if let old { photos.remove(old.file) }
    }

    func adjustPhoto(at index: Int, _ change: (inout FramePhoto) -> Void) {
        guard content.photos.indices.contains(index), var photo = content.photos[index] else { return }
        change(&photo)
        content.setPhoto(photo, at: index)
    }

    func removePhoto(at index: Int) {
        guard content.photos.indices.contains(index), let old = content.photos[index] else { return }
        content.setPhoto(nil, at: index)
        photos.remove(old.file)
    }
}
