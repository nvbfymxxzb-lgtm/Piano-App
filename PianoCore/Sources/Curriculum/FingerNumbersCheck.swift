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
