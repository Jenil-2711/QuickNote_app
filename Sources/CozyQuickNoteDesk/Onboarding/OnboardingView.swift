import SwiftUI

/// A small keyboard key, used to show a shortcut.
struct KeyCap: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 26, weight: .semibold, design: .rounded))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.beige))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.walnut.opacity(0.45), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: 3)
    }
}

/// The welcome tour: four short pages on a paper card over the dimmed room.
struct OnboardingView: View {
    let onFinish: () -> Void

    @ObservedObject private var captureShortcut = ShortcutSettings.capture
    @ObservedObject private var searchShortcut = ShortcutSettings.search
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var openAtLogin = LoginItem.isEnabled
    @State private var loginMessage: String?

    private let lastPage = 3

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)

            VStack(spacing: 20) {
                pageContent
                    .frame(maxWidth: .infinity, minHeight: 270)
                    .id(page)
                    .transition(.opacity)

                HStack(spacing: 8) {
                    ForEach(0...lastPage, id: \.self) { index in
                        Circle()
                            .fill(index == page ? Theme.sage : Theme.walnut.opacity(0.25))
                            .frame(width: 8, height: 8)
                    }
                }

                HStack(spacing: 10) {
                    Button("Skip") { onFinish() }
                        .buttonStyle(CozyButtonStyle(kind: .plain))
                        .keyboardShortcut(.cancelAction)
                        .opacity(page == lastPage ? 0 : 1)
                        .disabled(page == lastPage)
                    Spacer()
                    if page > 0 {
                        Button("Back") { withAnimation(reduceMotion ? nil : .default) { page -= 1 } }
                            .buttonStyle(CozyButtonStyle(kind: .plain))
                    }
                    Button(page == lastPage ? "Start" : "Next") {
                        if page == lastPage { onFinish() } else { withAnimation(reduceMotion ? nil : .default) { page += 1 } }
                    }
                    .buttonStyle(CozyButtonStyle(kind: .primary))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
            .frame(width: 540)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 10)))
            .padding(10)
            .background(WoodSurface().clipShape(RoundedRectangle(cornerRadius: 16)))
            .modifier(DimmedPanel(cornerRadius: 16))
            .shadow(color: .black.opacity(0.5), radius: 18, x: 0, y: 10)
        }
        .transition(.opacity)
    }

    // MARK: - Pages

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case 0:
            VStack(spacing: 14) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 46))
                    .foregroundColor(Theme.sage)
                title("Welcome to your study room")
                body("A calm place for quick thoughts. This short tour shows the three things worth knowing.")
            }
        case 1:
            VStack(spacing: 16) {
                title("1. Catch a thought")
                KeyCap(text: captureShortcut.display)
                body("Press it in any app. A translucent leaf appears. Write your thought, then press ⌘↩ or Pin it, and it lands on your cork board.")
            }
        case 2:
            VStack(spacing: 14) {
                title("2. Find it again")
                body("When a note is done, tick its circle and it moves to the Archive.")
                body("Can't find a note? Press")
                KeyCap(text: searchShortcut.display)
                body("and type a few letters.")
            }
        default:
            VStack(spacing: 12) {
                title("3. It stays out of your way")
                body("Closing this window, or pressing ⌘Q, only closes the room. Your shortcuts keep working. To switch them off completely, choose Quit Completely from the leaf in the menu bar.")
                Toggle("Open at login (recommended)", isOn: openAtLoginBinding)
                    .toggleStyle(.switch)
                    .tint(Theme.sage)
                    .font(Theme.serif(14, weight: .regular))
                    .foregroundColor(Theme.ink)
                    .disabled(!LoginItem.isAvailable)
                if let loginMessage {
                    Text(loginMessage).font(Theme.hand(13)).foregroundColor(Theme.terracotta)
                } else if !LoginItem.isAvailable {
                    Text("Available once the app is installed in Applications.")
                        .font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9))
                }
                body("You can change the shortcuts any time in Settings (⌘,).")
            }
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(Theme.serif(24))
            .foregroundColor(Theme.ink)
            .multilineTextAlignment(.center)
    }

    private func body(_ text: String) -> some View {
        Text(text)
            .font(Theme.hand(17))
            .foregroundColor(Theme.ink.opacity(0.9))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var openAtLoginBinding: Binding<Bool> {
        Binding(
            get: { openAtLogin },
            set: { wanted in
                do {
                    try LoginItem.setEnabled(wanted)
                    loginMessage = LoginItem.needsApproval
                        ? "Also allow it in System Settings → General → Login Items."
                        : nil
                } catch {
                    loginMessage = "Couldn't change this: \(error.localizedDescription)"
                }
                openAtLogin = LoginItem.isEnabled
            }
        )
    }
}
