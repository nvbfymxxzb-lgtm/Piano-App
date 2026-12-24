import Foundation
import MusicModel
import PracticeEngine
import ScoreImport

/// Every finger number the practice screen shows for a note, place by place, worked out the way the screen works them
/// out: the comparison behind `FingerNumbersAgreeTests` and `pianotool finger-numbers` (docs/FINGERING.md, "One finger
/// number everywhere"). A learner who sees 2 on the page and 3 on the key does not know which to believe.
public struct FingerNumbersCheck {
    /// One note, as it comes due in one passage, with the number each place shows for it. Nil: that place shows none.
    public struct Row: Sendable {
        /// The bar's number as the music prints it: a pickup bar is 0.
        public var bar: String
        /// Which note start in the bar, from 1, among those due in the passage.
        public var group: Int
        public var attack: ExpectedAttack
        /// Printed on the music, read back from the page's own file.
        public var music: Int?
        /// On the key, and the finger of the drawn hand that reaches it.
        public var keyboard: Int?
        /// The finger the hand-position hint names on this key, when it names one while the note is due.
        public var hint: Int?
        /// In the hint strip's line for this chord, or for the change of hand place this note starts.
        public var strip: Int?
        /// Whether the drawn hand is shown at this moment (else the coloured labels alone).
        public var handShown: Bool

        public var numbers: Set<Int> { Set([music, keyboard, hint, strip].compactMap { $0 }) }
        /// Two places say different things: two numbers, or a number on the music and none on the key, or the reverse.
        public var differs: Bool { numbers.count > 1 || (music == nil) != (keyboard == nil) }
        /// No place has a number: the key keeps its letter only.
        public var isGap: Bool { numbers.isEmpty }
    }

    let piece: SongEntry
    let size: HandSize
    /// Note id → the number printed on the music.
    public let page: [String: Int]
    private let suggested: [String: Int]
    private let tips: [Int: [FingeringTip]]
    private let names: [String: String]
    private let timeline: PassageTimeline

    public init(piece: SongEntry, size: HandSize = .average) {
        self.piece = piece
        self.size = size
        let score = piece.score
        suggested = ChordFingers.suggested(for: score, size: size)
        page = FingerNumbersCheck.printed(piece, size: size)
        tips = FingeringTips.all(score: score, handSize: size, level: piece.level)
        names = Dictionary(score.notes.map { ($0.id, $0.pitch.name) }, uniquingKeysWith: { a, _ in a })
        timeline = score.timeline(passage: score.wholePassage)
    }

    /// `measures`: a passage, as the practice screen starts one. `kept`: an easier version's notes; the others are left
    /// out of what is due, as the practice screen does.
    public func rows(selection: HandSelection = .both, measures: ClosedRange<Int>? = nil, kept: Set<String>? = nil) -> [Row] {
        let score = piece.score
        var timeline = measures.map { score.timeline(passage: score.passage(measures: $0.lowerBound, $0.upperBound)) } ?? self.timeline
        if let kept { timeline = timeline.keeping(noteIds: kept) }
        let attacks = timeline.attacks(for: selection)
        let guide = HandGuide.Prepared(attacks: attacks, handSize: size, chordNumbers: suggested)
        let places = HandPlaces(attacks: attacks, handSize: size, guide: guide, level: piece.level)
        let groups = DueNow.groups(attacks)
        var counts: [Int: Int] = [:]
        var out: [Row] = []
        for (i, group) in groups.enumerated() {
            let cues = places.lines(due: group.attacks, nextAtUs: i + 1 < groups.count ? groups[i + 1].timeUs : nil)
            let frame = PracticeHands(shapes: guide.shapes(atUs: group.timeUs), due: group.attacks, cues: cues, chordNumbers: suggested)
            let bar = group.attacks[0].measureIndex
            counts[bar, default: 0] += 1
            for a in group.attacks {
                let part = frame.parts.first { $0.hand == a.hand }
                let cue = frame.cues.first { $0.hand == a.hand && $0.kind != .next }
                out.append(Row(bar: score.measures[bar].number, group: counts[bar]!, attack: a, music: page[a.noteId],
                               keyboard: part?.targets.first { $0.midi == a.midi }?.finger,
                               hint: cue.flatMap { FingerNumbersCheck.named(in: $0, attacks: attacks)[a.midi] },
                               strip: strip(for: a, with: group.attacks.filter { $0.hand == a.hand }),
                               handShown: part?.asset != nil))
            }
        }
        return out
    }

    /// The keys a hint line names with a finger, as its words do (`HandPlace.positionText`, `changeText` and
    /// `HandCueSentences`): both ends of the hand, the chord side's thumb in a stride, or the note the thumb passes to.
    static func named(in line: HandCueLine, attacks: [ExpectedAttack]) -> [Int: Int] {
        let place = line.place
        if place.isCrossing, line.kind == .now {
            guard let first = attacks.first(where: { $0.id == place.attackId }) else { return [:] }
            return [first.midi: place.firstFinger]
        }
        if let pattern = place.pattern { return [pattern.chordMidi: 1] }
        var out: [Int: Int] = [:]
        if let midi = place.otherMidi, let finger = place.otherFinger { out[midi] = finger }
        out[place.thumbMidi] = 1
        return out
    }

    /// What the hint strip says about this note in its bar: in a chord's line, or in the line of the change of hand
    /// place that starts on it.
    private func strip(for a: ExpectedAttack, with chord: [ExpectedAttack]) -> Int? {
        var found: [Int] = []
        let keys = Array(Set(chord.map(\.midi))).sorted()
        for tip in tips[a.measureIndex] ?? [] where tip.hand == a.hand {
            switch tip.picture {
            case let .chord(notes, fingers):
                let mine = keys.map { k in chord.first { $0.midi == k }.flatMap { names[$0.noteId] } ?? "" }
                if keys.count >= 2, notes == mine, let i = keys.firstIndex(of: a.midi) { found.append(fingers[i]) }
            case let .hand(line):
                let starts = timeline.attacks.filter { $0.id == line.place.attackId }
                if starts.contains(where: { $0.noteId == a.noteId }),
                   let finger = FingerNumbersCheck.named(in: line, attacks: starts)[a.midi] { return finger }
            case nil: continue
            }
        }
        // The same chord twice in a bar with other fingers has a line for each.
        return found.first { $0 == page[a.noteId] } ?? found.first
    }

    /// Two keys one hand has down at once, as the music is written, with finger numbers it cannot have there.
    public struct HeldPair: Sendable {
        public enum Kind: String, CaseIterable, Sendable {
            /// In the order of the hand, but further apart than those two fingers reach: only the pedal, or a rolled
            /// chord, makes it possible.
            case tooWide = "too wide"
            case crossed
            case sameFinger = "one finger on two keys"
        }
        public var kind: Kind
        /// The bar the later of the two is struck in, as the music prints it.
        public var bar: String
        public var hand: Hand
        public var low: (midi: Int, finger: Int)
        public var high: (midi: Int, finger: Int)
        /// Struck together: a chord. Else one is held while the other is struck.
        public var together: Bool

        public var text: String {
            "bar \(bar) \(hand.rawValue) \(MIDINote.name(low.midi)) \(low.finger) + \(MIDINote.name(high.midi)) \(high.finger), \(kind.rawValue)"
        }
    }

    /// Every pair of keys that sound at the same time in one hand, ties joined, whose numbers on the music do not go
    /// together, by the span table of `FingeringRules` for an average hand. A finger may pass beyond the thumb in a run,
    /// not while the thumb's key is down. The line fingers and the app's chord fingers count alike; `numbers` (note id →
    /// finger) counts others than those on the music.
    public func heldPairs(numbers: [String: Int]? = nil) -> [HeldPair] {
        struct Sounding { var note: ScoreNote; var start: Rational; var end: Rational; var finger: Int }
        let numbers = numbers ?? page
        let score = piece.score
        var starts: [Int: Rational] = [:]
        var at = Rational(0)
        for m in score.measures { starts[m.index] = at; at = at + m.length }
        let notes = score.notes.filter { !$0.isGrace }.map { (note: $0, start: starts[$0.measureIndex]! + $0.onset) }
            .sorted { ($0.start, $0.note.midi) < ($1.start, $1.note.midi) }
        // A tie holds the key on: from the last note backwards, so that each one knows when the next ends.
        struct Key: Hashable { var staff: Int; var midi: Int; var at: Rational }
        var tied: [Key: Rational] = [:]
        var ends: [String: Rational] = [:]
        for (n, start) in notes.reversed() {
            let end = start + n.duration
            ends[n.id] = tied[Key(staff: n.staff, midi: n.midi, at: end)] ?? end
            if !n.isAttack { tied[Key(staff: n.staff, midi: n.midi, at: start)] = ends[n.id]! }
        }
        var out: [HeldPair] = []
        var down: [Hand: [Sounding]] = [:]
        for (n, start) in notes where n.isAttack {
            guard let finger = numbers[n.id] else { continue }
            var others = (down[n.hand] ?? []).filter { $0.end > start }
            for o in others where o.note.midi != n.midi {
                let mine = (midi: n.midi, finger: finger), its = (midi: o.note.midi, finger: o.finger)
                let (low, high) = n.midi < o.note.midi ? (mine, its) : (its, mine)
                let kind: HeldPair.Kind
                if low.finger == high.finger { kind = .sameFinger }
                else if (low.finger < high.finger) != (n.hand == .right) { kind = .crossed }
                else if !FingeringRules.withinReach(finger: low.finger, midi: low.midi, finger: high.finger, midi: high.midi, hand: n.hand) { kind = .tooWide }
                else { continue }
                out.append(HeldPair(kind: kind, bar: score.measures[n.measureIndex].number, hand: n.hand, low: low, high: high,
                                    together: o.start == start))
            }
            others.append(Sounding(note: n, start: start, end: ends[n.id]!, finger: finger))
            down[n.hand] = others
        }
        return out
    }

    /// The numbers on the drawn music, by note id: the practice screen's own notation file, read back in.
    static func printed(_ piece: SongEntry, size: HandSize) -> [String: Int] {
        let xml = piece.notation(chordNames: true, fingering: true, handSize: size)
        guard let read = try? ScoreImporter.importXML(Data(xml.utf8), fallbackTitle: piece.title) else { return [:] }
        struct Key: Hashable { var measure: Int; var onset: Rational; var staff: Int; var midi: Int }
        var byKey: [Key: [Int?]] = [:]
        for n in read.score.notes where n.isAttack {
            byKey[Key(measure: n.measureIndex, onset: n.onset, staff: n.staff, midi: n.midi), default: []].append(n.finger)
        }
        var out: [String: Int] = [:]
        for n in piece.score.notes where n.isAttack {
            // A key doubled in two voices has a number on each.
            guard let numbers = byKey[Key(measure: n.measureIndex, onset: n.onset, staff: n.staff, midi: n.midi)] else { continue }
            let wanted = n.finger
            if let f = numbers.compactMap({ $0 }).first(where: { $0 == wanted }) ?? numbers.compactMap({ $0 }).first { out[n.id] = f }
        }
        return out
    }
}
