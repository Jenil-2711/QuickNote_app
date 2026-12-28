import SwiftUI

/// Your own templates, next to the ones that come with the app.
@MainActor
final class TemplateLibrary: ObservableObject {
    static let shared = TemplateLibrary()

    @Published private(set) var saved: [NoteTemplate] = []
    private let store: TemplateStore

    init(store: TemplateStore = TemplateStore()) {
        self.store = store
        saved = (try? store.load()) ?? []          // an unusable file is kept and moved aside on the next save
    }

    /// The key may be there now.
    func openAgain() { saved = (try? store.load()) ?? saved }

    func setLockedAside() { try? store.setLockedAside() }

    /// Makes a template from a note. Returns what to tell the user.
    @discardableResult
    func add(from note: Note) -> String {
        guard !note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Write something in the note first, then save it as a template."
        }
        let template = NoteTemplate(from: note, taken: saved.map(\.name))
        return replace(with: saved + [template]) ?? "Saved as the template “\(template.name)”."
    }

    @discardableResult
    func remove(id: UUID) -> String {
        guard let template = saved.first(where: { $0.id == id }) else { return "" }
        return replace(with: saved.filter { $0.id != id }) ?? "Removed the template “\(template.name)”. Your notes are not changed."
    }

    /// Saves first and shows the change only when that worked. Returns the problem, if any.
    private func replace(with templates: [NoteTemplate]) -> String? {
        do {
            try store.save(templates)
            saved = templates
            return nil
        } catch {
            return "The template could not be saved: \(error.localizedDescription)"
        }
    }
}
