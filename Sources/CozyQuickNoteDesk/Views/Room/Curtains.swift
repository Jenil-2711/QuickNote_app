import SwiftUI

/// The curtains in front of the board while the notes are locked. They slide apart from the middle, and their folds
/// close up while they do.
struct Curtains: View {
    /// The board with its tabs, in the window.
    let board: CGRect
    /// The curtains hide the board completely; only then the notes are taken away from behind them.
    @Binding var areClosed: Bool

    /// How long everything takes, in seconds.
    enum Pace {
        static let welcome = 1.0, sign = 0.45, slide = 1.6, fade = 0.3
        static let opening = welcome + sign * 0.6 + slide + fade
    }

    @ObservedObject private var lock = NotesLock.shared
    /// 0 is closed, 1 is open.
    @State private var opening: CGFloat = NotesLock.shared.isLocked ? 0 : 1
    @State private var isShown = NotesLock.shared.isLocked
    @State private var signIsUp = !NotesLock.shared.isLocked
    @State private var opacity = 1.0
    @Environment(\.roomTone) private var tone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Everything is drawn for a board 666 points wide.
    private var unit: CGFloat { cloth.width / 666 }
    private var cloth: CGRect {
        let side = board.width * 0.014
        return CGRect(x: board.minX - side, y: board.minY - side, width: board.width + 2 * side, height: board.height + side * 3.2)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if isShown {
                Group {
                    rod
                    half(isLeft: true)
                    half(isLeft: false)
                    if lock.isLocked {
                        // A click on the curtains asks for the finger again, or for the password.
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: cloth.width, height: cloth.height)
                            .offset(x: cloth.minX, y: cloth.minY)
                            .onTapGesture { lock.hasTouchID ? lock.listen() : ask() }
                            .accessibilityHidden(true)
                    }
                    sign
                }
                .opacity(opacity)
                .allowsHitTesting(lock.isLocked)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { if lock.isLocked { lock.curtains(areShown: true) } }
        .onDisappear { lock.curtains(areShown: false) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in lock.listen() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in lock.stopListening() }
        .task(id: lock.isLocked) { await lock.isLocked ? close() : open() }
    }

    private func ask() { Task { await lock.askPassword() } }

    // MARK: - Moving

    private func close() async {
        if isShown && opening == 0 && !signIsUp { return areClosed = true }        // the app has just started
        if lock.isSudden || reduceMotion {
            (opening, opacity, signIsUp, isShown, areClosed) = (0, 1, false, true, true)
        } else {
            (opacity, isShown) = (0, true)
            withAnimation(.easeOut(duration: Pace.fade)) { opacity = 1 }
            withAnimation(.easeInOut(duration: Pace.slide)) { opening = 0 }
            await wait(Pace.slide)
            if Task.isCancelled { return }
            areClosed = true
            withAnimation(.easeOut(duration: Pace.sign)) { signIsUp = false }
        }
        lock.curtains(areShown: true)
    }

    private func open() async {
        areClosed = false
        guard isShown else { return }
        lock.curtains(areShown: false)
        if lock.isSudden {                                 // you went to a room without curtains
            (isShown, opening, signIsUp, opacity) = (false, 1, true, 1)
            return
        }
        await wait(Pace.welcome)
        if Task.isCancelled { return }
        if !reduceMotion {
            withAnimation(.easeIn(duration: Pace.sign)) { signIsUp = true }
            await wait(Pace.sign * 0.6)
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: Pace.slide)) { opening = 1 }
            await wait(Pace.slide)
            if Task.isCancelled { return }
        }
        withAnimation(.easeOut(duration: Pace.fade)) { opacity = 0 }
        await wait(Pace.fade)
        if Task.isCancelled { return }
        (isShown, opening, signIsUp, opacity) = (false, 1, true, 1)
    }

    private func wait(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }

    // MARK: - Drawing

    private var rod: some View {
        let thick = 10 * unit, over = 38 * unit
        return ZStack {
            Capsule().fill(Theme.walnut).overlay(Capsule().strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
            HStack {
                Circle().fill(Theme.walnut).frame(width: thick * 1.7, height: thick * 1.7)
                Spacer(minLength: 0)
                Circle().fill(Theme.walnut).frame(width: thick * 1.7, height: thick * 1.7)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: cloth.width + 2 * over, height: thick)
        .colorMultiply(tone.color)
        .shadow(color: .black.opacity(0.35), radius: 3, x: 0, y: 3)
        .offset(x: cloth.minX - over, y: cloth.minY - thick / 2)
        .accessibilityHidden(true)
    }

    private func half(isLeft: Bool) -> some View {
        let wide = cloth.width / 2 + 1, folded = cloth.width * 0.065, outward = 26 * unit * opening
        let width = wide + (folded - wide) * opening
        return ZStack {
            picture("curtain_wide")
            picture("curtain_folded").opacity(Double(opening))
        }
        .colorMultiply(tone.color)
        .scaleEffect(x: isLeft ? 1 : -1, y: 1)
        .frame(width: width, height: cloth.height)
        .shadow(color: .black.opacity(0.35), radius: 7 * unit, x: 0, y: 5 * unit)
        .offset(x: isLeft ? cloth.minX - outward : cloth.maxX - width + outward, y: cloth.minY - 9 * unit)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func picture(_ name: String) -> some View {
        if let image = AppResources.image(name) { Image(nsImage: image).resizable() } else { Theme.beige }
    }

    /// The flip board on its two cords, with the place for your finger below it.
    private var sign: some View {
        let top = 88 * unit
        return VStack(spacing: 0) {
            HStack(spacing: 270 * unit) { cord; cord }.frame(height: top)
            FlipSign(sign: lock.sign, unit: unit).colorMultiply(tone.color)
            HStack(spacing: 36 * unit) { cord; cord }.frame(height: 20 * unit)
            fingerPlace
        }
        .frame(width: cloth.width)
        .offset(x: cloth.minX, y: cloth.minY - (signIsUp ? cloth.maxY + 40 : 0))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your notes are locked")
    }

    private var cord: some View { Rectangle().fill(Theme.walnut.opacity(0.85)).frame(width: max(1.5, 2.5 * unit)).colorMultiply(tone.color).accessibilityHidden(true) }

    private var fingerPlace: some View {
        let side = max(52, 70 * unit)
        return VStack(spacing: 8 * unit) {
            if lock.hasTouchID {
                TouchIDSign()
                    .frame(width: side * 0.74, height: side * 0.74)
                    .frame(width: side, height: side)
                    .background(RoundedRectangle(cornerRadius: side * 0.22).fill(Theme.cream))
                    .overlay(RoundedRectangle(cornerRadius: side * 0.22).strokeBorder(Theme.walnut.opacity(0.55), lineWidth: 1.5))
                    .modifier(DimmedPanel(cornerRadius: side * 0.22))
                    .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 3)
            }
            Button("Use password") { ask() }
                .buttonStyle(CozyButtonStyle(kind: .plain))
                .modifier(DimmedPanel(cornerRadius: 16))
                .accessibilityLabel("Show my notes with the password of this Mac")
        }
    }
}

/// The flip board. It draws only while its letters turn.
private struct FlipSign: View {
    let sign: LockSign
    let unit: CGFloat

    @State private var before = LockSign.locked
    @State private var start = Date.distantPast
    @State private var isTurning = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let large = CGSize(width: 38, height: 54), small = CGSize(width: 16, height: 26)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isTurning)) { timeline in
            Canvas { context, _ in
                let time = isTurning ? timeline.date.timeIntervalSince(start) : FlipBoard.duration
                line(from: before.large, to: sign.large, tiles: FlipBoard.largeTiles, size: Self.large, gap: 3, top: 11, number: 0, at: time, in: context)
                line(from: before.small, to: sign.small, tiles: FlipBoard.smallTiles, size: Self.small, gap: 2, top: 83, number: 1, at: time, in: context)
            }
        }
        .frame(width: 351 * unit, height: 126 * unit)
        .background(RoundedRectangle(cornerRadius: 6 * unit).fill(Color(red: 0.10, green: 0.08, blue: 0.07)))
        .padding(9 * unit)
        .background(RoundedRectangle(cornerRadius: 10 * unit).fill(Theme.walnut))
        .overlay(RoundedRectangle(cornerRadius: 10 * unit).strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 7 * unit, x: 0, y: 6 * unit)
        .onChange(of: sign) { [sign] _ in
            before = sign
            start = Date()
            isTurning = !reduceMotion
        }
        .task(id: start) {
            try? await Task.sleep(nanoseconds: UInt64((FlipBoard.duration + 0.05) * 1_000_000_000))
            if !Task.isCancelled { isTurning = false }
        }
        .accessibilityElement()
        .accessibilityLabel("\(sign.large.lowercased()), \(sign.small.lowercased())")
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func line(from old: String, to new: String, tiles: Int, size: CGSize, gap: CGFloat, top: CGFloat, number: Int, at time: Double, in context: GraphicsContext) {
        let old = FlipBoard.line(old, tiles: tiles), new = FlipBoard.line(new, tiles: tiles)
        let width = CGFloat(tiles) * (size.width + gap) - gap, left = (351 - width) / 2
        for column in 0..<tiles {
            let tile = FlipBoard.tile(from: old[column], to: new[column], column: column, line: number, time: time)
            let place = CGRect(x: (left + CGFloat(column) * (size.width + gap)) * unit, y: top * unit, width: size.width * unit, height: size.height * unit)
            if tile.progress >= 1 {
                half(tile.new, isUpper: true, squash: 1, place, context)
                half(tile.new, isUpper: false, squash: 1, place, context)
            } else {
                // The upper half of the old letter falls down and shows the lower half of the new one on its back.
                half(tile.new, isUpper: true, squash: 1, place, context)
                half(tile.old, isUpper: false, squash: 1, place, context)
                let falls = tile.progress < 0.5
                half(falls ? tile.old : tile.new, isUpper: falls, squash: max(0.02, abs(1 - 2 * tile.progress)), place, context)
            }
            context.fill(Path(CGRect(x: place.minX, y: place.midY - 0.5, width: place.width, height: 1)), with: .color(.black.opacity(0.7)))
        }
    }

    private func half(_ letter: Character, isUpper: Bool, squash: Double, _ place: CGRect, _ context: GraphicsContext) {
        var context = context
        context.translateBy(x: place.midX, y: place.midY)
        context.scaleBy(x: 1, y: squash)
        let half = Path(CGRect(x: -place.width / 2, y: isUpper ? -place.height / 2 : 0, width: place.width, height: place.height / 2))
        context.fill(half, with: .color(isUpper ? Color(red: 0.18, green: 0.16, blue: 0.145) : Color(red: 0.15, green: 0.133, blue: 0.12)))
        guard letter != " " else { return }
        context.clip(to: half)
        context.draw(Text(String(letter)).font(.custom("DINAlternate-Bold", fixedSize: place.height * 0.78)).foregroundColor(Theme.cream), at: .zero)
    }
}
