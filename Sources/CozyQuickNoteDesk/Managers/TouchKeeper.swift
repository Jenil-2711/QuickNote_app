import LocalAuthentication
import LocalAuthenticationEmbeddedUI
import SwiftUI

extension NotesLock {
    static let shared = NotesLock(keeper: TouchKeeper.shared, opening: Curtains.Pace.opening + 0.1)
}

/// Asks macOS who you are.
@MainActor
final class TouchKeeper: ObservableObject, LockKeeper {
    static let shared = TouchKeeper()

    /// The question that is being asked; Apple's sign for Touch ID belongs to it.
    @Published private(set) var question = LAContext()

    var hasTouchID: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) }
    var hasPassword: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    func touch() async -> LockAnswer {
        let new = LAContext()
        new.localizedFallbackTitle = ""
        question = new
        // The sign must be in the window before the question: only then macOS shows no window of its own.
        try? await Task.sleep(nanoseconds: 150_000_000)
        return await Self.ask(new, .deviceOwnerAuthenticationWithBiometrics, "show your notes")
    }

    func password(_ reason: String) async -> LockAnswer {
        await Self.ask(LAContext(), .deviceOwnerAuthentication, reason)
    }

    func stop() { question.invalidate() }

    nonisolated private static func ask(_ context: LAContext, _ policy: LAPolicy, _ reason: String) async -> LockAnswer {
        await withCheckedContinuation { answer in
            context.evaluatePolicy(policy, localizedReason: reason) { isYou, error in
                answer.resume(returning: isYou ? .yes : TouchKeeper.answer(to: error))
            }
        }
    }

    nonisolated static func answer(to error: Error?) -> LockAnswer {
        guard let error = error as? LAError else { return .stopped }
        switch error.code {
        case .authenticationFailed: return .notMatched
        case .biometryLockout:      return .tooMany
        case .passcodeNotSet:       return .nothingToAsk
        default:                    return .stopped
        }
    }
}

/// Apple's own small sign for Touch ID, inside the room.
struct TouchIDSign: View {
    @ObservedObject private var keeper = TouchKeeper.shared

    var body: some View {
        Sign(question: keeper.question).id(ObjectIdentifier(keeper.question))
    }

    private struct Sign: NSViewRepresentable {
        let question: LAContext

        func makeNSView(context: Context) -> LAAuthenticationView { LAAuthenticationView(context: question, controlSize: .regular) }
        func updateNSView(_ view: LAAuthenticationView, context: Context) {}
    }
}
