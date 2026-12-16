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
        // Pitch class -> white key within the octave: 0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6 (a switch, not a list built
        // at each call: this runs for every note at every moment).
        let order: Int
        switch ((midi % 12) + 12) % 12 {
        case 0, 1: order = 0
        case 2, 3: order = 1
        case 4: order = 2
        case 5, 6: order = 3
        case 7, 8: order = 4
        case 9, 10: order = 5
        default: order = 6
        }
        return (midi / 12) * 7 + order
    }

    /// MIDI number of a white key. `whiteIndex` of the result is `white` for every key on a piano.
    static func midiOfWhite(_ white: Int) -> Int {
        let octave = white >= 0 ? white / 7 : (white - 6) / 7
        let degree = white - octave * 7
        let semis: Int
        switch degree {   // 0, 2, 4, 5, 7, 9, 11
        case 0: semis = 0
        case 1: semis = 2
        case 2: semis = 4
        case 3: semis = 5
        case 4: semis = 7
        case 5: semis = 9
        default: semis = 11
        }
        return octave * 12 + semis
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
            let mine = attacks.filter { $0.hand == hand }
            for a in ExpectedAttack.inTimeAndKeyOrder(mine) ? mine : mine.sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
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
        /// The drawn hands (`shapes(atUs:)`), one table per hand.
        let shapeTable: HandShapeTable
        /// Every hand shape the passage uses, once each, in the order they first come (both hands): the drawn hands to
        /// work out before a run reaches them (`HandPictureCache.prepare`).
        public let allShapes: [HandShape]

        public init(attacks: [ExpectedAttack], handSize: HandSize = .average) {
            self.init(attacks: attacks, handSize: handSize, pictures: true)
        }

        /// `pictures`: false leaves `allShapes` empty, for the hints (`HandPlaces`), which read the drawn hands but
        /// draw none.
        init(attacks: [ExpectedAttack], handSize: HandSize, pictures: Bool) {
            shifts = HandGuide.shiftIds(attacks)
            let table = HandShapeTable(attacks: attacks, shifts: shifts, size: handSize)
            shapeTable = table
            allShapes = pictures ? table.firstUses : []
            openingUs = attacks.map(\.timeUs).min() ?? 0
            var singles: [ExpectedAttack] = []
            var lastTime: [Hand: Int64] = [:]
            let ordered = ExpectedAttack.inTimeAndKeyOrder(attacks)
            for a in ordered ? attacks : attacks.sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
                if lastTime[a.hand] == a.timeUs { continue }
                lastTime[a.hand] = a.timeUs
                guard let finger = a.finger, HandGuide.span(midi: a.midi, finger: finger, hand: a.hand) != nil else { continue }
                singles.append(a)
            }
            fingeredSingles = singles
            rightSingles = singles.filter { $0.hand == .right }
            leftSingles = singles.filter { $0.hand == .left }
            let fingered = attacks.filter { $0.finger != nil }
            fingeredByTime = ordered ? fingered : fingered.sorted { $0.timeUs < $1.timeUs }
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

        /// Which way the hand goes for a hand move to `attack`: -1 down the keyboard (to the left), +1 up, 0 when the
        /// hand has no earlier place in the passage or does not change it. For the arrow on the move cue.
        public func moveDirection(to attack: ExpectedAttack) -> Int {
            guard let finger = attack.finger, let new = HandGuide.span(midi: attack.midi, finger: finger, hand: attack.hand) else { return 0 }
            let notes = attack.hand == .right ? rightSingles : leftSingles
            let before = Prepared.firstIndex(in: notes, after: attack.timeUs - 1)
            guard before > 0, let finger0 = notes[before - 1].finger,
                  let old = HandGuide.span(midi: notes[before - 1].midi, finger: finger0, hand: attack.hand) else { return 0 }
            return new.lowMidi == old.lowMidi ? 0 : (new.lowMidi > old.lowMidi ? 1 : -1)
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

/// Where each finger of one hand goes at a moment, for the drawn hand on the keyboard (Hand guide, Full).
/// Advice from the score's finger numbers only: the app cannot see the hands.
///
/// Positions use the white-key scale: white key `k` (as `HandGuide.whiteIndex`) has its centre at `k + 0.5`, and a black
/// key's centre is the boundary above the white key below it (`k + 1`). Thumb first. In the right hand the positions
/// rise from thumb to little finger; in the left hand they fall.
public struct HandShape: Equatable, Hashable, Sendable {
    public var hand: Hand
    /// Thumb first, five entries.
    public var positions: [Double]
    /// The key each finger plays near this moment, thumb first. Nil where the place is filled in: a finger with no
    /// note nearby sits on the next key, or evenly between its neighbours.
    public var keys: [Int?]
    /// Thumb first: true where the score itself gives this finger's number. False for a filled-in finger, and for a
    /// chord note the score gives no number, where the finger is the app's suggestion (lowest and highest notes to the
    /// outer fingers).
    public var fromMusic: [Bool]
    /// When the other hand is near, on the white-key scale: the line between the two hands, on this hand's thumb side,
    /// that its picture keeps to its own side of (`HandPicture`'s `room`), so the two drawn hands never lie on top of
    /// each other. Nil when the other hand is far, not shown, or on the little-finger side (the music crosses hands).
    public var room: Double?

    public init(hand: Hand, positions: [Double], keys: [Int?], fromMusic: [Bool]? = nil, room: Double? = nil) {
        self.hand = hand
        self.positions = positions
        self.keys = keys
        self.fromMusic = fromMusic ?? keys.map { $0 != nil }
        self.room = room
    }

    /// The fingers (1 to 5) that play nothing at this moment: their places are filled in.
    public var resting: Set<Int> { Set((1...5).filter { keys[$0 - 1] == nil }) }

    /// True where the music gives this finger's number and key.
    public func isFromMusic(_ finger: Int) -> Bool { (1...5).contains(finger) && fromMusic[finger - 1] }

    /// Suggested fingers for a chord the score gives no fingering, lowest note first. The span rules of
    /// `FingeringRules.chordFingers` (the usual 1-3-5, 1-2-5, 5-3-1, 5-2-1 shapes for triads). A chord wider than
    /// the hand gets the outer notes on the outer fingers, so it is still drawn. Nil for a single note (no way to
    /// tell) or more than five notes.
    public static func suggestedChordFingers(_ midis: [Int], hand: Hand, size: HandSize = .average) -> [Int]? {
        if let fingers = ChordFingerMemo.shared.fingers(midis, hand: hand, size: size) { return fingers }
        let notes = Array(Set(midis)).sorted()
        guard notes.count >= 2, notes.count <= 5, let low = notes.first, let high = notes.last else { return nil }
        let span = high - low
        var upward: [Int]     // thumb-side first, as fingers for the right hand from the lowest note
        switch notes.count {
        case 2: upward = span <= 2 ? [1, 2] : span <= 4 ? [1, 3] : span <= 6 ? [1, 4] : [1, 5]
        case 3: upward = span <= 4 ? [1, 2, 3] : [1, 3, 5]
        case 4: upward = span <= 6 ? [1, 2, 3, 4] : [1, 2, 3, 5]
        default: upward = [1, 2, 3, 4, 5]
        }
        if hand == .right { return upward }
        // Left hand: the thumb takes the top note, so the lowest note gets the outer finger.
        return upward.reversed()
    }

    /// The centre of a key on the white-key scale.
    public static func centre(of midi: Int) -> Double {
        let white = HandGuide.whiteIndex(midi)
        return HandGuide.midiOfWhite(white) == midi ? Double(white) + 0.5 : Double(white) + 1.0
    }

    /// The widest gap, in white keys, allowed between two neighbouring fingers. Thumb to index reaches further.
    static func maxStep(from finger: Int) -> Double { finger == 1 ? 3.0 : 2.0 }

    /// The narrowest gap, in white keys, between two neighbouring fingers: a semitone, a white key and the black key
    /// beside it. Fingers further apart need that much for each finger between, so none is squeezed out.
    static let minStep = 0.5

    /// A finger for a single note the music gives none, `here` on the mirrored scale (`HandShapeTable`): the finger
    /// already over that key in the hand position so far (`placed`); else, beyond the hand, the next finger out, one
    /// for each white key (a scale with no fingering written climbs 1, 2, 3, 4, 5), up to the thumb or little finger;
    /// between fingers, the nearest one. With no position yet, the left hand's little finger and the right hand's
    /// thumb, but only in a passage where that hand has finger numbers or chords somewhere (`fingered`): in one with none there
    /// is nothing to guess from, and no hand is drawn.
    static func suggestedFinger(for here: Double, placed: [Double?], hand: Hand, fingered: Bool) -> Int? {
        let known = (1...5).compactMap { f in placed[f].map { (f, $0) } }
        guard let low = known.min(by: { $0.1 < $1.1 }), let high = known.max(by: { $0.1 < $1.1 }) else {
            return fingered ? (hand == .left ? 5 : 1) : nil
        }
        if let on = known.first(where: { abs($0.1 - here) < 0.01 }) { return on.0 }
        if here < low.1 { return max(1, low.0 - max(1, Int((low.1 - here).rounded()))) }
        if here > high.1 { return min(5, high.0 + max(1, Int((here - high.1).rounded()))) }
        return known.min { abs($0.1 - here) < abs($1.1 - here) }!.0
    }

    /// Fingers for the keys of a chord, by key, keeping those the music gives (`given`): of every order of fingers
    /// that one hand can hold at once (`holds`), the one whose finger steps best match the keys' distances. Nil when
    /// no hand could hold the chord with those fingers.
    static func chordFingers(_ keys: [Int], given: [Int: Int], hand: Hand) -> [Int: Int]? {
        let sign: Double = hand == .right ? 1 : -1
        let order = Array(Set(keys)).sorted { sign * centre(of: $0) < sign * centre(of: $1) }
        guard (1...5).contains(order.count) else { return nil }
        var best: (score: Double, fingers: [Int: Int])?
        func search(_ k: Int, from low: Int, _ chosen: [Int: Int]) {
            if k == order.count {
                guard holds(chosen, hand: hand) else { return }
                var score = 0.0
                for (a, b) in zip(order, order.dropFirst()) {
                    let apart = abs(centre(of: b) - centre(of: a))
                    score += pow(Double(chosen[b]! - chosen[a]!) - apart / 1.5, 2)
                }
                if best == nil || score < best!.score { best = (score, chosen) }
                return
            }
            let left = order.count - k - 1
            for f in low...(5 - left) {
                if let g = given[order[k]], g != f { continue }
                var next = chosen
                next[order[k]] = f
                search(k + 1, from: f + 1, next)
            }
        }
        search(0, from: 1, [:])
        return best?.fingers
    }

    /// Whether a key from another moment would squeeze the hand: closer to a finger already placed than 1.25
    /// semitones a finger step (Minuet in G: 5 on the chord's G while 3 plays A leaves finger 4 over G sharp), unless
    /// the music writes both fingers (then it is the arrangement's own fingering, such as 2 on B then 4 on C). Such a
    /// key is left out: its finger rests in its place in the hand instead.
    static func squeezes(_ midi: Int, finger f: Int, given: Bool, keys: [Int?], givenFingers: [Bool]) -> Bool {
        for g in 1...5 where g != f {
            guard let k = keys[g], !(given && givenFingers[g]) else { continue }
            if Double(abs(midi - k)) < 1.25 * Double(abs(f - g)) - 0.01 { return true }
        }
        return false
    }

    /// How far apart neighbouring fingers lie in a hand at ease, in white keys: thumb to 2 a fourth (C to F), the
    /// others a white key and a half. A hand reaches further (`maxStep`) for notes played together or soon again.
    static func easyStep(from finger: Int) -> Double { finger == 1 ? 3.0 : 1.5 }

    /// Whether a key from another moment, not sounding now, would hold the hand wider than at ease against the
    /// fingers placed (`q`, mirrored scale): Ode to Joy's thumb on the low G, then E F G with 3 4 5 (the hand has gone
    /// back to C, it does not stay stretched an octave for a note already over), or Minuet in G's thumb on the low G
    /// still to come while 3 4 5 play E F♯ G (the hand moves when it gets there). A key the hand plays both before and
    /// after now, a figure it keeps coming back to (The Entertainer's broken octaves), keeps the stretch.
    static func staleStretch(_ note: LiteNote, at here: Double, q: [Double?], notes: [LiteNote], time: Int64) -> Bool {
        guard note.timeUs != time, let f = note.finger else { return false }
        var stretched = false
        for g in 1...5 where g != f {
            guard let there = q[g] else { continue }
            let low = min(f, g), high = max(f, g)
            var easy = 0.0
            for k in low..<high { easy += easyStep(from: k) }
            if abs(there - here) > easy + 0.01 { stretched = true; break }
        }
        guard stretched else { return false }
        // Played again on the other side of now: a figure, which keeps the stretch.
        var before = false, after = false
        for n in notes where n.midi == note.midi && n.finger == f {
            if n.timeUs < time { before = true } else if n.timeUs > time { after = true }
        }
        return !(before && after)
    }

    /// Whether one hand can hold these keys with these fingers at once (`fits`, each against the others).
    static func holds(_ fingers: [Int: Int], hand: Hand) -> Bool {
        let sign: Double = hand == .right ? 1 : -1
        var q = [Double?](repeating: nil, count: 6)
        for (midi, f) in fingers {
            guard (1...5).contains(f), q[f] == nil else { return false }
            q[f] = sign * centre(of: midi)
        }
        return fingers.values.allSatisfy { f in
            var others = q; others[f] = nil
            return fits(finger: f, at: q[f]!, with: others)
        }
    }

    /// Whether finger `f` at `here` (mirrored scale) fits the fingers already placed: in order, with room for the
    /// fingers between them (no two neighbours closer than a semitone: 3 on C sharp and 5 on D would squeeze 4 out),
    /// and within a hand's reach.
    static func fits(finger f: Int, at here: Double, with q: [Double?]) -> Bool {
        for g in 1...5 where g != f {
            guard let other = q[g] else { continue }
            let low = min(f, g), high = max(f, g)
            // The sum of `maxStep` from `low` up to `high`, without building a list (this runs for every note).
            let reach = 2.0 * Double(high - low) + (low == 1 ? maxStep(from: 1) - 2.0 : 0)
            let gap = g > f ? other - here : here - other
            if gap < minStep * Double(high - low) - 0.01 || gap > reach { return false }
        }
        return true
    }

    /// The shape at `time` from the fingered notes of one hand. `notes` are the candidates (the hand's notes in the
    /// current position), and the notes nearest in time win: those due now, then earlier ones, then later ones.
    /// A note that would cross fingers over or stretch past a hand's reach next to a nearer note is left out.
    static func make(hand: Hand, notes: [ExpectedAttack], atUs time: Int64, suggested: Set<String> = []) -> HandShape? {
        var lite: [LiteNote] = []
        lite.reserveCapacity(notes.count)
        for n in notes { lite.append(LiteNote(n, suggested: suggested)) }
        return make(hand: hand, lite: lite, atUs: time)
    }

    /// What `make` reads of a note, as plain values: copying a whole `ExpectedAttack` (three texts) for each note looked
    /// at, at every moment of a piece, was most of the time the drawn hands took to work out.
    struct LiteNote {
        var midi: Int
        var finger: Int?
        var timeUs: Int64
        var durationUs: Int64
        /// The music gives this finger (not the app's suggestion).
        var written: Bool

        init(_ a: ExpectedAttack, suggested: Set<String>) {
            midi = a.midi; finger = a.finger; timeUs = a.timeUs; durationUs = a.durationUs
            written = !suggested.contains(a.id)
        }
    }

    /// `make` from the notes as `LiteNote`s.
    static func make(hand: Hand, lite notes: [LiteNote], atUs time: Int64) -> HandShape? {
        // q rises with the finger number in both hands: the left hand is mirrored.
        let sign: Double = hand == .right ? 1 : -1
        var q = [Double?](repeating: nil, count: 6)
        var keys = [Int?](repeating: nil, count: 6)
        var given = [Bool](repeating: false, count: 6)
        var placedCount = 0
        // The notes are visited by index, nearest first, without copying them (this runs at every moment of a piece).
        for i in nearestFirst(notes, atUs: time) {
            if placedCount == 5 { break }
            let note = notes[i]
            guard let f = note.finger, f >= 1, f <= 5, q[f] == nil else { continue }
            let here = sign * centre(of: note.midi)
            let now = note.timeUs <= time && time < note.timeUs + max(note.durationUs, 1)
            guard fits(finger: f, at: here, with: q) else { continue }
            let written = note.written
            guard now || !squeezes(note.midi, finger: f, given: written, keys: keys, givenFingers: given),
                  now || !staleStretch(note, at: here, q: q, notes: notes, time: time) else { continue }
            q[f] = here; keys[f] = note.midi; given[f] = written
            placedCount += 1
        }
        var known: [Int] = []
        for f in 1...5 where q[f] != nil { known.append(f) }
        guard let first = known.first, let last = known.last else { return nil }
        // Fill in: one white key further for each finger outside the known ones, evenly between known ones.
        func nextUp(_ p: Double) -> Double { (p + 0.5).rounded(.down) + 0.5 }
        func nextDown(_ p: Double) -> Double { (p - 0.5).rounded(.up) - 0.5 }
        var f = first - 1
        while f >= 1 { q[f] = nextDown(q[f + 1]!); f -= 1 }
        f = last + 1
        while f <= 5 { q[f] = nextUp(q[f - 1]!); f += 1 }
        var k = 1
        while k < known.count {
            let a = known[k - 1], b = known[k]
            k += 1
            guard b - a > 1 else { continue }
            // Fingers that play nothing rest evenly between the playing fingers either side, as a stretched hand holds
            // them (UX plan 7.2). Not moved onto the nearest white key: in a stretch such as an octave from thumb to
            // little finger that left two fingers touching and a wide gap beside them.
            let qa = q[a]!, qb = q[b]!
            for g in (a + 1)..<b { q[g] = qa + (qb - qa) * Double(g - a) / Double(b - a) }
        }
        // Plain lists rather than `map` and slices: this runs at every moment of a piece.
        return HandShape(hand: hand, positions: [sign * q[1]!, sign * q[2]!, sign * q[3]!, sign * q[4]!, sign * q[5]!],
                         keys: [keys[1], keys[2], keys[3], keys[4], keys[5]], fromMusic: [given[1], given[2], given[3], given[4], given[5]])
    }

    /// The indices of `notes` in the order they shape the hand at `time`: those at or before it, nearest first, then those after it,
    /// nearest first; at the same time the lower key first. Notes already in time order (as `HandShapeTable` keeps
    /// them) are put in that order without sorting, which a long piece calls tens of thousands of times.
    static func nearestFirst(_ notes: [LiteNote], atUs time: Int64) -> [Int] {
        var inOrder = true
        var i = 1
        while i < notes.count {
            let a = notes[i - 1], b = notes[i]
            if a.timeUs > b.timeUs || (a.timeUs == b.timeUs && a.midi > b.midi) { inOrder = false; break }
            i += 1
        }
        guard inOrder else {
            return notes.indices.sorted { x, y in
                let a = notes[x], b = notes[y]
                let la = a.timeUs > time, lb = b.timeUs > time
                if la != lb { return !la }
                let da = abs(a.timeUs - time), db = abs(b.timeUs - time)
                if da != db { return da < db }
                if a.midi != b.midi { return a.midi < b.midi }
                return x < y
            }
        }
        var out: [Int] = []
        out.reserveCapacity(notes.count)
        // Up to `time`, latest first, each moment's notes lowest key first.
        var due = 0
        while due < notes.count, notes[due].timeUs <= time { due += 1 }
        var end = due
        while end > 0 {
            var start = end - 1
            while start > 0, notes[start - 1].timeUs == notes[end - 1].timeUs { start -= 1 }
            for k in start..<end { out.append(k) }
            end = start
        }
        for k in due..<notes.count { out.append(k) }
        return out
    }

    /// The closest two fingers of different hands may be drawn, in white keys, unless both play now: two thumbs on
    /// neighbouring white keys.
    public static let handGap = 1.0
    /// How far a thumb that plays nothing, tucked under the hand for want of room beside it, sits from the index
    /// finger, in white keys: under the 0.15 of a key within which `HandPicture` draws a thumb under the hand.
    static let tuck = 0.14
    /// How near the other hand must be (white keys between the hands' nearest fingers) for a hand to be given `room`.
    static let roomWithin = 3.0

    /// Both hands' shapes at `time`, chosen together so that neither is drawn on the other's keys (the owner, 13
    /// December: in Chopin's Prelude in E minor the right thumb was drawn on B3, under the left hand, from a note bars
    /// away). Each hand's candidates are as in `make`, in the same order, and with no note near the other hand the
    /// shapes are `make`'s. A note sounding at `time` is the music and
    /// is kept even when the hands are close or cross. Any other note, earlier or later, is kept only when it is at
    /// least `handGap` from the other hand's notes (those sounding, and those already kept) on its own side. Fingers
    /// that play nothing, filled in on the thumb side, keep clear of the other hand the same way, closing in on the
    /// hand's own fingers instead (never nearer than `minStep`). Each hand gets `room` when the other is near.
    /// `crowded` is true for a hand whose every note lay on the other hand's keys: it keeps its nearest note.
    static func pair(right: [ExpectedAttack], left: [ExpectedAttack], atUs time: Int64, suggested: Set<String> = [])
        -> (shapes: (right: HandShape?, left: HandShape?), crowded: [Bool]) {
        func sounding(_ a: ExpectedAttack) -> Bool { a.timeUs <= time && time < a.timeUs + max(a.durationUs, 1) }
        func before(_ a: ExpectedAttack, _ b: ExpectedAttack) -> Bool {
            let la = a.timeUs > time, lb = b.timeUs > time
            if la != lb { return !la }
            let da = abs(a.timeUs - time), db = abs(b.timeUs - time)
            if da != db { return da < db }
            if a.midi != b.midi { return a.midi < b.midi }
            return a.hand == .right && b.hand == .left
        }
        let lite = [right.map { LiteNote($0, suggested: suggested) }, left.map { LiteNote($0, suggested: suggested) }]
        let fingered = (right + left).filter { $0.finger.map { (1...5).contains($0) } ?? false }
        let ordered = fingered.sorted(by: before)
        // The keys each hand plays now, on the white-key scale.
        // The keys each hand plays now, on the white-key scale, and the nearest one to the other hand so far: the right
        // hand's lowest, the left hand's highest (with those kept below).
        var now: [Set<Double>] = [[], []]
        var near = [Double.infinity, -Double.infinity]
        for note in fingered where sounding(note) {
            let h = note.hand == .right ? 0 : 1, at = centre(of: note.midi)
            now[h].insert(at)
            near[h] = h == 0 ? min(near[h], at) : max(near[h], at)
        }
        // q rises with the finger number in both hands: the left hand is mirrored. Index 0 is the right hand.
        func sign(_ h: Int) -> Double { h == 0 ? 1 : -1 }
        var q = [[Double?]](repeating: [Double?](repeating: nil, count: 6), count: 2)
        var keys = [[Int?]](repeating: [Int?](repeating: nil, count: 6), count: 2)
        var given = [[Bool]](repeating: [Bool](repeating: false, count: 6), count: 2)
        var held: [[ExpectedAttack]] = [[], []]
        var blocked = [[Bool]](repeating: [Bool](repeating: false, count: 6), count: 2)
        for note in ordered {
            let h = note.hand == .right ? 0 : 1
            guard let f = note.finger, q[h][f] == nil, !blocked[h][f] else { continue }
            let at = centre(of: note.midi), here = sign(h) * at
            guard fits(finger: f, at: here, with: q[h]) else { continue }
            if !sounding(note), squeezes(note.midi, finger: f, given: !suggested.contains(note.id), keys: keys[h], givenFingers: given[h]) { continue }
            if !sounding(note), staleStretch(LiteNote(note, suggested: suggested), at: here, q: q[h], notes: lite[h], time: time) { continue }
            if !sounding(note) {
                // Clear of the other hand on this hand's side: right of the left hand, left of the right hand. A finger
                // whose nearest note is not plays nothing here: a note further off would only mix two chords.
                let clash = sign(h) * (at - near[1 - h]) < handGap - 0.01
                if clash { held[h].append(note); blocked[h][f] = true; continue }
            }
            q[h][f] = here; keys[h][f] = note.midi; given[h][f] = !suggested.contains(note.id)
            near[h] = h == 0 ? min(near[h], at) : max(near[h], at)
        }
        // A hand whose every note would lie on the other hand's keys keeps its nearest one: it is drawn where the
        // music puts it rather than not at all.
        var crowded = [false, false]
        for h in 0..<2 where !(1...5).contains(where: { q[h][$0] != nil }) {
            if let note = held[h].first, let f = note.finger {
                crowded[h] = true
                q[h][f] = sign(h) * centre(of: note.midi); keys[h][f] = note.midi; given[h][f] = !suggested.contains(note.id)
            }
        }
        let known = (0..<2).map { h in (1...5).filter { q[h][$0] != nil } }
        // A hand that plays something now stays on its keys; one that plays nothing now may wait beside the other.
        let playsNow = (0..<2).map { h in (1...5).contains { f in keys[h][f].map { k in now[h].contains(centre(of: k)) } ?? false } }
        // The nearest finger each hand plays, on the white-key scale (right: its lowest; left: its highest).
        let nearest: [Double?] = (0..<2).map { h in known[h].first.map { sign(h) * q[h][$0]! } }
        let apart = nearest[0].flatMap { r in nearest[1].map { r - $0 } }
        // Where the fingers filled in on each hand's thumb side may reach to, as q: past the other hand's nearest finger
        // by `handGap`, or, when both hands have such fingers, each to its own side of the middle.
        var bound: [Double?] = [nil, nil]
        if let apart, apart > 0, let r = nearest[0], let l = nearest[1] {
            let restR = (known[0].first ?? 1) > 1, restL = (known[1].first ?? 1) > 1
            let middle = (r + l) / 2
            bound[0] = restL ? middle + handGap / 2 : l + handGap
            bound[1] = -(restR ? middle - handGap / 2 : r - handGap)
        }
        func nextUp(_ p: Double) -> Double { (p + 0.5).rounded(.down) + 0.5 }
        func nextDown(_ p: Double) -> Double { (p - 0.5).rounded(.up) - 0.5 }
        var shapes: [HandShape?] = [nil, nil]
        for h in 0..<2 {
            guard let first = known[h].first, let last = known[h].last else { continue }
            // Fill in: one white key further for each finger outside the known ones, evenly between known ones.
            if first > 1 {
                for f in stride(from: first - 1, through: 1, by: -1) {
                    let next = q[h][f + 1]!
                    var place = nextDown(next)
                    if playsNow[h], let b = bound[h], place < b {
                        // No room outside the hand: a thumb tucks in under the index finger (drawn under the palm,
                        // `HandPicture.thumbUnder`); another finger closes up to its neighbour.
                        place = f == 1 && next - minStep < b ? next - tuck : min(b, next - minStep)
                    }
                    q[h][f] = place
                }
            }
            if last < 5 { for f in (last + 1)...5 { q[h][f] = nextUp(q[h][f - 1]!) } }
            for (a, b) in zip(known[h], known[h].dropFirst()) where b - a > 1 {
                // Fingers that play nothing rest evenly between the playing fingers either side, as a stretched hand holds
                // them (UX plan 7.2). Not moved onto the nearest white key: in a stretch such as an octave from thumb to
                // little finger that left two fingers touching and a wide gap beside them.
                let qa = q[h][a]!, qb = q[h][b]!
                for f in (a + 1)..<b { q[h][f] = qa + (qb - qa) * Double(f - a) / Double(b - a) }
            }
            shapes[h] = HandShape(hand: h == 0 ? .right : .left, positions: (1...5).map { sign(h) * q[h][$0]! },
                                  keys: Array(keys[h][1...5]), fromMusic: Array(given[h][1...5]))
        }
        // A hand that plays nothing now and would be drawn within `handGap` of the other, or across it (its notes, from
        // before or after, are where the other hand plays now: Für Elise's E and D sharp passed between the hands), waits
        // beside the other hand instead: moved away by whole white keys, its fingers playing nothing.
        if let r = shapes[0], let l = shapes[1], playsNow[0] != playsNow[1] {
            let w = playsNow[0] ? 1 : 0
            let gap = r.positions.min()! - l.positions.max()!
            if gap < handGap - 0.01 {
                let move = (handGap - gap).rounded(.up) * (w == 0 ? 1 : -1)
                let waiting = w == 0 ? r : l
                shapes[w] = HandShape(hand: waiting.hand, positions: waiting.positions.map { $0 + move }, keys: [nil, nil, nil, nil, nil],
                                      fromMusic: [false, false, false, false, false])
            }
        }
        // The line between the hands, when they are near and in order: halfway between their nearest fingers.
        if let r = shapes[0], let l = shapes[1], let low = r.positions.min(), let high = l.positions.max(),
           low > high, low - high < roomWithin {
            let middle = (low + high) / 2
            shapes[0]?.room = middle
            shapes[1]?.room = middle
        }
        return ((shapes[0], shapes[1]), crowded)
    }
}

extension HandGuide.Prepared {
    /// The hand shapes in force at `time`, right hand first. See `HandShape`.
    public func shapes(atUs time: Int64) -> [HandShape] {
        [shapeTable.right, shapeTable.left].compactMap { $0.shape(atUs: time) }
    }
}

/// Hand shapes worked out once per passage, at each moment a fingered note of either hand starts.
struct HandShapeTable: Sendable {
    struct PerHand: Sendable {
        var times: [Int64] = []
        var shapes: [HandShape?] = []

        func shape(atUs time: Int64) -> HandShape? {
            guard !times.isEmpty else { return nil }
            var lo = 0, hi = times.count
            while lo < hi {
                let mid = lo + (hi - lo) / 2
                if times[mid] <= time { lo = mid + 1 } else { hi = mid }
            }
            // Before the first note: the opening shape, so the hand is already there.
            if lo == 0 { return shapes.first(where: { $0 != nil }) ?? nil }
            for i in stride(from: lo - 1, through: 0, by: -1) where shapes[i] != nil { return shapes[i] }
            return nil
        }
    }
    var right = PerHand()
    var left = PerHand()

    /// Each shape once, both hands, in the order they first come; at the same moment the right hand first.
    var firstUses: [HandShape] {
        var timed: [(time: Int64, order: Int, shape: HandShape)] = []
        for (order, table) in [right, left].enumerated() {
            for (time, shape) in zip(table.times, table.shapes) {
                if let shape { timed.append((time, order, shape)) }
            }
        }
        timed.sort { ($0.time, $0.order) < ($1.time, $1.order) }
        var seen = Set<HandShape>()
        return timed.compactMap { seen.insert($0.shape).inserted ? $0.shape : nil }
    }

    /// How many notes either side of a moment can shape the hand.
    static let window = 16

    /// A thumb that plays nothing stays on the key it was on while that still fits the hand (in order, within
    /// reach of the fingers that play, and on its own side of the other hand's line), instead of following finger 2
    /// one key at a time: the hand does not move for it, and the hints, read from the drawn hands (`HandPlaces`), do
    /// not call it a move (the owner, 14 December 2026).
    static func steadyThumb(_ table: PerHand) -> PerHand {
        var out = table
        var previous: HandShape?
        for i in out.shapes.indices {
            guard var shape = out.shapes[i] else { continue }
            defer { previous = out.shapes[i] }
            guard let before = previous, shape.keys[0] == nil, before.positions[0] != shape.positions[0] else { continue }
            let sign: Double = shape.hand == .right ? 1 : -1
            let kept = before.positions[0]
            // Only a short way: a jump of the hand moves the thumb with it.
            guard abs(kept - shape.positions[0]) <= 1.01 else { continue }
            var q = [Double?](repeating: nil, count: 6)
            for f in 2...5 where shape.keys[f - 1] != nil { q[f] = sign * shape.positions[f - 1] }
            guard HandShape.fits(finger: 1, at: sign * kept, with: q), sign * kept < sign * shape.positions[1] - 0.49 else { continue }
            if let room = shape.room, sign * (kept - room) < 0.5 { continue }
            shape.positions[0] = kept
            out.shapes[i] = shape
        }
        return out
    }

    /// One hand's fingered notes (chords given suggested fingers), in time order, and the hand position each belongs to.
    struct Notes {
        var notes: [ExpectedAttack] = []
        var position: [Int] = []
        var suggested = Set<String>()
        /// `notes` as `HandShape.LiteNote`s, for `HandShape.make`.
        var lite: [HandShape.LiteNote] = []

        init(notes: [ExpectedAttack] = [], position: [Int] = [], suggested: Set<String> = []) {
            self.notes = notes
            self.position = position
            self.suggested = suggested
            lite.reserveCapacity(notes.count)
            for n in notes { lite.append(HandShape.LiteNote(n, suggested: suggested)) }
        }

        /// The notes that shape the hand at `time`: the nearest notes of the position it is in, so a long stretch stays
        /// quick to work out.
        func window(atUs time: Int64) -> [ExpectedAttack] { Array(notes[windowRange(atUs: time)]) }

        /// `window` as `LiteNote`s.
        func liteWindow(atUs time: Int64) -> [HandShape.LiteNote] { Array(lite[windowRange(atUs: time)]) }

        /// Where `window`'s notes are in `notes`.
        func windowRange(atUs time: Int64) -> Range<Int> {
            guard !notes.isEmpty else { return 0..<0 }
            var due = 0           // index of the first note later than time
            var hi = notes.count
            while due < hi {
                let mid = due + (hi - due) / 2
                if lite[mid].timeUs <= time { due = mid + 1 } else { hi = mid }
            }
            let here = position[max(due - 1, 0)]
            var low = max(due - 1, 0)
            while low > 0 && low > due - HandShapeTable.window && position[low - 1] == here { low -= 1 }
            var high = due
            while high < notes.count && high < due + HandShapeTable.window && position[high] == here { high += 1 }
            return low..<high
        }

        /// The first notes of the next hand position after `time`, where the hand goes next.
        func nextWindow(atUs time: Int64) -> [ExpectedAttack] {
            guard let due = notes.firstIndex(where: { $0.timeUs > time }) else { return [] }
            let current = position[max(due - 1, 0)]
            guard let start = position[due...].firstIndex(where: { $0 != current }) else { return [] }
            var end = start
            while end < notes.count && end < start + HandShapeTable.window && position[end] == position[start] { end += 1 }
            return Array(notes[start..<end])
        }
    }

    /// One hand's notes with a finger, sorted by time then key: the score's finger numbers, and suggested fingers for
    /// a chord that has none (`suggested` holds those notes' ids). The hand-position hints (`HandPlaces`) start from
    /// this list. The drawn hands go further (`init`): they also suggest fingers for single notes and for chords
    /// fingered in part, so each key asked for has a drawn finger on it.
    static func fingeredNotes(_ attacks: [ExpectedAttack], hand: Hand, size: HandSize) -> (notes: [ExpectedAttack], suggested: Set<String>) {
        // A chord with no finger numbers gets suggested ones, so the hand is drawn on it too.
        var suggested = Set<String>()
        var withFingers: [ExpectedAttack] = []
        for (_, group) in Dictionary(grouping: attacks.filter { $0.hand == hand }, by: \.timeUs) {
            let unfingered = group.filter { $0.finger == nil }.sorted { $0.midi < $1.midi }
            if unfingered.count == group.count, let fingers = HandShape.suggestedChordFingers(Set(group.map(\.midi)).sorted(), hand: hand, size: size),
               fingers.count == Set(group.map(\.midi)).count {
                let byMidi = Dictionary(zip(Set(group.map(\.midi)).sorted(), fingers), uniquingKeysWith: { a, _ in a })
                for var note in unfingered {
                    note.finger = byMidi[note.midi]
                    suggested.insert(note.id)
                    withFingers.append(note)
                }
            }
            withFingers.append(contentsOf: group.filter { $0.finger.map { (1...5).contains($0) } ?? false })
        }
        return (withFingers.sorted { ($0.timeUs, $0.midi, $0.id) < ($1.timeUs, $1.midi, $1.id) }, suggested)
    }

    /// The hand position of each note of `fingeredNotes`, numbered from 0. One hand position lasts while each new note
    /// fits the fingers placed since it began (in order and within reach). A stretch stays one spread position; a
    /// thumb passing under, or a jump, starts a new one.
    static func positionNumbers(_ notes: [ExpectedAttack], hand: Hand) -> [Int] {
        let sign: Double = hand == .right ? 1 : -1
        var position = [Int](repeating: 0, count: notes.count)
        var placed = [Double?](repeating: nil, count: 6)
        var current = 0
        for (i, note) in notes.enumerated() {
            let f = note.finger!, here = sign * HandShape.centre(of: note.midi)
            var others = placed; others[f] = nil
            if !HandShape.fits(finger: f, at: here, with: others) {
                current += 1
                placed = [Double?](repeating: nil, count: 6)
            }
            placed[f] = here
            position[i] = current
        }
        return position
    }

    /// `min()` and `max()` of a hand's five positions, as plain loops (this runs at every moment of a piece).
    static func lowest(_ p: [Double]) -> Double? {
        guard var m = p.first else { return nil }
        for x in p where x < m { m = x }
        return m
    }
    static func highest(_ p: [Double]) -> Double? {
        guard var m = p.first else { return nil }
        for x in p where x > m { m = x }
        return m
    }

    /// A chord's keys, lowest first, each once.
    static func sortedKeys(_ group: [ExpectedAttack]) -> [Int] {
        var keys: [Int] = []
        keys.reserveCapacity(group.count)
        for a in group {
            // Insertion into a short sorted list, skipping a key already there.
            var i = keys.count
            while i > 0 && keys[i - 1] > a.midi { i -= 1 }
            if i > 0 && keys[i - 1] == a.midi { continue }
            keys.insert(a.midi, at: i)
        }
        return keys
    }

    /// The moments notes start, each once, in time order. `notes` are in time order (as `init` builds them).
    static func distinctTimes(_ notes: [ExpectedAttack]) -> [Int64] {
        var out: [Int64] = []
        var last = Int64.min
        for i in 0..<notes.count {
            let t = notes[i].timeUs
            if !out.isEmpty && t == last { continue }
            if !out.isEmpty && t < last { return Array(Set(notes.map(\.timeUs))).sorted() }
            out.append(t)
            last = t
        }
        return out
    }

    /// Two time-ordered lists of distinct moments as one, each moment once.
    static func merged(_ a: [Int64], _ b: [Int64]) -> [Int64] {
        var out: [Int64] = []
        out.reserveCapacity(a.count + b.count)
        var i = 0, j = 0
        while i < a.count || j < b.count {
            let next: Int64
            if j == b.count || (i < a.count && a[i] <= b[j]) { next = a[i]; i += 1 } else { next = b[j]; j += 1 }
            if out.last != next { out.append(next) }
        }
        return out
    }

    init(attacks: [ExpectedAttack], shifts: Set<String>, size: HandSize = .average) {
        var hands: [Notes] = []
        for hand in [Hand.right, .left] {
            // q rises with the finger number in both hands: the left hand is mirrored.
            let sign: Double = hand == .right ? 1 : -1
            var suggested = Set<String>()
            var notes: [ExpectedAttack] = []
            // One hand position lasts while each new note fits the fingers placed since it began (in order and
            // within reach). A stretch stays one spread position; a thumb passing under, or a jump, starts a new one.
            var position: [Int] = []
            var placed = [Double?](repeating: nil, count: 6)
            // The key and whether the finger is the app's suggestion, for each finger placed.
            var placedKey = [Int?](repeating: nil, count: 6)
            var placedSuggested = [Bool](repeating: false, count: 6)
            var current = 0
            let groups = ExpectedAttack.groupedByTime(attacks.filter { $0.hand == hand })
            var chordCache: [[Int]: [Int: Int]] = [:]
            // Whether this hand has finger numbers to go by: written ones, or chords, which get suggested ones.
            let handFingered = attacks.contains { $0.hand == hand && $0.finger != nil } || groups.contains { $0.value.count > 1 }
            for (_, group) in groups {
                // Notes the music gives no finger get one, so the hand is drawn on every key it is asked to play (the
                // owner, 14 December 2026: the A minor warm-up's left-hand bass notes, which have none, left the drawn
                // left hand where the scale ended). The app's suggestion, drawn as such (`HandShape.fromMusic`).
                // Each note's finger by its place in `group` (plain loops: this runs for every moment of a piece).
                var fingers = [Int?](repeating: nil, count: group.count)
                var anyUnfingered = false
                for i in 0..<group.count {
                    let f = group[i].finger
                    fingers[i] = f
                    if f == nil { anyUnfingered = true }
                }
                let keys = group.count == 1 ? [group[0].midi] : HandShapeTable.sortedKeys(group)
                if anyUnfingered {
                    var byMidi: [Int: Int] = [:]
                    if keys.count == 1 {
                        byMidi[keys[0]] = HandShape.suggestedFinger(for: sign * HandShape.centre(of: keys[0]), placed: placed, hand: hand,
                                                                        fingered: handFingered)
                    } else {
                        var given: [Int: Int] = [:]
                        for a in group { if let f = a.finger { given[a.midi] = f } }
                        // The same chord, fingered the same way, comes back often (a rag's left hand): worked out once.
                        let cacheKey = keys + [-1] + given.sorted { $0.key < $1.key }.flatMap { [$0.key, $0.value] }
                        if let known = chordCache[cacheKey] {
                            byMidi = known
                        } else {
                            // A chord with no finger numbers: the usual chord fingers (`FingeringRules`) when a hand can
                            // hold them. Otherwise, and for a chord fingered only in part, the fingers a hand can hold that
                            // keep the music's (`chordFingers`); for a chord no hand can hold, the outer fingers on its
                            // outer notes.
                            if given.isEmpty, let chord = HandShape.suggestedChordFingers(keys, hand: hand, size: size), chord.count == keys.count,
                               HandShape.holds(Dictionary(zip(keys, chord), uniquingKeysWith: { a, _ in a }), hand: hand) {
                                byMidi = Dictionary(zip(keys, chord), uniquingKeysWith: { a, _ in a })
                            } else if let found = HandShape.chordFingers(keys, given: given, hand: hand) {
                                byMidi = found
                            } else if given.isEmpty, let lo = keys.first, let hi = keys.last,
                                      let outer = HandShape.chordFingers([lo, hi], given: [:], hand: hand) {
                                byMidi = outer
                            }
                            for (midi, f) in given { byMidi[midi] = f }
                            chordCache[cacheKey] = byMidi
                        }
                    }
                    for i in 0..<group.count where group[i].finger == nil {
                        if let f = byMidi[group[i].midi] { fingers[i] = f; suggested.insert(group[i].id) }
                    }
                }
                // The notes struck together move the hand together: if one does not fit the position so far, the
                // whole chord starts the next one (it used to split, and the notes placed first were left out).
                var struck: [ExpectedAttack] = []
                struck.reserveCapacity(group.count)
                for i in 0..<group.count {
                    guard let f = fingers[i], f >= 1, f <= 5 else { continue }
                    var note = group[i]
                    note.finger = f
                    struck.append(note)
                }
                // Lowest key first (then by id). A timeline's chord is already in that order: only checked, then.
                if struck.count > 1 {
                    var sorted = true
                    for i in 1..<struck.count where struck[i].midi < struck[i - 1].midi
                        || (struck[i].midi == struck[i - 1].midi && struck[i].id < struck[i - 1].id) { sorted = false; break }
                    if !sorted { struck.sort(by: { $0.midi != $1.midi ? $0.midi < $1.midi : $0.id < $1.id }) }
                }
                var trial = placed
                var ownFingers = [Bool](repeating: false, count: 6)
                for note in struck { ownFingers[note.finger!] = true }
                var fitsAll = true
                for note in struck {
                    let f = note.finger!, here = sign * HandShape.centre(of: note.midi)
                    var others = trial; others[f] = nil
                    guard HandShape.fits(finger: f, at: here, with: others) else { fitsAll = false; break }
                    // Against a finger placed by an earlier note (not this chord's), where either finger is the app's
                    // suggestion: keys closer than 1.25 semitones a finger step mean the hand has moved (Minuet in G:
                    // the chord G B D, suggested 5 3 1, then A with 3: the hand is now on F to C, not squeezing 4
                    // between G and A). Fingers the music writes that close stay one hand (Greensleeves: 2 on B, then
                    // 4 on C).
                    var tooClose = false
                    for g in 1...5 where g != f && !ownFingers[g] {
                        guard let there = placedKey[g], placedSuggested[g] || suggested.contains(note.id) else { continue }
                        if Double(abs(note.midi - there)) < 1.25 * Double(abs(f - g)) - 0.01 { tooClose = true; break }
                    }
                    if tooClose { fitsAll = false; break }
                    trial[f] = here
                }
                if fitsAll {
                    placed = trial
                } else {
                    current += 1
                    placed = [Double?](repeating: nil, count: 6)
                    placedKey = [Int?](repeating: nil, count: 6)
                    for note in struck {
                        let f = note.finger!, here = sign * HandShape.centre(of: note.midi)
                        var others = placed; others[f] = nil
                        if HandShape.fits(finger: f, at: here, with: others) { placed[f] = here }
                    }
                }
                for note in struck where placed[note.finger!] != nil {
                    placedKey[note.finger!] = note.midi
                    placedSuggested[note.finger!] = suggested.contains(note.id)
                }
                for note in struck {
                    notes.append(note)
                    position.append(current)
                }
            }
            hands.append(Notes(notes: notes, position: position, suggested: suggested))
        }
        // Each hand alone, at each moment one of its own notes starts.
        var alone = [PerHand(), PerHand()]
        for h in 0..<2 {
            for t in HandShapeTable.distinctTimes(hands[h].notes) {
                alone[h].times.append(t)
                alone[h].shapes.append(HandShape.make(hand: h == 0 ? .right : .left, lite: hands[h].liteWindow(atUs: t), atUs: t))
            }
        }
        guard !hands[0].notes.isEmpty, !hands[1].notes.isEmpty else {
            (right, left) = (HandShapeTable.steadyThumb(alone[0]), HandShapeTable.steadyThumb(alone[1]))
            return
        }
        defer { (right, left) = (HandShapeTable.steadyThumb(right), HandShapeTable.steadyThumb(left)) }
        // Both hands at every moment either hand's note starts, so a hand is never drawn on the other's keys
        // (`HandShape.pair`). Where the hands alone are `handGap` apart or more, nothing of one is on the other's keys:
        // together they are the same, with `room` when they are near, and are not worked out again.
        let times = HandShapeTable.merged(HandShapeTable.distinctTimes(hands[0].notes), HandShapeTable.distinctTimes(hands[1].notes))
        let suggested = hands[0].suggested.union(hands[1].suggested)
        // Each hand's last shape (without its line) and line. A hand that has not moved keeps its line while that still
        // clears the other hand's, so it is not drawn again each time only the other hand moves (in Clair de Lune that
        // was 789 hand pictures to show in a run against 551; each is a redraw on the main thread).
        // Kept as plain values for each hand rather than lists: this runs at every moment of a piece.
        var lastR: (shape: HandShape, room: Double?)?
        var lastL: (shape: HandShape, room: Double?)?
        func settle(_ r: HandShape?, _ l: HandShape?) -> (HandShape?, HandShape?) {
            guard var r, var l else { return (r, l) }
            let freshR = r.room, freshL = l.room
            var lineR = freshR, lineL = freshL
            var bareR = r, bareL = l
            bareR.room = nil
            bareL.room = nil
            var stillR = false, stillL = false
            if let before = lastR, before.shape == bareR {
                stillR = true
                if let kept = before.room { lineR = kept }
            }
            if let before = lastL, before.shape == bareL {
                stillL = true
                if let kept = before.room { lineL = kept }
            }
            // The right hand keeps to the right of its line and the left hand to the left of its own: apart while the
            // right hand's line is not left of the left hand's. A hand that moved takes the still hand's line if its
            // own fingers stay a quarter of a key clear of it; else both take the line halfway between them.
            var nearestR = r.positions[0], nearestL = l.positions[0]
            for p in r.positions where p < nearestR { nearestR = p }
            for p in l.positions where p > nearestL { nearestL = p }
            if let lr = lineR, let ll = lineL, lr < ll {
                if stillR, !stillL, lr - nearestL >= 0.25 { lineL = lr }
                else if stillL, !stillR, nearestR - ll >= 0.25 { lineR = ll }
                else { (lineR, lineL) = (freshR, freshL) }
            }
            // A still hand keeps its line when the other hand moves away (a line far from the other hand constrains
            // nothing); one that needs a line gets one.
            if (lineR == nil && freshR != nil) || (lineL == nil && freshL != nil) { (lineR, lineL) = (freshR, freshL) }
            if let lr = lineR, let ll = lineL, lr < ll { (lineR, lineL) = (freshR, freshL) }
            lastR = (bareR, lineR)
            lastL = (bareL, lineL)
            r.room = lineR
            l.room = lineL
            return (r, l)
        }
        for t in times {
            if let r = alone[0].shape(atUs: t), let l = alone[1].shape(atUs: t),
               let low = HandShapeTable.lowest(r.positions), let high = HandShapeTable.highest(l.positions), low - high >= HandShape.handGap {
                let room = low - high < HandShape.roomWithin ? (low + high) / 2 : nil
                var (r, l) = (r, l)
                r.room = room
                l.room = room
                let (sr, sl) = settle(r, l)
                right.times.append(t); right.shapes.append(sr)
                left.times.append(t); left.shapes.append(sl)
                continue
            }
            var windows = [hands[0].window(atUs: t), hands[1].window(atUs: t)]
            var (shapes, crowded) = HandShape.pair(right: windows[0], left: windows[1], atUs: t, suggested: suggested)
            // A hand whose notes now all lie under the other hand (it has finished there, and the other hand has taken
            // over those keys: Für Elise, bar 15) is shown where it goes next instead.
            if let h = crowded.firstIndex(of: true) {
                let next = hands[h].nextWindow(atUs: t)
                if !next.isEmpty {
                    windows[h] = next
                    let moved = HandShape.pair(right: windows[0], left: windows[1], atUs: t, suggested: suggested)
                    if !moved.crowded[h] { shapes = moved.shapes }
                }
            }
            let (sr, sl) = settle(shapes.right, shapes.left)
            right.times.append(t); right.shapes.append(sr)
            left.times.append(t); left.shapes.append(sl)
        }
    }
}

/// `FingeringRules.chordFingers` worked out once for each chord, hand and size, for any piece: the same chords come
/// back often (a rag's left hand), and the drawn hands and the fingering tips both ask (docs/FINGERING.md). The answer
/// depends on nothing else, so keeping it changes nothing but the time.
final class ChordFingerMemo: @unchecked Sendable {
    static let shared = ChordFingerMemo()
    private struct Key: Hashable { var midis: [Int]; var hand: Hand; var size: HandSize }
    private let lock = NSLock()
    private var kept: [Key: [Int]?] = [:]

    func fingers(_ midis: [Int], hand: Hand, size: HandSize) -> [Int]? {
        let key = Key(midis: midis, hand: hand, size: size)
        lock.lock()
        if let known = kept[key] { lock.unlock(); return known }
        lock.unlock()
        let found = FingeringRules.chordFingers(midis, hand: hand, size: size)
        lock.lock()
        // A bound on what is kept: far more chords than every song has; past it, start again.
        if kept.count > 20_000 { kept.removeAll() }
        kept[key] = .some(found)
        lock.unlock()
        return found
    }
}
