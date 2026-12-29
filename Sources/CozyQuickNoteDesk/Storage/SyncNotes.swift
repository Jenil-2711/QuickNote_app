import Foundation

/// Between the notes file of this Mac and the document that is the same on every Mac.
enum SyncNotes {
    private struct Picture: Codable { var picture: NotePicture? }
    private struct State: Codable { var isCompleted: Bool; var completedAt, deletedAt, reminderDate: Date? }
    private struct Place: Codable {
        var color: NoteColor, design: NoteDesign, isImportant: Bool, positionX, positionY, tiltDegrees: Double, displayOrder: Int
        var boardID: UUID?, source: NoteSource?, createdAt: Date
    }
    private struct Order: Codable { var order: Int }

    // MARK: - To the document

    /// Takes over what is on this Mac now. Only call this with notes that could really be read.
    /// - Parameter replaced: you went back to a backup, so everything that is missing now is meant to be gone.
    static func update(_ document: inout SyncDocument, with file: NotesFile, settings: [String: String] = [:], by mac: String, now: Date = Date(), replaced: Bool = false) {
        var things: [String: [String: String]] = [:]
        for (name, value) in settings { things["setting/" + name] = ["value": value] }
        for note in file.notes { things[id(note)] = parts(of: note) }
        for yarn in file.yarns { things["yarn/\(yarn.id.uuidString)"] = ["ends": write(yarn)] }
        let rooms = file.rooms.map { ("room/\($0.id.uuidString)", write($0)) }, boards = file.boards.map { ("board/\($0.id.uuidString)", write($0)) }
        for list in [rooms, boards] {
            for ((id, look), order) in zip(list, orders(of: list.map(\.0), in: document)) { things[id] = ["look": look, "order": write(Order(order: order))] }
        }
        let begin = write(Order(order: 0))
        let originals = ["room/\(NoteRoom.first.id.uuidString)": ["look": write(NoteRoom.first), "order": begin],
                         "board/\(NoteBoard.home.id.uuidString)": ["look": write(NoteBoard.home), "order": begin]]
        document.update(with: things, by: mac, now: now, originals: originals) { id, item in
            if id.hasPrefix("setting/") { return false }
            if replaced || id.hasPrefix("yarn/") { return true }
            // The app lets go only of what was in the Trash. Anything else that is missing was not deleted by you.
            if id.hasPrefix("note/") { return (item.parts["state"].flatMap { read(State.self, $0) })?.deletedAt != nil }
            if id.hasPrefix("board/") { return (item.parts["look"].flatMap { read(NoteBoard.self, $0) })?.deletedAt != nil }
            if id.hasPrefix("room/") { return (item.parts["look"].flatMap { read(NoteRoom.self, $0) })?.deletedAt != nil }
            return false                                   // from a newer version of the app
        }
    }

    private static func id(_ note: Note) -> String { "note/\(note.id.uuidString)" }

    private static func parts(of note: Note) -> [String: String] {
        ["text": note.text, "picture": write(Picture(picture: note.picture)),
         "state": write(State(isCompleted: note.isCompleted, completedAt: note.completedAt, deletedAt: note.deletedAt, reminderDate: note.reminderDate)),
         "place": write(Place(color: note.color, design: note.design, isImportant: note.isImportant, positionX: note.positionX, positionY: note.positionY,
                              tiltDegrees: note.tiltDegrees, displayOrder: note.displayOrder, boardID: note.boardID, source: note.source, createdAt: note.createdAt))]
    }

    /// The numbers of rooms or boards in their order. Those that are right already keep theirs, so that nothing seems changed.
    private static func orders(of ids: [String], in document: SyncDocument) -> [Int] {
        var result: [Int] = [], last = (order: -1, id: "")
        for id in ids {
            let order = document.items[id]?.parts["order"].flatMap { read(Order.self, $0)?.order } ?? last.order + 1
            guard (order, id) > last else { return Array(ids.indices) }
            last = (order, id)
            result.append(order)
        }
        return result
    }

    // MARK: - From the document

    /// How the rooms look.
    static func settings(in document: SyncDocument) -> [String: String] {
        Dictionary(uniqueKeysWithValues: document.items.compactMap { id, item in
            id.hasPrefix("setting/") ? item.parts["value"].map { (String(id.dropFirst(8)), $0.value) } : nil
        })
    }

    /// The notes as they are on every Mac. What did not change stays exactly as it is in `file`.
    static func file(from document: SyncDocument, over file: NotesFile) -> NotesFile {
        let there = document.items.filter { $0.value.isThere }
        func named(_ kind: String) -> [(id: UUID, item: SyncItem)] {
            there.compactMap { key, item in key.hasPrefix(kind) ? UUID(uuidString: String(key.dropFirst(kind.count))).map { ($0, item) } : nil }
        }
        func ordered<Thing: Decodable>(_ kind: String, _ type: Thing.Type) -> [Thing] {
            named(kind).compactMap { id, item in
                item.parts["look"].flatMap { read(type, $0) }.map { (item.parts["order"].flatMap { read(Order.self, $0)?.order } ?? .max, id.uuidString, $0) }
            }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
        }
        let known = Dictionary(file.notes.map { ($0.id, $0) }, uniquingKeysWith: { one, _ in one })
        let place = Dictionary(file.notes.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { one, _ in one })
        let notes = named("note/").compactMap { note($0.id, $0.item, known[$0.id]) }
            .sorted { (place[$0.id] ?? .max, $0.displayOrder, $0.id.uuidString) < (place[$1.id] ?? .max, $1.displayOrder, $1.id.uuidString) }
        var yarns: [Yarn] = []
        for yarn in named("yarn/").sorted(by: { $0.id.uuidString < $1.id.uuidString }).compactMap({ $0.item.parts["ends"].flatMap { read(Yarn.self, $0) } })
        where !yarns.contains(where: { $0.joinsSameNotes(as: yarn) }) { yarns.append(yarn) }
        return NotesFile(notes: notes, boards: ordered("board/", NoteBoard.self), yarns: yarns, rooms: ordered("room/", NoteRoom.self))
    }

    private static func note(_ id: UUID, _ item: SyncItem, _ old: Note?) -> Note? {
        let before = old.map(parts) ?? [:]
        func changed<Part: Decodable>(_ name: String, _ type: Part.Type) -> Part? {
            guard let part = item.parts[name], part.value != before[name] else { return nil }
            return read(type, part)
        }
        let words = item.parts["text"].flatMap { $0.value == old?.text ? nil : $0.value }, place = changed("place", Place.self), state = changed("state", State.self), picture = changed("picture", Picture.self)
        let time = Date(timeIntervalSince1970: TimeInterval(item.parts["text"]?.version.time ?? 0))
        var note: Note
        if let old { note = old } else {
            // Without its words or its place it cannot be shown; it stays in the document.
            guard let words, let place else { return nil }
            note = Note(id: id, text: words, color: place.color, design: place.design, isCompleted: false, createdAt: place.createdAt, updatedAt: time,
                        positionX: place.positionX, positionY: place.positionY, tiltDegrees: place.tiltDegrees, displayOrder: place.displayOrder)
        }
        if let words { (note.text, note.updatedAt) = (words, max(note.updatedAt, time)) }
        if let picture { note.picture = picture.picture }
        if let state { (note.isCompleted, note.completedAt, note.deletedAt, note.reminderDate) = (state.isCompleted, state.completedAt, state.deletedAt, state.reminderDate) }
        if let place {
            (note.color, note.design, note.isImportant, note.displayOrder) = (place.color, place.design, place.isImportant, place.displayOrder)
            (note.positionX, note.positionY, note.tiltDegrees) = (place.positionX, place.positionY, place.tiltDegrees)
            (note.boardID, note.source, note.createdAt) = (place.boardID, place.source, place.createdAt)
        }
        return note
    }

    // MARK: - Writing it down

    /// The same words for the same thing, always.
    private static func write<Thing: Encodable>(_ thing: Thing) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .secondsSince1970whole
        return (try? encoder.encode(thing)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    private static func read<Thing: Decodable>(_ type: Thing.Type, _ part: SyncPart) -> Thing? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(type, from: Data(part.value.utf8))
    }
}

private extension JSONEncoder.DateEncodingStrategy {
    /// Whole seconds, as in the notes file: a note that was saved and opened again has not changed.
    static var secondsSince1970whole: Self {
        .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Int(date.timeIntervalSince1970.rounded(.down)))
        }
    }
}
