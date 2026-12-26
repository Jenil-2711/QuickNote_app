import SwiftUI

/// The kitten: whether you have one, where it is and what it does. It walks only when you ask it to.
@MainActor
final class CatCompanion: ObservableObject {
    static let shared = CatCompanion()

    /// On its way from one seat to another since `start`.
    struct Walk: Equatable {
        let from: CatSeat
        let to: CatSeat
        /// Where the cushion lay when it set out.
        let cushion: CGRect
        let start: Date
        var way: [CatPlace.Leg] { CatPlace.way(from: from, to: to, cushion: cushion) }
    }

    enum Doing: Equatable {
        case home, sitting, sleeping, happy
        /// On its back with the ball of yarn, and then content, with closed eyes.
        case playing, played
        case walking(Walk)

        var isWalking: Bool { if case .walking = self { return true } else { return false } }
    }

    @Published private(set) var cat: Cat? {
        didSet { defaults.set(cat.flatMap { try? JSONEncoder().encode($0) }, forKey: "cat.kitten") }
    }
    @Published private(set) var doing: Doing
    /// Where it is, or where it is going.
    @Published private(set) var seat: CatSeat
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
    /// Where the cushion lies now; set in `init`.
    var cushionPlace: () -> CGRect = { CatPlace.cushion }
    private let defaults: UserDefaults
    private var mood = CatMood()
    private var next: Task<Void, Never>?
    private var quiet: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let known = defaults.data(forKey: "cat.kitten").flatMap { try? JSONDecoder().decode(Cat.self, from: $0) }
        cat = known
        // Before there was a cushion, only this was remembered.
        let place = defaults.string(forKey: "cat.seat").flatMap(CatSeat.init) ?? (defaults.bool(forKey: "cat.onDesk") ? .desk : .home)
        seat = place
        doing = place == .home ? .home : .sleeping
        soundOn = defaults.object(forKey: "cat.sound") as? Bool ?? true
        wasAsked = defaults.bool(forKey: "cat.asked")
        play = { SoundEffects.shared.play($0, evenWhenOff: true) }
        cushionPlace = { CatPlace.inRoom(DeskArrangement.shared.layout.frame(of: .cushion)) }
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
            settle(.home, at: .home)
            go(to: .desk, isStill: isStill)
        }
    }

    func letGo() {
        next?.cancel()
        quiet?.cancel()
        if let cat { defaults.set(try? JSONEncoder().encode(cat), forKey: "cat.before") }
        cat = nil
        settle(.home, at: .home)
    }

    // MARK: - What you can do

    /// Ring the bell. `isStill` is for Reduce Motion: it is simply there.
    func ring(isStill: Bool = false) {
        guard cat != nil else { return }
        rings += 1
        if soundOn { play(.bell) }
        guard seat != .desk, !doing.isWalking else { return }
        isDozing = false
        after(isStill ? 0.2 : 0.8) { $0.go(to: .desk, isStill: isStill) }
    }

    /// It is happy; on the cushion it rolls over and plays.
    func pet() {
        guard cat != nil, doing != .home, !doing.isWalking else { return }
        if mood.pet(), soundOn { play(.meow) }
        switch seat {
        case .cushion:
            if doing == .playing { return }
            doing = .playing
            after(6) { companion in
                companion.doing = .played
                companion.after(2.4) { $0.settle(.sitting, at: .cushion) }
            }
        case .ledge:
            doing = .happy
            after(2.4) { $0.settle(.sleeping, at: .ledge) }
        case .desk, .home:
            doing = .happy
            after(2.4) { $0.settle(.sitting, at: .desk) }
        }
    }

    /// You finished a note: it is happy for a moment, without a sound, and then does what it did before.
    func noteDone() {
        guard cat != nil, seat == .desk || seat == .cushion, doing == .sitting || doing == .sleeping else { return }
        let before = doing, place = seat
        doing = .happy
        after(2.4) { $0.settle(before, at: place) }
    }

    /// A click on its house: it goes home. When it is there already, the panel to change it opens.
    func clickHouse(isStill: Bool = false) {
        if doing.isWalking { return }
        if seat == .home { showChooser = true } else { goHome(isStill: isStill) }
    }

    /// Press and hold: it walks home.
    func goHome(isStill: Bool = false) { go(to: .home, isStill: isStill) }

    /// It walks to one of its places. While it is on its way, it finishes that first.
    func go(to target: CatSeat, isStill: Bool = false) {
        guard cat != nil, target != seat, !doing.isWalking else { return }
        let arrived: Doing = target == .home ? .home : target == .ledge ? .sleeping : .sitting
        if isStill { return settle(arrived, at: target) }
        quiet?.cancel()
        isDozing = false
        let walk = Walk(from: seat, to: target, cushion: cushionPlace(), start: Date())
        doing = .walking(walk)
        seat = target
        after(CatPlace.seconds(walk.way)) { $0.settle(arrived, at: target) }
    }

    /// Its cushion was put away: it sits on the desk instead.
    func cushionIsGone() {
        if seat == .cushion { next?.cancel(); settle(.sitting, at: .desk) }
    }

    /// It falls asleep when nothing happened for a while; sooner on its cushion, or when you are working.
    private func settle(_ new: Doing, at place: CatSeat) {
        doing = new
        seat = place
        isDozing = false
        defaults.set(place.rawValue, forKey: "cat.seat")
        quiet?.cancel()
        guard cat != nil else { return }
        quiet = Task { @MainActor [weak self] in
            let minutes = place == .cushion ? 1.5 : FocusTimer.shared.clock?.isRunning == true ? 1.0 : 6.0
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
