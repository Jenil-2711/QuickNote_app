import SwiftUI

/// The panel behind the note at the top: what is heard in the room.
struct SoundPanel: View {
    var body: some View {
        SoundChoices()
            .padding(18)
            .frame(width: 330)
            .background(PaperSurface())
            .modifier(DimmedPanel(cornerRadius: 0))
    }
}

/// What can be chosen for it, in the panel and in Settings.
struct SoundChoices: View {
    @ObservedObject private var ambient = AmbientPlayer.shared
    @State private var typed = ""
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: Binding(get: { ambient.isOn }, set: { _ in ambient.toggle() })) {
                Text("Sound in the room").font(Theme.serif(16)).frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .tint(Theme.sage)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(AmbientSound.builtIn) { choice($0) }
            }

            Rectangle().fill(Theme.walnut.opacity(0.25)).frame(height: 1)

            choice(.music)
            if ambient.music.songs.isEmpty {
                Text("Choose songs or a whole folder. They stay on your Mac.")
                    .font(Theme.hand(13)).fixedSize(horizontal: false, vertical: true)
            } else {
                songs
            }

            HStack(spacing: 8) {
                Image(systemName: "speaker.fill").accessibilityHidden(true)
                Slider(value: $ambient.volume, in: 0...1).accessibilityLabel("Volume")
                Image(systemName: "speaker.wave.2.fill").accessibilityHidden(true)
            }

            if let problem = ambient.problem {
                Text(problem).font(Theme.hand(13)).foregroundColor(Theme.terracotta).fixedSize(horizontal: false, vertical: true)
            }
            Text("It keeps playing while you use other apps, and stops when you close the room.")
                .font(Theme.hand(13)).foregroundColor(Theme.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(Theme.ink)
        .onAppear { ambient.loadMusic() }
    }

    /// Every song you chose: click one to play it.
    @ViewBuilder private var songs: some View {
        if ambient.sound == .music { playButtons }
        HStack(spacing: 8) {
            TextField("Find a song…", text: $typed)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Find a song")
            Button("Choose…") { ambient.chooseMusic() }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .help("Choose other songs or another folder")
        }
        let found = ambient.music.matching(typed)
        if found.isEmpty {
            Text("No song with this name.").font(Theme.hand(13))
        } else {
            ScrollViewReader { list in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(found, id: \.self) { row($0) }
                    }
                }
                .onAppear { if let song = ambient.song { list.scrollTo(song, anchor: .center) } }
                .onChange(of: ambient.song) { if let song = $0 { list.scrollTo(song) } }          // the song that plays stays in view
            }
            .frame(height: min(CGFloat(found.count) * 28, 168))
        }
    }

    private var playButtons: some View {
        let hasMore = ambient.music.songs.count > 1
        return VStack(spacing: 8) {
            Text(ambient.song.map { MusicList.title(of: $0) } ?? "Your music")
                .font(Theme.serif(13)).lineLimit(1).frame(maxWidth: .infinity)
            HStack(spacing: 10) {
                control("backward.fill", hasMore ? "Previous song" : "Choose more songs to go back", .plain) { ambient.nextSong(-1) }
                    .disabled(!hasMore).opacity(hasMore ? 1 : 0.5)
                control(ambient.isOn ? "pause.fill" : "play.fill", ambient.isOn ? "Pause" : "Play", .primary) { ambient.toggle() }
                control("forward.fill", hasMore ? "Next song" : "Choose more songs to go on", .plain) { ambient.nextSong(1) }
                    .disabled(!hasMore).opacity(hasMore ? 1 : 0.5)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func control(_ icon: String, _ help: String, _ kind: CozyButtonStyle.Kind, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 30, height: 18).contentShape(Rectangle())
        }
        .buttonStyle(CozyButtonStyle(kind: kind))
        .help(help)
        .accessibilityLabel(help)
    }

    private func row(_ song: URL) -> some View {
        let isPlaying = ambient.sound == .music && ambient.song == song
        let title = MusicList.title(of: song)
        return Button { ambient.play(song) } label: {
            HStack(spacing: 8) {
                Image(systemName: isPlaying ? (ambient.isOn ? "speaker.wave.2.fill" : "pause.fill") : "music.note").frame(width: 18).accessibilityHidden(true)
                Text(title).font(Theme.serif(13, weight: isPlaying ? .semibold : .regular)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 6)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6).fill(isPlaying ? Theme.beige : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityAddTraits(isPlaying ? .isSelected : [])
    }

    private func choice(_ sound: AmbientSound) -> some View {
        let isChosen = ambient.sound == sound
        return Button { ambient.choose(sound) } label: {
            HStack(spacing: 8) {
                Image(systemName: sound.icon).frame(width: 18).accessibilityHidden(true)
                Text(sound.label).font(Theme.serif(13, weight: .regular)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(isChosen ? Theme.beige : Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.walnut.opacity(isChosen ? 0.8 : 0.3), lineWidth: isChosen ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
