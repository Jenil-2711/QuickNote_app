import SwiftUI

/// The panel that opens from the arrow beside "New Note": ready-made notes in groups, and your own.
struct TemplatePicker: View {
    let onPick: (NoteTemplate) -> Void
    @ObservedObject private var library = TemplateLibrary.shared

    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(NoteTemplate.groups) { group in
                    section(group.name) {
                        ForEach(group.templates) { button(for: $0) }
                    }
                }
                section("My templates") {
                    ForEach(library.saved) { template in
                        button(for: template)
                            .contextMenu {
                                Button("Remove “\(template.name)”") {
                                    AppNavigation.shared.tell(library.remove(id: template.id))
                                }
                            }
                    }
                }
                Text(library.saved.isEmpty
                     ? "Right-click a note on the board and choose “Save as Template” to add your own."
                     : "Right-click one of your templates to remove it.")
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.ink.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
        }
        .frame(width: 380, height: 500)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Theme.serif(14)).foregroundColor(Theme.walnut)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: 8, content: content)
        }
    }

    private func button(for template: NoteTemplate) -> some View {
        Button { onPick(template) } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(template.color.color)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))
                    .frame(width: 14, height: 18)
                Text(template.name)
                    .font(Theme.serif(13, weight: .regular))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.walnut.opacity(0.3), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(NoteMarkup.plain(template.text))
        .accessibilityLabel("New \(template.name) note")
    }
}

/// A short message at the bottom of the room that goes away by itself.
struct MessageToast: View {
    @ObservedObject private var navigation = AppNavigation.shared

    var body: some View {
        Group {
            if let message = navigation.message {
                Text(message.text)
                    .font(Theme.serif(13, weight: .regular))
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(PaperSurface().clipShape(Capsule()))
                    .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
                    .modifier(DimmedPanel(cornerRadius: 24))
                    .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
                    .padding(.bottom, 72)              // above the Undo label
                    .allowsHitTesting(false)
            }
        }
        .task(id: navigation.message?.id) {
            guard let id = navigation.message?.id else { return }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if navigation.message?.id == id { navigation.message = nil }
        }
    }
}
