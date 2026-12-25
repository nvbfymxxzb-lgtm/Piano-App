import SwiftUI
import PianoCore

/// What "A song from its chords" holds while it is open: the sheet, what is chosen on it, what was undone, and the levels
/// and first bars worked out from it. Every change is kept on this iPad half a second later (`AppModel.keepChordDraft`).
final class ChordMaker: ObservableObject {
    struct Selection: Hashable { var part: String; var box: Int }

    /// A line at the top of the page, after a paste for example, until it is answered.
    struct Notice: Identifiable, Equatable {
        enum Kind { case read, capo, nothingRead, unsaved }
        var kind: Kind
        var title: String
        var text: String
        var id: Kind { kind }
        var isWarning: Bool { kind == .capo || kind == .nothingRead }
    }

    struct FirstBars { var xml: String; var score: Score }
    struct Easier: Equatable { var by: Int; var level: Int }
    enum Playing: Hashable { case way(ChordWay), firstBars }

    let id: String
    /// Whether the song was saved before: then Save changes it, and the notes being learned stay until it is pressed.
    let wasFinished: Bool
    private let app: AppModel

    @Published private(set) var sheet: ChordSheet
    /// The part that tapped and typed chords go to.
    @Published private(set) var part: String
    @Published private(set) var selected: Selection?
    @Published var typed = ""
    @Published private(set) var notices: [Notice] = []
    @Published private(set) var levels: [ChordWay: Int] = [:]
    @Published private(set) var fitting: ChordWay?
    @Published private(set) var firstBars: FirstBars?
    /// A move of the chords that would bring a way above the learner's level down by one or more.
    @Published private(set) var easier: Easier?
    @Published private(set) var playing: Playing?
    /// Counts up when the page should bring the keyboard up for the text field, or show the part being filled.
    @Published private(set) var typingAsked = 0
    @Published private(set) var shown = 0
    /// Whether that is a message at the top, else the end of the part being filled.
    private(set) var showsNotices = false

    private var earlier: [ChordSheet] = []
    /// What the last change was to: letters typed one after another into the name are undone together.
    private var lastChange: String?
    @Published private(set) var canUndo = false
    private var keeping: DispatchWorkItem?
    private var working: Task<Void, Never>?
    private var taps = TapSpeed()
    /// Saved or thrown away: nothing more is kept.
    private var closed = false

    init(app: AppModel, id: String) {
        self.app = app
        self.id = id
        let song = app.progress.chordSongs[id]
        wasFinished = song?.isFinished ?? false
        let sheet = song?.open ?? ChordSheet()
        self.sheet = sheet
        part = sheet.parts.first?.id ?? "1"
        if song?.draft != nil {
            notices = [Notice(kind: .unsaved, title: "These changes are not saved yet.", text: "The song you are learning is still as it was.")]
        }
        work()
    }

    /// How it will be played: what the learner chose, else the hardest way that is not above their level.
    var way: ChordWay { sheet.way ?? fitting ?? .held }
    var canSave: Bool { sheet.problem == nil }
    var partName: String { sheet.part(part)?.name ?? "" }
    /// Boxes for what is being typed, shown before they are added.
    var ghosts: [ChordSheet.Box] {
        guard selected == nil, !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        return ChordText.read(typed, beats: sheet.beats, typed: true).parts.first?.boxes ?? []
    }

    // MARK: Changing the sheet

    func change(_ what: String? = nil, _ body: (inout ChordSheet) -> Void) {
        var next = sheet
        body(&next)
        guard next != sheet else { return }
        if what == nil || what != lastChange {
            earlier.append(sheet)
            if earlier.count > 200 { earlier.removeFirst() }
        }
        lastChange = what
        canUndo = true
        sheet = next
        changed()
    }

    func undo() {
        guard let before = earlier.popLast() else { return }
        lastChange = nil
        canUndo = !earlier.isEmpty
        notices = []
        sheet = before
        changed()
    }

    private func changed() {
        if sheet.part(part) == nil { part = sheet.parts.last?.id ?? "" }
        if let s = selected, !(sheet.part(s.part)?.boxes.indices.contains(s.box) ?? false) { selected = nil }
        keeping?.cancel()
        let keep = DispatchWorkItem { [weak self] in self?.keep() }
        keeping = keep
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: keep)
        work()
    }

    /// Keeps the sheet now: when the page closes, or the app is left.
    func keep() {
        keeping?.cancel()
        guard !closed, !earlier.isEmpty || app.progress.chordSongs[id] != nil else { return }
        app.keepChordDraft(id, sheet)
    }

    // MARK: Boxes

    func select(_ place: Selection) {
        selected = selected == place ? nil : place
        part = place.part
        typed = ""
    }

    func deselect() { selected = nil }

    /// The "+" of a part, or its name: chords go here now.
    func fill(_ id: String, typing: Bool) {
        part = id
        selected = nil
        if typing { typingAsked += 1 }
        show()
    }

    private func show(notices: Bool = false) {
        showsNotices = notices
        shown += 1
    }

    var selectedBox: ChordSheet.Box? { selected.flatMap { s in sheet.part(s.part)?.boxes[s.box] } }

    /// "Bar 6" of the part, for the box being changed.
    var selectedBar: Int? {
        guard let s = selected, let part = sheet.part(s.part) else { return nil }
        return sheet.layout(of: part).firstIndex { $0.contains { $0.box == s.box } }.map { $0 + 1 }
    }

    private func editBox(_ body: (inout ChordSheet.Box) -> Void) {
        guard let s = selected else { return }
        change { sheet in
            guard let p = sheet.parts.firstIndex(where: { $0.id == s.part }), sheet.parts[p].boxes.indices.contains(s.box) else { return }
            body(&sheet.parts[p].boxes[s.box])
        }
    }

    /// One of the key's chords: into the box being changed and on to the next box, so a line is filled with one tap for
    /// each; after a part's last box, or with none chosen, one more bar.
    func tap(_ chord: TypedChord) {
        if let place = selected {
            editBox { $0 = ChordSheet.Box(chord.ascii, length: $0.length) }
            let next = place.box + 1, more = sheet.part(place.part)?.boxes.indices.contains(next) ?? false
            selected = more ? Selection(part: place.part, box: next) : nil
            if !more { show() }
        } else {
            append([ChordSheet.Box(chord.ascii)])
        }
    }

    private func append(_ boxes: [ChordSheet.Box]) {
        let part = self.part
        change { sheet in
            if let p = sheet.parts.firstIndex(where: { $0.id == part }) { sheet.parts[p].boxes += boxes }
        }
        show()
    }

    func setKind(_ kind: TypedChord.Kind) {
        editBox { box in
            guard var chord = box.reading.chord else { return }
            chord.kind = kind
            box = ChordSheet.Box(chord.ascii, length: box.length)
        }
    }

    func setBass(_ note: NoteName?) {
        editBox { box in
            guard let chord = box.reading.chord else { return }
            box = ChordSheet.Box(TypedChord(chord.root, chord.kind, bass: note).ascii, length: box.length)
        }
    }

    func setText(_ text: String) {
        notices.removeAll { $0.kind == .nothingRead }
        guard let name = ChordText.oneName(text) else {
            notices = [Notice(kind: .nothingRead, title: "One box holds one chord name.", text: "Type one name, such as Em or D/F♯. The box is as it was.")]
            show(notices: true)
            return
        }
        editBox { $0 = ChordSheet.Box(name, length: $0.length) }
    }
    func setLength(_ length: Int) { editBox { $0.length = length } }

    func removeBox() {
        guard let s = selected else { return }
        selected = nil
        change { sheet in
            guard let p = sheet.parts.firstIndex(where: { $0.id == s.part }) else { return }
            sheet.parts[p].boxes.remove(at: s.box)
        }
    }

    // MARK: Typing and pasting

    /// What was typed becomes boxes. Words are refused, not kept, and stay in the field to be put right.
    func addTyped() {
        guard !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if add(ChordText.read(typed, beats: sheet.beats, typed: true), quietly: true) { typed = "" }
    }

    /// A page of chords, or a line. The words on it are dropped here and kept nowhere.
    func paste(_ text: String) {
        selected = nil
        _ = add(ChordText.readPasted(text, beats: sheet.beats), quietly: false)
    }

    private func add(_ reading: ChordText.Reading, quietly: Bool) -> Bool {
        notices = []
        guard !reading.isEmpty else {
            notices = [Notice(kind: .nothingRead, title: "No chord names were found.", text: "A line of chords looks like this: G  D/F♯  Em  C")]
            show(notices: true)
            return false
        }
        var first: String?
        change { first = $0.add(reading, to: part) }
        if let first { part = first }
        if !quietly || reading.cutShort || reading.linesLeftOut > 0 || reading.crowded {
            let words = reading.summary
            let end = words.firstIndex(of: ".").map { words.index(after: $0) } ?? words.endIndex
            notices.append(Notice(kind: .read, title: String(words[..<end]), text: words[end...].trimmingCharacters(in: .whitespaces)))
        }
        if let capo = reading.capo {
            notices.append(Notice(kind: .capo, title: "The page says \u{201C}Capo \(capo)\u{201D}.",
                                  text: "The recording sounds \(capo) semitone\(capo == 1 ? "" : "s") higher than these chords."))
        }
        show(notices: !notices.isEmpty)
        return true
    }

    func dismiss(_ notice: Notice) { notices.removeAll { $0.id == notice.id } }

    func moveToCapo() {
        change { $0.moveToCapo() }
        notices.removeAll { $0.kind == .capo }
    }

    /// Back to the song as it was saved.
    func dropUnsaved() {
        guard let saved = app.progress.chordSongs[id]?.sheet else { return }
        change { $0 = saved }
        notices.removeAll { $0.kind == .unsaved }
    }

    // MARK: Parts and order

    func addPart() {
        var new: String?
        change { new = $0.addPart() }
        if let new { part = new; selected = nil; show() }
    }

    func copyPart(_ id: String) {
        guard let source = sheet.part(id) else { return }
        change { $0.addPart(named: source.name, boxes: source.boxes) }
    }

    func rename(_ id: String, to name: String) {
        change { sheet in
            guard let p = sheet.parts.firstIndex(where: { $0.id == id }) else { return }
            sheet.parts[p].name = sheet.freeName(name, except: id)
        }
    }

    func setAllLengths(_ id: String, _ length: Int) {
        change { sheet in
            guard let p = sheet.parts.firstIndex(where: { $0.id == id }) else { return }
            for b in sheet.parts[p].boxes.indices { sheet.parts[p].boxes[b].length = length }
        }
    }

    func movePlace(_ index: Int, by step: Int) {
        change { sheet in
            guard sheet.order.indices.contains(index), sheet.order.indices.contains(index + step) else { return }
            sheet.order.swapAt(index, index + step)
        }
    }

    func fillExample() {
        change { $0 = .example }
        part = sheet.parts.first?.id ?? part
        selected = nil
    }

    // MARK: How it goes

    func tapAlong() {
        if let speed = taps.tap(at: ProcessInfo.processInfo.systemUptime) { change("speed") { $0.speed = speed } }
    }

    func setSpeed(_ speed: Int) {
        change("speed") { $0.speed = min(max(speed, ChordSheet.speeds.lowerBound), ChordSheet.speeds.upperBound) }
    }

    /// What "Tap the changes" found, once the learner has said to use it. One change, so Undo takes it back whole.
    func use(_ result: TapResult) {
        selected = nil
        change { $0 = result.applied(to: $0) }
    }

    // MARK: Worked out from the sheet

    /// The levels, the first bars and an easier key, a moment after the last change and off the main thread.
    private func work() {
        working?.cancel()
        let sheet = self.sheet, learner = app.learnerLevel, hand = app.progress.settings.handSize
        working = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) { () -> (levels: [(way: ChordWay, level: Int)], fitting: ChordWay?, first: FirstBars?) in
                guard sheet.problem == nil else { return ([], nil, nil) }
                let levels = sheet.levels()
                let fitting = ChordSheet.fitting(levels, learner: learner)
                let first = sheet.firstBars(sheet.way ?? fitting).map {
                    FirstBars(xml: $0.notation(chordNames: true, fingering: true, handSize: hand), score: $0.score)
                }
                return (levels, fitting, first)
            }.value
            guard !Task.isCancelled, let self else { return }
            if !found.levels.isEmpty {
                self.levels = Dictionary(uniqueKeysWithValues: found.levels.map { ($0.way, $0.level) })
                self.fitting = found.fitting
            }
            self.firstBars = found.first
            let way = sheet.way ?? found.fitting ?? .held
            guard let level = self.levels[way], level > learner, found.first != nil else { self.easier = nil; return }
            let move = await Task.detached(priority: .utility) { () -> Easier? in
                guard let by = sheet.easierMove(way) else { return nil }
                var moved = sheet
                moved.move(by: by)
                return moved.levels().first { $0.way == way }.map { Easier(by: by, level: $0.level) }
            }.value
            guard !Task.isCancelled else { return }
            self.easier = move
        }
    }

    // MARK: Listening

    func play(_ what: Playing) {
        if playing == what { stopPlaying(); return }
        let score: Score?
        switch what {
        case .way(let way): score = sheet.firstBars(way, count: 2)?.score
        case .firstBars: score = firstBars?.score
        }
        guard let score else { return }
        playing = what
        app.play(score) { [weak self] in if self?.playing == what { self?.playing = nil } }
    }

    func stopPlaying() {
        guard playing != nil else { return }
        playing = nil
        app.silence()
    }

    // MARK: Leaving

    /// Ticks that belong to notes this save would change.
    var ticksLeftBehind: Int { app.progress.ticksLeftBehind(id, sheet: sheet, way: way) }

    func save() -> String? {
        guard let entry = app.finishChordSong(id, sheet: sheet, way: way) else { return nil }
        closed = true
        keeping?.cancel()
        return entry
    }

    func throwAway() {
        closed = true
        keeping?.cancel()
        app.deleteChordSong(id)
    }

    func leave() {
        stopPlaying()
        working?.cancel()
        keep()
    }
}
