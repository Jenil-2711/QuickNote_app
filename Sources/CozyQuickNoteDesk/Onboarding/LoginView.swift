import SwiftUI

extension AccountKeeper {
    /// The login is shown to everybody once the notes are kept in the Drive, too. Until then it is there only if you ask for it:
    /// COZY_TRY_LOGIN=1 only pretends, COZY_TRY_LOGIN=google really signs in. Neither touches your notes.
    static let shared: AccountKeeper = {
        guard let trial = PretendLogin.wanted, !TestRun.isOn else { return AccountKeeper(service: nil) }
        let name = "dev.cozy.QuickNoteDesk.try-login", empty = UserDefaults(suiteName: name)
        empty?.removePersistentDomain(forName: name)
        return AccountKeeper(service: trial == "google" && GoogleWords.isReady ? GoogleLogin() : PretendLogin(), defaults: empty ?? .standard)
    }()
}

/// Signing up and logging in: a paper card in front of the dimmed room.
struct LoginView: View {
    @ObservedObject var keeper: AccountKeeper
    @State private var code = ""
    @State private var name = ""
    @FocusState private var isWriting: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).contentShape(Rectangle())
            VStack(spacing: 14) {
                page
                if let problem = keeper.problem {
                    Text(problem)
                        .font(Theme.hand(14))
                        .foregroundColor(Theme.terracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.center)
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 38)
            .padding(.vertical, 28)
            .frame(width: 470)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 16)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 16))
            .shadow(color: .black.opacity(0.5), radius: 18, x: 0, y: 10)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: keeper.step)
        .onChange(of: keeper.step) { step in
            code = ""
            if case .name = step { name = keeper.suggestedName }
            isWriting = true
        }
        .onChange(of: keeper.problem) { if $0 != nil { code = "" } }
        .transition(.opacity)
    }

    @ViewBuilder private var page: some View {
        switch keeper.step {
        case .first:              first
        case .code(let email):    codePage(email)
        case .name(let email):    namePage(email)
        case .unknown(let email): unknownPage(email)
        }
    }

    // MARK: - Pages

    @ViewBuilder private var first: some View {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
        title(AppConstants.appName)
        words("Your notes, the same on every Mac.")
        large("Sign up with Google", hasG: true, isMain: true) { await keeper.signUp() }
        large("Log in", hasG: true) { await keeper.logIn() }
        link("Continue without an account") { keeper.goOnWithout() }
        small("With an account, your notes are kept in your own Google Drive. Without one, they stay only on this Mac.")
    }

    @ViewBuilder private func codePage(_ email: String) -> some View {
        symbol("envelope.badge", Theme.sage)
        title("Check your email")
        words("We sent a code to", email)
        ZStack {
            HStack(spacing: 9) {
                ForEach(0..<AccountKeeper.codeLength, id: \.self) { i in
                    let digits = Array(code)
                    Text(i < digits.count ? String(digits[i]) : " ")
                        .font(Theme.serif(27))
                        .frame(width: 46, height: 56)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(i == digits.count && isWriting ? Theme.sage : Theme.walnut.opacity(0.35), lineWidth: i == digits.count && isWriting ? 2.5 : 1.5))
                }
            }
            .accessibilityHidden(true)
            // The boxes only show what is written here.
            TextField("", text: $code)
                .textFieldStyle(.plain)
                .focused($isWriting)
                .frame(width: 320, height: 56)
                .opacity(0.02)
                .accessibilityLabel("Code from the email")
                .onChange(of: code) { typed in
                    let digits = AccountKeeper.digits(typed)
                    if digits != typed { code = digits } else if digits.count == AccountKeeper.codeLength { Task { await keeper.check(digits) } }
                }
        }
        .disabled(keeper.isBusy)
        large("Check the code", isMain: true, isOff: code.count < AccountKeeper.codeLength) { await keeper.check(code) }
        link("Send a new code") { Task { await keeper.sendAgain() } }
        link("Back") { keeper.back() }
        small("The code works for 10 minutes. If you cannot find the email, look in the spam folder.")
    }

    @ViewBuilder private func namePage(_ email: String) -> some View {
        symbol("checkmark.seal", Theme.sage)
        title("This email is yours")
        words("Now you can set up your account for", email)
        HStack(spacing: 12) {
            Text("What shall we call you?").font(Theme.serif(15))
            TextField("Your name", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(Theme.hand(16))
                .focused($isWriting)
                .onChange(of: name) { if $0.count > Account.longestName { name = String($0.prefix(Account.longestName)) } }
                .accessibilityLabel("Your name")
        }
        large("Enter my room", isMain: true, isOff: AccountKeeper.tidy(name).isEmpty) { await keeper.finish(name: name) }
        small("The notes you have on this Mac come along.")
    }

    @ViewBuilder private func unknownPage(_ email: String) -> some View {
        symbol("person.crop.circle.badge.xmark", Theme.terracotta)
        title("No account found")
        words("There is no account in this app for", email)
        large("Sign up with this email", isMain: true) { await keeper.signUpWithThisEmail() }
        large("Use another account", hasG: true) { await keeper.logIn() }
        link("Back") { keeper.back() }
    }

    // MARK: - Parts

    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name).font(.system(size: 46)).foregroundColor(color).frame(height: 56).accessibilityHidden(true)
    }

    private func title(_ text: String) -> some View {
        Text(text).font(Theme.serif(26)).accessibilityAddTraits(.isHeader)
    }

    private func words(_ text: String, _ email: String? = nil) -> some View {
        VStack(spacing: 2) {
            Text(text).font(Theme.hand(16)).foregroundColor(Theme.ink.opacity(0.9))
            if let email { Text(email).font(Theme.serif(16)).lineLimit(1).truncationMode(.middle) }
        }
    }

    private func small(_ text: String) -> some View {
        Text(text).font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
    }

    private func link(_ text: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(text).font(Theme.serif(14)).underline().contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .disabled(keeper.isBusy)
    }

    private func large(_ text: String, hasG: Bool = false, isMain: Bool = false, isOff: Bool = false, _ action: @escaping () async -> Void) -> some View {
        Button { Task { await action() } } label: {
            HStack(spacing: 10) {
                if keeper.isBusy && isMain {
                    ProgressView().controlSize(.small)
                } else if hasG {
                    Text("G").font(.system(size: 14, weight: .bold)).foregroundColor(Color(red: 0.23, green: 0.44, blue: 0.82))
                        .frame(width: 22, height: 22).background(Circle().fill(.white)).accessibilityHidden(true)
                }
                Text(text).font(Theme.serif(15))
            }
            .frame(maxWidth: .infinity, minHeight: 26)
        }
        .buttonStyle(CozyButtonStyle(kind: isMain ? .primary : .plain))
        .keyboardShortcut(isMain ? KeyboardShortcut.defaultAction : nil)
        .disabled(keeper.isBusy || isOff)
        .opacity(isOff ? 0.5 : 1)
    }
}
