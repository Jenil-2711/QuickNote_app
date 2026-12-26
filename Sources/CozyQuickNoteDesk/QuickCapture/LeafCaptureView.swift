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
                       height: geo.size.height * writing.height)
                .offset(x: geo.size.width * writing.minX,
                        y: geo.size.height * writing.minY)

                if manager.boards.count > 1 {
                    boardLabel
                        .position(x: geo.size.width * writing.midX, y: geo.size.height * (writing.maxY + 0.045))
                }
            }
        )
    }

    /// The board you used last, unless you choose another here.
    private var board: NoteBoard { manager.boards.first { $0.id == chosenBoard } ?? manager.board }

    /// Where the note will go; only when there are several boards.
    private var boardLabel: some View {
        Menu {
            ForEach(manager.boards) { option in
                Button(option.name) {
                    chosenBoard = option.id
                    LeafDraft.board = option.id
                }
            }
        } label: {
            Text(board.name).font(Theme.serif(13)).foregroundColor(Theme.ink)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Capsule().fill(board.color.color))
        .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))
        .colorMultiply(tone.color)
        .help("The board this note goes to")
        .accessibilityLabel("Board: \(board.name)")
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
