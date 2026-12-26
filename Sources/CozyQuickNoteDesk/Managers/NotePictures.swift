import AppKit
import ImageIO
import UniformTypeIdentifiers

/// A picture that is being dropped or pasted, wherever it comes from.
enum PictureSource {
    case file(URL)
    case data(Data)
    /// Some apps, such as Photos, write the file only when it is dropped.
    case promise(NSFilePromiseReceiver)

    private static let imageTypes: [NSPasteboard.PasteboardType] = [.png, .tiff, .init(UTType.jpeg.identifier), .init(UTType.heic.identifier)]
    private static let onlyImageFiles: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true,
                                                                              .urlReadingContentsConformToTypes: [UTType.image.identifier]]

    /// Only looks, without reading the picture.
    static func isIn(_ board: NSPasteboard) -> Bool {
        board.canReadObject(forClasses: [NSURL.self], options: onlyImageFiles) || promise(in: board) != nil || board.availableType(from: imageTypes) != nil
    }

    static func find(in board: NSPasteboard) -> PictureSource? {
        if let file = (board.readObjects(forClasses: [NSURL.self], options: onlyImageFiles) as? [URL])?.first { return .file(file) }
        if let promise = promise(in: board) { return .promise(promise) }
        for type in imageTypes {
            if let data = board.data(forType: type) { return .data(data) }
        }
        return nil
    }

    private static func promise(in board: NSPasteboard) -> NSFilePromiseReceiver? {
        let all = board.readObjects(forClasses: [NSFilePromiseReceiver.self], options: nil) as? [NSFilePromiseReceiver]
        return all?.first { $0.fileTypes.contains { (UTType($0) ?? UTType(filenameExtension: $0))?.conforms(to: .image) == true } }
    }

    /// Whether ⌘V should add a picture. Copied words stay words, also when a picture of them was copied along
    /// (as spreadsheets do); a picture copied in a browser may bring only its address.
    static func isForPasting(_ board: NSPasteboard) -> Bool {
        guard isIn(board) else { return false }
        if board.canReadObject(forClasses: [NSURL.self], options: onlyImageFiles) { return true }
        let words = (board.string(forType: .string) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty || (words.hasPrefix("http") && !words.contains { $0.isWhitespace })
    }
}

/// The app's own copies of the pictures on notes, in a "Pictures" folder beside the notes.
@MainActor
final class NotePictures: ObservableObject {
    static let shared = NotePictures()

    /// The picture on the leaf, until the note is pinned.
    @Published var onLeaf: NotePicture? = LeafDraft.picture {
        didSet { LeafDraft.picture = onLeaf }
    }

    let store = PhotoStore(name: "Pictures")
    private let cache = NSCache<NSString, CGImage>()
    /// Sharp on a large note, and small in memory.
    private static let shownSide = 900

    init() { cache.countLimit = 60 }

    /// For a note or a card.
    func small(_ picture: NotePicture) -> CGImage? {
        if let known = cache.object(forKey: picture.file as NSString) { return known }
        guard let image = store.image(picture.file, longestSide: Self.shownSide) else { return nil }
        cache.setObject(image, forKey: picture.file as NSString)
        return image
    }

    func large(_ picture: NotePicture) -> CGImage? { store.image(picture.file) }

    // MARK: - New pictures

    /// Makes a copy in the background. Problems are shown at the bottom of the room.
    func take(_ source: PictureSource, then use: @escaping @MainActor (NotePicture) -> Void) {
        switch source {
        case .file(let url):   copy({ try $0.addPicture(url) }, then: use)
        case .data(let data):  copy({ try $0.addPicture(data) }, then: use)
        case .promise(let receiver):
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("dropped-\(UUID().uuidString)", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let first = Once()
            receiver.receivePromisedFiles(atDestination: folder, options: [:], operationQueue: .main) { url, problem in
                MainActor.assumeIsolated {
                    guard !first.isDone else { return }
                    first.isDone = true
                    if let problem {
                        self.tell(problem)
                    } else {
                        self.copy({ store in
                            defer { try? FileManager.default.removeItem(at: folder) }
                            return try store.addPicture(url)
                        }, then: use)
                    }
                }
            }
        }
    }

    private final class Once { var isDone = false }

    private func copy(_ make: @escaping @Sendable (PhotoStore) throws -> NotePicture, then use: @escaping @MainActor (NotePicture) -> Void) {
        let store = store
        Task { @MainActor in
            do {
                use(try await Task.detached(priority: .userInitiated) { try make(store) }.value)
            } catch {
                tell(error)
            }
        }
    }

    private func tell(_ problem: Error) {
        AppNavigation.shared.tell("The picture could not be used: \(problem.localizedDescription)")
    }

    func put(_ source: PictureSource, on note: UUID) {
        take(source) { NoteManager.shared.setPicture($0, of: note) }
    }

    func choose(for note: UUID) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a picture for this note. The app keeps its own copy, only on this Mac."
        panel.prompt = "Use This Picture"
        panel.begin { [weak self] answer in
            guard answer == .OK, let url = panel.url else { return }
            self?.put(.file(url), on: note)
        }
    }

    func saveCopy(of picture: NotePicture) {
        let original = store.folder.appendingPathComponent(picture.file)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.jpeg]
        panel.nameFieldStringValue = "Picture.jpg"
        panel.begin { [weak self] answer in
            guard answer == .OK, let target = panel.url else { return }
            do {
                try Data(contentsOf: original).write(to: target, options: .atomic)
            } catch {
                self?.tell(error)
            }
        }
    }

    /// Deletes copies that no note and no backup needs. Called when the app starts and once a day.
    func cleanUp() {
        let kept = Set([onLeaf?.file].compactMap { $0 } + NoteManager.shared.picturesInUse)
        let folder = store.folder
        Task.detached(priority: .background) {
            PictureCleaner.clean(pictures: folder, notes: JSONNoteStore.defaultDirectory, keeping: kept)
        }
    }
}
