import SwiftUI

/// The backups part of Settings: what is kept, and going back to one of them.
struct BackupSettings: View {
    @ObservedObject private var manager = NoteManager.shared
    @State private var backups: [BackupStore.Backup] = []
    @State private var chosen: BackupStore.Backup?
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Once a day, before your first change, your notes are copied on this Mac. The last \(BackupStore.keptDaily) copies are kept.")
                .font(Theme.hand(13))
                .foregroundColor(Theme.ink.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            if let problem = manager.backupProblem {
                Text(problem)
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Menu(backups.isEmpty ? "No backups yet" : "Restore a backup…") {
                    ForEach(backups) { backup in
                        Button(label(for: backup)) { chosen = backup }
                    }
                }
                .fixedSize()
                .disabled(backups.isEmpty)

                Button("Show in Finder") { manager.showBackups() }
                    .buttonStyle(CozyButtonStyle(kind: .plain))
                    .disabled(backups.isEmpty)
            }

            if let message {
                Text(message)
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.ink.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear(perform: refresh)
        .alert("Go back to this backup?",
               isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil } }),
               presenting: chosen) { backup in
            Button("Cancel", role: .cancel) {}
            Button("Restore", role: .destructive) { restore(backup) }
        } message: { backup in
            Text("Your notes and boards will be exactly as they were in “\(label(for: backup))”. Notes as they are now are copied first, so you can come back to them from this same list.")
        }
    }

    private func refresh() {
        backups = manager.listBackups()
    }

    private func restore(_ backup: BackupStore.Backup) {
        do {
            try manager.restore(from: backup)
            message = "Restored “\(label(for: backup))”."
        } catch {
            message = "Nothing was changed. The backup could not be restored: \(error.localizedDescription)"
        }
        refresh()
    }

    private func label(for backup: BackupStore.Backup) -> String {
        let when = backup.date.formatted(date: .abbreviated, time: .shortened)
        let count = backup.noteCount == 1 ? "1 note" : "\(backup.noteCount) notes"
        return backup.kind == .daily ? "\(when) · \(count)" : "\(when) · \(count) · before a restore"
    }
}
