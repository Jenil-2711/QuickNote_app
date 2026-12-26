import SwiftUI

/// The boards for links and snippets: long strips of paper, newest first, in place of notes.
struct StripBoard: View {
    /// The cork, in the window.
    let cork: CGRect
    /// How large the board is drawn; 1 is the usual size.
    let scale: CGFloat
    let isResting: Bool
    @EnvironmentObject private var manager: NoteManager
    @ObservedObject private var navigation = AppNavigation.shared

    var body: some View {
        let strips = manager.strips(on: manager.board.id)
        ScrollViewReader { list in
            ScrollView {
                VStack(spacing: 14 * scale) {
                    ForEach(strips) { note in
                        Strip(note: note, isLink: manager.board.id == NoteBoard.links.id, scale: scale).id(note.id)
                    }
                }
                .padding(.horizontal, cork.width * 0.035)
                .padding(.vertical, 18 * scale)
            }
            .scrollIndicators(.never)
            .onAppear { show(navigation.highlightedNoteID, in: list) }
            .onChange(of: navigation.highlightedNoteID) { show($0, in: list) }
        }
        .frame(width: cork.width, height: cork.height)
        .clipped()
        .allowsHitTesting(!isResting)
        .offset(x: cork.minX, y: cork.minY)
    }

    private func show(_ id: UUID?, in list: ScrollViewProxy) {
        guard let id else { return }
        DispatchQueue.main.async { list.scrollTo(id, anchor: .center) }
    }
}

/// One link, or the words you copied with the page they come from.
private struct Strip: View {
    let note: Note
    let isLink: Bool
    let scale: CGFloat
    @EnvironmentObject private var manager: NoteManager
    @ObservedObject private var navigation = AppNavigation.shared
    @AppStorage("noteFontSize") private var fontSize = 15.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.roomTone) private var tone
    @State private var isHovering = false
    @State private var isOpen = false
    @State private var isTicked = false
    @State private var isFading = false

    /// The size that belongs to the board.
    private func size(_ points: CGFloat) -> CGFloat { max(7, points * scale * CGFloat(fontSize) / 15) }
    private static let shortLines = 6

    var body: some View {
        HStack(spacing: 12 * scale) {
            mark.padding(.leading, 21 * scale)
            VStack(alignment: .leading, spacing: 3 * scale) {
                Text(note.text)
                    .font(isLink ? Theme.serif(size(15)) : Theme.hand(size(16)))
                    .lineLimit(isLink ? 1 : isOpen ? nil : Self.shortLines)
                    .fixedSize(horizontal: false, vertical: true)
                    .strikethrough(isTicked)
                if let source = note.source {
                    Button { open(source) } label: {
                        Text(isLink ? source.shortAddress : source.line)
                            .font(Theme.serif(size(11.5), weight: .regular))
                            .foregroundColor(LightColor.link.color)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .help(source.address)
                }
            }
            .padding(.vertical, 9 * scale)
            Spacer(minLength: 8 * scale)
            if isHovering, let source = note.source {
                Button { open(source) } label: {
                    Image(systemName: "arrow.up.right.square").font(.system(size: size(15))).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Open the page in your browser")
                .accessibilityLabel("Open the page")
            }
            Text(when).font(Theme.serif(size(11), weight: .regular)).foregroundColor(Theme.ink.opacity(0.8)).fixedSize()
            Button(action: complete) {
                ZStack {
                    Circle().strokeBorder(Theme.ink.opacity(0.7), lineWidth: 1.5)
                    if isTicked {
                        Circle().fill(Color.green)
                        Image(systemName: "checkmark").font(.system(size: size(10), weight: .bold)).foregroundColor(.white)
                    }
                }
                .frame(width: 19 * scale, height: 19 * scale)
                .padding(5 * scale)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Done: file it in the Archive")
            .accessibilityLabel("Mark as done")
            .padding(.trailing, 8 * scale)
        }
        .foregroundColor(Theme.ink)
        .fixedSize(horizontal: false, vertical: true)
        .background(PaperSurface())
        .overlay(alignment: .leading) { Rectangle().fill(note.color.color).frame(width: 9 * scale) }
        .overlay(alignment: .top) {
            Circle().fill(Color(red: 0.84, green: 0.67, blue: 0.38))
                .overlay(Circle().strokeBorder(Color(red: 0.59, green: 0.44, blue: 0.23), lineWidth: 1))
                .frame(width: 9 * scale, height: 9 * scale)
                .offset(y: -2 * scale)
                .accessibilityHidden(true)
        }
        .overlay {
            if navigation.highlightedNoteID == note.id {
                Rectangle().strokeBorder(Color(red: 1.0, green: 0.84, blue: 0.35), lineWidth: 4)
            }
        }
        .colorMultiply(tone.color)
        .shadow(color: .black.opacity(0.36), radius: 3 * scale, x: 1, y: 3 * scale)
        .rotationEffect(.degrees(Double(Int(note.id.uuid.0) % 7 - 3) * 0.1))
        .opacity(isFading ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture(perform: click)
        .onHover { isHovering = $0 }
        .contextMenu {
            if let source = note.source { Button("Open the Page") { open(source) } }
            Button("Copy") { copy() }
            Menu("Colour") {
                ForEach(NoteColor.allCases) { color in Button(color.label) { manager.updateColor(id: note.id, color: color) } }
            }
            Divider()
            Button("Move to Trash") { manager.moveToTrash(id: note.id) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(note.accessibilitySummary)
    }

    private var mark: some View {
        Group {
            if isLink {
                Text((note.source?.site.first ?? note.text.first).map { String($0).uppercased() } ?? "•")
                    .font(Theme.serif(size(15)))
                    .frame(width: 30 * scale, height: 30 * scale)
                    .background(Circle().fill(note.color.color))
                    .overlay(Circle().strokeBorder(Theme.walnut.opacity(0.4), lineWidth: 1))
            } else {
                Text("“").font(Theme.serif(size(38))).foregroundColor(Theme.walnut.opacity(0.45)).frame(width: 30 * scale, height: 30 * scale, alignment: .top)
            }
        }
        .accessibilityHidden(true)
    }

    private var when: String {
        let days = Calendar.current
        if days.isDateInToday(note.createdAt) { return "Today" }
        if days.isDateInYesterday(note.createdAt) { return "Yesterday" }
        return note.createdAt.formatted(.dateTime.day().month(.abbreviated))
    }

    /// A link opens; a long snippet shows all its words.
    private func click() {
        if isLink, let source = note.source { open(source) } else { isOpen.toggle() }
    }

    private func open(_ source: NoteSource) {
        // Checked again: a file that was changed by hand must not start something else.
        if let url = NoteSource(title: source.title, address: source.address)?.url { NSWorkspace.shared.open(url) }
    }

    private func copy() {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(isLink ? note.source?.address ?? note.text : [note.text, note.source?.address].compactMap { $0 }.joined(separator: "\n"), forType: .string)
    }

    /// A green tick and a gentle fade, as on a note.
    private func complete() {
        guard !isTicked else { return }
        manager.complete(id: note.id, afterFade: reduceMotion ? 0.4 : 1.0)
        if reduceMotion { isTicked = true; return }
        withAnimation(.easeIn(duration: 0.2)) { isTicked = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { withAnimation(.easeOut(duration: 0.6)) { isFading = true } }
    }
}
