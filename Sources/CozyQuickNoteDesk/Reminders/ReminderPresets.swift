import Foundation

struct ReminderPreset: Identifiable {
    let title: String
    let date: Date
    var id: String { title }
}

/// The one-click choices in the reminder picker.
enum ReminderPresets {
    static func options(from now: Date, calendar: Calendar = .current) -> [ReminderPreset] {
        var options: [ReminderPreset] = []

        options.append(ReminderPreset(title: "In 1 hour", date: now.addingTimeInterval(3600)))

        if let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now),
           evening > now.addingTimeInterval(3600) {
            options.append(ReminderPreset(title: "This evening, 6 pm", date: evening))
        }

        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) {
            options.append(ReminderPreset(title: "Tomorrow, 9 am", date: morning))
        }

        if let monday = calendar.nextDate(after: now,
                                          matching: DateComponents(hour: 9, minute: 0, weekday: 2),
                                          matchingPolicy: .nextTime) {
            options.append(ReminderPreset(title: "Next Monday, 9 am", date: monday))
        }
        return options
    }
}
