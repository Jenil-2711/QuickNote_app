import SwiftUI

/// The main screen: the study room, with sticky notes pinned to the cork board.
struct BoardView: View {
    @EnvironmentObject private var manager: NoteManager
    @ObservedObject private var navigation = AppNavigation.shared
    @ObservedObject private var desk = DeskArrangement.shared
    @ObservedObject private var lock = NotesLock.shared
    /// The curtains hide the board; then it is not there at all, not even for a screen reader.
    @State private var curtainsAreClosed = NotesLock.shared.isLocked
    /// The box you draw on the empty board to select notes, and what was selected before it.
    @State private var marquee: CGRect?
    @State private var selectedBefore: Set<UUID> = []
    @AppStorage("noteFontSize") private var fontSize = 15.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var captureShortcut = ShortcutSettings.capture
    @ObservedObject private var searchShortcut = ShortcutSettings.search
    @ObservedObject private var clipShortcut = ShortcutSettings.clip

    /// How the board is shown while it comes forward or goes back. The notes are laid out once, at their new
    /// size; only the finished picture of the board moves and grows, which is smooth and costs little.
    private struct Move {
        var isLifted = false
        var scale: CGFloat = 1
        var shift: CGSize = .zero
        var opacity = 1.0
        /// 1 while the notes are still shown as before the move.
        var travel: CGFloat = 0
    }
    @State private var move = Move()
    @State private var memory = Memory()

    /// With one board there is nothing to choose, and the room looks as it always did.
    private var hasTabs: Bool { manager.boards.count > 1 }

    /// The last arrangement of the resting notes: it is worked out again only when something changed.
    private final class Memory {
        var items: [RestingNotes.Item] = []
        var board = CGSize.zero
        var spots: [UUID: RestingNotes.Spot] = [:]
    }

    var body: some View {
        GeometryReader { geo in
            let room = RoomGeometry(size: geo.size)
            let place = room.board(isLifted: move.isLifted, hasTabs: hasTabs)
            ZStack {
                RoomBackground()

                // Clicking the empty wall drops the blinking cursor; clicking the window opens its panel.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 1, coordinateSpace: .named("board")) { point in
                        let wasBusy = navigation.focusedNoteID != nil || !BoardSelection.shared.ids.isEmpty
                        letGo()
                        if !wasBusy && RoomWindow.shared.hasWindow && room.isOnGlass(point, in: RoomChoice.shared.style) { navigation.showWindowPanel = true }
                    }
                    .allowsHitTesting(!desk.isEditing)

                RoomControls(room: room)
                    .allowsHitTesting(!desk.isEditing)
                ShelfControls(room: room)
                    .allowsHitTesting(!desk.isEditing)

                // In front of the resting board, and behind the lifted one.
                CatLayer(room: room)
                    .allowsHitTesting(!desk.isEditing)
                    .opacity(desk.isEditing ? 0.4 : 1)
                    .zIndex(move.isLifted ? 0 : 1)

                // The room steps back behind the lifted board; a click anywhere on it lowers the board.
                Color.black
                    .opacity(navigation.isBoardLifted ? 0.28 : 0)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        letGo()
                        navigation.restBoard()
                    }
                    .allowsHitTesting(navigation.isBoardLifted)
                    .accessibilityHidden(true)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: navigation.isBoardLifted)

                if !lock.isLocked || !(curtainsAreClosed || lock.isSudden) {
                    board(place, room: room)
                        .allowsHitTesting(!lock.isLocked)
                        .accessibilityHidden(lock.isLocked)
                        .scaleEffect(move.scale, anchor: UnitPoint(x: place.frame.midX / max(1, geo.size.width),
                                                                   y: place.frame.midY / max(1, geo.size.height)))
                        .offset(move.shift)
                        .opacity(move.opacity)
                }

                // The pencils and other things stand in front of the resting board.
                if !move.isLifted && desk.mode == .off && RoomBackground.hasThingsInFront(desk.shown) {
                    let strip = room.rect(RoomRenderer.front)
                    RoomBackground(part: .front)
                        .frame(width: strip.width, height: strip.height)
                        .position(x: strip.midX, y: strip.midY)
                        .opacity(1 - move.travel)
                }

                let resting = room.board(isLifted: false, hasTabs: hasTabs)
                Curtains(board: resting.frame.union(resting.frame.offsetBy(dx: 0, dy: -resting.tabs)), areClosed: $curtainsAreClosed)

                if desk.mode != .off { DeskPieces(room: room) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(MouseWatcher { mouseMoved(to: $0, on: place) })
            .coordinateSpace(name: "board")
            .clipped()
            .onDrop(of: PictureDrop.types, delegate: PictureDrop(hover: { pictureHovers(at: $0, on: place) },
                                                                take: { drop($1, at: $0, on: place) }))
            .overlay(alignment: .top) {
                VStack(spacing: 0) {
                    warningTags
                    SelectionBar()
                }
            }
            .onDisappear {
                BoardSelection.shared.clear()
                desk.finish()
                if navigation.tab != .board { navigation.restBoard() }
            }
            .onAppear {
                move = Move(isLifted: navigation.isBoardLifted)
                tidyIfAsked(on: room.usualCork)
            }
            .onChange(of: navigation.isBoardLifted) { moveBoard(lifted: $0, in: room) }
            .onChange(of: desk.isEditing) { if $0 { navigation.restBoard() } }
            .onChange(of: navigation.tidyRequest) { _ in tidyIfAsked(on: room.usualCork) }
        }
    }

    /// The board with everything on it, already in its new place.
    private func board(_ place: BoardPlace, room: RoomGeometry) -> some View {
        let isResting = !move.isLifted
        let rest = room.board(isLifted: false, hasTabs: hasTabs)
        let hasStrips = manager.board.hasStrips
        let spots = !hasStrips && (isResting || move.travel > 0) ? restingSpots(on: rest) : [:]
        let shapes = hasStrips ? [] : noteShapes(on: place, spots: spots, from: rest), yarns = manager.shownYarns
        let thickness = Self.yarnThickness(on: place)
        return ZStack(alignment: .topLeading) {
            if hasTabs {
                let inset = place.tabs * 0.7, tuck = place.tabs * 0.25
                BoardTabs(height: place.tabs, tuck: tuck)
                    .frame(width: place.frame.width - 2 * inset, height: place.tabs + tuck, alignment: .bottomLeading)
                    .offset(x: place.frame.minX + inset, y: place.frame.minY - place.tabs)
                    .allowsHitTesting(!desk.isEditing)
            }
            Rectangle()
                .fill(Theme.walnut)
                .shadow(color: .black.opacity(0.5), radius: isResting ? 7 : 18, x: 0, y: isResting ? 6 : 14)
                .frame(width: place.frame.width - 2, height: place.frame.height - 2)
                .offset(x: place.frame.minX + 1, y: place.frame.minY + 1)
                .allowsHitTesting(false)
            if isResting {
                // Where it touches the desk.
                Capsule()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: place.frame.width - 6, height: 9 * place.scale)
                    .blur(radius: 4)
                    .offset(x: place.frame.minX + 3, y: place.frame.maxY - 4 * place.scale)
                    .allowsHitTesting(false)
            }
            RoomBackground(part: .board, board: manager.board.background)
                .frame(width: place.frame.width, height: place.frame.height)
                .offset(x: place.frame.minX, y: place.frame.minY)

            // The empty cork: a click drops the cursor, a drag draws the box that selects notes.
            Color.clear
                .contentShape(Rectangle())
                .frame(width: place.frame.width, height: place.frame.height)
                .onTapGesture { letGo() }
                .gesture(marqueeGesture(on: place))
                .contextMenu { boardItems }
                .offset(x: place.frame.minX, y: place.frame.minY)
                .allowsHitTesting(!isResting)

            // The boards for links and snippets have long strips in place of notes.
            Group {
                if hasStrips {
                    StripBoard(cork: place.cork, scale: place.scale, isResting: isResting)
                        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
                        .opacity(desk.isEditing ? 0.35 : 1)
                } else {
                    notes(on: place, room: room, rest: rest, spots: spots)
                    // Over the notes. Only its points and its button catch the mouse, never the string itself.
                    YarnLayer(shapes: shapes, yarns: yarns, thickness: thickness, isStill: isResting || desk.isEditing)
                        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
                        .allowsHitTesting(!isResting)
                        .opacity(desk.isEditing ? 0.35 : 1)
                }
            }

            if let marquee {
                Rectangle()
                    .fill(LightColor.selection.color.opacity(0.18))
                    .overlay(Rectangle().strokeBorder(LightColor.selection.color, lineWidth: 1.5))
                    .frame(width: marquee.width, height: marquee.height)
                    .offset(x: marquee.minX, y: marquee.minY)
                    .allowsHitTesting(false)
            }

            if manager.activeNotes.isEmpty {
                EmptyBoardTag()
                    .scaleEffect(place.scale)
                    .frame(width: place.cork.width, height: place.cork.height)
                    .offset(x: place.cork.minX, y: place.cork.minY)
                    .allowsHitTesting(false)
            }

            if isResting && !desk.isEditing {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: place.frame.width, height: place.frame.height)
                    .offset(x: place.frame.minX, y: place.frame.minY)
                    .onTapGesture(count: 1, coordinateSpace: .named("board")) { tapResting(at: $0, on: place) }
                    .contextMenu { boardItems }
                    .accessibilityLabel("Cork board")
                    .accessibilityHint("Lifts the board, so that you can write")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { navigation.liftBoard() }
            }
        }
        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
    }

    /// Yarn thickness on this board.
    private static func yarnThickness(on place: BoardPlace) -> CGFloat { place.frame.width * 0.0048 }

    /// The mouse moves over the room, or has left it (nil).
    private func mouseMoved(to point: CGPoint?, on place: BoardPlace) {
        guard NSEvent.pressedMouseButtons == 0 else { return }              // yarn or a note is being pulled
        guard let point, move.isLifted, !desk.isEditing, !manager.board.hasStrips else { return YarnBasket.shared.leave() }
        let shapes = noteShapes(on: place, spots: [:], from: place), thickness = Self.yarnThickness(on: place)
        let curves = manager.shownYarns.compactMap { yarn in YarnLayer.curve(yarn, in: shapes, thickness).map { (id: yarn.id, curve: $0) } }
        YarnBasket.shared.hover(point, over: shapes, curves)
    }

    /// Where each note is drawn, exactly as StickyNoteView does it.
    private func noteShapes(on place: BoardPlace, spots: [UUID: RestingNotes.Spot], from rest: BoardPlace) -> [NoteShape] {
        let usual = CGSize(width: place.cork.width / place.scale, height: place.cork.height / place.scale)
        let isResting = !move.isLifted
        return manager.activeNotes.map { note in
            let spot = (spots[note.id] ?? .init()).moved(by: place.scale / rest.scale)
            let zoom = CGFloat(manager.noteZoom) * place.scale * (isResting ? spot.growth : 1)
            let share = isResting ? 1 - move.travel : move.travel, before = isResting ? 1 / spot.growth : spot.growth
            return NoteShape(id: note.id, design: note.design, tilt: note.tiltDegrees,
                             middle: CGPoint(x: place.cork.minX + CGFloat(note.positionX) * place.cork.width + spot.shift.width * share,
                                             y: place.cork.minY + CGFloat(note.positionY) * place.cork.height + spot.shift.height * share),
                             square: NoteMetrics.side(of: note, on: usual, fontSize: CGFloat(fontSize)) * zoom, bar: NoteMetrics.controlsHeight * zoom,
                             scale: 1 + (before - 1) * move.travel, depth: Self.depth(of: note))
        }
    }

    /// Notes are laid out from the top-left corner and moved with .offset, so each note only occupies (and only
    /// catches clicks on) its own area.
    private func notes(on place: BoardPlace, room: RoomGeometry, rest: BoardPlace, spots: [UUID: RestingNotes.Spot]) -> some View {
        let isResting = !move.isLifted
        return ZStack(alignment: .topLeading) {
            ForEach(manager.activeNotes) { note in
                StickyNoteView(note: note, board: place.cork, usualBoard: room.usualCork, boardScale: place.scale, isResting: isResting,
                               spot: (spots[note.id] ?? .init()).moved(by: place.scale / rest.scale), travel: move.travel)
                    .zIndex(Self.depth(of: note))
            }
        }
        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
        .allowsHitTesting(!isResting)
        .opacity(desk.isEditing ? 0.35 : 1)          // the notes step back while you arrange the desk
    }

    /// A right click on the empty cork.
    @ViewBuilder
    private var boardItems: some View {
        Button("New Note") { navigation.addBlankNote() }
        if manager.noteBoards.count < NoteBoard.most {
            Button("New Board…") { navigation.boardEditor = .new([]) }
        }
        Divider()
        WoolItems()
        BoardItems(board: manager.board)
    }

    private func restingSpots(on rest: BoardPlace) -> [UUID: RestingNotes.Spot] {
        let zoom = CGFloat(manager.noteZoom) * rest.scale
        let usual = CGSize(width: rest.cork.width / rest.scale, height: rest.cork.height / rest.scale)
        let items = manager.activeNotes.map { note in
            let side = NoteMetrics.side(of: note, on: usual, fontSize: CGFloat(fontSize))
            return RestingNotes.Item(
                id: note.id,
                paper: NoteMetrics.shape(side: side, design: note.design, tilt: note.tiltDegrees, paperOnly: true).scaled(by: zoom),
                middle: CGPoint(x: CGFloat(note.positionX) * rest.cork.width, y: CGFloat(note.positionY) * rest.cork.height),
                most: max(1, 1 / zoom))
        }
        if items != memory.items || rest.cork.size != memory.board {
            memory.spots = RestingNotes.arrange(items, on: rest.cork.size)
            memory.items = items
            memory.board = rest.cork.size
        }
        return memory.spots
    }

    /// Important notes stay in front.
    private static func depth(of note: Note) -> Double {
        Double(note.displayOrder) + (note.isImportant ? 1_000_000 : 0)
    }

    /// Stops writing and forgets the selection.
    private func letGo() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        BoardSelection.shared.clear()
    }

    /// The note in front at this point.
    private func note(at point: CGPoint, on place: BoardPlace) -> Note? {
        if manager.board.hasStrips { return nil }
        let spots = move.isLifted ? [:] : restingSpots(on: place)
        return manager.activeNotes
            .filter { frame(of: $0, on: place, spot: spots[$0.id] ?? .init(), paperOnly: true).contains(point) }
            .max { Self.depth(of: $0) < Self.depth(of: $1) }
    }

    /// A picture is dragged over the board: the note it would land on is outlined.
    private func pictureHovers(at point: CGPoint?, on place: BoardPlace) -> Bool {
        let isFree = !lock.isLocked && !desk.isEditing && !manager.board.hasStrips && navigation.largePicture == nil && navigation.boardEditor == nil
        let target = isFree ? point.flatMap { note(at: $0, on: place) }?.id : nil
        if navigation.pictureTarget != target { navigation.pictureTarget = target }
        guard isFree, let point else { return false }
        return target != nil || place.frame.contains(point)
    }

    /// On a note, the picture goes there; on the empty cork, it becomes a new note.
    private func drop(_ source: PictureSource, at point: CGPoint, on place: BoardPlace) {
        if lock.isLocked { return }
        if let note = note(at: point, on: place) {
            NotePictures.shared.put(source, on: note.id)
            return
        }
        let spot = CGPoint(x: (point.x - place.cork.minX) / place.cork.width, y: (point.y - place.cork.minY) / place.cork.height)
        let board = manager.board.id
        NotePictures.shared.take(source) {
            manager.addNote(text: "", color: NoteColor.allCases.randomElement() ?? .cream, on: board, picture: $0, at: spot)
        }
    }

    /// A click on the resting board ticks a box, or lifts the board; on a note, that note also gets the cursor.
    private func tapResting(at point: CGPoint, on place: BoardPlace) {
        let note = note(at: point, on: place)
        if let note, let box = NoteTextView.view(for: note.id), let click = NSApp.currentEvent?.locationInWindow,
           box.visibleRect.contains(box.convert(click, from: nil)), box.tickBox(at: box.convert(click, from: nil)) {
            return
        }
        if let note {
            manager.bringToFront(id: note.id)
            navigation.focusRequest = note.id          // this lifts the board too
        } else {
            navigation.liftBoard()
        }
    }

    /// Lays the board out in its new place at once, but shows it where it was, and lets it travel from there.
    private func moveBoard(lifted: Bool, in room: RoomGeometry) {
        guard lifted != move.isLifted else { return }
        if lifted && desk.isEditing { desk.finish() }
        marquee = nil
        let from = room.board(isLifted: move.isLifted, hasTabs: hasTabs).frame, to = room.board(isLifted: lifted, hasTabs: hasTabs).frame
        if reduceMotion {
            move = Move(isLifted: lifted, opacity: 0)
        } else {
            move = Move(isLifted: lifted, scale: from.width / to.width,
                        shift: CGSize(width: from.midX - to.midX, height: from.midY - to.midY), travel: 1)
        }
        DispatchQueue.main.async {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.82)) {
                move = Move(isLifted: lifted)
            }
        }
    }

    private func marqueeGesture(on place: BoardPlace) -> some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .named("board"))
            .onChanged { value in
                if manager.board.hasStrips { return }
                if marquee == nil {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    // With ⇧ the box adds to what is selected already.
                    selectedBefore = NSEvent.modifierFlags.contains(.shift) ? BoardSelection.shared.ids : []
                }
                let box = CGRect(x: min(value.startLocation.x, value.location.x), y: min(value.startLocation.y, value.location.y),
                                 width: abs(value.translation.width), height: abs(value.translation.height))
                marquee = box
                let touched = manager.activeNotes.filter { frame(of: $0, on: place).intersects(box) }
                BoardSelection.shared.set(selectedBefore.union(touched.map(\.id)))
            }
            .onEnded { _ in marquee = nil }
    }

    /// Where a note is seen in the room.
    private func frame(of note: Note, on place: BoardPlace, spot: RestingNotes.Spot = .init(), paperOnly: Bool = false) -> CGRect {
        let board = place.cork
        let usual = CGSize(width: board.width / place.scale, height: board.height / place.scale)
        let side = NoteMetrics.side(of: note, on: usual, fontSize: CGFloat(fontSize))
        return NoteMetrics.shape(side: side, design: note.design, tilt: note.tiltDegrees, paperOnly: paperOnly)
            .scaled(by: CGFloat(manager.noteZoom) * place.scale * spot.growth)
            .offsetBy(dx: spot.shift.width, dy: spot.shift.height)
            .offsetBy(dx: board.minX + CGFloat(note.positionX) * board.width, dy: board.minY + CGFloat(note.positionY) * board.height)
    }

    private func tidyIfAsked(on board: CGSize) {
        guard !lock.isLocked, let order = navigation.tidyRequest else { return }
        if manager.board.hasStrips {
            DispatchQueue.main.async { navigation.tidyRequest = nil }
            return
        }
        DispatchQueue.main.async {
            navigation.tidyRequest = nil
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.55)) {
                manager.tidy(order, on: board) { note in
                    NoteMetrics.shape(side: NoteMetrics.side(of: note, on: board, fontSize: CGFloat(fontSize)),
                                      design: note.design, tilt: note.tiltDegrees)
                }
            }
        }
    }

    private var warningTags: some View {
        VStack(spacing: 8) {
            if let message = manager.loadNotice {
                warningTag(message, button: "Dismiss") { manager.loadNotice = nil }
            }
            if let message = manager.warning {
                warningTag(message, button: "Dismiss") { manager.warning = nil }
            }
            if let problem = manager.backupProblem {
                warningTag(problem, button: "Settings…") { SettingsWindowController.shared.show(.backups) }
            }
            ForEach([captureShortcut, searchShortcut, clipShortcut].compactMap(\.launchProblem), id: \.self) { problem in
                warningTag(problem, button: "Settings…") { SettingsWindowController.shared.show(.shortcuts) }
            }
        }
        .padding(14)
    }

    private func warningTag(_ message: String, button: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message)
                .font(Theme.serif(12, weight: .regular))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(button, action: action)
                .buttonStyle(CozyButtonStyle(kind: .plain))
        }
        .foregroundColor(Theme.cream)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.terracotta))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.walnut.opacity(0.5), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 4)
    }
}

/// A little kraft-paper label shown on an empty board.
struct EmptyBoardTag: View {
    @ObservedObject private var shortcuts = ShortcutSettings.shared
    @Environment(\.roomTone) private var tone

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 26))
                .foregroundColor(Theme.sage)
            Text("Your board is clear")
                .font(Theme.serif(20))
                .foregroundColor(Theme.ink)
            Text("Press \(shortcuts.display) from anywhere to pin a thought.")
                .font(Theme.hand(15))
                .foregroundColor(Theme.ink.opacity(0.9))
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
        .background(PaperSurface(tint: Theme.beige).clipShape(RoundedRectangle(cornerRadius: 6)))
        .overlay(alignment: .top) {
            PushPin(color: Color(red: 0.78, green: 0.22, blue: 0.20)).offset(y: -6)
        }
        .colorMultiply(tone.color)
        .rotationEffect(.degrees(-1.5))
        .shadow(color: .black.opacity(0.35), radius: 5, x: 2, y: 4)
        .allowsHitTesting(false)
    }
}
