import SwiftUI

/// The search window: a field at the top and the matching notes below it.
struct SearchView: View {
    @ObservedObject var model: SearchModel
    let onOpen: (Note) -> Void

    @FocusState private var focused: Bool

    var body: some View {
        let results = model.results
        let total = model.matchCount

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Theme.walnut.opacity(0.7))
                TextField("Search your notes…", text: $model.query)
                    .accessibilityLabel("Search your notes")
                    .textFieldStyle(.plain)
                    .font(Theme.hand(20))
                    .foregroundColor(Theme.ink)
                    .focused($focused)
                    .onSubmit {
                        if let note = model.selectedNote { onOpen(note) }
                    }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)

            if results.isEmpty {
                Text(model.query.isEmpty ? "No notes yet." : "No notes match.")
                    .font(Theme.hand(16))
                    .foregroundColor(Theme.ink.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
            } else {
                // Scrolls only when long notes make the list taller than the window.
                ViewThatFits(in: .vertical) {
                    list(results)
                    ScrollViewReader { proxy in
                        ScrollView { list(results) }
                            .onChange(of: model.selection) { index in
                                if results.indices.contains(index) { proxy.scrollTo(results[index].id) }
                            }
                    }
                }
                if total > results.count {
                    Text("Showing \(results.count) of \(total). Type more to narrow it down.")
                        .font(Theme.hand(14))
                        .foregroundColor(Theme.ink.opacity(0.9))
                        .padding(.bottom, 8)
                }
            }

            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)
            Text("↑ ↓ choose  ·  ↩ open  ·  esc close" + (NotesLock.shared.isAnyHidden ? "  ·  without locked rooms" : ""))
                .font(Theme.serif(11, weight: .regular))
                .foregroundColor(Theme.ink.opacity(0.9))
                .padding(.vertical, 8)
        }
        .frame(width: 560)
        .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 8)))
        .padding(8)
        .background(WoodSurface().clipShape(RoundedRectangle(cornerRadius: 14)))
        .modifier(DimmedPanel(cornerRadius: 14))
        .modifier(InSystemLight())
        .shadow(color: .black.opacity(0.45), radius: 16, x: 0, y: 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { DispatchQueue.main.async { focused = true } }
    }

    private func list(_ results: [Note]) -> some View {
        VStack(spacing: 4) {
            ForEach(Array(results.enumerated()), id: \.element.id) { index, note in
                row(note, selected: index == model.selection)
                    .onTapGesture { onOpen(note) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(note.accessibilitySummary)
                    .accessibilityHint("Opens the note")
                    .accessibilityAddTraits(index == model.selection ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { onOpen(note) }
            }
        }
        .padding(10)
    }

    private func row(_ note: Note, selected: Bool) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(note.color.color)
                .frame(width: 10, height: 34)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))

            Text(snippet(of: note.plainText))
                .font(Theme.hand(16))
                .foregroundColor(Theme.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            if note.picture != nil {
                Image(systemName: "photo").foregroundColor(Theme.ink.opacity(0.7))
            }

            if note.isImportant {
                Image(systemName: "star.fill")
                    .foregroundColor(Theme.gold)
            }

            if let board = NoteManager.shared.board(of: note), let place = place(of: note, on: board) {
                Text(place)
                    .font(Theme.serif(11))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(board.color.color))
                    .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))
            }

            if note.isCompleted {
                Text("Archive")
                    .font(Theme.serif(11))
                    .foregroundColor(Theme.cream)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.walnut.opacity(0.8)))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.sage.opacity(0.28) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Theme.sage.opacity(0.7) : Color.clear, lineWidth: 1.5))
        .contentShape(Rectangle())
    }

    /// "College  ·  Exams"; nothing while there is only one place where it can be.
    private func place(of note: Note, on board: NoteBoard) -> String? {
        let manager = NoteManager.shared
        let room = manager.rooms.count > 1 ? manager.room(of: note)?.name : nil
        let name = !note.isCompleted && manager.boards(in: board.room).count > 1 ? board.name : nil
        let parts = [room, name].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }

    private func snippet(of text: String) -> String {
        let flat = text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return flat.count > 110 ? String(flat.prefix(110)) + "…" : flat
    }
}
