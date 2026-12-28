import SwiftUI
import Carbon.HIToolbox

/// Click it, press the keys you want, done. Esc cancels, Delete resets to the default.
struct ShortcutRecorder: View {
    @ObservedObject var settings: ShortcutSettings

    @State private var isRecording = false
    @State private var monitor: Any?
    /// Only one listens at a time, or the other would take the next keys you press.
    @MainActor private static var stopOther: (@MainActor () -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Button {
                if isRecording { stopRecording(cancelled: true) } else { startRecording() }
            } label: {
                Text(isRecording ? "Press the new shortcut…" : settings.display)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .frame(minWidth: 170)
            }
            .buttonStyle(CozyButtonStyle(kind: isRecording ? .primary : .plain))
            .help("Click, then press the keys you want to use")
            .accessibilityLabel("\(settings.action.title) shortcut, currently \(settings.display)")
            .accessibilityHint("Activate, then press the keys you want to use")

            Button(settings.action.defaultShortcut == nil ? "Remove" : "Reset") { settings.resetToDefault() }
                .accessibilityLabel("Reset \(settings.action.title) shortcut")
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .disabled(settings.shortcut == settings.action.defaultShortcut)
                .opacity(settings.shortcut == settings.action.defaultShortcut ? 0.5 : 1)
        }
        .onDisappear {
            if isRecording { stopRecording(cancelled: true) }
        }
    }

    // MARK: - Recording

    private func startRecording() {
        Self.stopOther?()
        Self.stopOther = { stopRecording(cancelled: true) }
        isRecording = true
        settings.message = nil
        ShortcutSettings.suspendAll()  // so pressing a current shortcut records it instead of firing it

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil                 // swallow every key while recording
        }
    }

    private func handle(_ event: NSEvent) {
        let noModifiers = event.modifierFlags
            .intersection(.deviceIndependentFlagsMask)
            .intersection([.command, .option, .control, .shift])
            .isEmpty
        let code = Int(event.keyCode)

        if code == kVK_Escape && noModifiers {
            stopRecording(cancelled: true)
        } else if (code == kVK_Delete || code == kVK_ForwardDelete) && noModifiers {
            stopRecording(cancelled: false)
            settings.resetToDefault()
        } else {
            stopRecording(cancelled: false)
            settings.change(to: Shortcut.from(event: event))
        }
    }

    private func stopRecording(cancelled: Bool) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
        Self.stopOther = nil
        if cancelled { ShortcutSettings.resumeAll() }
    }
}
