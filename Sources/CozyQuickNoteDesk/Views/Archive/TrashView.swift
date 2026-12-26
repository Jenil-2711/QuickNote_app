import SwiftUI

/// Deleted notes. Each one can be restored to where it was until its 30 days are over.
struct TrashView: View {
    private enum Pending: Equatable {
        case note(UUID)
        case everything
    }

    @EnvironmentObject private var manager: NoteManager
    @State private var pending: Pending?

    var body: some View {
        let notes = manager.trashedNotes

        WoodenPanel(title: "The Trash", subtitle: "Deleted notes stay here for \(Note.trashDays) days, then they are gone.") {
            if notes.isEmpty {
                EmptyPanelMessage(title: "The Trash is empty", text: "Notes you delete can be brought back from here.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(notes) { note in
                            NoteCard(note: note, details: details(for: note), deleteTitle: "Delete now",
                                     onRestore: { manager.restoreFromTrash(id: note.id) },
                                     onDelete: { pending = .note(note.id) })
                        }
                    }
                    .padding(20)
                }
            }
        } footer: {
            if !notes.isEmpty {
                PanelFooter(text: notes.count == 1 ? "1 deleted note" : "\(notes.count) deleted notes",
                            button: "Empty Trash", help: "Permanently delete every note in the Trash") {
                    pending = .everything
                }
            }
        }
        .alert(pending == .everything ? "Empty the Trash?" : "Delete permanently?",
               isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { action in
            Button("Keep it", role: .cancel) {}
            Button(action == .everything ? "Empty Trash" : "Delete", role: .destructive) {
                switch action {
                case .note(let id): manager.deleteForever(id: id)
                case .everything:   manager.emptyTrash()
                }
            }
        } message: { _ in
            Text("This cannot be undone.")
        }
    }

    private func details(for note: Note) -> String {
        guard let deleted = note.deletedAt else { return "" }
        let left = note.trashDaysLeft(now: Date())
        return manager.boardPrefix(for: note) + "Deleted \(deleted.formatted(date: .abbreviated, time: .shortened))  ·  "
            + (left == 1 ? "1 day left" : "\(left) days left")
    }
}
