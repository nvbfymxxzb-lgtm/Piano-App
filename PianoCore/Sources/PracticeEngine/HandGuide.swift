import Foundation
import MusicModel

/// The hand-position guide (wishlist item 0). Advice from the score's fingering only: the app cannot see the hands,
/// so it never knows which finger was used or where they really are.
///
/// A "shift" is a note whose suggested finger puts the hand on a different five-key span from the note before it.
/// Finger 1 is the thumb. In the right hand the thumb is the lowest of the five keys; in the left hand it is the highest.
/// A thumb passing under or over onto a neighbouring key is not announced as a move, but the five-key span still follows
/// the fingering, because the keys under the hand have changed.
public enum HandGuide {
    /// White-key index of a MIDI note. A black key counts as the white key below it.
    static func whiteIndex(_ midi: Int) -> Int {
        let order = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]   // pitch class -> white key within the octave
        return (midi / 12) * 7 + order[((midi % 12) + 12) % 12]
    }

    /// MIDI number of a white key. `whiteIndex` of the result is `white` for every key on a piano.
    static func midiOfWhite(_ white: Int) -> Int {
        let octave = white >= 0 ? white / 7 : (white - 6) / 7
        let degree = white - octave * 7
        let semis = [0, 2, 4, 5, 7, 9, 11]
        return octave * 12 + semis[degree]
    }

    /// The lowest white key of the five-key span, when this note is played with this finger.
    static func positionWhite(midi: Int, finger: Int, hand: Hand) -> Int {
        let white = whiteIndex(midi)
        if hand == .right { return white - (finger - 1) }
        return white - (5 - finger)
    }

    /// The five white keys the suggested fingering covers for one note. Nil when the note has no finger.
    public static func span(midi: Int, finger: Int, hand: Hand) -> HandSpan? {
        guard (1...5).contains(finger) else { return nil }
        let low = positionWhite(midi: midi, finger: finger, hand: hand)
        return HandSpan(hand: hand, lowMidi: midiOfWhite(low), highMidi: midiOfWhite(low + 4))
    }

    /// The attacks (ids) before which the hand must move, per hand. Attacks without a finger, and chords (a second
    /// note at the same time as the first), are skipped: they neither start nor end a position.
    public static func shiftIds(_ attacks: [ExpectedAttack]) -> Set<String> {
        var out = Set<String>()
        for hand in [Hand.right, Hand.left] {
            var last: (position: Int, finger: Int, midi: Int)?
            var lastTime: Int64?
            for a in attacks.filter({ $0.hand == hand }).sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
                if lastTime == a.timeUs { continue }    // a chord note
                lastTime = a.timeUs
                guard let finger = a.finger else { continue }
                let here = positionWhite(midi: a.midi, finger: finger, hand: hand)
                if let prev = last, prev.position != here {
                    // A thumb passing under or over the hand for a neighbouring key is part of moving along, not a new place.
                    let thumbPass = (finger == 1 || prev.finger == 1) && abs(a.midi - prev.midi) <= 3
                    // One white key of difference is a small reach inside the same hand, as in a broken chord
                    // fingered 1–3–5. It is not a new place, so it is not announced as a move.
                    let smallReach = abs(here - prev.position) <= 1
                    if !thumbPass && !smallReach { out.insert(a.id) }
                }
                last = (here, finger, a.midi)
            }
        }
        return out
    }

    /// The shift to speak while these notes are on screen.
    ///
    /// A shift is announced on the fingered note before it, and again when the shift note itself is due.
    /// In Wait mode that is while the previous note is still waiting. In time, it is during the previous note,
    /// so the hand can move before the new key. A shift with nothing before it is announced on its own note.
    public static func announcedShift(among due: [ExpectedAttack], in attacks: [ExpectedAttack], shifts: Set<String>) -> ExpectedAttack? {
        if let here = due.first(where: { shifts.contains($0.id) && $0.finger != nil }) { return here }
        guard let now = due.map(\.timeUs).max() else { return nil }
        let later = attacks.filter { $0.timeUs > now && $0.finger != nil }
        guard let nextTime = later.map(\.timeUs).min() else { return nil }
        return later.first { $0.timeUs == nextTime && shifts.contains($0.id) }
    }

    /// The five-key span in force for each hand at a moment.
    /// Uses the latest fingered single note at or before `timeUs`. A hand with none yet uses its next fingered note,
    /// so the outline is already there before the first note. Chords carry no fingering and do not move the span.
    public static func spans(in attacks: [ExpectedAttack], atUs time: Int64) -> [HandSpan] {
        var latest: [Hand: HandSpan] = [:]
        var upcoming: [Hand: HandSpan] = [:]
        var lastTime: [Hand: Int64] = [:]
        for a in attacks.sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
            if lastTime[a.hand] == a.timeUs { continue }
            lastTime[a.hand] = a.timeUs
            guard let finger = a.finger, let span = span(midi: a.midi, finger: finger, hand: a.hand) else { continue }
            if a.timeUs <= time { latest[a.hand] = span }
            else if upcoming[a.hand] == nil { upcoming[a.hand] = span }
        }
        return [Hand.right, Hand.left].compactMap { latest[$0] ?? upcoming[$0] }
    }

    /// The shift set and the fingered notes of one passage, built once.
    /// Each later question is a binary search on that list, so a long piece does not sort every note again.
    /// The answers match `shiftIds`, `spans(in:atUs:)` and `announcedShift(among:in:shifts:)`.
    public struct Prepared: Sendable {
        public let shifts: Set<String>
        /// The lowest note at each time that has a finger the five-key span can use, earliest first.
        public let fingeredSingles: [ExpectedAttack]
        /// The earliest attack in the passage, or 0 when there is none. This is the moment used before the first note.
        public let openingUs: Int64
        private let rightSingles: [ExpectedAttack]
        private let leftSingles: [ExpectedAttack]
        /// Every attack that has a finger, stable-sorted by time. A chord tone with a finger still marks the next time,
        /// even though it does not move the five-key span, so the cue stays on the same note as `announcedShift`.
        private let fingeredByTime: [ExpectedAttack]

        public init(attacks: [ExpectedAttack]) {
            shifts = HandGuide.shiftIds(attacks)
            openingUs = attacks.map(\.timeUs).min() ?? 0
            var singles: [ExpectedAttack] = []
            var lastTime: [Hand: Int64] = [:]
            for a in attacks.sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
                if lastTime[a.hand] == a.timeUs { continue }
                lastTime[a.hand] = a.timeUs
                guard let finger = a.finger, HandGuide.span(midi: a.midi, finger: finger, hand: a.hand) != nil else { continue }
                singles.append(a)
            }
            fingeredSingles = singles
            rightSingles = singles.filter { $0.hand == .right }
            leftSingles = singles.filter { $0.hand == .left }
            fingeredByTime = attacks.filter { $0.finger != nil }.sorted { $0.timeUs < $1.timeUs }
        }

        public func spans(atUs time: Int64) -> [HandSpan] {
            [span(in: rightSingles, atUs: time), span(in: leftSingles, atUs: time)].compactMap { $0 }
        }

        public func announcedShift(among due: [ExpectedAttack]) -> ExpectedAttack? {
            if let here = due.first(where: { shifts.contains($0.id) && $0.finger != nil }) { return here }
            guard let now = due.map(\.timeUs).max() else { return nil }
            let start = Prepared.firstIndex(in: fingeredByTime, after: now)
            guard start < fingeredByTime.count else { return nil }
            let nextTime = fingeredByTime[start].timeUs
            var i = start
            while i < fingeredByTime.count, fingeredByTime[i].timeUs == nextTime {
                if shifts.contains(fingeredByTime[i].id) { return fingeredByTime[i] }
                i += 1
            }
            return nil
        }

        private func span(in notes: [ExpectedAttack], atUs time: Int64) -> HandSpan? {
            guard !notes.isEmpty else { return nil }
            let next = Prepared.firstIndex(in: notes, after: time)
            let chosen = next > 0 ? notes[next - 1] : notes[0]
            guard let finger = chosen.finger else { return nil }
            return HandGuide.span(midi: chosen.midi, finger: finger, hand: chosen.hand)
        }

        /// The first note whose time is strictly later than `time`. `notes` is sorted by time.
        private static func firstIndex(in notes: [ExpectedAttack], after time: Int64) -> Int {
            var lo = 0
            var hi = notes.count
            while lo < hi {
                let mid = lo + (hi - lo) / 2
                if notes[mid].timeUs <= time { lo = mid + 1 } else { hi = mid }
            }
            return lo
        }
    }
}

/// The five white keys one hand covers, from the lowest to the highest. The black keys between them are inside the span.
public struct HandSpan: Equatable, Hashable, Sendable {
    public var hand: Hand
    public var lowMidi: Int
    public var highMidi: Int

    public init(hand: Hand, lowMidi: Int, highMidi: Int) {
        self.hand = hand
        self.lowMidi = lowMidi
        self.highMidi = highMidi
    }
}
