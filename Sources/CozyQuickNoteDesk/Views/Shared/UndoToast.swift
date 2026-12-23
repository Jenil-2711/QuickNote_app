import SwiftUI

/// "Note moved to the Trash. Undo" at the bottom of the room for a few seconds.
/// The Notes menu can still undo the last step after it has gone.
struct UndoToast: View {
    @ObservedObject private var manager = NoteManager.shared
    @State private var visibleID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let step = manager.lastStep, step.id == visibleID {
                HStack(spacing: 14) {
                    Text(step.message)
                        .font(Theme.serif(13, weight: .regular))
                        .foregroundColor(Theme.ink)
                    Button("Undo") { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) { manager.undoLastStep() } }
                        .buttonStyle(CozyButtonStyle(kind: .primary))
                }
                .padding(.leading, 18)
                .padding(.trailing, 8)
                .padding(.vertical, 8)
                .background(PaperSurface().clipShape(Capsule()))
                .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
                .modifier(DimmedPanel(cornerRadius: 24))
                .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
                .padding(.bottom, 22)
            }
        }
        .task(id: manager.lastStep?.id) {
            guard let step = manager.lastStep, step.date.timeIntervalSinceNow > -8 else { return }
            visibleID = step.id
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            if !Task.isCancelled { visibleID = nil }
        }
    }
}
