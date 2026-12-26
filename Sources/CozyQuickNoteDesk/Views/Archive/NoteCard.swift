import SwiftUI

/// One note as an index card with two buttons, in the Archive and the Trash.
struct NoteCard: View {
    let note: Note
    let details: String
    var isHighlighted = false
    /// The red button. The other one is always "Restore".
    let deleteTitle: String
    let onRestore: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 4)
                .fill(note.color.color)
                .frame(width: 12)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))

            if let picture = note.picture {
                let shape = CGFloat(min(max(picture.aspect, 0.5), 2)), height: CGFloat = 60
                NotePhoto(picture: picture, size: CGSize(width: height * shape, height: height), side: 200, hasTape: false)
                    .onTapGesture { AppNavigation.shared.largePicture = picture }
                    .accessibilityLabel("Picture")
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(note.text.isEmpty ? (note.picture == nil ? "(empty note)" : "(only a picture)") : note.plainText)
                    .font(Theme.hand(17))
                    .foregroundColor(Theme.ink)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let source = note.source {
                    Text(source.shortAddress).font(Theme.serif(11, weight: .regular)).foregroundColor(LightColor.link.color).lineLimit(1)
                }
                Text(details)
                    .font(Theme.serif(11, weight: .regular))
                    .foregroundColor(Theme.ink.opacity(0.9))
            }

            VStack(spacing: 8) {
                Button("Restore", action: onRestore)
                    .buttonStyle(CozyButtonStyle(kind: .primary))
                    .accessibilityLabel("Restore note: \(note.accessibilitySummary)")
                Button(deleteTitle, action: onDelete)
                    .buttonStyle(CozyButtonStyle(kind: .danger))
                    .accessibilityLabel("\(deleteTitle): \(note.accessibilitySummary)")
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 8).fill(note.color.color.opacity(0.35)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.walnut.opacity(0.3), lineWidth: 1))
        .overlay {
            if isHighlighted {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color(red: 1.0, green: 0.84, blue: 0.35), lineWidth: 5)
                    .shadow(color: Color(red: 1.0, green: 0.78, blue: 0.2), radius: 8)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 3, x: 0, y: 2)
    }
}
