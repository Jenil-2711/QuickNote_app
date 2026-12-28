import Foundation

/// The arithmetic of setting a reminder like an alarm: a countdown in hours, minutes and seconds,
/// or an exact date and time.
enum ReminderTiming {
    /// A reminder must be at least this far ahead to be worth setting.
    static let minimumSeconds: TimeInterval = 3
    /// ...and no further than 30 days.
    static let maximumSeconds: TimeInterval = 30 * 24 * 3600

    /// Hours, minutes and seconds added together. Any numbers work: 90 minutes is 1 hour 30 minutes.
    static func interval(hours: Int, minutes: Int, seconds: Int) -> TimeInterval {
        // Each part is limited first: a very long number typed by mistake would not fit.
        func part(_ number: Int) -> Int { min(max(0, number), Int(maximumSeconds)) }
        let total = part(hours) * 3600 + part(minutes) * 60 + part(seconds)
        return min(TimeInterval(total), maximumSeconds)
    }

    static func isValid(_ interval: TimeInterval) -> Bool {
        interval >= minimumSeconds && interval <= maximumSeconds
    }

    /// Why an exact time cannot be used, or nil when it can.
    static func problem(with interval: TimeInterval) -> String? {
        if interval > maximumSeconds { return "That is more than 30 days away. Pick an earlier time." }
        if interval < minimumSeconds { return "Pick a time in the future." }
        return nil
    }

    /// "10 sec", "2 hr", "1 hr 5 min", "1 day 1 hr 1 min 1 sec".
    static func describe(_ interval: TimeInterval) -> String {
        var total = Int(interval.rounded())
        let days = total / 86_400; total %= 86_400
        let hours = total / 3600; total %= 3600
        let minutes = total / 60
        let seconds = total % 60

        var parts: [String] = []
        if days > 0 { parts.append("\(days) day\(days == 1 ? "" : "s")") }
        if hours > 0 { parts.append("\(hours) hr") }
        if minutes > 0 { parts.append("\(minutes) min") }
        if seconds > 0 { parts.append("\(seconds) sec") }
        return parts.isEmpty ? "now" : parts.joined(separator: " ")
    }

    /// Adds time to a countdown (the "+10 min" buttons) and tidies it into hours, minutes and seconds.
    static func adding(_ extraSeconds: Int, hours: Int, minutes: Int, seconds: Int) -> (hours: Int, minutes: Int, seconds: Int) {
        let total = Int(min(interval(hours: hours, minutes: minutes, seconds: seconds) + TimeInterval(extraSeconds), maximumSeconds))
        return (total / 3600, (total % 3600) / 60, total % 60)
    }

    /// "Today 3:42 PM", "Tomorrow 7:00 AM" or "Sat 5 Dec, 7:00 AM".
    static func clockText(for date: Date, now: Date, withSeconds: Bool, calendar: Calendar = .current) -> String {
        let time = date.formatted(date: .omitted, time: withSeconds ? .standard : .shortened)
        if calendar.isDate(date, inSameDayAs: now) { return "Today \(time)" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) {
            return "Tomorrow \(time)"
        }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + ", " + time
    }
}
