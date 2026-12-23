import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The picture frames and the books: invisible buttons exactly over their pictures, each with its panel.
struct ShelfControls: View {
    let room: RoomGeometry
    @ObservedObject private var shelf = ShelfLibrary.shared
    @State private var openPhoto: Int?
    @State private var openBook: Int?
    @ObservedObject private var scene = RoomWindow.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            lantern
            ForEach(RoomLayout.photoFrames.indices, id: \.self) { i in
                let frame = RoomLayout.photoFrames[i]
                let area = CGRect(x: frame.middle.x - frame.size.width / 2, y: frame.middle.y - frame.size.height / 2,
                                  width: frame.size.width, height: frame.size.height)
                button(area, help: shelf.content.photos[i] == nil ? "Put a photo in this frame" : "Change this photo",
                       isOpen: binding($openPhoto, i)) { openPhoto = i } panel: { PhotoPanel(index: i) }
            }
            ForEach(RoomLayout.books.indices, id: \.self) { i in
                let book = shelf.content.books[i]
                button(RoomLayout.books[i].frame, help: book.map { "\($0.title) · \($0.status.label)" } ?? "Name this book",
                       isOpen: binding($openBook, i)) { openBook = i } panel: { BookPanel(index: i) { openBook = nil } }
            }
        }
        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
    }

    private var lantern: some View {
        let frame = room.rect(RoomLayout.lantern)
        return Button { scene.candleOn.toggle() } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .frame(width: frame.width, height: frame.height)
            .help(scene.candleOn ? "Put the candle out" : "Light the candle")
            .accessibilityLabel("Candle in the lantern")
            .accessibilityValue(scene.candleOn ? "On" : "Off")
            .offset(x: frame.minX, y: frame.minY)
    }

    private func binding(_ open: Binding<Int?>, _ index: Int) -> Binding<Bool> {
        Binding(get: { open.wrappedValue == index }, set: { if !$0, open.wrappedValue == index { open.wrappedValue = nil } })
    }

    /// Placed with .offset, so each one catches clicks only in its own area.
    private func button<Panel: View>(_ area: CGRect, help: String, isOpen: Binding<Bool>, _ action: @escaping () -> Void,
                                     @ViewBuilder panel: @escaping () -> Panel) -> some View {
        let frame = room.rect(area)
        return Button(action: action) { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .frame(width: frame.width, height: frame.height)
            .help(help)
            .accessibilityLabel(help)
            .popover(isPresented: isOpen, arrowEdge: .bottom, content: panel)
            .offset(x: frame.minX, y: frame.minY)
    }
}

/// Choose a photo for a frame and decide how much of it is seen.
struct PhotoPanel: View {
    let index: Int
    @ObservedObject private var shelf = ShelfLibrary.shared
    /// The photo as it looks while you drag or zoom; the room is painted when you let go.
    @State private var draft: FramePhoto?
    @State private var dragged: CGSize = .zero
    /// Loaded once for each photo, not on every step of a drag.
    @State private var image: CGImage?
    @State private var problem: String?

    /// The opening of the frame, enlarged.
    private var opening: CGSize {
        let size = RoomLayout.photoFrames[index].size
        let room = RoomLayout.imageSize
        let scale = 210 / (size.height * room.height)
        return CGSize(width: size.width * room.width * scale, height: 210)
    }

    var body: some View {
        VStack(spacing: 14) {
            Text("Picture frame").font(Theme.serif(17)).foregroundColor(Theme.ink)

            if let photo = draft ?? shelf.content.photos[index], let image {
                preview(photo, image)
                Picker("", selection: Binding(get: { photo.fills }, set: { fills in change { $0.fills = fills } })) {
                    Text("Fill the frame").tag(true)
                    Text("Whole photo").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if photo.fills {
                    HStack(spacing: 8) {
                        Image(systemName: "minus.magnifyingglass").accessibilityHidden(true)
                        Slider(value: Binding(get: { photo.zoom }, set: { zoom in
                            var next = photo
                            next.zoom = zoom
                            draft = next
                        }), in: FramePhoto.zooms) { editing in
                            if !editing { keepDraft() }
                        }
                        .accessibilityLabel("Zoom")
                        Image(systemName: "plus.magnifyingglass").accessibilityHidden(true)
                    }
                    .foregroundColor(Theme.ink)
                    Text("Drag the photo to choose the part you see.")
                        .font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9))
                }
                HStack {
                    Button("Another photo…") { choose() }.buttonStyle(CozyButtonStyle(kind: .plain))
                    Spacer()
                    Button("Leaf picture") {
                        draft = nil
                        shelf.removePhoto(at: index)
                    }
                    .buttonStyle(CozyButtonStyle(kind: .danger))
                    .help("Take the photo out of the frame. Your original is not touched.")
                }
            } else {
                Text("Choose a picture from your Mac. The app keeps its own small copy, only on this Mac.")
                    .font(Theme.hand(14)).foregroundColor(Theme.ink.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Choose a photo…") { choose() }.buttonStyle(CozyButtonStyle(kind: .primary))
            }

            if let problem {
                Text(problem).font(Theme.hand(13)).foregroundColor(Theme.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(width: 290)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
        .task(id: shelf.content.photos[index]?.file) {
            image = shelf.content.photos[index].flatMap { shelf.photos.image($0.file) }
        }
    }

    private func preview(_ photo: FramePhoto, _ image: CGImage) -> some View {
        let size = CGSize(width: image.width, height: image.height)
        var shown = photo
        shown.drag(dragged, photo: size, in: opening)
        let place = shown.place(photo: size, in: opening)
        return ZStack(alignment: .topLeading) {
            Theme.cream
            Image(decorative: image, scale: 1)
                .resizable()
                .frame(width: place.width, height: place.height)
                .offset(x: place.minX, y: place.minY)
        }
        .frame(width: opening.width, height: opening.height, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .overlay(Rectangle().strokeBorder(Theme.oak, lineWidth: 6).padding(-6))
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { if photo.fills { dragged = $0.translation } }
                .onEnded { value in
                    dragged = .zero
                    guard photo.fills else { return }
                    var next = photo
                    next.drag(value.translation, photo: size, in: opening)
                    draft = next
                    keepDraft()
                }
        )
        .padding(8)
        .accessibilityLabel("Your photo in the frame")
    }

    private func change(_ change: (inout FramePhoto) -> Void) {
        draft = nil
        shelf.adjustPhoto(at: index, change)
    }

    private func keepDraft() {
        guard let kept = draft else { return }
        shelf.adjustPhoto(at: index) { $0 = kept }
        draft = nil
    }

    private func choose() {
        let index = index
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a picture for the frame"
        panel.prompt = "Use This Photo"
        panel.begin { answer in
            guard answer == .OK, let url = panel.url else { return }
            do {
                try ShelfLibrary.shared.setPhoto(from: url, at: index)
                draft = nil
                problem = nil
            } catch {
                problem = error.localizedDescription
                AppNavigation.shared.tell("The photo could not be used: \(error.localizedDescription)")
            }
        }
    }
}

/// Name a book on the shelf and remember how far you are with it.
struct BookPanel: View {
    let index: Int
    let onDone: () -> Void
    @ObservedObject private var shelf = ShelfLibrary.shared
    @State private var typed = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        let book = shelf.content.books[index]
        VStack(alignment: .leading, spacing: 12) {
            Text(book?.title ?? "Which book is this?")
                .font(Theme.serif(17)).foregroundColor(Theme.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            if let book {
                Picker("", selection: Binding(get: { book.status }, set: { status in
                    var next = book
                    next.status = status
                    shelf.setBook(next, at: index)
                })) {
                    ForEach(ShelfBook.Status.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            TextField(book == nil ? "Type a title…" : "Another title…", text: $typed)
                .textFieldStyle(.roundedBorder)
                .focused($isTyping)
                .onSubmit { use(ShelfLibrary.titles.matches(typed, limit: 1).first ?? typed) }
                .accessibilityLabel("Title of the book")

            let matches = ShelfLibrary.titles.matches(typed)
            if !matches.isEmpty || !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(matches, id: \.self) { title in row(title, icon: "book.closed") { use(title) } }
                    // Your own title, unless it is one of the list already.
                    if ShelfLibrary.titles.exact(typed) == nil, let own = ShelfBook(title: typed)?.title {
                        row("Use “\(own)”", icon: "pencil") { use(own) }
                    }
                }
            }

            if book != nil {
                HStack {
                    Button("Remove the title") {
                        shelf.setBook(nil, at: index)
                        typed = ""
                    }
                    .buttonStyle(CozyButtonStyle(kind: .danger))
                    Spacer()
                    Button("Done") { onDone() }.buttonStyle(CozyButtonStyle(kind: .primary))
                }
            }
        }
        .padding(18)
        .frame(width: 320)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
        .onAppear { if book == nil { DispatchQueue.main.async { isTyping = true } } }
    }

    private func row(_ title: String, icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundColor(Theme.walnut).frame(width: 16).accessibilityHidden(true)
                Text(title).font(Theme.serif(13, weight: .regular)).foregroundColor(Theme.ink).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func use(_ title: String) {
        // A new title starts as "want to read"; a corrected one keeps its place.
        guard let book = ShelfBook(title: title, status: shelf.content.books[index]?.status ?? .want) else { return }
        shelf.setBook(book, at: index)
        typed = ""
    }
}
