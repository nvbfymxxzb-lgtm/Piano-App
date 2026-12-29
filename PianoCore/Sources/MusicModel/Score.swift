import Foundation

public enum Hand: String, Codable, Sendable { case right, left }
public enum HandSelection: String, Codable, Sendable, CaseIterable { case right, left, both }
public enum TieRole: String, Codable, Sendable { case start, `continue`, stop }

public struct TimeSignature: Codable, Hashable, Sendable {
    public var beats: Int
    public var beatType: Int
    public init(beats: Int, beatType: Int) { self.beats = beats; self.beatType = beatType }
    public var length: Rational { Rational(beats, beatType) }
    /// Length of one counted beat. Compound meters (6/8, 9/8, 12/8) count dotted quarters.
    public var beatLength: Rational {
        if beatType == 8 && beats % 3 == 0 && beats > 3 { return Rational(3, 8) }
        return Rational(1, beatType)
    }
}

public struct ScoreWarning: Codable, Hashable, Sendable {
    public var code: String
    public var message: String
    public var measureIndex: Int?
    public init(code: String, message: String, measureIndex: Int? = nil) {
        self.code = code; self.message = message; self.measureIndex = measureIndex
    }
}

public struct ScoreNote: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var measureIndex: Int
    public var staff: Int            // 1 = upper, 2 = lower
    public var voice: Int
    public var pitch: SpelledPitch
    public var midi: Int
    public var onset: Rational       // within the measure, in whole notes
    public var duration: Rational
    public var tie: TieRole?
    public var isGrace: Bool
    public var hand: Hand
    public var finger: Int?
    /// Marked staccato (or staccatissimo/spiccato): meant to be short. Nil when the score says nothing.
    public var staccato: Bool?
    /// Where the note sits in a slur. Nil when no slur touches it.
    public var slur: SlurRole?
    /// A breath mark, caesura or fermata: the phrase breathes after this note.
    public var phraseEnd: Bool?
    /// `MusicXMLWriter` draws this note's slur and staccato dot: set for `TinyNotation`'s signs only. An imported song's
    /// are read (`slur`, `staccato`) but still not drawn where the app writes its music itself.
    public var drawsMarks: Bool?

    public init(id: String, measureIndex: Int, staff: Int, voice: Int, pitch: SpelledPitch, onset: Rational,
                duration: Rational, tie: TieRole? = nil, isGrace: Bool = false, hand: Hand, finger: Int? = nil,
                staccato: Bool? = nil, slur: SlurRole? = nil, phraseEnd: Bool? = nil, drawsMarks: Bool? = nil) {
        self.id = id; self.measureIndex = measureIndex; self.staff = staff; self.voice = voice
        self.pitch = pitch; self.midi = pitch.midi; self.onset = onset; self.duration = duration
        self.tie = tie; self.isGrace = isGrace; self.hand = hand; self.finger = finger
        self.staccato = staccato; self.slur = slur; self.phraseEnd = phraseEnd; self.drawsMarks = drawsMarks
    }

    /// True when the learner must strike this note (not a tie continuation, not a grace note).
    public var isAttack: Bool { !isGrace && tie != .continue && tie != .stop }

    /// Key used to find the drawn note in the notation view: measure, MIDI pitch, onset.
    public var matchKey: String { "\(measureIndex):\(midi):\(onset.n)/\(onset.d)" }
}

public enum SlurRole: String, Codable, Hashable, Sendable { case start, inside, end }

/// What the music asks for, where the app cannot tell from the notes alone.
/// Every field is optional: nil means unknown, and unknown intent is never graded or corrected (review T9).
public struct MusicalIntent: Codable, Hashable, Sendable {
    /// Which hand carries the tune. `.none` means there is no single melody line, as in broken-chord pieces.
    public enum Melody: String, Codable, Hashable, Sendable { case right, left, none }
    /// `.legato`: notes are joined unless the score marks otherwise. `.mixed`: only slurred notes are joined.
    public enum Touch: String, Codable, Hashable, Sendable { case legato, mixed }
    /// `.even`: meant at one level. `.shaped`: loudness changes on purpose (crescendos, accents, dynamics).
    public enum Dynamics: String, Codable, Hashable, Sendable { case even, shaped }

    public var melody: Melody?
    public var touch: Touch?
    public var dynamics: Dynamics?

    public init(melody: Melody? = nil, touch: Touch? = nil, dynamics: Dynamics? = nil) {
        self.melody = melody; self.touch = touch; self.dynamics = dynamics
    }

    public static let unknown = MusicalIntent()

    /// Fills unknown fields from another source (for example the score's own marks), keeping known ones.
    public func merged(with other: MusicalIntent) -> MusicalIntent {
        MusicalIntent(melody: melody ?? other.melody, touch: touch ?? other.touch, dynamics: dynamics ?? other.dynamics)
    }
}

public struct Measure: Codable, Hashable, Sendable {
    public var index: Int
    public var number: String
    public var length: Rational
    public var time: TimeSignature
    public var keyFifths: Int
    public var minor: Bool
    public var tempoBPM: Int?        // quarter notes per minute, when it changes here
    public var repeatStart: Bool
    public var repeatEnd: Bool
    public var endings: [Int]        // volta numbers this measure belongs to
    public var isPickup: Bool

    public init(index: Int, number: String, length: Rational, time: TimeSignature, keyFifths: Int = 0, minor: Bool = false,
                tempoBPM: Int? = nil, repeatStart: Bool = false, repeatEnd: Bool = false, endings: [Int] = [], isPickup: Bool = false) {
        self.index = index; self.number = number; self.length = length; self.time = time
        self.keyFifths = keyFifths; self.minor = minor; self.tempoBPM = tempoBPM
        self.repeatStart = repeatStart; self.repeatEnd = repeatEnd; self.endings = endings; self.isPickup = isPickup
    }
}

/// A point in the written score: a measure and a distance from its start, in whole notes.
public struct ScorePosition: Codable, Hashable, Sendable {
    public var measureIndex: Int
    public var onset: Rational
    public init(measureIndex: Int, onset: Rational = .zero) { self.measureIndex = measureIndex; self.onset = onset }
}

/// One pass through a measure during playback (repeats create several).
public struct Occurrence: Codable, Hashable, Sendable {
    public var index: Int
    public var measureIndex: Int
    public var pass: Int
}

public struct Score: Codable, Hashable, Sendable {
    public static let currentSchemaVersion = 1
    public var schemaVersion: Int = Score.currentSchemaVersion
    public var title: String
    public var composer: String
    public var measures: [Measure]
    public var notes: [ScoreNote]
    public var warnings: [ScoreWarning]
    /// Measures that hold notation the app does not grade (ornaments, grace notes, unsupported marks).
    public var unscoredMeasures: Set<Int>
    /// Dynamic marks and hairpins found in the file. Nil for scores without them (and for the app's own songs).
    public var dynamicMarkCount: Int?

    /// What the score's own marks say about intent: shaped dynamics when it has hairpins or more than one dynamic.
    /// Touch and melody are never guessed from the notes.
    public var musicalIntent: MusicalIntent {
        MusicalIntent(dynamics: (dynamicMarkCount ?? 0) >= 2 ? .shaped : nil)
    }

    public init(title: String, composer: String = "", measures: [Measure], notes: [ScoreNote],
                warnings: [ScoreWarning] = [], unscoredMeasures: Set<Int> = []) {
        self.title = title; self.composer = composer; self.measures = measures; self.notes = notes
        self.warnings = warnings; self.unscoredMeasures = unscoredMeasures
    }

    public static let defaultTempoBPM = 80

    /// Tempo in force at a measure (the latest change at or before it).
    public func tempo(atMeasure index: Int) -> Int {
        var bpm = Score.defaultTempoBPM
        for m in measures where m.index <= index { if let t = m.tempoBPM { bpm = t } }
        return bpm
    }

    public var baseTempo: Int { tempo(atMeasure: 0) }

    /// The tempo as a player reads it: in compound meters (6/8, 9/8, 12/8) the beat is a dotted quarter.
    /// Tempo is stored in quarter notes per minute; this converts for display and for writing the mark.
    public func tempoMark(atMeasure index: Int) -> (unit: String, perMinute: Int, dotted: Bool) {
        let q = tempo(atMeasure: index)
        let m = measures.last { $0.index <= index } ?? measures.first
        if let m, m.time.beatLength == Rational(3, 8) { return ("♩.", Int((Double(q) * 2 / 3).rounded()), true) }
        return ("♩", q, false)
    }

    /// The tempo in words for a song's page: "♩ = 80", or "♩ = 80 to 144" when the speed changes on the way.
    public var tempoText: String {
        let marks = measures.isEmpty ? [tempoMark(atMeasure: 0)] : measures.map { tempoMark(atMeasure: $0.index) }
        let speeds = marks.map(\.perMinute), slow = speeds.min()!, fast = speeds.max()!
        // Meters with different beats have no one unit to give a range in: the first speed, as before.
        guard slow != fast, Set(marks.map(\.unit)).count == 1 else { return "\(marks[0].unit) = \(marks[0].perMinute)" }
        return "\(marks[0].unit) = \(slow) to \(fast)"
    }

    public func notes(inMeasure index: Int) -> [ScoreNote] { notes.filter { $0.measureIndex == index } }

    /// Measures in the order they are played, with repeats and first/second endings expanded.
    public func playbackOrder() -> [Occurrence] {
        var result: [Occurrence] = []
        var i = 0
        var repeatStartIndex = 0
        var pass = 1
        var guardCount = 0
        while i < measures.count && guardCount < measures.count * 4 + 16 {
            guardCount += 1
            let m = measures[i]
            if m.repeatStart && repeatStartIndex != i { repeatStartIndex = i; pass = 1 }
            if !m.endings.isEmpty && !m.endings.contains(pass) { i += 1; continue }
            result.append(Occurrence(index: result.count, measureIndex: i, pass: pass))
            if m.repeatEnd {
                if pass == 1 { pass = 2; i = repeatStartIndex; continue }
                pass = 1; repeatStartIndex = i + 1
            }
            i += 1
        }
        return result
    }
}

/// A stretch of the playback order chosen for practice.
public struct Passage: Codable, Hashable, Sendable {
    public var firstOccurrence: Int
    public var lastOccurrence: Int
    public init(firstOccurrence: Int, lastOccurrence: Int) {
        self.firstOccurrence = firstOccurrence; self.lastOccurrence = lastOccurrence
    }
}

extension ExpectedAttack {
    /// The attacks grouped by start time, earliest first, each group in the order given: the same as
    /// `Dictionary(grouping: attacks, by: \.timeUs).sorted { $0.key < $1.key }`, without the dictionary and its sort
    /// when the attacks are already in time order (a timeline's are), which the hand guide and the hints do for every
    /// piece.
    /// Whether `attacks` are already in order of time, then key, as a timeline gives them. Sorting a list in that order
    /// by time (and key) changes nothing, as Swift's sort is stable, so the callers skip it: a long piece has
    /// thousands of notes, and sorting them is slow in a debug build.
    public static func inTimeAndKeyOrder(_ attacks: [ExpectedAttack]) -> Bool {
        var i = 1
        while i < attacks.count {
            let a = attacks[i - 1].timeUs, b = attacks[i].timeUs
            if b < a || (b == a && attacks[i].midi < attacks[i - 1].midi) { return false }
            i += 1
        }
        return true
    }

    public static func groupedByTime(_ attacks: [ExpectedAttack]) -> [(key: Int64, value: [ExpectedAttack])] {
        var inOrder = true
        var i = 1
        while i < attacks.count {
            if attacks[i].timeUs < attacks[i - 1].timeUs { inOrder = false; break }
            i += 1
        }
        guard inOrder else { return Dictionary(grouping: attacks, by: \.timeUs).sorted { $0.key < $1.key } }
        var out: [(key: Int64, value: [ExpectedAttack])] = []
        var start = 0
        while start < attacks.count {
            var end = start + 1
            while end < attacks.count, attacks[end].timeUs == attacks[start].timeUs { end += 1 }
            out.append((key: attacks[start].timeUs, value: Array(attacks[start..<end])))
            start = end
        }
        return out
    }
}

/// A note the learner is expected to strike, placed in time.
public struct ExpectedAttack: Codable, Hashable, Sendable, Identifiable {
    public var id: String              // "noteId@occurrence"
    public var noteId: String
    public var matchKey: String
    public var midi: Int
    public var hand: Hand
    public var occurrenceIndex: Int
    public var measureIndex: Int
    public var position: Rational      // whole notes from the passage start
    public var onsetInMeasure: Rational  // whole notes from the start of its measure
    public var timeUs: Int64           // microseconds from the passage start at the chosen tempo
    public var durationUs: Int64       // sounding length including ties
    public var unscored: Bool
    public var finger: Int?
    /// Written length in whole notes, ties included. Lets "long note" mean a quarter or longer in any meter.
    public var writtenLength: Rational?
    public var staccato: Bool?
    public var slur: SlurRole?
    public var phraseEnd: Bool?
}

/// The notes of a passage placed in time at a chosen tempo.
public struct PassageTimeline: Sendable {
    /// The measure being played at a time, or nil before the start.
    public func measureIndex(atUs time: Int64) -> Int? {
        guard let i = measureStartsUs.lastIndex(where: { $0 <= time }) else { return measureIndexes.first }
        return measureIndexes[i]
    }

    public let passage: Passage
    public let tempoPercent: Int
    public let attacks: [ExpectedAttack]       // every hand, sorted by time
    public let totalUs: Int64
    public let measureStartsUs: [Int64]        // one per occurrence in the passage
    public let measureIndexes: [Int]           // the measure played at each of those occurrences
    public let beatTimesUs: [Int64]            // metronome clicks
    public let downbeatTimesUs: Set<Int64>
    /// Notes an easier version leaves out (see `keeping(noteIds:)`). They stay on the music, greyed, but are not
    /// in `attacks`: never graded, never played by Listen, and a key pressed for one is neither a mistake nor credit.
    /// Always empty for an ordinary passage.
    public internal(set) var droppedAttacks: [ExpectedAttack] = []

    public func attacks(for hand: HandSelection) -> [ExpectedAttack] {
        switch hand {
        case .both: return attacks
        case .right: return attacks.filter { $0.hand == .right }
        case .left: return attacks.filter { $0.hand == .left }
        }
    }

    /// The same passage as one tap per distinct onset of the chosen hand(s), all on `pitch`, for rhythm-only practice
    /// (review T11): chords count once, tie continuations and rests are not taps, and the beat grid is unchanged.
    public func collapsedToOnsets(hand: HandSelection, pitch: Int = 60) -> PassageTimeline {
        var taps: [ExpectedAttack] = []
        for a in attacks(for: hand) where !a.unscored {
            if let last = taps.last, last.timeUs == a.timeUs {
                taps[taps.count - 1].durationUs = max(last.durationUs, a.durationUs)
                continue
            }
            var t = a
            t.id = "tap\(taps.count)@\(a.occurrenceIndex)"; t.midi = pitch; t.hand = .right
            t.matchKey = "\(a.measureIndex):tap:\(a.onsetInMeasure.n)/\(a.onsetInMeasure.d)"
            taps.append(t)
        }
        return PassageTimeline(passage: passage, tempoPercent: tempoPercent, attacks: taps, totalUs: totalUs,
                               measureStartsUs: measureStartsUs, measureIndexes: measureIndexes,
                               beatTimesUs: beatTimesUs, downbeatTimesUs: downbeatTimesUs)
    }

    /// The same passage with only the notes in `noteIds` (`ScoreNote.id`) to play: an easier version of the music.
    /// Every other attack moves to `droppedAttacks`. Times, beats and measures are unchanged, so the kept notes keep
    /// their written place, length and finger.
    public func keeping(noteIds: Set<String>) -> PassageTimeline {
        var kept: [ExpectedAttack] = [], dropped: [ExpectedAttack] = droppedAttacks
        for a in attacks { if noteIds.contains(a.noteId) { kept.append(a) } else { dropped.append(a) } }
        return PassageTimeline(passage: passage, tempoPercent: tempoPercent, attacks: kept, totalUs: totalUs,
                               measureStartsUs: measureStartsUs, measureIndexes: measureIndexes,
                               beatTimesUs: beatTimesUs, downbeatTimesUs: downbeatTimesUs, droppedAttacks: dropped)
    }

    /// Attacks of the hand that is not being practised.
    public func otherHandAttacks(for hand: HandSelection) -> [ExpectedAttack] {
        switch hand {
        case .both: return []
        case .right: return attacks.filter { $0.hand == .left }
        case .left: return attacks.filter { $0.hand == .right }
        }
    }
}

extension Score {
    public var wholePassage: Passage {
        Passage(firstOccurrence: 0, lastOccurrence: max(0, playbackOrder().count - 1))
    }

    /// The passage covering measures `first...last` (measure indexes), first time through.
    public func passage(measures first: Int, _ last: Int) -> Passage {
        let order = playbackOrder()
        let a = order.first { $0.measureIndex >= first }?.index ?? 0
        let fallback = order.last { $0.measureIndex <= last }?.index ?? a
        let firstHit = order.first { $0.index >= a && $0.measureIndex == last }?.index ?? fallback
        return Passage(firstOccurrence: a, lastOccurrence: max(a, firstHit))
    }

    /// Microseconds per whole note at a measure, scaled by the practice tempo percentage.
    func microsPerWhole(measure: Int, tempoPercent: Int) -> Rational {
        microsPerWhole(bpm: tempo(atMeasure: measure), tempoPercent: tempoPercent)
    }

    func microsPerWhole(bpm: Int, tempoPercent: Int) -> Rational {
        Rational(Int64(240_000_000) * 100, Int64(bpm) * Int64(max(tempoPercent, 1)))
    }

    /// `tempo(atMeasure:)` for each measure, by its position in `measures`, worked out in one pass rather than one
    /// pass per measure (a long piece's timeline asked it for every measure). The same answers: when the measures are
    /// in index order, the last tempo mark at or before each one; otherwise each is asked as before.
    func temposByPosition() -> [Int] {
        var inOrder = true
        for i in measures.indices.dropFirst() where measures[i].index <= measures[i - 1].index { inOrder = false; break }
        guard inOrder else { return measures.map { tempo(atMeasure: $0.index) } }
        var bpm = Score.defaultTempoBPM
        return measures.map { m in
            if let t = m.tempoBPM { bpm = t }
            return bpm
        }
    }

    /// Practice speeds the app offers (the tempo control and lesson phrases).
    public static let practicePercents = Array(stride(from: 40, through: 120, by: 5))

    /// True when every timeline this score can produce stays within exact 64-bit arithmetic (review R5).
    /// Mirrors `timeline(passage:tempoPercent:)` with overflow-checked fractions; a file failing it is rejected at import.
    public func timingIsSafe(tempoPercents: [Int] = Score.practicePercents) -> Bool {
        let order = playbackOrder()
        let byMeasure = Dictionary(grouping: notes, by: { $0.measureIndex })
        let tempos = temposByPosition()
        for percent in tempoPercents {
            var timeCursor = Rational.zero, positionCursor = Rational.zero
            for occ in order {
                let m = measures[occ.measureIndex]
                let perWhole = microsPerWhole(bpm: tempos[occ.measureIndex], tempoPercent: percent)
                guard let measureUs = Rational.checkedProduct(m.length, perWhole),
                      let end = Rational.checkedSum(timeCursor, measureUs),
                      let nextPosition = Rational.checkedSum(positionCursor, m.length) else { return false }
                for note in byMeasure[m.index] ?? [] {
                    guard let onUs = Rational.checkedProduct(note.onset, perWhole),
                          let lengthUs = Rational.checkedProduct(note.duration, perWhole),
                          let start = Rational.checkedSum(timeCursor, onUs),
                          Rational.checkedSum(start, lengthUs) != nil,
                          Rational.checkedSum(positionCursor, note.onset) != nil else { return false }
                }
                timeCursor = end; positionCursor = nextPosition
            }
        }
        return true
    }

    public func timeline(passage: Passage, tempoPercent: Int = 100) -> PassageTimeline {
        let order = playbackOrder()
        guard !order.isEmpty else {
            return PassageTimeline(passage: passage, tempoPercent: tempoPercent, attacks: [], totalUs: 0,
                                   measureStartsUs: [], measureIndexes: [], beatTimesUs: [], downbeatTimesUs: [])
        }
        let lo = min(max(passage.firstOccurrence, 0), order.count - 1)
        let hi = min(max(passage.lastOccurrence, lo), order.count - 1)
        let byMeasure = Dictionary(grouping: notes, by: { $0.measureIndex })

        struct Placed { var note: ScoreNote; var occ: Occurrence; var position: Rational; var timeUs: Int64; var endUs: Int64 }
        var placed: [Placed] = []
        var measureStarts: [Int64] = []
        var beats: [Int64] = []
        var downbeats: Set<Int64> = []
        var positionCursor = Rational.zero
        var timeCursor = Rational.zero

        let tempos = temposByPosition()
        for occ in order[lo...hi] {
            let m = measures[occ.measureIndex]
            let perWhole = microsPerWhole(bpm: tempos[occ.measureIndex], tempoPercent: tempoPercent)
            let startUs = timeCursor.rounded
            measureStarts.append(startUs)
            // Metronome clicks. A pickup measure counts back from its end.
            let beat = m.time.beatLength
            var offset = m.isPickup ? (m.length - beat * Rational(Int64((m.length / beat).doubleValue.rounded(.down)))) : Rational.zero
            var first = !m.isPickup
            while offset < m.length {
                let t = (timeCursor + offset * perWhole).rounded
                beats.append(t)
                if first { downbeats.insert(t) }
                first = false
                offset += beat
            }
            for note in byMeasure[m.index] ?? [] where !note.isGrace {
                let t = (timeCursor + note.onset * perWhole).rounded
                let e = (timeCursor + (note.onset + note.duration) * perWhole).rounded
                placed.append(Placed(note: note, occ: occ, position: positionCursor + note.onset, timeUs: t, endUs: e))
            }
            positionCursor += m.length
            timeCursor += m.length * perWhole
        }

        // In time order, then key, then id. Sorted by position with the keys in plain lists, so the comparison does
        // not copy each placed note (a long piece sorts thousands).
        do {
            let times = placed.map(\.timeUs), midis = placed.map(\.note.midi)
            let order = placed.indices.sorted { x, y in
                if times[x] != times[y] { return times[x] < times[y] }
                if midis[x] != midis[y] { return midis[x] < midis[y] }
                return placed[x].note.id < placed[y].note.id
            }
            var inOrder: [Placed] = []
            inOrder.reserveCapacity(placed.count)
            for i in order { inOrder.append(placed[i]) }
            placed = inOrder
        }
        // Follow tie chains so a tied note sounds for its full length.
        var attacks: [ExpectedAttack] = []
        for p in placed where p.note.isAttack {
            var endUs = p.endUs
            var written = p.note.duration
            var lastOfChain = p.note
            if p.note.tie == .start {
                var searching = true
                while searching {
                    searching = false
                    // `placed` is in time order, so the tied-to note, which starts within 1 µs of `endUs`, is looked
                    // for only there: the first such note in that order, as a search from the start would find.
                    var lo = 0, hi = placed.count
                    while lo < hi {
                        let mid = lo + (hi - lo) / 2
                        if placed[mid].timeUs < endUs - 1 { lo = mid + 1 } else { hi = mid }
                    }
                    var found: Placed?
                    var k = lo
                    while k < placed.count, placed[k].timeUs <= endUs + 1 {
                        let c = placed[k]
                        if c.note.midi == p.note.midi && !c.note.isAttack && c.timeUs > p.timeUs && c.endUs > endUs { found = c; break }
                        k += 1
                    }
                    if let next = found {
                        endUs = next.endUs
                        written += next.note.duration
                        lastOfChain = next.note
                        searching = next.note.tie == .continue
                    }
                }
            }
            attacks.append(ExpectedAttack(
                id: "\(p.note.id)@\(p.occ.index)", noteId: p.note.id, matchKey: p.note.matchKey, midi: p.note.midi,
                hand: p.note.hand, occurrenceIndex: p.occ.index, measureIndex: p.occ.measureIndex,
                position: p.position, onsetInMeasure: p.note.onset, timeUs: p.timeUs, durationUs: max(endUs - p.timeUs, 1),
                unscored: unscoredMeasures.contains(p.occ.measureIndex), finger: p.note.finger,
                writtenLength: written, staccato: p.note.staccato,
                // A slur or breath on the tied-to note governs how the whole held note ends.
                slur: lastOfChain.slur ?? p.note.slur, phraseEnd: lastOfChain.phraseEnd ?? p.note.phraseEnd))
        }
        return PassageTimeline(passage: Passage(firstOccurrence: lo, lastOccurrence: hi), tempoPercent: tempoPercent,
                               attacks: attacks, totalUs: timeCursor.rounded, measureStartsUs: measureStarts,
                               measureIndexes: order[lo...hi].map { $0.measureIndex },
                               beatTimesUs: beats, downbeatTimesUs: downbeats)
    }
}
