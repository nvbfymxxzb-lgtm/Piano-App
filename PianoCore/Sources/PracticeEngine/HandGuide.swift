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
