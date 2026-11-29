import Foundation

/// Remembers whether the welcome tour has been seen.
enum Onboarding {
    static let key = "onboardingDone"

    static func isDone(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key)
    }

    static func markDone(_ defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }
}
