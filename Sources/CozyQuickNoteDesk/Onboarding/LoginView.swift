import SwiftUI

extension AccountKeeper {
    /// COZY_TRY_LOGIN=1 only pretends, to look at the pages. Tests have no login at all.
    static let shared: AccountKeeper = {
        guard !TestRun.isOn else { return AccountKeeper(service: nil) }
        guard PretendLogin.isWanted else { return AccountKeeper(service: GoogleWords.isReady ? GoogleLogin.shared : nil) }
        let name = "dev.cozy.QuickNoteDesk.try-login", empty = UserDefaults(suiteName: name)
        empty?.removePersistentDomain(forName: name)
        return AccountKeeper(service: PretendLogin(), defaults: empty ?? .standard)
    }()
}

/// Signing up and logging in: the whole window is a view over the city, and the words stand in its quiet part.
struct LoginView: View {
    @ObservedObject var keeper: AccountKeeper
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onTapGesture {}       // nothing behind it can be clicked
                LoginScene(hour: .now, moves: !reduceMotion).accessibilityHidden(true)
                // In a narrow window the words need a darker place.
                LinearGradient(colors: [.clear, LoginColor.dark.opacity(coversTheScene(geo.size) ? 0.80 : 0)], startPoint: .init(x: 0.32, y: 0), endPoint: .init(x: 0.56, y: 0))
                    .allowsHitTesting(false)
                bar
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LoginPanel(keeper: keeper, large: min(138, geo.size.height * 0.176 - (keeper.problem == nil ? 0 : 20)))
                    Spacer(minLength: 0)
                    foot
                }
                .frame(width: LoginPanel.width)
                .padding(.top, 56)
                .padding(.bottom, 22)
                .padding(.trailing, Self.edge(geo.size))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }
        }
        .foregroundColor(LoginColor.paper)
        .environment(\.colorScheme, .dark)
        .transition(.opacity)
    }

    private static func edge(_ size: CGSize) -> CGFloat { max(28, size.width * 0.05) }

    /// The words begin where the picture is not dark enough for them.
    private func coversTheScene(_ size: CGSize) -> Bool {
        let scale = LoginSceneView.place(in: size).width / LoginLayout.size.width
        return size.width - LoginPanel.width - Self.edge(size) < LoginLayout.words * scale
    }

    private var bar: some View {
        HStack(spacing: 28) {
            Spacer().frame(width: 48)                        // room for the window's traffic-light buttons
            HStack(spacing: 8) {
                Image(systemName: "leaf.fill").foregroundColor(LoginColor.leaf).accessibilityHidden(true)
                Text(AppConstants.appName).font(Theme.serif(15))
            }
            Spacer()
            link("Privacy", "blob/main/docs/PRIVACY.md")
            link("Help", "issues")
        }
        .font(Theme.serif(14, weight: .regular))
        .padding(.leading, 16)
        .padding(.trailing, 40)
        .frame(height: 52)
    }

    @ViewBuilder private func link(_ text: String, _ page: String) -> some View {
        if let url = URL(string: "https://github.com/Jenil-2711/QuickNote_app/" + page) {
            Link(text, destination: url).foregroundColor(LoginColor.paper.opacity(0.85)).help("Opens in your browser")
        }
    }

    private var foot: some View {
        VStack(spacing: 3) {
            Text("With an account, your notes are kept in your own Google Drive.")
            HStack(spacing: 4) {
                Text("Only this app can open that folder.")
                link("How that works", "blob/main/docs/PRIVACY.md").underline()
            }
        }
        .font(Theme.serif(12.5, weight: .regular))
        .foregroundColor(LoginColor.paper.opacity(0.72))
        .frame(maxWidth: .infinity)
    }
}

enum LoginColor {
    static let paper = Color(red: 0.984, green: 0.953, blue: 0.886)
    static let ink = Color(red: 0.20, green: 0.14, blue: 0.10)
    static let leaf = Color(red: 0.75, green: 0.88, blue: 0.56)
    static let problem = Color(red: 1.0, green: 0.74, blue: 0.62)
    static let dark = Color(red: 0.035, green: 0.04, blue: 0.085)
}

/// The words, the fields and the buttons of each page.
struct LoginPanel: View {
    static let width: CGFloat = 396

    @ObservedObject var keeper: AccountKeeper
    /// The size of the one big word.
    var large: CGFloat = 138
    @State private var code = ""
    @State private var name = ""
    @FocusState private var isWriting: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            page
            if let problem = keeper.problem {
                Text(problem)
                    .font(Theme.hand(15))
                    .foregroundColor(LoginColor.problem)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
        }
        .frame(width: Self.width, alignment: .leading)
        .foregroundColor(LoginColor.paper)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: keeper.step)
        .onChange(of: keeper.step) { step in
            code = ""
            if case .name = step { name = keeper.suggestedName }
            isWriting = true
        }
        .onChange(of: keeper.problem) { if $0 != nil { code = "" } }
    }

    @ViewBuilder private var page: some View {
        switch keeper.step {
        case .first:              first
        case .code(let email):    codePage(email)
        case .name:               namePage
        case .unknown(let email): unknownPage(email)
        }
    }

    // MARK: - Pages

    @ViewBuilder private var first: some View {
        above("sparkles", "For every thought that comes by")
        Text("Cozy")
            .font(Theme.serif(large, weight: .light))
            .tracking(-large * 0.02)
            .shadow(color: Color(red: 1, green: 0.84, blue: 0.59).opacity(0.30), radius: 30)
            .padding(.leading, -large * 0.045)
            .accessibilityLabel(AppConstants.appName)
            .accessibilityAddTraits(.isHeader)
        words("Catch it on a leaf.\nFind it again on every Mac.", size: 20)
        VStack(spacing: 12) {
            button("Sign up with Google", hasLogo: true, isMain: true) { await keeper.signUp() }
            button("Log in with Google", hasLogo: true) { await keeper.logIn() }
        }
        .padding(.top, 32)
        if keeper.problem == nil {                          // whoever misses that box cannot come in
            Text("On Google's page, please tick the box for the app's own folder.")
                .font(Theme.hand(15))
                .foregroundColor(LoginColor.paper.opacity(0.85))
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        below("Continue without an account", arrow: true) { keeper.goOnWithout() }
    }

    @ViewBuilder private func codePage(_ email: String) -> some View {
        above("envelope", email)
        title("Check your email")
        words("We sent you a code. Type it here.\nIf you cannot find it, look in the spam folder.")
        ZStack {
            HStack(spacing: 10) {
                ForEach(0..<AccountKeeper.codeLength, id: \.self) { i in
                    let digits = Array(code), isNext = i == digits.count && isWriting
                    Text(i < digits.count ? String(digits[i]) : " ")
                        .font(Theme.serif(34, weight: .light))
                        .frame(maxWidth: .infinity)
                        .frame(height: 68)
                        .background(RoundedRectangle(cornerRadius: 14).fill(LoginColor.paper.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isNext ? LoginColor.leaf : LoginColor.paper.opacity(0.24), lineWidth: isNext ? 2 : 1))
                        .shadow(color: isNext ? LoginColor.leaf.opacity(0.35) : .clear, radius: 11)
                }
            }
            .accessibilityHidden(true)
            // The boxes only show what is written here.
            TextField("", text: $code)
                .textFieldStyle(.plain)
                .focused($isWriting)
                .frame(maxWidth: .infinity)
                .frame(height: 68)
                .opacity(0.02)
                .accessibilityLabel("Code from the email")
                .onChange(of: code) { typed in
                    let digits = AccountKeeper.digits(typed)
                    if digits != typed { code = digits } else if digits.count == AccountKeeper.codeLength { Task { await keeper.check(digits) } }
                }
        }
        .disabled(keeper.isBusy)
        .padding(.top, 26)
        button("Check the code", isMain: true, isOff: code.count < AccountKeeper.codeLength) { await keeper.check(code) }.padding(.top, 18)
        HStack {
            below("Send a new code") { Task { await keeper.sendAgain() } }
            below("Back") { keeper.back() }
        }
    }

    @ViewBuilder private var namePage: some View {
        above("checkmark.seal", "This email is yours")
        title("What shall we call you?")
        words("The notes you have on this Mac come along. A backup of them is made first.")
        VStack(spacing: 10) {
            TextField("Your name", text: $name)
                .textFieldStyle(.plain)
                .font(Theme.serif(26, weight: .light))
                .focused($isWriting)
                .onChange(of: name) { if $0.count > Account.longestName { name = String($0.prefix(Account.longestName)) } }
                .accessibilityLabel("Your name")
            Rectangle().fill(LoginColor.paper.opacity(isWriting ? 0.85 : 0.45)).frame(height: 1.5)
        }
        .padding(.top, 28)
        button("Enter my room", isMain: true, isOff: AccountKeeper.tidy(name).isEmpty) { await keeper.finish(name: name) }.padding(.top, 24)
    }

    @ViewBuilder private func unknownPage(_ email: String) -> some View {
        above("person.crop.circle.badge.xmark", email)
        title("No account found")
        words("Nobody has signed up with this email yet.")
        VStack(spacing: 12) {
            button("Sign up with this email", isMain: true) { await keeper.signUpWithThisEmail() }
            button("Use another account", hasLogo: true) { await keeper.logIn() }
        }
        .padding(.top, 30)
        below("Back") { keeper.back() }
    }

    // MARK: - Parts

    private func above(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(text).lineLimit(1).truncationMode(.middle)
        }
        .font(Theme.hand(16))
        .foregroundColor(LoginColor.leaf)
        .padding(.bottom, 8)
    }

    private func title(_ text: String) -> some View {
        Text(text).font(Theme.serif(50, weight: .light)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    private func words(_ text: String, size: CGFloat = 16.5) -> some View {
        Text(text)
            .font(Theme.serif(size, weight: .regular))
            .lineSpacing(4)
            .foregroundColor(LoginColor.paper.opacity(0.88))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
    }

    private func below(_ text: String, arrow: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(text)
                if arrow { Image(systemName: "arrow.right").font(.system(size: 12)).accessibilityHidden(true) }
            }
            .font(Theme.serif(14.5, weight: .regular))
            .foregroundColor(LoginColor.paper.opacity(0.88))
            .padding(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(keeper.isBusy)
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
    }

    private func button(_ text: String, hasLogo: Bool = false, isMain: Bool = false, isOff: Bool = false, _ action: @escaping () async -> Void) -> some View {
        Button { Task { await action() } } label: {
            HStack(spacing: 11) {
                if keeper.isBusy && isMain {
                    ProgressView().controlSize(.small).environment(\.colorScheme, .light)
                } else if hasLogo, let logo = AppResources.image("google_g") {
                    // As Google wants it: in its own colours, on white.
                    Image(nsImage: logo).resizable().scaledToFit().frame(width: 17, height: 17)
                        .frame(width: 26, height: 26).background(Circle().fill(.white)).accessibilityHidden(true)
                }
                Text(text)
            }
        }
        .buttonStyle(LoginButtonStyle(isMain: isMain))
        .keyboardShortcut(isMain ? KeyboardShortcut.defaultAction : nil)
        .disabled(keeper.isBusy || isOff)
        .opacity(isOff ? 0.45 : 1)
    }
}

/// Warm paper for the first choice, and glass for the other.
private struct LoginButtonStyle: ButtonStyle {
    let isMain: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        configuration.label
            .font(Theme.serif(16))
            .foregroundColor(isMain ? LoginColor.ink : LoginColor.paper)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background {
                if isMain {
                    shape.fill(LinearGradient(colors: [Color(red: 1, green: 0.973, blue: 0.91), Color(red: 0.94, green: 0.886, blue: 0.77)], startPoint: .top, endPoint: .bottom))
                } else {
                    shape.fill(LoginColor.paper.opacity(configuration.isPressed ? 0.16 : 0.08))
                }
            }
            .overlay(shape.strokeBorder(isMain ? Color.white.opacity(0.35) : LoginColor.paper.opacity(0.26), lineWidth: 1))
            .shadow(color: isMain ? Color(red: 1, green: 0.82, blue: 0.55).opacity(0.20) : .clear, radius: 17, x: 0, y: 8)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .contentShape(shape)
    }
}
