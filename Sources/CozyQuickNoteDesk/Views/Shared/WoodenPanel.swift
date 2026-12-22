import SwiftUI

/// A sheet of paper in a wooden frame over the blurred room: the Archive and the Trash.
struct WoodenPanel<Content: View, Footer: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        ZStack {
            RoomBackground(dim: 0.30, isBlurred: true)

            VStack(spacing: 0) {
                VStack(spacing: 2) {
                    Text(title)
                        .font(Theme.serif(26))
                        .foregroundColor(Theme.ink)
                    Text(subtitle)
                        .font(Theme.hand(14))
                        .foregroundColor(Theme.ink.opacity(0.9))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
                .padding(.bottom, 14)

                Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1).padding(.horizontal, 24)
                content
                footer
            }
            .background(PaperSurface())
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(10)
            .background(WoodSurface().clipShape(RoundedRectangle(cornerRadius: 14)))
            .modifier(DimmedPanel(cornerRadius: 14))
            .shadow(color: .black.opacity(0.5), radius: 18, x: 0, y: 10)
            .frame(maxWidth: 800, maxHeight: .infinity)
            .padding(.horizontal, 32)
            .padding(.vertical, 24)
        }
    }
}

/// The bar at the bottom of a wooden panel: a count and one red button.
struct PanelFooter: View {
    let text: String
    let button: String
    let help: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1).padding(.horizontal, 24)
            HStack(spacing: 12) {
                Text(text)
                    .font(Theme.hand(15))
                    .foregroundColor(Theme.ink.opacity(0.9))
                Spacer(minLength: 12)
                Button(button, action: action)
                    .buttonStyle(CozyButtonStyle(kind: .danger))
                    .help(help)
                    .accessibilityHint(help)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
    }
}

/// What an empty wooden panel says.
struct EmptyPanelMessage: View {
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "leaf.fill").font(.system(size: 30)).foregroundColor(Theme.sage)
            Text(title).font(Theme.serif(18)).foregroundColor(Theme.ink)
            Text(text).font(Theme.hand(15)).foregroundColor(Theme.ink.opacity(0.9))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
