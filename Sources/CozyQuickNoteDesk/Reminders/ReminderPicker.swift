import SwiftUI

/// The small panel that opens from a note's bell button.
struct ReminderPicker: View {
    let existing: Date?
    let onSet: (Date) -> Void
    let onClear: () -> Void

    @State private var date: Date
    @State private var allowed = true

    init(existing: Date?, onSet: @escaping (Date) -> Void, onClear: @escaping () -> Void) {
        self.existing = existing
        self.onSet = onSet
        self.onClear = onClear
        _date = State(initialValue: existing ?? Date().addingTimeInterval(3600))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(existing == nil ? "Remind me" : "Reminder set")
                .font(Theme.serif(17))
                .foregroundColor(Theme.ink)

            if let existing {
                Text(existing.formatted(date: .abbreviated, time: .shortened))
                    .font(Theme.hand(15))
                    .foregroundColor(Theme.ink.opacity(0.75))
            }

            VStack(spacing: 6) {
                ForEach(ReminderPresets.options(from: Date())) { option in
                    Button(option.title) { onSet(option.date) }
                        .buttonStyle(CozyButtonStyle(kind: .plain))
                        .frame(maxWidth: .infinity)
                }
            }

            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)

            DatePicker("", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.graphical)
                .labelsHidden()

            HStack {
                if existing != nil {
                    Button("Remove") { onClear() }
                        .buttonStyle(CozyButtonStyle(kind: .danger))
                }
                Spacer()
                Button("Set reminder") { onSet(date) }
                    .buttonStyle(CozyButtonStyle(kind: .primary))
                    .disabled(date <= Date())
            }

            if !allowed {
                Text("Notifications are switched off for this app. Turn them on in System Settings → Notifications.")
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !SystemReminders.isAvailable {
                Text("Reminders work in the installed app (not with swift run).")
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.ink.opacity(0.6))
            }
        }
        .padding(16)
        .frame(width: 290)
        .background(PaperSurface())
        .task { allowed = await SystemReminders.shared.notificationsAllowed() }
    }
}
