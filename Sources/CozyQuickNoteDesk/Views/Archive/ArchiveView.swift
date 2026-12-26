import SwiftUI

/// Completed notes, filed on index cards. Deleting one moves it to the Trash.
struct ArchiveView: View {
    @EnvironmentObject private var manager: NoteManager
    @ObservedObject private var navigation = AppNavigation.shared
    @State private var confirmEmpty = false

    var body: some View {
        let notes = manager.archivedNotes

        WoodenPanel(title: "The Archive", subtitle: "Finished notes rest here. Restore them or let them go.") {
            if notes.isEmpty {
                EmptyPanelMessage(title: "Nothing filed yet", text: "Tick the circle on a note and it will rest here.")
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(notes) { note in
                                NoteCard(note: note, details: dates(for: note),
                                         isHighlighted: navigation.highlightedNoteID == note.id,
                                         deleteTitle: "Delete",
                                         onRestore: { manager.restore(id: note.id) },
                                         onDelete: { manager.moveToTrash(id: note.id) })
                            }
                        }
                        .padding(20)
                    }
                    .onAppear { showHighlighted(with: proxy) }
                    .onChange(of: navigation.highlightedNoteID) { _ in showHighlighted(with: proxy) }
                }
            }
        } footer: {
            if !notes.isEmpty {
                PanelFooter(text: notes.count == 1 ? "1 finished note" : "\(notes.count) finished notes",
                            button: "Empty Archive", help: "Move every finished note to the Trash") {
                    confirmEmpty = true
                }
            }
        }
        .alert("Empty the archive?", isPresented: $confirmEmpty) {
            Button("Keep them", role: .cancel) {}
            Button("Move to Trash", role: .destructive) { manager.moveArchiveToTrash() }
        } message: {
            Text("Every finished note moves to the Trash, where it can be restored for \(Note.trashDays) days.")
        }
    }

    /// Scrolls to the note opened from search.
    private func showHighlighted(with proxy: ScrollViewProxy) {
        guard let id = navigation.highlightedNoteID else { return }
        DispatchQueue.main.async { proxy.scrollTo(id, anchor: .center) }
    }

    private func dates(for note: Note) -> String {
        var text = manager.boardPrefix(for: note) + "Created \(note.createdAt.formatted(date: .abbreviated, time: .shortened))"
        if let done = note.completedAt {
            text += "  ·  Completed \(done.formatted(date: .abbreviated, time: .shortened))"
        }
        return text
    }
}
