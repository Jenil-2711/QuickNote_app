import Foundation
import CoreGraphics

/// The picture on a note: the name of the app's own copy, and its shape, so that a note can be laid out
/// before the picture is read.
struct NotePicture: Codable, Equatable {
    var file: String
    /// Width divided by height.
    var aspect: Double

    /// A note with a picture is at least this much larger than a short note without one.
    static let growth: CGFloat = 1.5
    /// The white edge of the print, as a share of the note.
    static let edge: CGFloat = 0.016
}

extension NoteDesign {
    struct Places: Equatable {
        /// The print with its white edge.
        var picture: CGRect?
        var words: CGRect
    }

    /// Where the picture and the words go, as fractions of the note. The whole picture is always seen, never a
    /// part of it, and there is always a line to write on below it.
    func places(aspect: Double?, hasWords: Bool) -> Places {
        let all = textRect
        guard let aspect, aspect.isFinite, aspect > 0 else { return Places(picture: nil, words: all) }
        let shape = CGFloat(min(max(aspect, 0.2), 8)), edges = 2 * NotePicture.edge
        let highest = all.height * (hasWords ? 0.66 : 0.74)
        let width = min(all.width - edges, (highest - edges) * shape)
        let print = CGRect(x: all.midX - (width + edges) / 2, y: all.minY, width: width + edges, height: width / shape + edges)
        let top = print.maxY + 0.02
        return Places(picture: print, words: CGRect(x: all.minX, y: top, width: all.width, height: all.maxY - top))
    }
}

extension Note {
    var hasWords: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var places: NoteDesign.Places { design.places(aspect: picture?.aspect, hasWords: hasWords) }
}
