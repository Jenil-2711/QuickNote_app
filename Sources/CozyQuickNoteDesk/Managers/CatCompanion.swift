import SwiftUI

/// The kitten: whether you have one, where it is and what it does. It walks only when you ask it to.
@MainActor
final class CatCompanion: ObservableObject {
    static let shared = CatCompanion()

    enum Doing: Equatable {
        case home, sitting, sleeping, happy
        /// On its way since that moment.
        case coming(Date), going(Date)

        var isWalking: Bool {
            switch self {
            case .coming, .going: return true
            default: return false
            }
        }
    }

    @Published private(set) var cat: Cat? {
        didSet { defaults.set(cat.flatMap { try? JSONEncoder().encode($0) }, forKey: "cat.kitten") }
    }
    @Published private(set) var doing: Doing
    /// At home it looks out for a while, and then dozes.
    @Published private(set) var isDozing = true
    /// Counts the rings, so that the bell swings each time.
    @Published private(set) var rings = 0
    @Published var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "cat.sound") } }
    /// The question whether you would like a companion is asked only once.
    @Published private(set) var wasAsked: Bool { didSet { defaults.set(wasAsked, forKey: "cat.asked") } }
    /// The panel to choose its colour, bow and name is open.
    @Published var showChooser = false

    /// The kitten you said goodbye to, so that it can come back as it was.
    var remembered: Cat? { defaults.data(forKey: "cat.before").flatMap { try? JSONDecoder().decode(Cat.self, from: $0) } }

    /// Replaced in tests.
    var play: (SoundEffect) -> Void = { _ in }
    private let defaults: UserDefaults
    private var mood = CatMood()
    private var next: Task<Void, Never>?
    private var quiet: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let known = defaults.data(forKey: "cat.kitten").flatMap { try? JSONDecoder().decode(Cat.self, from: $0) }
        cat = known
        doing = defaults.bool(forKey: "cat.onDesk") ? .sleeping : .home
        soundOn = defaults.object(forKey: "cat.sound") as? Bool ?? true
        wasAsked = defaults.bool(forKey: "cat.asked")
        play = { SoundEffects.shared.play($0, evenWhenOff: true) }
    }

    var shouldAsk: Bool { cat == nil && !wasAsked }

    // MARK: - Having a kitten

    func answer(_ wantsOne: Bool) {
        wasAsked = true
        if wantsOne { showChooser = true }
    }

    /// Welcomes a new kitten, which comes to you at once, or changes the one you have.
    func welcome(_ new: Cat, isStill: Bool = false) {
        let isNew = cat == nil
        wasAsked = true
        cat = new
        if isNew {
            settle(.home)
            come(isStill: isStill)
        }
    }

    func letGo() {
        next?.cancel()
        quiet?.cancel()
        if let cat { defaults.set(try? JSONEncoder().encode(cat), forKey: "cat.before") }
        cat = nil
        settle(.home)
    }

    // MARK: - What you can do

    /// Ring the bell. `isStill` is for Reduce Motion: it is simply there.
    func ring(isStill: Bool = false) {
        guard cat != nil else { return }
        rings += 1
        if soundOn { play(.bell) }
        if doing == .home {
            isDozing = false
            after(isStill ? 0.2 : 0.8) { $0.come(isStill: isStill) }
        }
    }

    func pet() {
        guard cat != nil, doing != .home, !doing.isWalking else { return }
        if mood.pet(), soundOn { play(.meow) }
        doing = .happy
        after(2.4) { $0.settle(.sitting) }
    }

    /// Press and hold: it walks home.
    func goHome(isStill: Bool = false) {
        guard cat != nil, doing != .home, !doing.isWalking else { return }
        if isStill { return settle(.home) }
        quiet?.cancel()
        doing = .going(Date())
        after(CatPlace.seconds(CatPlace.wayHome)) { $0.settle(.home) }
    }

    private func come(isStill: Bool) {
        guard cat != nil, doing == .home else { return }
        if isStill { return settle(.sitting) }
        doing = .coming(Date())
        after(CatPlace.seconds(CatPlace.wayOut)) { $0.settle(.sitting) }
    }

    /// It falls asleep when nothing happened for a while; sooner when it is dark or you are working.
    private func settle(_ new: Doing) {
        doing = new
        isDozing = false
        defaults.set(new != .home, forKey: "cat.onDesk")
        quiet?.cancel()
        guard cat != nil else { return }
        quiet = Task { @MainActor [weak self] in
            let minutes = FocusTimer.shared.clock?.isRunning == true ? 1.0 : 6.0
            try? await Task.sleep(nanoseconds: UInt64(minutes * 60 * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            if self.doing == .sitting { self.doing = .sleeping }
            if self.doing == .home { self.isDozing = true }
        }
    }

    private func after(_ seconds: Double, _ action: @escaping @MainActor (CatCompanion) -> Void) {
        next?.cancel()
        next = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }
}
