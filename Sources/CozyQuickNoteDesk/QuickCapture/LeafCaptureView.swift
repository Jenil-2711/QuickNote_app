import SwiftUI

/// The popup: a translucent leaf you write your thought on.
struct LeafCaptureView: View {
    /// Returns false when the note could not be saved.
    let onSave: (String, NoteColor, UUID) -> Bool
    let onClose: () -> Void

    @State private var text: String = LeafDraft.text
    @State private var color: NoteColor = LeafDraft.color
    @State private var chosenBoard: UUID? = LeafDraft.board
    @State private var saveFailed = false
    @ObservedObject private var manager = NoteManager.shared
    @ObservedObject private var pictures = NotePictures.shared
    @State private var isTarget = false
    @FocusState private var focused: Bool

    // The writing area, as fractions of the leaf image (the pale patch in leaf.png).
    private let writing = LeafLayout.writingArea
    @Environment(\.roomTone) private var tone
    private var ink: Color { LightColor(red: 0.10, green: 0.20, blue: 0.09).lit(by: tone).lit(by: tone).color }

    var body: some View {
        VStack(spacing: 14) {
            leaf
                .overlay(alignment: .bottom) { if saveFailed { failureTag } }
            controls
        }
        .padding(30)
        .onAppear { DispatchQueue.main.async { focused = true } }
    }

    private var failureTag: some View {
        Text("This couldn't be saved to disk. Your text is kept here: try Pin it again.")
            .font(Theme.serif(12, weight: .regular))
            .foregroundColor(Theme.cream)
            .multilineTextAlignment(.center)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.terracotta))
            .frame(width: 320)
            .padding(.bottom, 90)
    }

    // MARK: - Leaf

    private var leaf: some View {
        Group {
            if let image = AppResources.image("leaf") {
                Image(nsImage: image).resizable().scaledToFit()
                    .colorMultiply(tone.color)
            } else {
                Image(systemName: "leaf.fill").resizable().scaledToFit().foregroundColor(.orange)
            }
        }
        .frame(width: 450)      // no drop shadow: the leaf is translucent, a shadow would show through it
        .overlay(
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("A thought, an idea…")
                            .font(Theme.hand(18))
                            .foregroundColor(ink.opacity(0.85))
                            .padding(.horizontal, 5)
                            .padding(.top, 8)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: textBinding)
                        .accessibilityLabel("Your thought")
                        .font(Theme.hand(18))
                        .foregroundColor(ink)
                        .scrollContentBackground(.hidden)
                        .scrollIndicators(.never)
                        .focused($focused)
                }
                .frame(width: geo.size.width * writing.width,
                       height: geo.size.height * writing.height * (pictures.onLeaf == nil ? 1 : Self.wordsShare))
                .offset(x: geo.size.width * writing.minX,
                        y: geo.size.height * writing.minY)

                if let picture = pictures.onLeaf {
                    let room = CGSize(width: geo.size.width * writing.width, height: geo.size.height * writing.height * (1 - Self.wordsShare) - 6)
                    leafPicture(picture, in: room)
                        .position(x: geo.size.width * writing.midX, y: geo.size.height * writing.maxY - room.height / 2)
                }

                if manager.rooms.count > 1 || (manager.noteBoards.count > 1 && !NotesLock.shared.isLocked) {
                    boardLabel
                        .position(x: geo.size.width * writing.midX, y: geo.size.height * (writing.maxY + 0.045))
                }
            }
        )
        .overlay {
            // A golden edge while a picture is held over the leaf.
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(Color(red: 1.0, green: 0.84, blue: 0.35), lineWidth: 4)
                .opacity(isTarget ? 1 : 0)
                .allowsHitTesting(false)
        }
        .onDrop(of: PictureDrop.types, delegate: PictureDrop(hover: { point in
            if isTarget != (point != nil) { isTarget = point != nil }
            return point != nil
        }, take: { _, source in pictures.take(source) { pictures.onLeaf = $0 } }))
    }

    /// The part of the writing area that is left for words when there is a picture.
    private static let wordsShare: CGFloat = 0.5

    private func leafPicture(_ picture: NotePicture, in room: CGSize) -> some View {
        let shape = CGFloat(min(max(picture.aspect, 0.2), 8)), width = min(room.width, room.height * shape)
        return NotePhoto(picture: picture, size: CGSize(width: width, height: width / shape), side: 300, hasTape: false)
            .colorMultiply(tone.color)
            .accessibilityElement()
            .accessibilityLabel("Picture")
            .overlay(alignment: .topTrailing) {
                Button { pictures.onLeaf = nil } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Theme.cream)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Theme.walnut))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: 9, y: -9)
                .help("Take the picture off")
                .accessibilityLabel("Take the picture off")
            }
    }

    /// The board you used last, unless you choose another here.
    private var board: NoteBoard { manager.noteBoardsEverywhere.first { $0.id == chosenBoard } ?? manager.noteBoard }

    /// The names of boards in a locked room are hidden; the room itself is not.
    private func label(_ board: NoteBoard) -> String {
        let room = manager.rooms.count > 1 ? manager.rooms.first { $0.id == board.room }?.name : nil
        let parts = [room, NotesLock.shared.isHidden(board.room) ? nil : board.name].compactMap { $0 }
        return parts.joined(separator: "  ·  ")
    }

    private func choose(_ board: NoteBoard) {
        chosenBoard = board.id
        LeafDraft.board = board.id
    }

    /// Where the note will go; only when there are several boards.
    private var boardLabel: some View {
        Menu {
            ForEach(manager.rooms) { room in
                let boards = manager.noteBoards(in: room.id)
                if NotesLock.shared.isHidden(room.id) {
                    if let first = boards.first { Button(room.name) { choose(first) } }
                } else if manager.rooms.count > 1 {
                    Section(room.name) { ForEach(boards) { option in Button(option.name) { choose(option) } } }
                } else {
                    ForEach(boards) { option in Button(option.name) { choose(option) } }
                }
            }
        } label: {
            Text(label(board)).font(Theme.serif(13)).foregroundColor(Theme.ink)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Capsule().fill(board.color.color))
        .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))
        .colorMultiply(tone.color)
        .help("The board this note goes to")
        .accessibilityLabel("Board: \(label(board))")
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { text },
            set: { newValue in
                text = newValue
                LeafDraft.text = newValue      // autosave the draft while typing
            }
        )
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 12) {
            ForEach(NoteColor.allCases) { option in
                Circle()
                    .fill(option.color)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().strokeBorder(Theme.walnut.opacity(color == option ? 0.9 : 0.25),
                                                   lineWidth: color == option ? 2 : 1))
                    .onTapGesture {
                        color = option
                        LeafDraft.color = option
                    }
                    .help(option.label)
                    .accessibilityElement()
                    .accessibilityLabel("\(option.label) colour")
                    .accessibilityAddTraits(color == option ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction {
                        color = option
                        LeafDraft.color = option
                    }
            }
            Spacer(minLength: 12)
            Button("Close") { onClose() }                              // Esc is handled in AppDelegate
                .buttonStyle(CozyButtonStyle(kind: .plain))
            Button("Pin it") { saveFailed = !onSave(text, color, board.id) }
                .keyboardShortcut(.return, modifiers: .command)        // ⌘↩
                .buttonStyle(CozyButtonStyle(kind: .primary))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PaperSurface().clipShape(Capsule()))
        .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
        .modifier(DimmedPanel(cornerRadius: 24))
        .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 4)
        .frame(width: 460)
    }
}
