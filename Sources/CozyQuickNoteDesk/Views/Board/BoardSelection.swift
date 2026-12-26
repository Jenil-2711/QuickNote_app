import SwiftUI

/// The notes selected on the board, and how far they are being dragged together.
@MainActor
final class BoardSelection: ObservableObject {
    static let shared = BoardSelection()

    @Published private(set) var ids: Set<UUID> = []
    @Published var drag: CGSize = .zero

    func contains(_ id: UUID) -> Bool { ids.contains(id) }

    func toggle(_ id: UUID) {
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
    }

    func set(_ new: Set<UUID>) {
        if new != ids { ids = new }
    }

    func clear() {
        if !ids.isEmpty { ids = [] }
        if drag != .zero { drag = .zero }
    }
}

/// The bar that appears while notes are selected.
struct SelectionBar: View {
    @ObservedObject private var selection = BoardSelection.shared
    @EnvironmentObject private var manager: NoteManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Notes may have left the board in another way since they were selected.
        let ids = selection.ids.intersection(manager.activeNotes.map(\.id))
        if !ids.isEmpty {
            HStack(spacing: 12) {
                Text(ids.count == 1 ? "1 selected" : "\(ids.count) selected")
                    .font(Theme.serif(13))
                    .foregroundColor(Theme.ink)

                HStack(spacing: 6) {
                    ForEach(NoteColor.allCases) { color in
                        Button { manager.setColor(color, ids: ids) } label: {
                            Circle().fill(color.color)
                                .overlay(Circle().strokeBorder(Theme.walnut.opacity(0.45), lineWidth: 1))
                                .frame(width: 18, height: 18)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(color.label)
                        .accessibilityLabel("Colour all \(color.label.lowercased())")
                    }
                }

                button("Important", "star") { manager.toggleImportant(ids: ids) }
                MoveToBoardMenu(ids: ids) { Label("Board", systemImage: "rectangle.on.rectangle") }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Move to another board")
                button("Archive", "checkmark.circle") { finish { manager.complete(ids: ids) } }
                button("Trash", "trash") { finish { manager.moveToTrash(ids: ids) } }

                Button { selection.clear() } label: {
                    Image(systemName: "xmark").foregroundColor(Theme.ink).frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Clear the selection (Esc)")
                .accessibilityLabel("Clear the selection")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(PaperSurface().clipShape(Capsule()))
            .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 26))
            .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
        }
    }

    private func button(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: icon) }
            .buttonStyle(CozyButtonStyle(kind: .plain))
    }

    private func finish(_ action: () -> Void) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) { action() }
        selection.clear()
    }
}
