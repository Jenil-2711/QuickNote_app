import SwiftUI

/// One sticky note on the cork board: draggable, editable in place, tilted a few degrees.
struct StickyNoteView: View {
    let note: Note
    /// The cork as it is drawn now, in window coordinates.
    let board: CGRect
    /// The cork at its usual size, for which notes are measured, and how large it is drawn now.
    let usualBoard: CGSize
    let boardScale: CGFloat
    /// The board rests: notes can be read, and are edited once it is lifted.
    let isResting: Bool
    /// How the note uses the free cork while the board rests (the shift in points of this board).
    var spot = RestingNotes.Spot()
    /// 1 when the board begins to move: the note is still shown as it was before. 0 when it has arrived.
    var travel: CGFloat = 0

    @EnvironmentObject private var manager: NoteManager
    @AppStorage("noteFontSize") private var fontSize = 15.0
    @ObservedObject private var navigation = AppNavigation.shared
    @ObservedObject private var permission = ReminderPermission.shared
    @ObservedObject private var selection = BoardSelection.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.roomTone) private var tone

    @State private var ownDrag: CGSize = .zero
    private var isSelected: Bool { selection.contains(note.id) }
    /// Selected notes move together.
    private var dragOffset: CGSize { isSelected && selection.drag != .zero ? selection.drag : ownDrag }
    @State private var isHovering = false
    @State private var isTicked = false
    @State private var isFading = false
    @State private var showReminder = false

    /// All notes are drawn this large: with the board, and smaller on a full board that was tidied.
    private var zoom: CGFloat { CGFloat(manager.noteZoom) * boardScale * (isResting ? spot.growth : 1) }
    private var controlsHeight: CGFloat { NoteMetrics.controlsHeight * zoom }
    private var restingSide: CGFloat { NoteMetrics.restingSide(of: note, on: usualBoard) }
    private var usualSide: CGFloat { NoteMetrics.side(of: note, on: usualBoard, fontSize: CGFloat(fontSize)) }
    private var side: CGFloat { usualSide * zoom }

    /// While the board moves: from the size the note had before to its own.
    private var travelScale: CGFloat {
        let before: CGFloat = isResting ? 1 / spot.growth : spot.growth
        return 1 + (before - 1) * travel
    }

    /// The upper left corner of the note in the window.
    private var corner: CGPoint {
        let middleX: CGFloat = board.minX + CGFloat(note.positionX) * board.width
        let middleY: CGFloat = board.minY + CGFloat(note.positionY) * board.height
        let x: CGFloat = middleX - side / 2 + dragOffset.width + shift.width
        let y: CGFloat = middleY - (side + controlsHeight) / 2 + dragOffset.height + shift.height
        return CGPoint(x: x, y: y)
    }

    private var shift: CGSize {
        let share = isResting ? 1 - travel : travel
        return CGSize(width: spot.shift.width * share, height: spot.shift.height * share)
    }

    /// On the resting board the words use the free space of the paper, so that they stay easy to read.
    private var wordSize: CGFloat {
        let size = CGFloat(fontSize) * zoom
        guard isResting else { return size }
        return NoteGrowth.readingSize(text: note.text, design: note.design, picture: note.picture?.aspect, side: side, smallest: size, largest: max(size, CGFloat(fontSize)))
    }

    private var pinColor: Color {
        let colors = [Color(red: 0.78, green: 0.22, blue: 0.20),
                      Color(red: 0.22, green: 0.42, blue: 0.70),
                      Color(red: 0.24, green: 0.55, blue: 0.34),
                      Color(red: 0.90, green: 0.70, blue: 0.20)]
        return colors[Int(note.id.uuid.0) % colors.count]
    }

    var body: some View {
        VStack(spacing: 2 * zoom) {
            paper
            controls
                .scaleEffect(zoom)
                .frame(width: NoteMetrics.controlsWidth(side: usualSide) * zoom, height: (NoteMetrics.controlsHeight - 2) * zoom)
                .opacity(isResting ? 0 : 1)               // only the paper, for a calm look
                .accessibilityHidden(isResting)
        }
        .frame(width: side, height: side + controlsHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(note.accessibilitySummary)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: isSelected ? "Deselect" : "Select") { selection.toggle(note.id) }
        .accessibilityAction(named: "Move left") { manager.nudge(id: note.id, dx: -0.03, dy: 0) }
        .accessibilityAction(named: "Move right") { manager.nudge(id: note.id, dx: 0.03, dy: 0) }
        .accessibilityAction(named: "Move up") { manager.nudge(id: note.id, dx: 0, dy: -0.03) }
        .accessibilityAction(named: "Move down") { manager.nudge(id: note.id, dx: 0, dy: 0.03) }
        .onHover { isHovering = $0 }
        .rotationEffect(.degrees(note.tiltDegrees))
        .opacity(isFading ? 0 : 1)
        .scaleEffect(isFading && !reduceMotion ? 0.92 : 1)
        .scaleEffect(travelScale)
        // Placed with .offset from the board's top-left corner instead of .position.
        // .position made every note's frame as big as the whole room, so the newest note
        // swallowed clicks meant for the notes underneath it (they could only be ticked
        // in the order they were added).
        .offset(x: corner.x, y: corner.y)
    }

    // MARK: - Paper

    private var paper: some View {
        let places = note.places, tr = places.words
        return ZStack {
            NoteArt(design: note.design, tint: note.color.color)
                .colorMultiply(tone.color)          // the paper darkens with the room
                .frame(width: side, height: side)
                .shadow(color: .black.opacity(0.38), radius: 4, x: 2, y: 4)

            NoteTextBox(
                noteID: note.id,
                text: note.text,
                fontSize: wordSize,
                width: tr.width * side,
                margin: 5 * zoom,
                ink: Daylight.ink(in: tone),
                linkInk: Daylight.link(in: tone),
                onSaveAsTemplate: saveAsTemplate,
                movingIDs: { movingIDs },
                onShiftClick: { selection.toggle(note.id) },
                onChange: {
                    manager.updateText(id: note.id, text: $0)
                    YarnBasket.shared.leave()                          // no points while you write; the mouse brings them back
                    if usualSide > restingSide { manager.bringToFront(id: note.id) }   // a grown note stays on top while you write
                },
                onFocus: { writing in
                    if writing {
                        navigation.focusedNoteID = note.id
                    } else if navigation.focusedNoteID == note.id {
                        navigation.focusedNoteID = nil
                    }
                }
            )
            .onAppear(perform: takeFocusIfAsked)
            .onDisappear { if YarnBasket.shared.dragged?.note == note.id { YarnBasket.shared.dragged = nil } }
            .onDisappear { if navigation.focusedNoteID == note.id { navigation.focusedNoteID = nil } }
            .onChange(of: navigation.focusRequest) { _ in takeFocusIfAsked() }
            .frame(width: tr.width * side, height: tr.height * side)
            .position(x: tr.midX * side, y: tr.midY * side)

            if let picture = note.picture, let area = places.picture {
                NotePhoto(picture: picture, size: CGSize(width: area.width * side, height: area.height * side), side: side)
                    .colorMultiply(tone.color)
                    .onTapGesture {
                        if NSEvent.modifierFlags.contains(.shift) { selection.toggle(note.id) } else { navigation.largePicture = picture }
                    }
                    .contextMenu { PictureItems(note: note) }
                    .position(x: area.midX * side, y: area.midY * side)
                    .accessibilityElement()
                    .accessibilityLabel("Picture")
                    .accessibilityHint("Shows it large")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { navigation.largePicture = picture }
            }

            if isSelected {
                let paper = note.design.paperRect
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(LightColor.selection.color, lineWidth: 3)
                    .shadow(color: LightColor.selection.color.opacity(0.7), radius: 5)
                    .frame(width: paper.width * side + 8, height: paper.height * side + 8)
                    .position(x: paper.midX * side, y: paper.midY * side)
                    .allowsHitTesting(false)
            }

            if navigation.highlightedNoteID == note.id || navigation.pictureTarget == note.id {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color(red: 1.0, green: 0.84, blue: 0.35), lineWidth: 5)
                    .shadow(color: Color(red: 1.0, green: 0.78, blue: 0.2), radius: 12)
                    .frame(width: side - 6, height: side - 6)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            if note.isImportant {
                Image(systemName: "star.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .padding(6)
                    .background(Circle().fill(Theme.gold))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.8), lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                    .colorMultiply(tone.color)
                    .scaleEffect(zoom)
                    .position(x: side * 0.88, y: side * 0.12)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if let pinY = note.design.pinY {
                PushPin(color: pinColor)
                    .colorMultiply(tone.color)
                    .accessibilityHidden(true)
                    .scaleEffect(zoom)
                    .position(x: side / 2, y: CGFloat(pinY) * side)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: side, height: side)
        // Dragging works from the paper margins; the text box handles its own clicks,
        // so dragging never fights with text selection.
        .contentShape(Rectangle())
        .gesture(dragGesture)
        .contextMenu {
            PictureItems(note: note)
            Divider()
            Button("Save as Template") { saveAsTemplate() }
            MoveToBoardMenu(ids: movingIDs) { Text("Move to Board") }
        }
        .onTapGesture {
            if NSEvent.modifierFlags.contains(.shift) {
                selection.toggle(note.id)
            } else {
                selection.clear()
                manager.bringToFront(id: note.id)          // clicking a note lifts it above its neighbours
            }
        }
    }

    /// Selected notes move together, also to another board.
    private var movingIDs: Set<UUID> { isSelected ? selection.ids : [note.id] }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .global)
            .onChanged { value in
                if isSelected && selection.ids.count > 1 {
                    selection.drag = value.translation
                    return
                }
                if ownDrag == .zero { manager.bringToFront(id: note.id) }
                ownDrag = value.translation
                YarnBasket.shared.dragged = (note.id, value.translation)
            }
            .onEnded { value in
                if isSelected && selection.ids.count > 1 {
                    manager.moveTogether(ids: selection.ids, dx: Double(value.translation.width / board.width),
                                         dy: Double(value.translation.height / board.height))
                    selection.drag = .zero
                    return
                }
                let x = (CGFloat(note.positionX) * board.width + value.translation.width) / board.width
                let y = (CGFloat(note.positionY) * board.height + value.translation.height) / board.height
                manager.move(id: note.id, toX: Double(x), y: Double(y))
                ownDrag = .zero
                YarnBasket.shared.dragged = nil
            }
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 6) {
            Button(action: complete) {
                ZStack {
                    Circle().strokeBorder(Theme.ink.opacity(0.7), lineWidth: 1.5)
                    if isTicked {
                        Circle().fill(Color.green)
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 20, height: 20)
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Mark as done")
            .accessibilityLabel("Mark as done")

            Spacer(minLength: 0)

            Button { NoteTextView.view(for: note.id)?.toggleBoxes() } label: {
                Image(systemName: "checklist")
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Checklist.progress(of: note.text).map { "\($0.done) of \($0.total) done. Click to add boxes or go back to plain text" }
                  ?? "Make a checklist (of the selected lines, or the whole note)")
            .accessibilityLabel("Checklist on or off")

            Menu {
                ForEach(NoteColor.allCases) { option in
                    Button(option.label) { manager.updateColor(id: note.id, color: option) }
                }
            } label: {
                Image(systemName: "paintpalette")
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Change colour")
            .accessibilityLabel("Change colour")

            Button { manager.toggleImportant(id: note.id) } label: {
                Image(systemName: note.isImportant ? "star.fill" : "star")
                    .foregroundColor(note.isImportant ? Theme.gold : Theme.ink)
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(note.isImportant ? "Important: stays in front. Click to clear" : "Mark as important (stays in front)")
            .accessibilityLabel(note.isImportant ? "Clear important mark" : "Mark as important")

            Button { showReminder = true } label: {
                Image(systemName: bellIcon)
                    .foregroundColor(note.reminderDate == nil ? Theme.ink : Theme.terracotta)
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(bellHelp)
            .accessibilityLabel(note.reminderDate == nil ? "Set a reminder"
                                : permission.allowed ? "Change or remove the reminder"
                                : "Change or remove the reminder. It will not ring: notifications are switched off")
            .popover(isPresented: $showReminder, arrowEdge: .bottom) {
                ReminderPicker(
                    existing: note.reminderDate,
                    onSet: { date in
                        manager.setReminder(id: note.id, at: date)
                        showReminder = false
                    },
                    onClear: {
                        manager.clearReminder(id: note.id)
                        showReminder = false
                    }
                )
            }

            Button { manager.moveToTrash(id: note.id) } label: {
                Image(systemName: "trash")
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Move to the Trash")
            .accessibilityLabel("Move note to the Trash")
        }
        .foregroundColor(Theme.ink)
        .padding(.horizontal, 6)
        .frame(width: NoteMetrics.controlsWidth(side: usualSide), height: NoteMetrics.controlsHeight - 2)
        .background(Capsule().fill(LightColor.cream.lit(by: tone).color.opacity(0.92)))
        .overlay(Capsule().strokeBorder(Theme.walnut.opacity(0.35), lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 2)
        .opacity(isHovering || isTicked ? 1 : 0.85)
    }

    private var bellIcon: String {
        if note.reminderDate == nil { return "bell" }
        return permission.allowed ? "bell.fill" : "bell.slash.fill"
    }

    private var bellHelp: String {
        guard let date = note.reminderDate else { return "Remind me about this note" }
        let when = "Reminder: \(date.formatted(date: .abbreviated, time: .shortened))"
        return permission.allowed ? when : when + ". It will not ring: notifications are switched off for this app"
    }

    /// Reads the note again, so that words typed a moment ago are included.
    private func saveAsTemplate() {
        guard let current = manager.notes.first(where: { $0.id == note.id }) else { return }
        navigation.tell(TemplateLibrary.shared.add(from: current))
    }

    private func takeFocusIfAsked() {
        guard navigation.focusRequest == note.id else { return }
        DispatchQueue.main.async {
            if let box = NoteTextView.view(for: note.id) {
                box.window?.makeFirstResponder(box)
                if let place = navigation.focusPlace {
                    box.setSelectedRange(NSRange(location: min(place, (box.string as NSString).length), length: 0))
                }
            }
            navigation.focusPlace = nil
            navigation.focusRequest = nil
        }
    }

    /// Green tick, a gentle fade, then the note moves into the Archive (never deleted).
    /// The manager owns the wait, so quitting during the fade still files the note.
    private func complete() {
        guard !isTicked else { return }
        if reduceMotion {
            isTicked = true
            manager.complete(id: note.id, afterFade: 0.4)      // just long enough to see the tick
            return
        }
        manager.complete(id: note.id, afterFade: 1.15)
        withAnimation(.easeIn(duration: 0.2)) { isTicked = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.easeOut(duration: 0.7)) { isFading = true }
        }
    }
}
