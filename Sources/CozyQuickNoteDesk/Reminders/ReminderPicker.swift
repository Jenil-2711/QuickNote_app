import SwiftUI

/// A small, flat button for the quick "+10 min" additions.
private struct ChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.serif(12))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Theme.cream))
            .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.4), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}

/// The panel that opens from a note's bell button. Set a reminder like an alarm:
/// "In" counts down from now (any hours, minutes and seconds), "At" picks an exact date and time.
struct ReminderPicker: View {
    let existing: Date?
    let onSet: (Date) -> Void
    let onClear: () -> Void

    private enum Mode: String, CaseIterable, Identifiable {
        case after = "In"
        case at = "At"
        var id: String { rawValue }
    }

    @State private var mode: Mode
    @State private var hours = 0
    @State private var minutes = 10
    @State private var seconds = 0
    @State private var atDate: Date
    @ObservedObject private var permission = ReminderPermission.shared

    init(existing: Date?, onSet: @escaping (Date) -> Void, onClear: @escaping () -> Void) {
        self.existing = existing
        self.onSet = onSet
        self.onClear = onClear
        _mode = State(initialValue: existing == nil ? .after : .at)
        _atDate = State(initialValue: existing ?? Date().addingTimeInterval(3600))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(existing == nil ? "Remind me" : "Reminder set")
                .font(Theme.serif(17))
                .foregroundColor(Theme.ink)

            if let existing {
                Text(ReminderTiming.clockText(for: existing, now: Date(), withSeconds: false))
                    .font(Theme.hand(15))
                    .foregroundColor(Theme.ink.opacity(0.9))
            }

            Picker("", selection: $mode) {
                ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch mode {
            case .after: countdown
            case .at:    exactTime
            }

            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)

            TimelineView(.periodic(from: Date(), by: 1)) { context in
                footer(now: context.date)
            }

            if !permission.allowed {
                Text("Notifications are switched off for this app. The reminder is saved but will not ring until you turn them on in System Settings → Notifications.")
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !SystemReminders.isAvailable {
                Text("Reminders work in the installed app (not with swift run).")
                    .font(Theme.hand(13))
                    .foregroundColor(Theme.ink.opacity(0.9))
            }
        }
        .padding(16)
        .frame(width: 300)
        .background(PaperSurface())
        .modifier(DimmedPanel(cornerRadius: 0))
        .task { await permission.request() }
    }

    // MARK: - "In": a countdown

    private var countdown: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                numberField("hours", value: $hours)
                numberField("min", value: $minutes)
                numberField("sec", value: $seconds)
            }
            HStack(spacing: 6) {
                chip("+1 min", 60)
                chip("+5 min", 300)
                chip("+10 min", 600)
                chip("+30 min", 1800)
                chip("+1 hr", 3600)
            }
            Button("Clear") { hours = 0; minutes = 0; seconds = 0 }
                .buttonStyle(.link)
                .font(Theme.serif(12, weight: .regular))
        }
    }

    private func numberField(_ title: String, value: Binding<Int>) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 2) {
                TextField("0", value: value, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 52)
                Stepper("", value: value, in: 0...9999)
                    .labelsHidden()
            }
            Text(title)
                .font(Theme.serif(11, weight: .regular))
                .foregroundColor(Theme.ink.opacity(0.9))
        }
    }

    private func chip(_ title: String, _ extra: Int) -> some View {
        Button(title) {
            let sum = ReminderTiming.adding(extra, hours: hours, minutes: minutes, seconds: seconds)
            hours = sum.hours
            minutes = sum.minutes
            seconds = sum.seconds
        }
        .buttonStyle(ChipButtonStyle())
    }

    // MARK: - "At": an exact date and time

    private var exactTime: some View {
        DatePicker("", selection: $atDate, in: Date()..., displayedComponents: [.date, .hourAndMinute])
            .datePickerStyle(.stepperField)
            .labelsHidden()
    }

    // MARK: - Summary and buttons

    private func target(at now: Date) -> Date? {
        switch mode {
        case .after:
            let interval = ReminderTiming.interval(hours: hours, minutes: minutes, seconds: seconds)
            return ReminderTiming.isValid(interval) ? now.addingTimeInterval(interval) : nil
        case .at:
            return ReminderTiming.isValid(atDate.timeIntervalSince(now)) ? atDate : nil
        }
    }

    private func footer(now: Date) -> some View {
        let date = target(at: now)
        return VStack(alignment: .leading, spacing: 10) {
            Group {
                if let date {
                    Text("Rings \(ReminderTiming.clockText(for: date, now: now, withSeconds: mode == .after && seconds != 0)) · in \(ReminderTiming.describe(date.timeIntervalSince(now)))")
                } else {
                    Text(mode == .after ? "Set at least a few seconds."
                         : ReminderTiming.problem(with: atDate.timeIntervalSince(now)) ?? "Pick a time in the future.")
                }
            }
            .font(Theme.hand(14))
            .foregroundColor(date == nil ? Theme.terracotta : Theme.ink.opacity(0.9))
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                if existing != nil {
                    Button("Remove") { onClear() }
                        .buttonStyle(CozyButtonStyle(kind: .danger))
                }
                Spacer()
                Button("Set reminder") {
                    if let chosen = target(at: Date()) { onSet(chosen) }
                }
                .buttonStyle(CozyButtonStyle(kind: .primary))
                .disabled(date == nil)
            }
        }
    }
}
