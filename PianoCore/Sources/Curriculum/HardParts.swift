import Foundation
import MusicModel
import TheoryKit
import PracticeEngine
import Difficulty

/// "Learn the hard parts first" (owner's request, 14 December 2026): before a hard song, a short, optional set of
/// exercises that take what makes this piece hard (its hard chords and their changes, its hardest bars, a tricky
/// rhythm, a big hand jump) one at a time, each quick to master, and then join them back into their phrases.
///
/// Worked out from the notes only, once per song, off the main thread: nothing here runs per note. The picks are the
/// app's drafts, not a teacher's (docs/FINGERING.md, docs/TEACHER-AUDIT.md). Every exercise is played on the existing
/// practice screen: a stage either plays bars of the piece itself (`.piece`) or a tiny piece made from the piece's own
/// keys (`.drill`, from `HardParts.drillEntry`), with its hand, mode and speed set as "Practise bar N" sets them.
public struct HardPartStage: Hashable, Sendable, Identifiable {
    public enum Source: String, Hashable, Sendable { case piece, drill }
    public enum Kind: String, Hashable, Sendable { case play, tap }

    /// The part's id, "#", and the stage's short name. Saved when the stage is done.
    public var id: String
    public var title: String
    public var detail: String
    public var source: Source
    public var kind: Kind
    /// Measure indices in the source (the piece, or the drill), first and last inclusive.
    public var first: Int
    public var last: Int
    public var hand: HandSelection
    public var mode: PracticeMode
    public var tempoPercent: Int
    /// About how long it takes, in minutes, to get it right.
    public var minutes: Int
}

/// One key of a drill: its written pitch and finger.
public struct DrillKey: Hashable, Sendable {
    public var pitch: SpelledPitch
    public var finger: Int?
    public init(pitch: SpelledPitch, finger: Int?) { self.pitch = pitch; self.finger = finger }
}

public struct HardPart: Hashable, Sendable, Identifiable {
    public enum Kind: String, Hashable, Sendable, CaseIterable { case chord, jump, rhythm, passage, join }

    /// Made from what the part is, so a tick stays with it while the notes stay the same.
    public var id: String
    public var kind: Kind
    /// "A minor chord, right hand", "Bars 79–80", "Left hand jump", "Rhythm of bar 12", "Put it back together".
    public var title: String
    /// One plain sentence: why this is hard.
    public var why: String
    /// The hand the part is about (`.both` for passages and joining in two-hand pieces).
    public var hand: HandSelection
    /// Where it is in the piece: measure indices, first and last inclusive.
    public var first: Int
    public var last: Int
    /// A chord's keys low to high, or a jump's two places (the keys it leaves, then the keys it lands on), with each
    /// key's finger (nil where neither the score nor the app's chord rules give one). Empty for other kinds.
    public var keys: [[DrillKey]]
    /// The little piece a `.drill` stage plays: one strike per half note, two to a bar.
    public var drill: [[DrillKey]]
    public var stages: [HardPartStage]
    /// How much the part is needed, for choosing between parts (not shown): a chord's difficulty, a passage's score,
    /// how many times a jump like it comes, 1 for a rhythm the piece is built on (else 0), 0 for the joining.
    public var weight: Double

    public var minutes: Int { stages.reduce(0) { $0 + $1.minutes } }
}

public struct HardPartsPlan: Hashable, Sendable {
    public var songId: String
    /// In the order to practise: chords, jumps, rhythm, passages, and last the joining.
    public var parts: [HardPart]
    public var minutes: Int { parts.reduce(0) { $0 + $1.minutes } }
    public var stages: [HardPartStage] { parts.flatMap(\.stages) }
}

public enum HardParts {
    /// At most this many parts before the joining: a handful, not dozens. Fewer for the easiest songs.
    public static func maxParts(level: Int) -> Int { level <= 2 ? 2 : level <= 4 ? 4 : 5 }
    /// A chord is offered when its difficulty (worked out in `Facts.chords`) reaches this: higher for harder songs,
    /// whose players already know the plain three-note shapes.
    static func chordThreshold(level: Int) -> Double { 3 + 0.5 * Double(max(0, level - 3)) }
    /// A jump: the hand's middle moves at least this many semitones, and fast enough (`jumpSpeed`, semitones a second).
    static let jumpTravel = 12
    static let jumpSpeed = 14.0
    /// A rhythm is offered when its score (`RhythmCandidate.score`) reaches this.
    static let rhythmThreshold = 3.0
    /// A rhythm this tricky in one bar (or syncopation in a quarter of the bars), or a jump made this many times, is
    /// what the piece is built on: it comes before a second passage or chord.
    static let strongRhythm = 6.0
    static let patternJumps = 8
    /// A second hardest passage is offered when at least this share of the first's difficulty.
    static let secondPassageShare = 0.7

    // MARK: The plan

    /// The hard parts of a song, worked out from its notes. `familiarChords` are chord names (`ChordSpec.symbol`, or
    /// the keys' names when the app cannot name the chord) the player has already learned elsewhere: they are less
    /// likely to be picked. `handSize`: whose chord fingers the drills show, as the music does; the parts picked are the
    /// same for every hand.
    public static func plan(for song: SongEntry, familiarChords: Set<String> = [], handSize: HandSize = .average) -> HardPartsPlan {
        // A song made from chords is one pattern all through, and its steps already take its parts one at a time.
        if song.origin == .chords { return HardPartsPlan(songId: song.id, parts: []) }
        let facts = Facts(song: song, handSize: handSize)
        let cap = maxParts(level: song.hintLevel)

        let passages = facts.passages()
        let chords = facts.chords(familiar: familiarChords)
        let jump = facts.hardestJump()
        let rhythm = facts.trickiestRhythm()

        // Up to the cap, most needed first: the hardest passage, the hardest chord, a rhythm or jump the piece is built
        // on (syncopation all through, a stride left hand), the second passage and chord, then a one-off rhythm or jump.
        // Each kind is left out when the piece has nothing hard of it.
        var queue: [(priority: Double, part: HardPart)] = []
        for (i, p) in passages.enumerated() { queue.append((i == 0 ? 100 : 70, p)) }
        for (i, c) in chords.enumerated() { queue.append((i == 0 ? 90 : 60, c)) }
        if let r = rhythm { queue.append((r.weight >= 1 ? 85 : 50, r)) }
        // A jump that is the same move as a chord's change is practised there already.
        if let j = jump, !chords.prefix(2).contains(where: { $0.drill.contains(j.keys[0]) && $0.drill.contains(j.keys[1]) }) {
            queue.append((j.weight >= Double(HardParts.patternJumps) ? 80 : 45, j))
        }
        var picked = queue.sorted { $0.priority > $1.priority }.prefix(cap).map(\.part)

        let order: [HardPart.Kind] = [.chord, .jump, .rhythm, .passage]
        picked.sort { (order.firstIndex(of: $0.kind)!, $0.first, $0.id) < (order.firstIndex(of: $1.kind)!, $1.first, $1.id) }
        if let join = facts.join(after: picked) { picked.append(join) }
        return HardPartsPlan(songId: song.id, parts: picked)
    }

    /// The little piece a part's `.drill` stages play: its strikes as half notes, two to a bar, in the piece's key,
    /// in the part's hand, with the finger numbers the drawn hand follows. Nil for parts without a drill.
    public static func drillEntry(for part: HardPart, in song: SongEntry) -> SongEntry? {
        guard !part.drill.isEmpty else { return nil }
        return littlePiece(id: "hardparts-\(song.id)-\(drillSlug(part.id))", title: "\(song.title): \(part.title)", strikes: part.drill,
                           hand: part.hand == .left ? .left : .right, from: part.first, of: song)
    }

    /// Strikes as half notes, two to a bar, for one hand, in the key this bar of the song has.
    static func littlePiece(id: String, title: String, strikes: [[DrillKey]], hand: Hand, from first: Int, of song: SongEntry) -> SongEntry {
        let from = song.score.measures.indices.contains(first) ? song.score.measures[first] : song.score.measures.first
        let fifths = from?.keyFifths ?? 0, minor = from?.minor ?? false
        let bars = (strikes.count + 1) / 2
        var measures: [Measure] = []
        var notes: [ScoreNote] = []
        for b in 0..<bars {
            measures.append(Measure(index: b, number: "\(b + 1)", length: Rational(1, 1), time: TimeSignature(beats: 4, beatType: 4),
                                    keyFifths: fifths, minor: minor, tempoBPM: b == 0 ? 60 : nil))
        }
        for (i, strike) in strikes.enumerated() {
            for (k, key) in strike.enumerated() {
                notes.append(ScoreNote(id: "hp\(i).\(k)", measureIndex: i / 2, staff: hand == .left ? 2 : 1, voice: 1, pitch: key.pitch,
                                       onset: i % 2 == 0 ? .zero : Rational(1, 2), duration: Rational(1, 2), hand: hand, finger: key.finger))
            }
        }
        let score = Score(title: title, measures: measures, notes: notes)
        var entry = SongEntry(id: id, origin: .bundled, level: 1, score: score,
                              intent: MusicalIntent(melody: MusicalIntent.Melody.none, touch: .legato, dynamics: .even))
        // No chord names over a drill: the part's title names the chord, and two names a bar crowd each other.
        entry.chordNames = []
        entry.displayXMLWithChords = entry.displayXML
        return entry
    }

    static func drillSlug(_ id: String) -> String {
        String(id.map { $0.isLetter || $0.isNumber ? $0 : "-" })
    }

    // MARK: Done

    /// The slowest speed, in percent, at which a pass still ticks an in-time step ("done at 50%"); below it a run is
    /// practice only. The owner chose full speed with the option to go slower (14 December 2026).
    public static let slowestTick = 50

    /// Whether a graded run completes a stage, as a learning step's task is completed (docs/GRADING.md, "Task credit"
    /// and "Learn the hard parts first"): a pass of exactly its bars, hand and mode, played on the piece or on the
    /// part's drill as the stage says (`spec.songId` is the id of what was played). In time, at the stage's speed or
    /// faster it is `.full`; slower, down to `slowestTick`, it is `.slower` at the speed played. Nil otherwise.
    public static func credit(_ stage: HardPartStage, part: HardPart, song: SongEntry, report: AttemptReport, spec: AttemptSpec) -> HardPartCredit? {
        guard stage.kind == .play, report.result == .pass else { return nil }
        let expected = stage.source == .piece ? song.id : "hardparts-\(song.id)-\(drillSlug(part.id))"
        guard spec.songId == expected, spec.firstMeasure == stage.first, spec.lastMeasure == stage.last,
              spec.hand == stage.hand, spec.mode == stage.mode else { return nil }
        return stage.mode == .wait ? .full : speedCredit(stage, tempoPercent: spec.tempoPercent)
    }

    /// A rhythm tap completes its stage when it passes, at the speed it was tapped (the tap screen is opened on the
    /// stage's bars and hand).
    public static func creditTap(_ stage: HardPartStage, report: AttemptReport, tempoPercent: Int) -> HardPartCredit? {
        guard stage.kind == .tap, report.result == .pass else { return nil }
        return speedCredit(stage, tempoPercent: tempoPercent)
    }

    static func speedCredit(_ stage: HardPartStage, tempoPercent: Int) -> HardPartCredit? {
        if tempoPercent >= stage.tempoPercent { return .full }
        return tempoPercent >= slowestTick ? .slower(percent: tempoPercent) : nil
    }

    /// What is saved for a stage: its id when done at its speed, "id@80" when done slower at 80%.
    public static func savedId(_ stage: HardPartStage, _ credit: HardPartCredit) -> String {
        switch credit {
        case .full: return stage.id
        case .slower(let percent): return "\(stage.id)@\(percent)"
        }
    }

    /// How a stage is done, from what is saved: at its speed, or the fastest slower speed it passed at; nil when not.
    public static func stageCredit(_ stage: HardPartStage, done: Set<String>) -> HardPartCredit? {
        if done.contains(stage.id) { return .full }
        let prefix = stage.id + "@"
        let speeds = done.filter { $0.hasPrefix(prefix) }.compactMap { Int($0.dropFirst(prefix.count)) }
        return speeds.max().map { .slower(percent: $0) }
    }

    /// How a part is done: every stage done, `.full` when all at their speed, otherwise `.slower` at the slowest of
    /// them ("done at 80%"). Nil while a stage is not done.
    public static func partCredit(_ part: HardPart, done: Set<String>) -> HardPartCredit? {
        var slowest: Int?
        for stage in part.stages {
            switch stageCredit(stage, done: done) {
            case nil: return nil
            case .full: continue
            case .slower(let p)?: slowest = min(slowest ?? p, p)
            }
        }
        return slowest.map { .slower(percent: $0) } ?? .full
    }

    /// A part is done (ticked) when every one of its stages is, at its speed or slower.
    public static func isDone(_ part: HardPart, done: Set<String>) -> Bool { partCredit(part, done: done) != nil }

    /// The first stage not done yet, or nil when the part is done.
    public static func nextStage(_ part: HardPart, done: Set<String>) -> HardPartStage? {
        part.stages.first { stageCredit($0, done: done) == nil }
    }

    // MARK: When to offer it

    /// The level the player is at: the hardest song with a finished step, otherwise the placement's starting level,
    /// otherwise 1.
    public static func playerLevel(progress: AppProgress, songs: [SongEntry]) -> Int {
        let played = songs.filter { $0.origin != .chords && !(progress.songs[$0.id]?.completedSteps.isEmpty ?? true) }.map(\.level).max()
        return played ?? progress.placement?.startLevel ?? 1
    }

    /// Offered once before starting a song (besides the song page, where it is always there): when the song is above
    /// the player's level, none of its steps is done yet, its hard parts are not all done, and it has not been offered
    /// for this song before, whatever the answer was (`AppProgress.markHardPartsOffered`).
    public static func offerBeforeStarting(_ song: SongEntry, plan: HardPartsPlan, progress: AppProgress, songs: [SongEntry]) -> Bool {
        guard !plan.parts.isEmpty, !progress.hardPartsOffered.contains(song.id),
              progress.songs[song.id]?.completedSteps.isEmpty ?? true else { return false }
        let done = progress.hardPartsDone[song.id] ?? []
        guard !plan.parts.allSatisfy({ isDone($0, done: done) }) else { return false }
        return song.level > playerLevel(progress: progress, songs: songs)
    }

    /// Chords the player has learned in other songs' hard parts: every stage of a chord part done.
    public static func familiarChords(progress: AppProgress, except songId: String) -> Set<String> {
        var stagesByPart: [String: Set<String>] = [:]
        for (song, ids) in progress.hardPartsDone where song != songId {
            for id in ids {
                guard let hash = id.firstIndex(of: "#") else { continue }
                // "hold" or "hold@80": done at its speed or slower, the chord is learned either way.
                let stage = id[id.index(after: hash)...].split(separator: "@").first.map(String.init) ?? ""
                stagesByPart[song + "@" + id[..<hash], default: []].insert(stage)
            }
        }
        var out: Set<String> = []
        for (key, stages) in stagesByPart {
            let part = key.split(separator: "@", maxSplits: 1).last.map(String.init) ?? ""
            let fields = part.split(separator: "|").map(String.init)
            guard fields.count >= 3, fields[0] == "chord", Set(chordStageNames).isSubset(of: stages) else { continue }
            out.insert(fields[2])
        }
        return out
    }

    static let chordStageNames = ["hold", "change", "music"]

    /// "bar 9" or "bars 9–10", as printed.
    public static func barsText(_ first: Int, _ last: Int, in score: Score) -> String {
        let a = score.measures[first].number, b = score.measures[last].number
        return first == last ? "bar \(a)" : "bars \(a)–\(b)"
    }
}

/// How a hard part's step (or the whole part) was done.
public enum HardPartCredit: Hashable, Sendable {
    /// At the step's speed or faster.
    case full
    /// Slower than the step asks, at this speed (the owner's "option to go slower"): ticked, and said as "done at 80%".
    case slower(percent: Int)
}

extension AppProgress {
    /// Ticks a stage of a song's hard parts, keeping the best: a pass at its speed replaces a slower one, a slower one
    /// never replaces it, and of two slower ones the faster is kept. Returns true when this changed what is saved.
    /// Kept apart from the song's own steps: it never changes them, nor a grade, review, skill or the practice log.
    @discardableResult
    public mutating func markHardPartStage(songId: String, stage: HardPartStage, credit: HardPartCredit) -> Bool {
        var done = hardPartsDone[songId] ?? []
        let before = HardParts.stageCredit(stage, done: done)
        switch (before, credit) {
        case (.full?, _): return false
        case (.slower(let old)?, .slower(let new)) where new <= old: return false
        default: break
        }
        done = done.filter { !$0.hasPrefix(stage.id + "@") }
        done.insert(HardParts.savedId(stage, credit))
        hardPartsDone[songId] = done
        return true
    }

    /// The song's hard parts were offered before starting it (taken or skipped): not offered again.
    public mutating func markHardPartsOffered(songId: String) {
        hardPartsOffered.insert(songId)
    }
}

// MARK: - The analysis

/// Notes one hand strikes together, first time through.
private struct Strike {
    let measure: Int
    let onset: Rational
    let seconds: Double
    let hand: Hand
    let notes: [ScoreNote]       // low to high, one per key
    var midis: [Int] { notes.map(\.midi) }
    var low: Int { notes.first!.midi }
    var high: Int { notes.last!.midi }
    var centre: Double { Double(low + high) / 2 }
}

private struct Facts {
    let song: SongEntry
    let score: Score
    let strikes: [Strike]
    /// Note id → finger, as the music shows it at this hand size: the score's, or the app's chord fingers.
    let fingers: [String: Int]
    /// Per measure: how many times the thumb passes under or a finger crosses over, as the hand-position hints say it
    /// (each written note counted once, however often it is repeated).
    let passes: [Int: Int]
    let thumbUnders: [Int: Int]

    init(song: SongEntry, handSize: HandSize) {
        self.song = song
        self.score = song.score
        let suggested = ChordFingers.suggested(for: song.score)
        var fingers = handSize == .average ? suggested : ChordFingers.suggested(for: song.score, size: handSize)
        for n in song.score.notes { if let f = n.finger { fingers[n.id] = f } }
        self.fingers = fingers
        // Where each measure starts, in seconds at the written tempo, in score order.
        var start: [Int: Double] = [:], perWhole: [Int: Double] = [:]
        var t = 0.0
        for m in score.measures {
            let w = 240.0 / Double(max(score.tempo(atMeasure: m.index), 1))
            start[m.index] = t; perWhole[m.index] = w
            t += m.length.doubleValue * w
        }
        var groups: [String: [ScoreNote]] = [:]
        var order: [String] = []
        for n in score.notes where n.isAttack {
            let key = "\(n.measureIndex)|\(n.onset)|\(n.hand.rawValue)"
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(n)
        }
        strikes = order.map { key -> Strike in
            let ns = groups[key]!
            var byKey: [Int: ScoreNote] = [:]
            for n in ns where byKey[n.midi] == nil { byKey[n.midi] = n }
            let n0 = ns[0]
            let secs = (start[n0.measureIndex] ?? 0) + n0.onset.doubleValue * (perWhole[n0.measureIndex] ?? 3)
            return Strike(measure: n0.measureIndex, onset: n0.onset, seconds: secs, hand: n0.hand, notes: byKey.keys.sorted().map { byKey[$0]! })
        }.sorted { ($0.seconds, $0.hand == .left ? 0 : 1) < ($1.seconds, $1.hand == .left ? 0 : 1) }
        let attacks = score.timeline(passage: score.wholePassage).attacks
        let measureOf = Dictionary(attacks.map { ($0.id, ($0.noteId, $0.measureIndex)) }, uniquingKeysWith: { a, _ in a })
        var seenNotes: Set<String> = [], counted: [Int: Int] = [:], unders: [Int: Int] = [:]
        for place in HandPlaces(attacks: attacks, level: song.hintLevel, chordNumbers: suggested).all {
            switch place.change {
            case .thumbUnder, .crossOver:
                guard let (note, m) = measureOf[place.attackId], !seenNotes.contains(note) else { continue }
                seenNotes.insert(note)
                counted[m, default: 0] += 1
                if case .thumbUnder = place.change { unders[m, default: 0] += 1 }
            default: continue
            }
        }
        passes = counted
        thumbUnders = unders
    }

    // MARK: Words

    func handWord(_ h: Hand) -> String { h == .right ? "right hand" : "left hand" }
    func selection(_ h: Hand) -> HandSelection { h == .right ? .right : .left }
    func bars(_ a: Int, _ b: Int) -> String { HardParts.barsText(a, b, in: score) }
    func names(_ notes: [ScoreNote]) -> String { notes.map(\.pitch.name).joined(separator: " ") }
    /// A strike's keys with their fingers, as the music shows them: the score's, or the app's chord fingers.
    func keys(_ s: Strike) -> [DrillKey] {
        s.notes.map { DrillKey(pitch: $0.pitch, finger: fingers[$0.id]) }
    }
    /// A strike in words: "D", "the octave D", "D and F", "the chord B♭ D F".
    func what(_ s: Strike) -> String {
        switch s.notes.count {
        case 1: return s.notes[0].pitch.name
        case 2 where s.notes[0].pitch.name == s.notes[1].pitch.name: return "the octave \(s.notes[0].pitch.name)"
        case 2: return "\(s.notes[0].pitch.name) and \(s.notes[1].pitch.name)"
        default: return "the chord \(names(s.notes))"
        }
    }
    static let counts = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
    func count(_ n: Int) -> String { n < Self.counts.count ? Self.counts[n] : "\(n)" }
    func times(_ n: Int) -> String { n == 1 ? "once" : n == 2 ? "twice" : "\(n) times" }

    /// How far apart, in words: "6 keys", "an octave", "more than an octave", "2 octaves".
    func distance(_ semitones: Int) -> String {
        switch semitones {
        case ..<12: return "\(semitones) keys"
        case 12: return "an octave"
        case 13...20: return "more than an octave"
        case 21...26: return "2 octaves"
        default: return "more than 2 octaves"
        }
    }

    /// A gap between two onsets, as a note length: "an eighth note".
    func noteValue(_ r: Rational) -> String? {
        switch (r.n, r.d) {
        case (1, 32): return "a thirty-second note"
        case (1, 16): return "a sixteenth note"
        case (1, 8): return "an eighth note"
        case (3, 16): return "a dotted eighth note"
        case (1, 4): return "a quarter note"
        case (3, 8): return "a dotted quarter note"
        case (1, 2): return "a half note"
        default: return nil
        }
    }

    /// Bars `a...b` with the hands that play there (both when both do).
    func handsIn(_ a: Int, _ b: Int) -> HandSelection {
        let hands = Set(strikes.filter { (a...b).contains($0.measure) }.map(\.hand))
        return hands.count == 1 ? selection(hands.first!) : .both
    }

    /// The notes of bars `a...b`, as written, for telling a repeat of the same music from new music.
    func signature(_ a: Int, _ b: Int) -> String {
        strikes.filter { (a...b).contains($0.measure) }
            .map { "\($0.measure - a)/\($0.onset)/\($0.hand.rawValue)/\($0.midis)" }.joined(separator: ",")
    }

    func stage(_ partId: String, _ name: String, _ title: String, _ detail: String, _ source: HardPartStage.Source,
               _ kind: HardPartStage.Kind = .play, first: Int, last: Int, hand: HandSelection, mode: PracticeMode,
               tempo: Int = 100, minutes: Int = 1) -> HardPartStage {
        HardPartStage(id: "\(partId)#\(name)", title: title, detail: detail, source: source, kind: kind, first: first, last: last,
                      hand: hand, mode: mode, tempoPercent: mode == .wait ? 100 : tempo, minutes: minutes)
    }

    // MARK: Hard chords

    func chords(familiar: Set<String>) -> [HardPart] {
        struct Candidate { var strikes: [Strike]; var name: String; var symbol: String; var weight: Double; var why: String }
        var byShape: [String: [Strike]] = [:]
        var order: [String] = []
        // Three keys or more, or two keys an octave or more apart: a shape the hand has to make.
        for s in strikes where s.notes.count >= 3 || (s.notes.count == 2 && s.high - s.low >= 12) {
            let key = "\(s.hand.rawValue)|\(s.midis)"
            if byShape[key] == nil { order.append(key) }
            byShape[key, default: []].append(s)
        }
        var candidates: [Candidate] = []
        for key in order {
            let all = byShape[key]!, s = all[0]
            var spellings: [Int: NoteName] = [:]
            for n in s.notes { spellings[n.pitch.pitchClass] = NoteName(n.pitch.step, n.pitch.alter) }
            let spec = ChordFinder.identify(pitchClasses: Set(s.midis.map { $0 % 12 }), bassPitchClass: s.notes[0].pitch.pitchClass, spellings: spellings)
            // A chord the app cannot name is kept when it is an octave (with notes inside), or three different notes
            // with no two a step apart (a chord with a note left out, as jazz voicings do); notes a step apart come
            // from voices moving, not a chord shape to hold.
            if spec == nil {
                let octave = s.high - s.low == 12 && s.notes.first!.pitch.name == s.notes.last!.pitch.name
                let stepApart = zip(s.midis, s.midis.dropFirst()).contains { $1 - $0 <= 2 }
                guard octave || (Set(s.midis.map { $0 % 12 }).count >= 3 && !stepApart) else { continue }
            }
            // A chord the app cannot name is known by its shape: the distances from its lowest key.
            let symbol = spec?.symbol ?? "shape " + s.midis.map { String($0 - s.low) }.joined(separator: "-")
            let span = s.high - s.low
            let blacks = s.midis.filter { [1, 3, 6, 8, 10].contains($0 % 12) }.count
            // A shape the app's chord rules cannot finger, or wider than a ninth, is usually rolled or shared
            // between the hands: not one to hold as a chord.
            guard span <= 14, s.notes.allSatisfy({ $0.finger != nil }) || HandShape.suggestedChordFingers(s.midis, hand: s.hand) != nil else { continue }
            var weight = 0.0
            var said: [String] = []
            if s.notes.count >= 4 { weight += 1.5; said.append("\(count(s.notes.count)) notes at once") }
            if blacks > 0 { weight += 0.8 * Double(blacks); said.append(blacks == 1 ? "one black key" : "\(count(blacks)) black keys") }
            if span >= 12 { weight += 1.5 + 0.6 * Double(span - 12); said.append(span == 12 ? "the hand stretches a whole octave" : "the hand stretches wider than an octave") }
            else if span >= 10 { weight += 1; said.append("a wide stretch") }
            if let spec, spec.inversion > 0 { weight += 1; said.append("the root is not at the bottom (\(spec.inversionName))") }
            if let spec, spec.quality != .major && spec.quality != .minor { weight += 1 }
            if spec == nil { weight += 0.5 }
            if !familiar.contains(symbol) { weight += 1 }
            if all.count >= 8 { weight += 1 } else if all.count >= 3 { weight += 0.5 }
            guard weight >= HardParts.chordThreshold(level: song.hintLevel), !said.isEmpty else { continue }
            var why = said.count == 1 ? said[0] : said.dropLast().joined(separator: ", ") + (said.count > 2 ? ", and " : " and ") + said.last!
            why = why.prefix(1).uppercased() + why.dropFirst()
            if all.count >= 3 { why += "; it comes \(times(all.count)) in the piece" }
            let octave = s.notes.count >= 2 && s.notes.first!.pitch.name == s.notes.last!.pitch.name && s.high - s.low == 12
            let name = spec.map { "\($0.rootName) \($0.quality.title) chord" }
                ?? (octave ? (s.notes.count == 2 ? "Octave \(s.notes[0].pitch.name)" : "Octave \(s.notes[0].pitch.name) with \(names(Array(s.notes.dropFirst().dropLast())))")
                           : "Chord \(names(s.notes))")
            candidates.append(Candidate(strikes: all, name: name, symbol: symbol, weight: weight, why: why + "."))
        }
        // The hardest first; one voicing per chord name.
        candidates.sort { ($0.weight, -$0.strikes[0].seconds) > ($1.weight, -$1.strikes[0].seconds) }
        var seen: Set<String> = []
        var out: [HardPart] = []
        for c in candidates where !seen.contains(c.symbol) {
            seen.insert(c.symbol)
            out.append(chordPart(c.strikes, name: c.name, symbol: c.symbol, why: c.why, weight: c.weight))
            if out.count == 2 { break }
        }
        return out
    }

    /// The chord's hardest change in the piece: where the hand comes from or goes to with the most keys moving and
    /// the farthest to travel. Its bars are the ones played "In the music".
    private func chordPart(_ all: [Strike], name: String, symbol: String, why: String, weight: Double) -> HardPart {
        let hand = all[0].hand
        let line = strikes.filter { $0.hand == hand }
        func cost(_ a: Strike, _ b: Strike) -> Double {
            Double(Set(a.midis).symmetricDifference(b.midis).count) + abs(a.centre - b.centre) / 2
        }
        var changes: [(at: Strike, other: Strike, before: Bool, cost: Double)] = []
        for s in all {
            guard let i = line.firstIndex(where: { $0.seconds == s.seconds }) else { continue }
            let before = line[..<i].last { $0.midis != s.midis }
            let after = line[(i + 1)...].first { $0.midis != s.midis }
            for (o, isBefore) in [(before, true), (after, false)] {
                guard let o, abs(o.measure - s.measure) <= 1 else { continue }
                changes.append((s, o, isBefore, cost(s, o)))
            }
        }
        // The first change in the piece that is nearly as hard as the hardest: met early, and worth the practice.
        let hardest = changes.map(\.cost).max() ?? 0
        let best = changes.first { $0.cost >= hardest * 0.8 }
        let at = best?.at ?? all[0]
        let id = "chord|\(hand == .right ? "R" : "L")|\(symbol)|\(at.midis.map(String.init).joined(separator: "."))"
        let chordKeys = keys(at)
        let fingerText = chordKeys.allSatisfy { $0.finger != nil } ? ", fingers \(chordKeys.map { String($0.finger!) }.joined(separator: " "))" : ""
        var drill = Array(repeating: chordKeys, count: 4)
        var changeDetail = "Play the chord 4 times, lifting the hand in between."
        let first = min(at.measure, best?.other.measure ?? at.measure), last = max(at.measure, best?.other.measure ?? at.measure)
        if let b = best {
            let other = keys(b.other)
            drill += b.before ? [other, chordKeys, other, chordKeys] : [chordKeys, other, chordKeys, other]
            // "G C E", "the octave G", "G and B" or "G": the chord is already named, so no "the chord" here.
            let otherName = b.other.notes.count >= 3 ? names(b.other.notes) : what(b.other)
            changeDetail = b.before ? "From \(otherName) into this chord and back, as in \(bars(first, last)), until the hand finds it at once."
                                    : "From this chord to \(otherName) and back, as in \(bars(first, last)), until the hand finds it at once."
        }
        let sel = selection(hand)
        var stages = [
            stage(id, "hold", "Find it and hold it", "Play \(names(at.notes))\(fingerText). Hold it, let go, play it again.", .drill,
                  first: 0, last: 1, hand: sel, mode: .wait),
        ]
        if best != nil {
            stages.append(stage(id, "change", "Change chords", changeDetail, .drill, first: 2, last: 3, hand: sel, mode: .wait))
        }
        stages.append(stage(id, "music", "In the music", "\(bars(first, last).prefix(1).uppercased() + bars(first, last).dropFirst()), \(handWord(hand)) alone, in time at full speed.",
                            .piece, first: first, last: last, hand: sel, mode: .rhythm, tempo: 100))
        return HardPart(id: id, kind: .chord, title: "\(name), \(handWord(hand))", why: why, hand: sel, first: first, last: last,
                        keys: [chordKeys], drill: best == nil ? Array(drill.prefix(4)) : drill, stages: stages, weight: weight)
    }

    // MARK: Hand jumps

    func hardestJump() -> HardPart? {
        struct Jump { var from: Strike; var to: Strike; var travel: Int; var speed: Double }
        var jumps: [Jump] = []
        for hand in [Hand.left, .right] {
            let line = strikes.filter { $0.hand == hand }
            for (a, b) in zip(line, line.dropFirst()) where b.measure - a.measure <= 1 {
                let travel = Int(abs(b.centre - a.centre).rounded())
                let gap = max(b.seconds - a.seconds, 0.12)
                // Both places within an octave can be reached by stretching (5 to 1), without moving the hand.
                guard travel >= HardParts.jumpTravel, max(a.high, b.high) - min(a.low, b.low) > 12 else { continue }
                let speed = Double(travel) / gap
                guard speed >= HardParts.jumpSpeed else { continue }
                jumps.append(Jump(from: a, to: b, travel: travel, speed: speed))
            }
        }
        jumps.sort { ($0.from.seconds, $0.from.hand == .left ? 0 : 1) < ($1.from.seconds, $1.from.hand == .left ? 0 : 1) }
        // The first jump nearly as quick as the quickest: met early in the piece.
        guard let fastest = jumps.map(\.speed).max(), let j = jumps.first(where: { $0.speed >= fastest * 0.8 }) else { return nil }
        let hand = j.from.hand, sel = selection(hand)
        // Jumps of the same hand, as far, come back: a pattern (a stride left hand).
        let alike = jumps.filter { $0.from.hand == hand && abs($0.travel - j.travel) <= 7 }.count
        let up = j.to.centre > j.from.centre
        let gap = noteValue(j.to.onset - j.from.onset + (j.to.measure > j.from.measure ? score.measures[j.from.measure].length : .zero))
        var why = "The \(handWord(hand)) leaps \(up ? "up" : "down") \(distance(j.travel)), from \(what(j.from)) to \(what(j.to))"
        why += gap.map { ", in \($0)" } ?? ", with no time to look"
        why += alike >= 20 ? ", and does it again and again, all through the piece." : alike >= 4 ? ", and does it \(times(alike)) in the piece." : "."
        let first = j.from.measure, last = j.to.measure
        let id = "jump|\(hand == .right ? "R" : "L")|\(j.from.midis.map(String.init).joined(separator: "."))>\(j.to.midis.map(String.init).joined(separator: "."))|m\(first)"
        let a = keys(j.from), b = keys(j.to)
        let stages = [
            stage(id, "land", "Land it", "Jump from \(what(j.from)) to \(what(j.to)) and back, 4 times. Look at where you land; then try it with your eyes on the music.",
                  .drill, first: 0, last: 3, hand: sel, mode: .wait),
            stage(id, "slow", "In the music, slowly", "\(bars(first, last).prefix(1).uppercased() + bars(first, last).dropFirst()), \(handWord(hand)) alone, in time at 60% speed.",
                  .piece, first: first, last: last, hand: sel, mode: .rhythm, tempo: 60),
            stage(id, "fast", "Full speed", "The same bars at full speed.", .piece, first: first, last: last, hand: sel, mode: .rhythm, tempo: 100),
        ]
        return HardPart(id: id, kind: .jump, title: "\(handWord(hand).prefix(1).uppercased() + handWord(hand).dropFirst()) jump, \(bars(first, last))",
                        why: why, hand: sel, first: first, last: last, keys: [a, b], drill: [a, b, a, b, a, b, a, b], stages: stages,
                        weight: Double(alike))
    }

    // MARK: Tricky rhythm

    func trickiestRhythm() -> HardPart? {
        var found: [(measure: Int, hand: Hand, score: Double, why: String)] = []
        var seen: Set<String> = []
        var syncopatedBars = 0, countedBars = 0
        for m in score.measures where !m.isPickup {
            countedBars += 1
            let sig = signature(m.index, m.index)
            let repeated = seen.contains(sig)
            seen.insert(sig)
            var barHasSync = false
            defer { if barHasSync { syncopatedBars += 1 } }
            let beat = m.time.beatLength
            let compound = m.time.beatLength == Rational(3, 8)
            for hand in [Hand.right, .left] {
                let mine = score.notes.filter { $0.measureIndex == m.index && $0.hand == hand && !$0.isGrace }
                // One per moment struck (the longest note of a chord), so a chord counts once.
                var byOnset: [Rational: ScoreNote] = [:]
                for n in mine where n.isAttack {
                    if let o = byOnset[n.onset], o.duration >= n.duration { continue }
                    byOnset[n.onset] = n
                }
                let attacks = byOnset.keys.sorted().map { byOnset[$0]! }
                guard attacks.count >= 2 else { continue }
                let onsets = Set(attacks.map(\.onset))
                // How strong a point of the bar is: a beat 3, half a beat (a third in compound time) 2, a quarter of
                // a beat (a sixth) 1, anything finer 0.
                let parts = compound ? (3, 6) : (2, 4)
                func strength(_ r: Rational) -> Int {
                    let q = r / beat
                    if q.d == 1 { return 3 }
                    if (q * Rational(parts.0, 1)).d == 1 { return 2 }
                    if (q * Rational(parts.1, 1)).d == 1 { return 1 }
                    return 0
                }
                /// The first point after `r` at least as strong as `level`.
                func next(after r: Rational, level: Int) -> Rational {
                    let unit = beat * Rational(1, level >= 3 ? 1 : level == 2 ? parts.0 : parts.1)
                    let k = r / unit
                    return Rational(k.n / k.d + 1, 1) * unit
                }
                // Syncopation: a note starts on a weak point and sounds on through a stronger one (held or tied over
                // it), as an off-beat note held over the beat, or the short–long–short of a ragtime figure.
                var sync = 0, afterRest = 0, tuplets = 0, dotted = 0
                for n in attacks {
                    let here = strength(n.onset)
                    guard (1...2).contains(here) else { continue }
                    let end = n.onset + n.duration
                    if ((here + 1)...3).contains(where: { level in let p = next(after: n.onset, level: level); return p < end || (n.tie == .start && p == end) }) {
                        sync += 1
                    }
                    // Nothing struck or held on the beat before it: it comes in after a rest.
                    let k = n.onset / beat
                    let beatBefore = Rational(k.n / k.d, 1) * beat
                    if !onsets.contains(beatBefore) && !mine.contains(where: { $0.onset < beatBefore && $0.onset + $0.duration > beatBefore }) {
                        afterRest += 1
                    }
                }
                if sync > 0 { barHasSync = true }
                if repeated { continue }
                if !compound {
                    // Triplets are tricky next to ordinary notes, in this hand or against the other hand's notes that
                    // fall between them (two against three); a steady run of triplets is just fast notes.
                    let three = attacks.filter { $0.duration.d % 3 == 0 }
                    if let unit = three.map(\.duration).min() {
                        let plain = attacks.contains { $0.duration.d % 3 != 0 && $0.duration < beat }
                        let other = score.notes.filter { $0.measureIndex == m.index && $0.hand != hand && $0.isAttack }
                        let against = other.contains { o in (o.onset / unit).d != 1 && !onsets.contains(o.onset) }
                        if plain || against { tuplets = three.count }
                    }
                    dotted = attacks.filter { $0.duration == Rational(3, 16) || $0.duration == Rational(3, 32) }.count
                }
                let s = 2.0 * Double(sync) + 1.0 * Double(min(tuplets, 6)) / 1.5 + 1.0 * Double(dotted) + 0.5 * Double(afterRest)
                guard s >= HardParts.rhythmThreshold else { continue }
                var said: [(Double, String)] = []
                if sync > 0 { said.append((2.0 * Double(sync), "notes start between the beats and carry over them (syncopation)")) }
                if tuplets > 0 { said.append((Double(min(tuplets, 6)) / 1.5, "triplets: three notes in the time of two")) }
                if dotted > 0 { said.append((Double(dotted), "a dotted rhythm, long–short, kept crisp")) }
                if afterRest > 0 { said.append((0.5 * Double(afterRest), "notes come in just after the beat, after a rest")) }
                let top = said.sorted { $0.0 > $1.0 }.prefix(2).map(\.1)
                var why = top.joined(separator: ", and ")
                why = why.prefix(1).uppercased() + why.dropFirst() + "."
                found.append((m.index, hand, s, why))
            }
        }
        // Syncopation in a quarter of the bars or more: the piece is built on it (a rag), and the part says so.
        let builtOn = countedBars > 0 && Double(syncopatedBars) >= Double(countedBars) * 0.25
        // The first bar nearly as tricky as the trickiest, met early in the piece so tapping it helps at once; in a
        // piece full of syncopation, the first bar that is typical of it.
        guard let top = found.map(\.score).max(), let b = found.first(where: { $0.score >= top * (builtOn ? 0.5 : 0.75) }) else { return nil }
        let why = builtOn ? String(b.why.dropLast()) + "; the whole piece is full of it." : b.why
        let sel = selection(b.hand)
        let id = "rhythm|\(b.hand == .right ? "R" : "L")|m\(b.measure)"
        let where_ = bars(b.measure, b.measure)
        let stages = [
            stage(id, "tap", "Tap it", "Tap the \(handWord(b.hand))'s rhythm of \(where_) on any key, with the beat, at 70% speed.", .piece, .tap,
                  first: b.measure, last: b.measure, hand: sel, mode: .rhythm, tempo: 70),
            stage(id, "play", "Play it", "Now the notes: \(where_), \(handWord(b.hand)) alone, in time at full speed.", .piece,
                  first: b.measure, last: b.measure, hand: sel, mode: .rhythm, tempo: 100),
        ]
        return HardPart(id: id, kind: .rhythm, title: "The rhythm of \(where_)", why: why, hand: sel, first: b.measure, last: b.measure,
                        keys: [], drill: [], stages: stages, weight: builtOn || b.score >= HardParts.strongRhythm ? 1 : 0)
    }

    // MARK: Hardest passages

    /// The index of the phrase (as the song's steps divide it) that holds a measure.
    func phraseOf(_ measure: Int) -> Int? { song.phrases.firstIndex { $0.contains(measure) } }

    func passages() -> [HardPart] {
        // The difficulty score of the bars, plus the thumb passing under or fingers crossing over, which it does not
        // count: 3 points each, up to four.
        func withPasses(_ w: DifficultyAnalyzer.Window) -> DifficultyAnalyzer.Window {
            var w = w
            w.total += 3 * Double(min(w.measures.reduce(0) { $0 + (passes[$1] ?? 0) }, 4))
            return w
        }
        let pairs = DifficultyAnalyzer.windows(score, length: 2).map(withPasses)
            .sorted { ($0.total, -$0.measures.lowerBound) > ($1.total, -$1.measures.lowerBound) }
        let singles = Dictionary(DifficultyAnalyzer.windows(score, length: 1).map { ($0.measures.lowerBound, withPasses($0)) }, uniquingKeysWith: { a, _ in a })
        if pairs.isEmpty, let only = singles.values.max(by: { $0.total < $1.total }), only.total > 0 { return [passagePart(only)] }
        var chosen: [DifficultyAnalyzer.Window] = []
        var sigs: Set<String> = []   // each chosen bar's music, to leave out a repeat of it
        for w in pairs where w.total > 0 {
            guard !chosen.contains(where: { $0.measures.overlaps(w.measures) }) else { continue }
            // The second from another phrase, so the two are not one spot practised twice.
            let phrasesHere = Set(w.measures.compactMap(phraseOf))
            guard !chosen.contains(where: { !phrasesHere.isDisjoint(with: $0.measures.compactMap(phraseOf)) }) else { continue }
            let barSigs = Set(w.measures.map { signature($0, $0) })
            guard sigs.isDisjoint(with: barSigs) else { continue }
            if let first = chosen.first, w.total < first.total * HardParts.secondPassageShare { break }
            sigs.formUnion(barSigs)
            // One bar alone when the difficulty is in it: harder alone than the two together by a sixth or more.
            let a = singles[w.measures.lowerBound], b = singles[w.measures.upperBound]
            let hardest = [a, b].compactMap { $0 }.max { ($0.total, -$0.measures.lowerBound) < ($1.total, -$1.measures.lowerBound) }
            chosen.append(hardest.map { $0.total >= w.total * 7 / 6 ? $0 : w } ?? w)
            if chosen.count == 2 { break }
        }
        return chosen.map(passagePart)
    }

    private func passagePart(_ w: DifficultyAnalyzer.Window) -> HardPart {
        let first = w.measures.lowerBound, last = w.measures.upperBound
        let here = strikes.filter { (first...last).contains($0.measure) }
        let hands = handsIn(first, last)
        func busiest() -> Hand {
            let r = here.filter { $0.hand == .right }.count, l = here.filter { $0.hand == .left }.count
            return r >= l ? .right : .left
        }
        let passCount = (first...last).reduce(0) { $0 + (passes[$1] ?? 0) }
        var said: [(Double, String)] = []
        for (key, part) in w.contributions where part > 1 {
            let raw = w.raw[key] ?? 0
            switch key {
            case "density": if raw >= 4 { said.append((part, "fast notes, up to \(Int(raw.rounded())) a second in the \(handWord(busiest()))")) }
            case "leaps":
                let biggest = here.indices.dropFirst().compactMap { i -> (Int, Hand)? in
                    let b = here[i]
                    guard let a = here[..<i].last(where: { $0.hand == b.hand }) else { return nil }
                    return (Int(abs(b.centre - a.centre).rounded()), b.hand)
                }.max { $0.0 < $1.0 }
                if let (d, h) = biggest, d > 12 { said.append((part, "quick leaps of \(distance(d)) in the \(handWord(h))")) }
                else if let (d, h) = biggest, d == 12 { said.append((part, "notes an octave apart, one after the other, in the \(handWord(h))")) }
                else if let (d, h) = biggest, d >= 9 { said.append((part, "wide jumps between notes in the \(handWord(h))")) }
            case "independence": if hands == .both { said.append((part, "the hands play different rhythms")) }
            case "chords": said.append((part, raw >= 3 ? "chords of \(count(Int(raw))) notes in one hand" : "two notes at once in one hand"))
            case "stretch": said.append((part, raw > 12 ? "stretches wider than an octave" : "wide stretches"))
            case "shifts": said.append((part, "the hand keeps changing place"))
            // "rhythm" also counts short notes, which "fast notes" says better; a tricky rhythm has its own part.
            case "voices": said.append((part, "two lines in one hand"))
            default: break
            }
        }
        if passCount >= 2 {
            let under = (first...last).reduce(0) { $0 + (thumbUnders[$1] ?? 0) }, over = passCount - under
            let words = over == 0 ? "the thumb passes under \(times(under))"
                : under == 0 ? "a finger crosses over the thumb \(times(over))"
                : "the thumb passes under \(times(under)) and a finger crosses over \(times(over))"
            said.append((4 * Double(min(passCount, 4)), words))
        }
        let top = said.sorted { ($0.0, $1.1) > ($1.0, $0.1) }.prefix(2).map(\.1)
        var why = top.isEmpty ? "the hardest bars of the piece, by the app's count" : top.joined(separator: ", and ")
        why = why.prefix(1).uppercased() + why.dropFirst() + "."
        let id = "passage|m\(first)-\(last)"
        let where_ = bars(first, last)
        var stages: [HardPartStage] = []
        let enough: (Hand) -> Bool = { h in here.filter { $0.hand == h }.count >= 3 }
        if hands == .both && enough(.right) && enough(.left) {
            stages.append(stage(id, "rh", "Right hand", "\(where_.prefix(1).uppercased() + where_.dropFirst()), right hand alone. The music waits for you.",
                                .piece, first: first, last: last, hand: .right, mode: .wait))
            stages.append(stage(id, "lh", "Left hand", "Now the left hand alone.", .piece, first: first, last: last, hand: .left, mode: .wait))
        }
        let both = hands
        let together = both == .both ? "Hands together" : "Find the notes"
        stages.append(stage(id, "wait", together, both == .both ? "Both hands, at your own pace." : "\(where_.prefix(1).uppercased() + where_.dropFirst()) at your own pace.",
                            .piece, first: first, last: last, hand: both, mode: .wait))
        stages.append(stage(id, "slow", "In time, slowly", "With the beat at 60% speed.", .piece, first: first, last: last, hand: both, mode: .rhythm, tempo: 60))
        stages.append(stage(id, "fast", "Full speed", "With the beat at full speed.", .piece, first: first, last: last, hand: both, mode: .rhythm, tempo: 100))
        return HardPart(id: id, kind: .passage, title: where_.prefix(1).uppercased() + where_.dropFirst(), why: why, hand: both,
                        first: first, last: last, keys: [], drill: [], stages: stages, weight: w.total)
    }

    // MARK: Joining

    /// The phrases that hold the parts, each played in time at full speed: the hard spots back in the music around them.
    func join(after parts: [HardPart]) -> HardPart? {
        guard !parts.isEmpty else { return nil }
        let phrases = song.phrases
        var wanted: [Int] = []
        // Passages first, then the rest, so the hardest music is surely joined when there are more than three.
        for p in parts.sorted(by: { ($0.kind == .passage ? 0 : 1, $0.first) < ($1.kind == .passage ? 0 : 1, $1.first) }) {
            if let i = phrases.firstIndex(where: { $0.contains(p.first) }), !wanted.contains(i) { wanted.append(i) }
        }
        let chosen = wanted.prefix(3).sorted()
        guard !chosen.isEmpty else { return nil }
        let hands = handsIn(phrases[chosen.first!].lowerBound, phrases[chosen.last!].upperBound)
        let id = "join|" + chosen.map { "\(phrases[$0].lowerBound)-\(phrases[$0].upperBound)" }.joined(separator: ",")
        let stages = chosen.map { i -> HardPartStage in
            let r = phrases[i]
            return stage(id, "p\(i)", "Phrase \(i + 1)", "\(bars(r.lowerBound, r.upperBound).prefix(1).uppercased() + bars(r.lowerBound, r.upperBound).dropFirst()), in time at full speed, without stopping.",
                         .piece, first: r.lowerBound, last: r.upperBound, hand: handsIn(r.lowerBound, r.upperBound), mode: .rhythm, tempo: 100, minutes: 2)
        }
        let one = chosen.count == 1
        return HardPart(id: id, kind: .join, title: "Put it back together",
                        why: one ? "Play the hard spot inside its phrase, so it joins the music around it."
                                 : "Play each hard spot inside its phrase, so it joins the music around it.",
                        hand: hands, first: phrases[chosen.first!].lowerBound, last: phrases[chosen.last!].upperBound,
                        keys: [], drill: [], stages: stages, weight: 0)
    }
}
