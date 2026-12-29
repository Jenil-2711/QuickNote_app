import SwiftUI

/// The pages of Settings, always in view on the left: so you know what can be changed.
enum SettingsPage: String, CaseIterable, Identifiable {
    case general, account, notes, room, window, sounds, focus, kitten, shortcuts, backups, tips
    var id: String { rawValue }

    /// The account only when there is somewhere to sign in to.
    @MainActor static var shown: [SettingsPage] { allCases.filter { $0 != .account || AccountKeeper.shared.isAvailable } }

    var label: String {
        switch self {
        case .general:   return "General"
        case .account:   return "Account"
        case .notes:     return "Notes and boards"
        case .room:      return "Room and light"
        case .window:    return "Window and seasons"
        case .sounds:    return "Sounds and music"
        case .focus:     return "Focus timer"
        case .kitten:    return "Kitten"
        case .shortcuts: return "Shortcuts"
        case .backups:   return "Backups"
        case .tips:      return "Tips"
        }
    }

    var icon: String {
        switch self {
        case .general:   return "gearshape"
        case .account:   return "person.crop.circle"
        case .notes:     return "note.text"
        case .room:      return "lamp.desk"
        case .window:    return "cloud.sun"
        case .sounds:    return "music.note"
        case .focus:     return "timer"
        case .kitten:    return "pawprint"
        case .shortcuts: return "keyboard"
        case .backups:   return "clock.arrow.circlepath"
        case .tips:      return "lightbulb"
        }
    }
}

/// The page that is open; it stays open for the next time.
@MainActor
final class SettingsPages: ObservableObject {
    static let shared = SettingsPages()
    @Published var current = SettingsPage.general
}

/// Everything you can change, dressed like the rest of the room: a walnut header over a paper sheet.
struct SettingsView: View {
    @ObservedObject private var pages = SettingsPages.shared
    @ObservedObject private var lock = NotesLock.shared

    var body: some View {
        VStack(spacing: 0) {
            Text("Settings")
                .font(Theme.serif(18))
                .foregroundColor(Theme.cream)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(WoodSurface())

            HStack(spacing: 0) {
                list
                Rectangle().fill(Theme.walnut.opacity(0.3)).frame(width: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(pages.current.label).font(Theme.serif(24)).accessibilityAddTraits(.isHeader)
                        page
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .id(pages.current)                       // each page begins at its top
            }
            .font(Theme.serif(14, weight: .regular))
            .foregroundColor(Theme.ink)
            .background(PaperSurface())
        }
        .frame(width: 780, height: 620)
        .modifier(DimmedPanel(cornerRadius: 0))
        .modifier(InSystemLight())
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(SettingsPage.shown) { item in
                let isOpen = pages.current == item
                Button { pages.current = item } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.icon).frame(width: 20).accessibilityHidden(true)
                        Text(item.label).font(Theme.serif(14, weight: isOpen ? .semibold : .regular)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .foregroundColor(isOpen ? Theme.cream : Theme.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(isOpen ? Theme.walnut.opacity(0.85) : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOpen ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 208)
        .background(Theme.beige.opacity(0.45))
    }

    @ViewBuilder private var page: some View {
        switch pages.current {
        case .general:   GeneralSettings()
        case .account:   AccountSettings(keeper: .shared)
        case .notes:     if lock.isLocked { LockedSettings() } else { NotesSettings() }
        case .room:      RoomSettings()
        case .window:    WindowChoices(hasLight: false)
        case .sounds:    SoundSettings()
        case .focus:     FocusChoices()
        case .kitten:    KittenSettings()
        case .shortcuts: ShortcutsSettings()
        case .backups:   if lock.isLocked { LockedSettings() } else { BackupSettings() }
        case .tips:      TipsSettings()
        }
    }
}

/// A part of a page with its title.
struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Theme.serif(16)).foregroundColor(Theme.walnut).accessibilityAddTraits(.isHeader)
            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)
            content()
        }
    }
}

/// A line of explanation.
struct SettingsHint: View {
    let text: String
    var isProblem = false

    var body: some View {
        Text(text)
            .font(Theme.hand(13))
            .foregroundColor(isProblem ? Theme.terracotta : Theme.ink.opacity(0.9))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A switch at the right end of its line.
struct SettingsSwitch: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { Text(title).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch)
            .tint(Theme.sage)
    }
}
