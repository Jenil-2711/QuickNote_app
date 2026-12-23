import SwiftUI

/// The main screen: the study room, with sticky notes pinned to the cork board.
struct BoardView: View {
    @EnvironmentObject private var manager: NoteManager
    @ObservedObject private var navigation = AppNavigation.shared
    @AppStorage("noteFontSize") private var fontSize = 15.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var captureShortcut = ShortcutSettings.capture
    @ObservedObject private var searchShortcut = ShortcutSettings.search

    var body: some View {
        GeometryReader { geo in
            let room = RoomGeometry(size: geo.size)
            ZStack {
                RoomBackground()

                // Clicking empty wall or board drops the blinking cursor.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { NSApp.keyWindow?.makeFirstResponder(nil) }

                RoomControls(room: room)

                // Notes are laid out from the top-left corner and moved with .offset,
                // so each note only occupies (and only catches clicks on) its own area.
                ZStack(alignment: .topLeading) {
                    ForEach(manager.activeNotes) { note in
                        StickyNoteView(note: note, board: room.boardRect)
                            .zIndex(Double(note.displayOrder) + (note.isImportant ? 1_000_000 : 0))   // important notes stay in front
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)

                if manager.activeNotes.isEmpty {
                    EmptyBoardTag()
                        .position(x: room.boardRect.midX, y: room.boardRect.midY)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .overlay(alignment: .top) { warningTags }
            .onAppear { tidyIfAsked(on: room.boardRect.size) }
            .onChange(of: navigation.tidyRequest) { _ in tidyIfAsked(on: room.boardRect.size) }
        }
    }

    private func tidyIfAsked(on board: CGSize) {
        guard let order = navigation.tidyRequest else { return }
        DispatchQueue.main.async {
            navigation.tidyRequest = nil
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.55)) {
                manager.tidy(order, on: board) { note in
                    NoteMetrics.shape(side: NoteMetrics.side(of: note, on: board, fontSize: CGFloat(fontSize)),
                                      design: note.design, tilt: note.tiltDegrees)
                }
            }
        }
    }

    private var warningTags: some View {
        VStack(spacing: 8) {
            if let message = manager.loadNotice {
                warningTag(message, button: "Dismiss") { manager.loadNotice = nil }
            }
            if let message = manager.warning {
                warningTag(message, button: "Dismiss") { manager.warning = nil }
            }
            if let problem = manager.backupProblem {
                warningTag(problem, button: "Settings…") { SettingsWindowController.shared.show() }
            }
            ForEach([captureShortcut, searchShortcut].compactMap(\.launchProblem), id: \.self) { problem in
                warningTag(problem, button: "Settings…") { SettingsWindowController.shared.show() }
            }
        }
        .padding(14)
    }

    private func warningTag(_ message: String, button: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message)
                .font(Theme.serif(12, weight: .regular))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(button, action: action)
                .buttonStyle(CozyButtonStyle(kind: .plain))
        }
        .foregroundColor(Theme.cream)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.terracotta))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.walnut.opacity(0.5), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
    }
}

/// A little kraft-paper label shown on an empty board.
struct EmptyBoardTag: View {
    @ObservedObject private var shortcuts = ShortcutSettings.shared
    @Environment(\.roomTone) private var tone

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 26))
                .foregroundColor(Theme.sage)
            Text("Your board is clear")
                .font(Theme.serif(20))
                .foregroundColor(Theme.ink)
            Text("Press \(shortcuts.display) from anywhere to pin a thought.")
                .font(Theme.hand(15))
                .foregroundColor(Theme.ink.opacity(0.9))
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
        .background(PaperSurface(tint: Theme.beige).clipShape(RoundedRectangle(cornerRadius: 6)))
        .overlay(alignment: .top) {
            PushPin(color: Color(red: 0.78, green: 0.22, blue: 0.20)).offset(y: -6)
        }
        .colorMultiply(tone.color)
        .rotationEffect(.degrees(-1.5))
        .shadow(color: .black.opacity(0.35), radius: 5, x: 2, y: 4)
        .allowsHitTesting(false)
    }
}
