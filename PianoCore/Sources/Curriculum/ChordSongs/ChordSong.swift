import Foundation
import MusicModel
import PracticeEngine
import Difficulty

/// A song the learner made from its chords, as it is saved in their progress file: what they typed, and the notes the
/// app made from it.
public struct ChordSong: Codable, Hashable, Identifiable, Sendable {
    public private(set) var id: String
    /// What was typed. For a finished song, what its notes were made from.
    public var sheet: ChordSheet
    /// The notes being learned. Nil while the song is not finished ("Carry on").
    public private(set) var notes: ChordNotes?
    /// Changes to a finished song that are not saved into its notes yet.
    public var draft: ChordSheet?
    public var changed: Date

    /// An id for a new song.
    public static func newId() -> String { String(UUID().uuidString.lowercased().filter { $0 != "-" }.prefix(10)) }

    public init(id: String = ChordSong.newId(), sheet: ChordSheet = ChordSheet(), now: Date = Date()) {
        self.id = id; self.sheet = sheet; changed = now
    }

    public var title: String { ChordSong.title(sheet) }
    static func title(_ sheet: ChordSheet) -> String {
        let name = sheet.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "My song" : name
    }
    public var isFinished: Bool { notes != nil }
    /// What the making page opens with.
    public var open: ChordSheet { draft ?? sheet }

    /// The song's id in the library. The notes are part of it: other notes have other ticks, bests and reviews, and
    /// going back to earlier notes brings theirs back.
    public var entryId: String? { notes.map { ChordSong.prefix(id) + $0.mark } }
    /// What every version's id starts with.
    static func prefix(_ id: String) -> String { "chords-\(id)-" }
    /// The chord song a library id belongs to.
    public static func songId(of entryId: String) -> String? {
        let bits = entryId.components(separatedBy: "-")
        return bits.count == 3 && bits[0] == "chords" ? bits[1] : nil
    }

    /// The song for the library. Nil for one that is not finished.
    public func entry() -> SongEntry? {
        guard let notes, let id = entryId else { return nil }
        if let entry = notes.entry(id: id, title: title) { return entry }
        // Saved notes that cannot be read are made again from the boxes.
        return ChordMusic.make(sheet, way: notes.way)?.entry(id: id, title: title)
    }

    /// Finishes the song: this sheet, played this way. False when the sheet is not ready.
    mutating func finish(_ new: ChordSheet, way: ChordWay, now: Date) -> Bool {
        var new = new
        new.way = way
        // Only the name changed: the notes stay exactly as they are.
        var renamed = sheet
        renamed.name = new.name
        if notes != nil, renamed == new { sheet = new; draft = nil; changed = now; return true }
        guard let made = ChordMusic.make(new, way: way) else { return false }
        sheet = new; notes = made; draft = nil; changed = now
        return true
    }
}

extension ChordSheet {
    /// The part as a song to look at, listen to and measure, before it is saved. Nil when the sheet is not ready.
    public func preview(_ way: ChordWay) -> SongEntry? {
        ChordMusic.make(self, way: way)?.entry(id: "chords-preview-\(way.rawValue)", title: ChordSong.title(self))
    }

    /// Only the first bars, for the page's picture of the music. The whole song would draw slowly at every change.
    public func firstBars(_ way: ChordWay, count: Int = 4) -> SongEntry? {
        guard let notes = ChordMusic.make(self, way: way) else { return nil }
        return notes.opening(count)?.entry(id: "chords-first-bars", title: "")
    }

    /// Each way of playing with its level: the app's own estimate.
    public func levels() -> [(way: ChordWay, level: Int)] {
        ChordWay.inOrder(beats).compactMap { way -> (way: ChordWay, level: Int)? in
            guard let score = try? ChordMusic.make(self, way: way)?.score(title: "") else { return nil }
            return (way, ChordSheet.level(score))
        }
    }

    /// The hardest way that is not above the learner's level; the easiest when they all are.
    public static func fitting(_ levels: [(way: ChordWay, level: Int)], learner: Int) -> ChordWay {
        let fits = levels.filter { $0.level <= learner }
        guard let top = fits.map(\.level).max() else { return levels.min { $0.level < $1.level }?.way ?? .held }
        return fits.last { $0.level == top }!.way
    }

    /// The smallest move that makes this way of playing a level easier, or nil when none does.
    public func easierMove(_ way: ChordWay) -> Int? {
        guard let now = level(way), now > 1 else { return nil }
        for by in [-1, 1, -2, 2, -3, 3, -4, 4, -5, 5, -6, 6] where ChordSheet.moves.contains(moved + by) {
            var s = self
            s.move(by: by)
            if let level = s.level(way), level < now { return by }
        }
        return nil
    }

    func level(_ way: ChordWay) -> Int? {
        guard let score = try? ChordMusic.make(self, way: way)?.score(title: "") else { return nil }
        return ChordSheet.level(score)
    }
    static func level(_ score: Score) -> Int { DifficultyAnalyzer.analyze(score, wholeBeats: true).estimatedLevel }
}

// MARK: In the progress file

extension AppProgress {
    /// Saves a song as finished and returns its id in the library, or nil when the sheet is not ready.
    ///
    /// Ticks for passages whose notes did not change come along to a new version, as the learner did play those notes.
    /// Everything else stays with the version it was earned on, and comes back with it.
    @discardableResult
    public mutating func finishChordSong(_ id: String, sheet: ChordSheet, way: ChordWay, now: Date = Date()) -> String? {
        var song = chordSongs[id] ?? ChordSong(id: id, sheet: sheet, now: now)
        let before = song.entryId
        guard song.finish(sheet, way: way, now: now), let after = song.entryId else { return nil }
        chordSongs[song.id] = song
        if let before, before != after, let old = songs[before], let steps = song.notes?.plan.steps {
            let same = old.completedSteps.intersection(steps.map(\.id).filter { $0.hasPrefix("p.") || $0.hasPrefix("j.") })
            if !same.isEmpty {
                var new = songs[after] ?? SongProgress(songId: after)
                new.completedSteps.formUnion(same)
                new.lastPracticed = max(new.lastPracticed ?? .distantPast, old.lastPracticed ?? .distantPast)
                songs[after] = new
            }
        }
        return after
    }

    /// The saved song played another way, from its own page. Changes not saved yet stay where they are.
    @discardableResult
    public mutating func playChordSong(_ id: String, way: ChordWay, now: Date = Date()) -> String? {
        guard let song = chordSongs[id] else { return nil }
        let entry = finishChordSong(id, sheet: song.sheet, way: way, now: now)
        if var draft = song.draft { draft.way = way; chordSongs[id]?.draft = draft }
        return entry
    }

    /// Keeps what the making page holds, as it is typed: a new song until it is finished, or the changes to a finished
    /// one, whose notes stay as they are. An empty new song is not kept. Nothing happens when nothing changed.
    public mutating func keepChordDraft(_ id: String, _ sheet: ChordSheet, now: Date = Date()) {
        if var song = chordSongs[id] {
            guard song.open != sheet else { return }
            if song.isFinished { song.draft = sheet == song.sheet ? nil : sheet } else { song.sheet = sheet }
            song.changed = now
            chordSongs[id] = song
        } else if !sheet.isEmpty || !sheet.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            chordSongs[id] = ChordSong(id: id, sheet: sheet, now: now)
        }
    }

    /// Songs begun and not finished, the latest first: "Carry on".
    public var unfinishedChordSongs: [ChordSong] {
        chordSongs.values.filter { !$0.isFinished }.sorted { ($0.changed, $0.id) > ($1.changed, $1.id) }
    }

    /// How many of this version's ticks a change would leave behind, to say before it is made.
    public func ticksLeftBehind(_ id: String, sheet: ChordSheet, way: ChordWay) -> Int {
        guard let song = chordSongs[id], let entryId = song.entryId, let done = songs[entryId]?.completedSteps, !done.isEmpty,
              let notes = song.notes else { return 0 }
        var copy = song
        guard copy.finish(sheet, way: way, now: song.changed), copy.entryId != entryId, let next = copy.notes else { return 0 }
        let mine = Set(notes.plan.steps.map(\.id)).intersection(done)
        let there = Set(next.plan.steps.map(\.id).filter { $0.hasPrefix("p.") || $0.hasPrefix("j.") })
        return mine.subtracting(there).count
    }

    /// The ticks each way of playing already has, for the song's page: finished steps of all its steps.
    public func ticks(_ song: ChordSong, way: ChordWay) -> (done: Int, steps: Int)? {
        var copy = song
        guard copy.finish(song.sheet, way: way, now: song.changed), let id = copy.entryId, let notes = copy.notes else { return nil }
        let steps = notes.plan.steps
        return (steps.filter { songs[id]?.completedSteps.contains($0.id) ?? false }.count, steps.count)
    }

    /// Takes the song out with every version's ticks.
    public mutating func deleteChordSong(_ id: String) {
        chordSongs[id] = nil
        let own = ChordSong.prefix(id)
        songs = songs.filter { !$0.key.hasPrefix(own) }
        easierStepsDone = easierStepsDone.filter { !$0.key.hasPrefix(own) }
        hardPartsDone = hardPartsDone.filter { !$0.key.hasPrefix(own) }
        hardPartsOffered = hardPartsOffered.filter { !$0.hasPrefix(own) }
        byHeart = byHeart.filter { !$0.key.hasPrefix(own) }
        teachMe = teachMe.filter { !$0.key.hasPrefix(own) }
        lead = lead.filter { !$0.key.hasPrefix(own) }
    }

    /// This backup as it goes back on an iPad that has `here`: songs made from chords come back with it, and none that is
    /// here is lost, as they were typed by hand. A song in both stays as the one changed last, and
    /// ticks the backup knows nothing about stay too.
    public func restored(over here: AppProgress) -> AppProgress {
        var out = self
        out.notedSpots = AppProgress.together(notedSpots, here.notedSpots)
        for (id, mine) in here.chordSongs {
            if let theirs = out.chordSongs[id], theirs.changed >= mine.changed || theirs == mine { continue }
            out.chordSongs[id] = mine
            let own = ChordSong.prefix(id)
            for (key, p) in here.songs where key.hasPrefix(own) && out.songs[key] == nil { out.songs[key] = p }
            for (key, p) in here.easierStepsDone where key.hasPrefix(own) && out.easierStepsDone[key] == nil { out.easierStepsDone[key] = p }
            for (key, p) in here.hardPartsDone where key.hasPrefix(own) && out.hardPartsDone[key] == nil { out.hardPartsDone[key] = p }
            for (key, p) in here.byHeart where key.hasPrefix(own) && out.byHeart[key] == nil { out.byHeart[key] = p }
            for (key, p) in here.teachMe where key.hasPrefix(own) && out.teachMe[key] == nil { out.teachMe[key] = p }
            for (key, p) in here.lead where key.hasPrefix(own) && out.lead[key] == nil { out.lead[key] = p }
            out.hardPartsOffered.formUnion(here.hardPartsOffered.filter { $0.hasPrefix(own) })
        }
        return out
    }
}

// MARK: A phrase that comes back

extension SongEntry {
    /// A run as practice of the phrase where it is taught: a chorus played at its third coming is the one chorus.
    /// Anything else, and any other song, is as it was.
    public func whereTaught(_ run: RunContext) -> RunContext {
        guard !twins.isEmpty, run.firstMeasure <= run.lastMeasure, let first = twins[run.firstMeasure],
              (run.firstMeasure...run.lastMeasure).allSatisfy({ twins[$0] == first + $0 - run.firstMeasure }) else { return run }
        var out = run
        out.firstMeasure = first
        out.lastMeasure = first + run.lastMeasure - run.firstMeasure
        return out
    }

    /// The bars that went wrong, as the bars where they are taught, each once.
    public func whereTaught(_ bars: [Int]) -> [Int] {
        guard !twins.isEmpty else { return bars }
        return bars.reduce(into: []) { out, bar in
            let own = twins[bar] ?? bar
            if !out.contains(own) { out.append(own) }
        }
    }
}
