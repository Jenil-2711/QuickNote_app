import SwiftUI
import UniformTypeIdentifiers

/// The picture on a note: a small print with a white edge, held by a strip of tape.
struct NotePhoto: View {
    let picture: NotePicture
    let size: CGSize
    /// The size of the note, for the edge and the tape.
    let side: CGFloat
    var hasTape = true

    var body: some View {
        ZStack {
            Rectangle().fill(Color(red: 1.0, green: 0.99, blue: 0.97))
            if let image = NotePictures.shared.small(picture) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .padding(side * NotePicture.edge)
            } else {
                Image(systemName: "photo").foregroundColor(Theme.ink.opacity(0.5))      // its copy is missing
            }
        }
        .frame(width: size.width, height: size.height)
        .shadow(color: .black.opacity(0.32), radius: side * 0.009, x: 0, y: side * 0.006)
        .overlay(alignment: .top) {
            if hasTape {
                Rectangle()
                    .fill(Color(red: 0.91, green: 0.83, blue: 0.66).opacity(0.8))
                    .frame(width: side * 0.17, height: side * 0.05)
                    .rotationEffect(.degrees(-4))
                    .offset(y: -side * 0.028)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
    }
}

/// What you can do with the picture of a note.
struct PictureItems: View {
    let note: Note

    var body: some View {
        if let picture = note.picture {
            Button("Show Large") { AppNavigation.shared.largePicture = picture }
            Button("Replace Picture…") { NotePictures.shared.choose(for: note.id) }
            Button("Save a Copy…") { NotePictures.shared.saveCopy(of: picture) }
            Button("Remove Picture") { NoteManager.shared.setPicture(nil, of: note.id) }
        } else {
            Button("Add Picture…") { NotePictures.shared.choose(for: note.id) }
        }
    }
}

/// A picture on its own, over the darkened room. A click anywhere puts it away.
struct LargePicture: View {
    let picture: NotePicture
    @State private var image: CGImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.62)
                if let image {
                    let room = CGSize(width: max(50, geo.size.width - 120), height: max(50, geo.size.height - 120))
                    let shape = CGFloat(image.width) / CGFloat(max(1, image.height))
                    let width = min(room.width, room.height * shape)
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: width, height: width / shape)
                        .padding(12)
                        .background(Color(red: 1.0, green: 0.99, blue: 0.97))
                        .modifier(DimmedPanel(cornerRadius: 0))
                        .shadow(color: .black.opacity(0.5), radius: 16, x: 0, y: 8)
                } else {
                    Text("The copy of this picture is missing.").font(Theme.serif(16)).foregroundColor(Theme.cream)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .contentShape(Rectangle())
        .onTapGesture { AppNavigation.shared.largePicture = nil }
        .accessibilityElement()
        .accessibilityLabel("Large picture")
        .accessibilityHint("Click to close")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { AppNavigation.shared.largePicture = nil }
        .onAppear { image = NotePictures.shared.large(picture) }
    }
}

/// Takes pictures that are dropped on a view.
struct PictureDrop: DropDelegate {
    /// What a view must accept for this.
    static let types: [UTType] = [.fileURL, .image] + NSFilePromiseReceiver.readableDraggedTypes.compactMap { UTType($0) }

    /// Whether a picture may be dropped at this point; nil when it has left.
    let hover: (CGPoint?) -> Bool
    let take: (CGPoint, PictureSource) -> Void

    /// What is being dragged now, in any app.
    private var dragged: NSPasteboard { NSPasteboard(name: .drag) }

    func validateDrop(info: DropInfo) -> Bool { PictureSource.isIn(dragged) }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: hover(info.location) ? .copy : .forbidden)
    }

    func dropExited(info: DropInfo) { _ = hover(nil) }

    func performDrop(info: DropInfo) -> Bool {
        let point = info.location, isWelcome = hover(point)
        _ = hover(nil)
        guard isWelcome, let source = PictureSource.find(in: dragged) else { return false }
        take(point, source)
        return true
    }
}
