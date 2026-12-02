import Foundation
import MusicModel

/// Easier ways into a piece (UX plan Phase 4): the same written notes with some of them left out.
///
/// Nothing is invented, moved, lengthened or re-fingered. A kept note is the original `ScoreNote`, unchanged; a left-out
/// note stays on the music, greyed, and is never graded (`PassageTimeline.keeping(noteIds:)`).
public enum Simplifier {
    /// Which notes one easier step keeps, and what it leaves out.
    public struct Part: Hashable, Sendable {
        /// Every kept note (`ScoreNote.id`): the struck notes, their tie continuations, and grace notes of the melody hand.
        public var keptNoteIds: Set<String>
        /// The struck notes kept (tie continuations and grace notes not counted).
        public var keptAttackCount: Int
        /// Left-out notes the learner would otherwise play (struck notes and grace notes; tie continuations not counted).
        public var droppedCount: Int { droppedOtherHand + droppedSameHand }
        /// Left-out notes of the hand that does not carry the melody.
        public var droppedOtherHand: Int
        /// Left-out notes of the melody hand: lower notes of its chords and lower voices.
        public var droppedSameHand: Int
        /// Notation keys ("measure:midi:onset") of every left-out note, without any key a kept note also uses.
        public var droppedMatchKeys: [String]
        /// Left-out notes drawn in one chord shape with a kept note (same measure, onset, staff and voice). The music
        /// may draw these black, because a kept note in the same shape is never greyed. They are still not graded.
        public var droppedSharingChord: Int = 0

        /// "left hand and inner chord notes", naming only what is actually left out.
        public func droppedDescription(melodyHand: Hand, bassKept: Bool) -> String {
            let other = melodyHand == .right ? "left hand" : "right hand"
            var parts: [String] = []
            if droppedOtherHand > 0 { parts.append(bassKept ? "the rest of the \(other)" : other) }
            if droppedSameHand > 0 { parts.append("inner chord notes") }
            return parts.isEmpty ? "nothing" : parts.joined(separator: " and ")
        }
    }

    /// Absolute start of every measure (in whole notes), in written order, ignoring repeats.
    static func measureStarts(_ score: Score) -> [Int: Rational] {
        var out: [Int: Rational] = [:]
        var cursor = Rational.zero
        for m in score.measures { out[m.index] = cursor; cursor += m.length }
        return out
    }

    /// The melody hand's top note at each onset where that hand strikes a note, in written order.
    /// Ties at one onset (the same pitch in two voices) go to the lower voice number.
    public static func melodyLine(_ score: Score, hand: Hand) -> [ScoreNote] {
        let mine = score.notes.filter { $0.hand == hand && $0.isAttack }
        let byOnset = Dictionary(grouping: mine, by: { OnsetKey(measure: $0.measureIndex, onset: $0.onset) })
        return byOnset.keys.sorted().compactMap { key in
            byOnset[key]!.max { ($0.midi, -$0.voice, $1.id) < ($1.midi, -$1.voice, $0.id) }
        }
    }

    /// One note of `hand` per measure: the lowest note starting on the measure's first beat, or, when none does,
    /// the lowest of the notes starting earliest in the measure. Measures where the hand strikes nothing get none.
    public static func bassNotes(_ score: Score, hand: Hand) -> [ScoreNote] {
        let theirs = score.notes.filter { $0.hand == hand && $0.isAttack }
        let byMeasure = Dictionary(grouping: theirs, by: { $0.measureIndex })
        return byMeasure.keys.sorted().compactMap { m in
            let notes = byMeasure[m]!
            guard let earliest = notes.map(\.onset).min() else { return nil }
            // Onset zero is the earliest possible, so "earliest" covers both rules.
            return notes.filter { $0.onset == earliest }.min { ($0.midi, $0.id) < ($1.midi, $1.id) }
        }
    }

    /// Step 1: the melody alone.
    public static func melodyOnly(_ score: Score, melodyHand: Hand) -> Part { both(score, melodyHand: melodyHand).melody }

    /// Step 2: the melody, plus one bass note per measure from the other hand, at its written length.
    public static func melodyAndBass(_ score: Score, melodyHand: Hand) -> Part { both(score, melodyHand: melodyHand).bass }

    /// Both easier steps, sharing one melody line and one tie analysis.
    public static func both(_ score: Score, melodyHand: Hand, line: [ScoreNote]? = nil, ties: [String: String]? = nil)
        -> (melody: Part, bass: Part) {
        let other: Hand = melodyHand == .right ? .left : .right
        let ties = ties ?? tieRoots(score)
        let melody = Set((line ?? melodyLine(score, hand: melodyHand)).map(\.id))
        let withBass = melody.union(bassNotes(score, hand: other).map(\.id))
        return (part(score, melodyHand: melodyHand, roots: melody, ties: ties),
                part(score, melodyHand: melodyHand, roots: withBass, ties: ties))
    }

    /// For each tie continuation, the struck note its chain starts from. A continuation whose start cannot be found
    /// maps to itself. One pass in time order, with notes looked up by pitch, hand and end time.
    public static func tieRoots(_ score: Score) -> [String: String] {
        let starts = measureStarts(score)
        struct Placed { let note: ScoreNote; let start: Rational; let end: Rational }
        struct EndKey: Hashable { let midi: Int; let hand: Hand; let end: Rational }
        let placed = score.notes.filter { !$0.isGrace }.map { n -> Placed in
            let s = (starts[n.measureIndex] ?? .zero) + n.onset
            return Placed(note: n, start: s, end: s + n.duration)
        }.sorted { ($0.start, $0.note.id) < ($1.start, $1.note.id) }
        let byEnd = Dictionary(grouping: placed, by: { EndKey(midi: $0.note.midi, hand: $0.note.hand, end: $0.end) })
        var root: [String: String] = [:]
        for p in placed where !p.note.isAttack {
            // The note it is tied from: same pitch, same hand, ending exactly here. Same voice first.
            let from = (byEnd[EndKey(midi: p.note.midi, hand: p.note.hand, end: p.start)] ?? []).filter { $0.note.id != p.note.id }
                .min { ($0.note.voice == p.note.voice ? 0 : 1, $0.note.id) < ($1.note.voice == p.note.voice ? 0 : 1, $1.note.id) }
            if let from { root[p.note.id] = root[from.note.id] ?? from.note.id } else { root[p.note.id] = p.note.id }
        }
        return root
    }

    /// Where a note is drawn as part of one chord shape: same measure, onset, staff and voice.
    struct ChordSlot: Hashable { let measure: Int; let onset: Rational; let staff: Int; let voice: Int }

    static func part(_ score: Score, melodyHand: Hand, roots: Set<String>) -> Part {
        part(score, melodyHand: melodyHand, roots: roots, ties: tieRoots(score))
    }

    static func part(_ score: Score, melodyHand: Hand, roots: Set<String>, ties: [String: String]) -> Part {
        var kept: Set<String> = [], keptKeys: Set<String> = [], droppedKeys: [String] = []
        var keptAttacks = 0, otherHand = 0, sameHand = 0
        for n in score.notes {
            let keep: Bool
            if n.isGrace { keep = n.hand == melodyHand }
            else if n.isAttack { keep = roots.contains(n.id) }
            else { keep = roots.contains(ties[n.id] ?? n.id) || (ties[n.id] == n.id && n.hand == melodyHand) }
            if keep {
                kept.insert(n.id); keptKeys.insert(n.matchKey)
                if n.isAttack { keptAttacks += 1 }
            } else {
                droppedKeys.append(n.matchKey)
                if n.isAttack || n.isGrace { if n.hand == melodyHand { sameHand += 1 } else { otherHand += 1 } }
            }
        }
        var seen: Set<String> = []
        let grey = droppedKeys.filter { !keptKeys.contains($0) && seen.insert($0).inserted }
        // Left-out notes drawn in one chord shape with a kept note. The music page cannot always colour single noteheads
        // of such a chord, and then leaves the whole shape black so a kept note is never grey.
        let keptSlots = Set(score.notes.filter { kept.contains($0.id) && !$0.isGrace }
            .map { ChordSlot(measure: $0.measureIndex, onset: $0.onset, staff: $0.staff, voice: $0.voice) })
        let shared = score.notes.filter { n in
            !kept.contains(n.id) && n.isAttack
                && keptSlots.contains(ChordSlot(measure: n.measureIndex, onset: n.onset, staff: n.staff, voice: n.voice))
        }.count
        return Part(keptNoteIds: kept, keptAttackCount: keptAttacks, droppedOtherHand: otherHand, droppedSameHand: sameHand,
                    droppedMatchKeys: grey, droppedSharingChord: shared)
    }

    struct OnsetKey: Hashable, Comparable {
        let measure: Int
        let onset: Rational
        static func < (a: OnsetKey, b: OnsetKey) -> Bool { (a.measure, a.onset) < (b.measure, b.onset) }
    }
}

/// Checks that "melody only" really plays the tune, before a song is offered an easier version. A song that fails is
/// left out of the feature; the limits are fixed here and are not loosened to let a song through.
public enum MelodyCheck {
    /// At most this share of the extracted line may be inner-voice notes (see `Report.innerVoiceNotes`).
    public static let innerVoiceLimit = 0.05
    /// At most this share of steps between consecutive line notes may be wider than an octave.
    public static let leapLimit = 0.05
    /// At most this share of measures may have the other hand playing while the melody hand is silent.
    public static let silentMeasureLimit = 0.05

    public struct Report: Hashable, Sendable {
        /// Why the song cannot have an easier version. Empty means it passed.
        public var problems: [String]
        public var lineNotes: Int
        /// Onsets of the melody hand left without a line note (always 0 unless extraction is broken).
        public var uncoveredOnsets: Int
        /// Line notes that sound under a higher note of the same hand still being held, or that belong to a later voice
        /// starting together with a lower voice-1 note: accompaniment taking the place of the tune.
        public var innerVoiceNotes: Int
        /// Steps between consecutive line notes wider than an octave.
        public var leaps: Int
        /// Measures where the other hand plays and the melody hand does not.
        public var silentMeasures: Int
        public var passed: Bool { problems.isEmpty }
    }

    public static func run(_ score: Score, intent: MusicalIntent) -> Report {
        run(score, intent: intent, line: nil, ties: nil)
    }

    public static func run(_ score: Score, intent: MusicalIntent, line knownLine: [ScoreNote]?, ties knownTies: [String: String]?) -> Report {
        var problems: [String] = []
        guard let melody = intent.melody else {
            return Report(problems: ["The song has no melody-hand data."], lineNotes: 0, uncoveredOnsets: 0, innerVoiceNotes: 0, leaps: 0, silentMeasures: 0)
        }
        guard melody == .right else {
            let why = melody == .none ? "The song is marked as having no single melody line." : "The melody is marked in the left hand, so there is no separate bass hand for step 2."
            return Report(problems: [why], lineNotes: 0, uncoveredOnsets: 0, innerVoiceNotes: 0, leaps: 0, silentMeasures: 0)
        }
        let hand = Hand.right, other = Hand.left
        let line = knownLine ?? Simplifier.melodyLine(score, hand: hand)
        let mine = score.notes.filter { $0.hand == hand && $0.isAttack }

        // (b) Every onset of the melody hand has its line note.
        let onsets = Set(mine.map { Simplifier.OnsetKey(measure: $0.measureIndex, onset: $0.onset) })
        let covered = Set(line.map { Simplifier.OnsetKey(measure: $0.measureIndex, onset: $0.onset) })
        let uncovered = onsets.subtracting(covered).count
        if line.isEmpty { problems.append("The melody hand has no notes.") }
        if uncovered > 0 { problems.append("\(uncovered) onsets of the melody hand have no note in the extracted line.") }

        // (c) Not dominated by inner voices: compare with the notes still sounding in the same hand.
        let starts = Simplifier.measureStarts(score)
        let ends = knownTies ?? Simplifier.tieRoots(score)
        var chainEnd: [String: Rational] = [:]
        for n in score.notes where !n.isGrace {
            let end = (starts[n.measureIndex] ?? .zero) + n.onset + n.duration
            let root = n.isAttack ? n.id : (ends[n.id] ?? n.id)
            chainEnd[root] = max(chainEnd[root] ?? end, end)
        }
        func start(_ n: ScoreNote) -> Rational { (starts[n.measureIndex] ?? .zero) + n.onset }
        // Sweep in time order: the notes of the hand still sounding at each line note (started earlier, not yet ended).
        let byStart = mine.map { (start: start($0), end: chainEnd[$0.id] ?? start($0), note: $0) }.sorted { $0.start < $1.start }
        let startsAt = Dictionary(grouping: byStart, by: { $0.start })
        var sounding: [(start: Rational, end: Rational, note: ScoreNote)] = []
        var next = 0
        var inner = 0
        for n in line.sorted(by: { start($0) < start($1) }) {
            let t = start(n)
            while next < byStart.count && byStart[next].start < t { sounding.append(byStart[next]); next += 1 }
            sounding.removeAll { $0.end <= t }
            let heldAbove = sounding.contains { $0.note.midi > n.midi }
            let voiceOneBelow = n.voice != 1 && (startsAt[t] ?? []).contains { $0.note.voice == 1 && $0.note.midi < n.midi }
            if heldAbove || voiceOneBelow { inner += 1 }
        }
        if !line.isEmpty && Double(inner) > innerVoiceLimit * Double(line.count) {
            problems.append("\(inner) of \(line.count) line notes are inner-voice or accompaniment notes (limit \(Int(innerVoiceLimit * 100))%).")
        }

        // Leaps wider than an octave, more than rarely.
        var leaps = 0
        for (a, b) in zip(line, line.dropFirst()) where abs(a.midi - b.midi) > 12 { leaps += 1 }
        let steps = max(line.count - 1, 0)
        if steps > 0 && Double(leaps) > leapLimit * Double(steps) {
            problems.append("\(leaps) of \(steps) steps in the line jump more than an octave (limit \(Int(leapLimit * 100))%).")
        }

        // The song marks one melody hand for the whole piece; there is no per-passage mark. A passage where the other
        // hand plays alone would be one where the tune may have moved there. A melody note tied into a measure counts
        // as the melody hand sounding there.
        let mineMeasures = Set(score.notes.filter { $0.hand == hand && !$0.isGrace }.map(\.measureIndex))
        let otherMeasures = Set(score.notes.filter { $0.hand == other && $0.isAttack }.map(\.measureIndex))
        let silent = otherMeasures.subtracting(mineMeasures).count
        if !score.measures.isEmpty && Double(silent) > silentMeasureLimit * Double(score.measures.count) {
            problems.append("In \(silent) of \(score.measures.count) measures only the left hand plays, so the tune may move there.")
        }
        return Report(problems: problems, lineNotes: line.count, uncoveredOnsets: uncovered, innerVoiceNotes: inner, leaps: leaps,
                      silentMeasures: silent)
    }
}
