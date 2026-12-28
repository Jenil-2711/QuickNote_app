import SwiftUI

/// Encryption on the page "Notes and boards".
@MainActor
struct SafeChoices: View {
    @ObservedObject private var keeper = SafeKeeper.shared
    @ObservedObject private var manager = NoteManager.shared
    @State private var isAskingOff = false

    var body: some View {
        SettingsGroup(title: "Encryption") {
            if manager.needsKey {
                SettingsHint(text: "Your notes are encrypted, and this Mac does not have the key. Open the room to type your recovery key.", isProblem: true)
            } else {
                SettingsSwitch(title: "Encrypt my notes", isOn: Binding(get: { keeper.isOn }, set: { $0 ? keeper.begin() : (isAskingOff = true) }))
                    .disabled(keeper.isWorking)
                if keeper.isWorking { SettingsHint(text: "Working… Please leave the app open.") }
                if let message = keeper.message { SettingsHint(text: message) }
                if let problem = keeper.problem { SettingsHint(text: problem, isProblem: true) }
                if keeper.isOn {
                    HStack(spacing: 10) {
                        Button("Show my recovery key…") { Task { await keeper.look() } }.buttonStyle(CozyButtonStyle(kind: .plain))
                        Button("Make a new one…") { Task { await keeper.beginNewKey() } }.buttonStyle(CozyButtonStyle(kind: .plain))
                    }
                    .disabled(keeper.isWorking)
                    SettingsHint(text: "Your notes, their backups and pictures, your templates and the unfinished leaf are encrypted. The app keeps the everyday key in the Keychain of this Mac.")
                } else {
                    SettingsHint(text: "Your notes, their backups and pictures, your templates and the unfinished leaf are written so that only this app on this Mac can read them. There is nothing to type each day. Reminders no longer show the words of a note.")
                    SettingsHint(text: "Before it begins you get a recovery key. Without that key and without this Mac, nobody can open your notes again.", isProblem: true)
                }
            }
        }
        .sheet(isPresented: Binding(get: { keeper.step != nil }, set: { if !$0 { keeper.step = nil } })) { SafeSteps().interactiveDismissDisabled(keeper.isWorking) }
        .alert("Stop encrypting your notes?", isPresented: $isAskingOff) {
            Button("Keep encrypting", role: .cancel) {}
            Button("Stop", role: .destructive) { Task { await keeper.switchOff() } }
        } message: {
            Text("Your notes and backups become ordinary files again, which other apps can read. Your recovery key is then no longer needed for them.")
        }
    }
}

/// See the key, show that you have it, and begin.
@MainActor
private struct SafeSteps: View {
    @ObservedObject private var keeper = SafeKeeper.shared
    @State private var typed = ["", ""]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch keeper.step {
            case .see(let vault)?:
                title("Your recovery key")
                KeyCard(key: vault.recovery)
                words("This key was made just now, by chance, only for you. Write it on paper or keep it in a password manager. Do not keep it only on this Mac.")
                HStack(spacing: 10) {
                    keepButtons(vault.recovery)
                    Spacer(minLength: 0)
                    cancel
                    Button("I have saved it") {
                        typed = ["", ""]
                        keeper.askForParts(of: vault)
                    }
                    .buttonStyle(CozyButtonStyle(kind: .primary))
                }
            case .check(let vault, let places)?:
                let isRight = places.indices.allSatisfy { clean(typed[$0]) == vault.recovery.parts[places[$0]] }
                title("Type two parts of your key")
                ForEach(places.indices, id: \.self) { i in
                    HStack(spacing: 14) {
                        Text("Part \(places[i] + 1) of \(RecoveryKey.partCount)").font(Theme.serif(15)).frame(width: 110, alignment: .leading)
                        TextField("", text: $typed[i])
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 18, weight: .semibold, design: .monospaced))
                            .frame(width: 110)
                            .accessibilityLabel("Part \(places[i] + 1) of your recovery key")
                    }
                }
                words("Then the app makes encrypted copies beside your files, opens each one again and compares it. Only when all of them are right do they take the place of the readable files. If anything does not match, nothing changes.")
                HStack(spacing: 10) {
                    Button("Back") { keeper.step = .see(vault) }.buttonStyle(CozyButtonStyle(kind: .plain))
                    Spacer(minLength: 0)
                    cancel
                    Button(keeper.isWorking ? "Working…" : "Encrypt my notes") { keeper.use(vault) }
                        .buttonStyle(CozyButtonStyle(kind: .primary))
                        .disabled(!isRight)
                        .opacity(isRight ? 1 : 0.5)
                }
                .disabled(keeper.isWorking)
            case .look(let key)?:
                title("Your recovery key")
                KeyCard(key: key)
                HStack(spacing: 10) {
                    keepButtons(key)
                    Spacer(minLength: 0)
                    Button("Done") { keeper.step = nil }.buttonStyle(CozyButtonStyle(kind: .primary)).keyboardShortcut(.defaultAction)
                }
            case nil:
                EmptyView()
            }
        }
        .foregroundColor(Theme.ink)
        .padding(24)
        .frame(width: 560, alignment: .leading)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
        .modifier(InSystemLight())
    }

    private func clean(_ text: String) -> String {
        text.uppercased().filter { !$0.isWhitespace }.replacingOccurrences(of: "O", with: "0").replacingOccurrences(of: "[IL]", with: "1", options: .regularExpression)
    }

    private var cancel: some View {
        Button("Cancel") { keeper.step = nil }.buttonStyle(CozyButtonStyle(kind: .plain)).keyboardShortcut(.cancelAction)
    }

    @ViewBuilder private func keepButtons(_ key: RecoveryKey) -> some View {
        Button("Copy") { keeper.copy(key) }
            .buttonStyle(CozyButtonStyle(kind: .plain))
            .help("Paste it into your password manager. It leaves the clipboard after two minutes.")
        Button("Print…") { keeper.print(key) }.buttonStyle(CozyButtonStyle(kind: .plain))
    }

    private func title(_ text: String) -> some View { Text(text).font(Theme.serif(20)).accessibilityAddTraits(.isHeader) }
    private func words(_ text: String) -> some View { Text(text).font(Theme.hand(15)).fixedSize(horizontal: false, vertical: true) }
}

private struct KeyCard: View {
    let key: RecoveryKey

    var body: some View {
        VStack(spacing: 12) {
            row(Array(key.parts.prefix(4)))
            row(Array(key.parts.dropFirst(4)))
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.cream))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1.5))
        .accessibilityElement()
        .accessibilityLabel(key.parts.map { $0.map(String.init).joined(separator: " ") }.joined(separator: ", "))
    }

    private func row(_ parts: [String]) -> some View {
        HStack(spacing: 26) {
            ForEach(parts.indices, id: \.self) { Text(parts[$0]).font(.system(size: 24, weight: .bold, design: .monospaced)) }
        }
    }
}

/// In the room, when the notes are encrypted and this Mac does not have their key.
@MainActor
struct RecoveryPanel: View {
    @State private var typed = ""
    @State private var problem: String?
    @State private var isAsking = false
    private let keeper = SafeKeeper.shared

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).contentShape(Rectangle()).onTapGesture {}
            VStack(alignment: .leading, spacing: 14) {
                Text("Your notes are encrypted").font(Theme.serif(20)).accessibilityAddTraits(.isHeader)
                words("This Mac does not have their key. Type your recovery key once, and the app remembers it here.")
                TextField("Your recovery key", text: $typed)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .onSubmit(open)
                if let problem { words(problem).foregroundColor(Theme.terracotta) }
                HStack(spacing: 10) {
                    Button("Ask the Keychain again") { problem = keeper.askKeychainAgain() }.buttonStyle(CozyButtonStyle(kind: .plain))
                    Spacer(minLength: 0)
                    Button("Open my notes", action: open).buttonStyle(CozyButtonStyle(kind: .primary))
                }
                Button("I do not have it. Begin with an empty board…") { isAsking = true }
                    .buttonStyle(.plain)
                    .font(Theme.hand(14))
                    .underline()
            }
            .foregroundColor(Theme.ink)
            .padding(24)
            .frame(width: 500)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 16)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 16))
            .shadow(color: .black.opacity(0.4), radius: 14, x: 0, y: 8)
        }
        .alert("Begin with an empty board?", isPresented: $isAsking) {
            Button("Cancel", role: .cancel) {}
            Button("Begin", role: .destructive) { problem = keeper.beginWithoutNotes() }
        } message: {
            Text("Your encrypted notes are not deleted. They stay beside the new ones, in case you find your recovery key.")
        }
    }

    private func open() { problem = keeper.recover(typed) }
    private func words(_ text: String) -> some View { Text(text).font(Theme.hand(15)).fixedSize(horizontal: false, vertical: true) }
}
