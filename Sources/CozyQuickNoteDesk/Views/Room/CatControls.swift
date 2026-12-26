import SwiftUI

/// The kitten in the room with what you can click: the kitten itself, the bell and its house.
struct CatLayer: View {
    let room: RoomGeometry
    @ObservedObject private var companion = CatCompanion.shared
    @ObservedObject private var lighting = RoomLighting.shared
    @ObservedObject private var desk = DeskArrangement.shared
    @Environment(\.daylight) private var daylight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let cat = companion.cat {
            let tone = Daylight.onDesk(in: daylight, lamp: lighting.lampOn && !desk.layout.isPutAway(.lamp) ? lighting.lampLevel : 0,
                                       bulbs: lighting.lightsOn && lighting.lightsMode != .flow ? lighting.lightsLevel : 0, bulbsColor: lighting.lightsColor)
            ZStack(alignment: .topLeading) {
                CatPicture(look: CatLook(cat: cat, doing: companion.doing, isDozing: companion.isDozing, rings: companion.rings,
                                         tone: tone, moves: !reduceMotion))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                spot(CatPlace.house) {
                    Button { companion.showChooser = true } label: { Color.clear.contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .help("\(cat.name)’s house: change the kitten")
                        .accessibilityLabel("\(cat.name)’s house")
                }
                spot(CatPlace.bell.insetBy(dx: -8, dy: -3)) {
                    Button { companion.ring(isStill: reduceMotion) } label: { Color.clear.contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .help("Ring for \(cat.name)")
                        .accessibilityLabel("Ring for \(cat.name)")
                }
                if companion.doing != .home && !companion.doing.isWalking { kitten(cat) }
            }
            .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
        }
    }

    /// A click pets it; press and hold sends it home.
    private func kitten(_ cat: Cat) -> some View {
        let isAsleep = companion.doing == .sleeping, place = CatPlace.desk
        let width: CGFloat = isAsleep ? 190 : 140, height: CGFloat = isAsleep ? 120 : 190
        return spot(CGRect(x: place.x - width / 2, y: place.y - height, width: width, height: height)) {
            Color.clear
                .contentShape(Rectangle())
                .gesture(LongPressGesture(minimumDuration: 0.8).onEnded { _ in companion.goHome(isStill: reduceMotion) }
                    .exclusively(before: TapGesture().onEnded { companion.pet() }))
                .contextMenu {
                    Button("Pet \(cat.name)") { companion.pet() }
                    Button("Send \(cat.name) Home") { companion.goHome(isStill: reduceMotion) }
                    Button("Change the Kitten…") { companion.showChooser = true }
                }
                .help("Click to pet \(cat.name), press and hold to send it home")
                .accessibilityElement()
                .accessibilityLabel("\(cat.name), \(isAsleep ? "asleep" : "sitting with you")")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { companion.pet() }
                .accessibilityAction(named: "Send home") { companion.goHome(isStill: reduceMotion) }
        }
    }

    private func spot<Content: View>(_ area: CGRect, @ViewBuilder _ content: () -> Content) -> some View {
        let frame = room.rect(CatPlace.part(area))
        return content().frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
    }
}

/// Asked once, on the board: would you like a kitten?
struct CatQuestion: View {
    @ObservedObject private var companion = CatCompanion.shared

    var body: some View {
        if companion.shouldAsk {
            HStack(spacing: 16) {
                if let picture = CatPortrait.image(Cat()) {
                    Image(decorative: picture, scale: 1).resizable().scaledToFit().frame(width: 92)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Would you like a companion?").font(Theme.serif(18)).foregroundColor(Theme.ink)
                    Text("A kitten can live in your room. It comes when you ring for it, and otherwise it is quiet.")
                        .font(Theme.hand(14)).foregroundColor(Theme.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button("Yes, please") { companion.answer(true) }.buttonStyle(CozyButtonStyle(kind: .primary))
                        Button("No, thank you") { companion.answer(false) }.buttonStyle(CozyButtonStyle(kind: .plain))
                    }
                }
            }
            .padding(18)
            .frame(width: 440)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 14)))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 14))
            .shadow(color: .black.opacity(0.4), radius: 10, x: 0, y: 6)
            .padding(.bottom, 28)
        }
    }
}

/// The sitting kitten for the panels.
@MainActor
enum CatPortrait {
    private static var known: [String: CGImage] = [:]

    static func image(_ cat: Cat) -> CGImage? {
        let key = "\(cat.coat.rawValue)-\(cat.bow.rawValue)"
        if let image = known[key] { return image }
        let image = CatPainter.poses(cat, tone: .white, only: [.sit])[.sit]
        known[key] = image
        return image
    }

    static func forget() { known = [:] }
}

/// Choose the colour, the bow and the name.
struct CatChooser: View {
    @ObservedObject private var companion = CatCompanion.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = Cat()
    @State private var name = ""
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).contentShape(Rectangle()).onTapGesture { close() }
            VStack(spacing: 16) {
                Text(companion.cat == nil ? "Choose your kitten" : "Your kitten").font(Theme.serif(20))

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(Cat.Coat.allCases) { coat in
                        let isChosen = draft.coat == coat
                        Button { draft.coat = coat } label: {
                            VStack(spacing: 2) {
                                if let picture = CatPortrait.image(Cat(coat: coat, bow: draft.bow)) {
                                    Image(decorative: picture, scale: 1).resizable().scaledToFit().frame(height: 86)
                                }
                                Text(coat.label).font(Theme.serif(12, weight: .regular)).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 10).fill(isChosen ? Theme.beige : Theme.cream))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.walnut.opacity(isChosen ? 0.8 : 0.25), lineWidth: isChosen ? 2 : 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(coat.label)
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                }

                HStack(spacing: 10) {
                    Text("Bow").font(Theme.serif(14))
                    ForEach(Cat.Bow.allCases) { bow in
                        let isChosen = draft.bow == bow
                        Button { draft.bow = bow } label: {
                            Circle()
                                .fill(bow.color?.color ?? Theme.cream)
                                .overlay { if bow == .none { Image(systemName: "nosign").foregroundColor(Theme.ink.opacity(0.7)) } }
                                .overlay(Circle().strokeBorder(Theme.walnut.opacity(isChosen ? 0.9 : 0.3), lineWidth: isChosen ? 2.5 : 1))
                                .frame(width: 24, height: 24)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(bow.label)
                        .accessibilityLabel(bow.label)
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    Text("Name").font(Theme.serif(14))
                    TextField(Cat.usualName, text: $name)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: name) { if $0.count > Cat.longestName { name = String($0.prefix(Cat.longestName)) } }
                        .onSubmit { save() }
                        .accessibilityLabel("Name of the kitten")
                    Toggle("Sounds", isOn: $companion.soundOn).toggleStyle(.switch).tint(Theme.sage).font(Theme.serif(13, weight: .regular))
                }

                HStack(spacing: 10) {
                    if companion.cat != nil {
                        Button("Say goodbye") {
                            let name = companion.cat?.name ?? Cat.usualName
                            companion.letGo()
                            close()
                            AppNavigation.shared.tell("Goodbye, \(name)! To have a kitten again, choose Room > Get a Kitten in the menu bar.")
                        }
                        .buttonStyle(CozyButtonStyle(kind: .danger))
                        .help("The kitten and its house leave the room")
                    }
                    Spacer()
                    Button("Cancel") { close() }.buttonStyle(CozyButtonStyle(kind: .plain)).keyboardShortcut(.cancelAction)
                    Button(companion.cat == nil ? "Welcome home" : "Done") { save() }.buttonStyle(CozyButtonStyle(kind: .primary))
                }
            }
            .foregroundColor(Theme.ink)
            .padding(24)
            .frame(width: 560)
            .background(PaperSurface().clipShape(RoundedRectangle(cornerRadius: 16)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
            .modifier(DimmedPanel(cornerRadius: 16))
            .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 8)
        }
        .onAppear {
            let known = companion.cat ?? companion.remembered
            draft = known ?? Cat()
            name = known?.name ?? ""
        }
        .onDisappear { CatPortrait.forget() }
    }

    private func save() {
        draft.rename(name)
        companion.welcome(draft, isStill: reduceMotion)
        close()
    }

    private func close() { companion.showChooser = false }
}
