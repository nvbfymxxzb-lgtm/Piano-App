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
        /// The drawn hands (`shapes(atUs:)`), one table per hand.
        let shapeTable: HandShapeTable
        /// Every hand shape the passage uses, once each, in the order they first come (both hands): the drawn hands to
        /// work out before a run reaches them (`HandPictureCache.prepare`).
        public let allShapes: [HandShape]

        public init(attacks: [ExpectedAttack], handSize: HandSize = .average) {
            shifts = HandGuide.shiftIds(attacks)
            let table = HandShapeTable(attacks: attacks, shifts: shifts, size: handSize)
            shapeTable = table
            allShapes = table.firstUses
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

    public init(hand: Hand, positions: [Double], keys: [Int?], fromMusic: [Bool]? = nil) {
        self.hand = hand
        self.positions = positions
        self.keys = keys
        self.fromMusic = fromMusic ?? keys.map { $0 != nil }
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
        if let fingers = FingeringRules.chordFingers(midis, hand: hand, size: size) { return fingers }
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

    /// Whether finger `f` at `here` (mirrored scale) fits the fingers already placed: in order, with room for the
    /// fingers between them (no two neighbours closer than a semitone: 3 on C sharp and 5 on D would squeeze 4 out),
    /// and within a hand's reach.
    static func fits(finger f: Int, at here: Double, with q: [Double?]) -> Bool {
        for g in 1...5 where g != f {
            guard let other = q[g] else { continue }
            let low = min(f, g), high = max(f, g)
            let reach = (low..<high).map(maxStep(from:)).reduce(0, +)
            let gap = g > f ? other - here : here - other
            if gap < minStep * Double(high - low) - 0.01 || gap > reach { return false }
        }
        return true
    }

    /// The shape at `time` from the fingered notes of one hand. `notes` are the candidates (the hand's notes in the
    /// current position), and the notes nearest in time win: those due now, then earlier ones, then later ones.
    /// A note that would cross fingers over or stretch past a hand's reach next to a nearer note is left out.
    static func make(hand: Hand, notes: [ExpectedAttack], atUs time: Int64, suggested: Set<String> = []) -> HandShape? {
        // q rises with the finger number in both hands: the left hand is mirrored.
        let sign: Double = hand == .right ? 1 : -1
        let ordered = notes.filter { $0.finger.map { (1...5).contains($0) } ?? false }.sorted { a, b in
            let la = a.timeUs > time, lb = b.timeUs > time
            if la != lb { return !la }
            let da = abs(a.timeUs - time), db = abs(b.timeUs - time)
            if da != db { return da < db }
            return a.midi < b.midi
        }
        var q = [Double?](repeating: nil, count: 6)
        var keys = [Int?](repeating: nil, count: 6)
        var given = [Bool](repeating: false, count: 6)
        for note in ordered {
            guard let f = note.finger, q[f] == nil else { continue }
            let here = sign * centre(of: note.midi)
            if fits(finger: f, at: here, with: q) { q[f] = here; keys[f] = note.midi; given[f] = !suggested.contains(note.id) }
        }
        let known = (1...5).filter { q[$0] != nil }
        guard let first = known.first, let last = known.last else { return nil }
        // Fill in: one white key further for each finger outside the known ones, evenly between known ones.
        func nextUp(_ p: Double) -> Double { (p + 0.5).rounded(.down) + 0.5 }
        func nextDown(_ p: Double) -> Double { (p - 0.5).rounded(.up) - 0.5 }
        if first > 1 { for f in stride(from: first - 1, through: 1, by: -1) { q[f] = nextDown(q[f + 1]!) } }
        if last < 5 { for f in (last + 1)...5 { q[f] = nextUp(q[f - 1]!) } }
        for (a, b) in zip(known, known.dropFirst()) where b - a > 1 {
            // Fingers that play nothing rest evenly between the playing fingers either side, as a stretched hand holds
            // them (UX plan 7.2). Not moved onto the nearest white key: in a stretch such as an octave from thumb to
            // little finger that left two fingers touching and a wide gap beside them.
            let qa = q[a]!, qb = q[b]!
            for f in (a + 1)..<b { q[f] = qa + (qb - qa) * Double(f - a) / Double(b - a) }
        }
        return HandShape(hand: hand, positions: (1...5).map { sign * q[$0]! }, keys: Array(keys[1...5]), fromMusic: Array(given[1...5]))
    }
}

extension HandGuide.Prepared {
    /// The hand shapes in force at `time`, right hand first. See `HandShape`.
    public func shapes(atUs time: Int64) -> [HandShape] {
        [shapeTable.right, shapeTable.left].compactMap { $0.shape(atUs: time) }
    }
}

/// Hand shapes worked out once per passage, at each moment a fingered note of that hand starts.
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

    /// One hand's notes with a finger, sorted by time then key: the score's finger numbers, and suggested fingers for
    /// a chord that has none (`suggested` holds those notes' ids). The drawn hands and the hand-position hints
    /// (`HandPlaces`) both start from this list.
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

    init(attacks: [ExpectedAttack], shifts: Set<String>, size: HandSize = .average) {
        for hand in [Hand.right, .left] {
            let (notes, suggested) = HandShapeTable.fingeredNotes(attacks, hand: hand, size: size)
            guard !notes.isEmpty else { continue }
            let position = HandShapeTable.positionNumbers(notes, hand: hand)
            var table = PerHand()
            let times = Array(Set(notes.map(\.timeUs))).sorted()
            var due = 0           // index of the first note later than t
            for t in times {
                while due < notes.count && notes[due].timeUs <= t { due += 1 }
                let here = position[max(due - 1, 0)]
                // The nearest notes of this position only, so a long stretch stays quick to work out.
                var low = max(due - 1, 0)
                while low > 0 && low > due - HandShapeTable.window && position[low - 1] == here { low -= 1 }
                var high = due
                while high < notes.count && high < due + HandShapeTable.window && position[high] == here { high += 1 }
                table.times.append(t)
                table.shapes.append(HandShape.make(hand: hand, notes: Array(notes[low..<high]), atUs: t, suggested: suggested))
            }
            if hand == .right { right = table } else { left = table }
        }
    }
}
