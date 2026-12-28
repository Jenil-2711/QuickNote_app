import AppKit
import ImageIO
import UniformTypeIdentifiers

/// The app's own small copies of your pictures, in a folder beside the notes: "Photos" for the frames, the wall and
/// the window, "Pictures" for the notes.
/// A copy holds only the picture: where and when it was taken is not kept.
struct PhotoStore {
    let folder: URL
    /// Pictures on notes are encrypted with the notes; those for the room are not.
    private let safe: NotesSafe?
    /// Enough for a frame on a large, sharp screen, also when zoomed in.
    static let longestSide = 1200

    enum Problem: LocalizedError {
        case notAPicture
        var errorDescription: String? { "This file could not be opened as a picture." }
    }

    init(directory: URL = JSONNoteStore.defaultDirectory, name: String = "Photos", safe: NotesSafe? = nil) {
        self.safe = safe
        folder = directory.appendingPathComponent(name, isDirectory: true)
    }

    /// Makes a small copy and returns its name.
    func add(_ original: URL, longestSide: Int = PhotoStore.longestSide) throws -> String {
        try write(Self.small(CGImageSourceCreateWithURL(original as CFURL, nil), longestSide))
    }

    /// Large enough to read a screenshot.
    static let longestNoteSide = 2400

    func addPicture(_ original: URL) throws -> NotePicture { try addPicture(CGImageSourceCreateWithURL(original as CFURL, nil)) }
    func addPicture(_ data: Data) throws -> NotePicture { try addPicture(CGImageSourceCreateWithData(data as CFData, nil)) }

    private func addPicture(_ source: CGImageSource?) throws -> NotePicture {
        let image = try Self.onWhite(Self.small(source, Self.longestNoteSide))
        return NotePicture(file: try write(image), aspect: Double(image.width) / Double(max(1, image.height)))
    }

    private static func small(_ source: CGImageSource?, _ longestSide: Int) throws -> CGImage {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,        // the right way up
                                        kCGImageSourceThumbnailMaxPixelSize: longestSide]
        guard let source, let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { throw Problem.notAPicture }
        return image
    }

    /// A JPEG has no clear parts; without this they would turn black.
    private static func onWhite(_ image: CGImage) -> CGImage {
        guard ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo),
              let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        let all = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(all)
        context.draw(image, in: all)
        return context.makeImage() ?? image
    }

    private func write(_ image: CGImage) throws -> String {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + ".jpg"
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { throw Problem.notAPicture }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw CocoaError(.fileWriteUnknown) }
        let picture = data as Data
        try (safe?.seal(picture) ?? picture).write(to: folder.appendingPathComponent(name), options: .atomic)
        return name
    }

    /// The picture, no larger than needed.
    func image(_ name: String, longestSide: Int) -> CGImage? {
        try? Self.small(source(name), longestSide)
    }

    func image(_ name: String) -> CGImage? {
        guard let source = source(name) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// The picture as an ordinary file, for a copy elsewhere.
    func data(_ name: String) throws -> Data {
        guard isOwn(name) else { throw Problem.notAPicture }
        let data = try Data(contentsOf: folder.appendingPathComponent(name))
        return try safe?.open(data) ?? data
    }

    private func source(_ name: String) -> CGImageSource? {
        guard let data = try? data(name) else { return nil }
        return CGImageSourceCreateWithData(data as CFData, nil)
    }

    func remove(_ name: String) {
        if isOwn(name) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
    }

    /// Only plain names of files in this folder, never a path to somewhere else.
    private func isOwn(_ name: String) -> Bool { !name.isEmpty && !name.contains("/") && !name.hasPrefix(".") }
}
