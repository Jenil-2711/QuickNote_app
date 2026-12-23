import AppKit
import ImageIO
import UniformTypeIdentifiers

/// The app's own small copies of the photos in the picture frames, in a "Photos" folder beside the notes.
/// A copy holds only the picture: where and when it was taken is not kept.
struct PhotoStore {
    let folder: URL
    /// Enough for a frame on a large, sharp screen, also when zoomed in.
    static let longestSide = 1200

    enum Problem: LocalizedError {
        case notAPicture
        var errorDescription: String? { "This file could not be opened as a picture." }
    }

    init(directory: URL = JSONNoteStore.defaultDirectory) {
        folder = directory.appendingPathComponent("Photos", isDirectory: true)
    }

    /// Makes a small copy and returns its name.
    func add(_ original: URL, longestSide: Int = PhotoStore.longestSide) throws -> String {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,        // the right way up
                                        kCGImageSourceThumbnailMaxPixelSize: longestSide]
        guard let source = CGImageSourceCreateWithURL(original as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { throw Problem.notAPicture }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + ".jpg"
        guard let target = CGImageDestinationCreateWithURL(folder.appendingPathComponent(name) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw Problem.notAPicture }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw CocoaError(.fileWriteUnknown) }
        return name
    }

    func image(_ name: String) -> CGImage? {
        guard isOwn(name), let source = CGImageSourceCreateWithURL(folder.appendingPathComponent(name) as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    func remove(_ name: String) {
        if isOwn(name) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
    }

    /// Only plain names of files in this folder, never a path to somewhere else.
    private func isOwn(_ name: String) -> Bool { !name.isEmpty && !name.contains("/") && !name.hasPrefix(".") }
}
