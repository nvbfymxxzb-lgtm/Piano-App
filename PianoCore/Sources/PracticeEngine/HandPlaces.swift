import MusicModel

/// One place of a hand on the keyboard, read from the drawn hands (`HandGuide.Prepared`): a new one begins where the key
/// under the drawn thumb changes (the owner, 14 December 2026: the words and the picture must agree). It is where the
/// marks over the keys go and how the passes are counted (`HardParts`). What a hand is told about it, and whether a
/// finger that plays really goes that far, is worked out from the notes in `HandCaptions`.
///
/// The drawn hands come from the score's finger numbers, with the app's suggestions where it has none (chords, as in
/// Ode to Joy's left hand): drafts nobody has checked at the piano (docs/FINGERING.md).
public struct HandPlace: Equatable, Hashable, Sendable {
    public enum Change: Equatable, Hashable, Sendable {
        /// The first place of the hand in the passage.
        case start
        /// The hand moves along the keyboard. `whiteKeys`: how far the thumb goes, counted in white keys; nil when a
        /// black key under the thumb makes a count unclear. `direction`: +1 to the right (higher), -1 to the left.
        case move(whiteKeys: Int?, direction: Int)
        /// The thumb passes under the hand to the place's first note, after `after`: by the nearest notes of the two
        /// moments, chords too. The hard parts count these; the lines are stricter (`HandCaptions`).
        case thumbUnder(after: Int)
        /// `finger` crosses over the thumb to the place's first note.
        case crossOver(finger: Int)
        /// The hand starts jumping back and forth between two places (a stride left hand between bass and chord):
        /// said once, as a pattern (`pattern`), and not again while it holds.
        case jumps
    }

    /// A hand jumping back and forth, every place of it: the chord side's thumb key, which stays, and the other side
    /// (the bass), which may change. While it holds the hint says the pattern, which stays true for both places.
    public struct Pattern: Equatable, Hashable, Sendable {
        public var chordMidi: Int
        public var chordName: String
    }

    public var hand: Hand
    public var change: Change
    /// The note the place starts with (`ExpectedAttack.id` and `noteId`) and its time.
    public var attackId: String
    public var noteId: String
    public var timeUs: Int64
    /// The thumb's key: the note the thumb plays in this place, or the key it rests on (a white key).
    public var thumbMidi: Int
    public var thumbName: String
    /// The keys the hand covers, white keys at both ends (five white keys, or more for a stretch): for the bracket
    /// drawn over the keyboard.
    public var lowMidi: Int
    public var highMidi: Int
    /// For a move: how far the thumb goes counting every key, black and white (semitones), always positive; 0 otherwise.
    public var keysMoved: Int = 0
    /// A change the player need not be told as a move, however far it is: the same key with another finger, the same move
    /// made again a moment later, or a figure going round (`HandPlaces.Rules`).
    public var isRepeat: Bool = false
    /// Whether the change is news by the thumb's key: not `isRepeat`, and farther than `Rules.quietShift`. While the
    /// other hand plays, the drawn hand goes ahead to such a place (`HandCueLine.handGoesAhead`).
    public var announced: Bool = true
    /// The back-and-forth this place is part of, if any (`Change.jumps`).
    public var pattern: Pattern?
}

/// Each hand's places through a passage, worked out once (speed budget: during a run only binary searches).
public struct HandPlaces: Sendable {
    /// Which place changes are said as moves, by the piece's level (the owner's coordinator, 14 December 2026): a
    /// beginner is told every real move ("shift your left hand 2 spots to the right"); an advanced player is not told
    /// each small shift or each jump of a figure going round.
    public struct Rules: Equatable, Sendable {
        /// The farthest the thumb may shift, in semitones, without being called a move (0: every shift is).
        public var quietShift: Int
        /// How far back, in the piece's time, a move counts as just made: the same move again within it is not said.
        public var repeatUs: Int64
        /// Also not said: going back to a place the hand has been in twice within `repeatUs` (a figure going round).
        public var quietFigures: Bool
        /// A hand jumping back and forth (a stride) is said once, as a pattern (`Change.jumps`).
        public var patterns: Bool

        /// Levels 1 to 3: every place change, only an immediate repeat of the same move quiet. Levels 4 and 5: a shift
        /// of two semitones or less quiet. Level 6 and up: a major third or less, a longer window, strides as patterns.
        /// No level: as levels 4 and 5.
        public static func forLevel(_ level: Int?) -> Rules {
            switch level ?? 4 {
            case ...3: return Rules(quietShift: 0, repeatUs: 3_000_000, quietFigures: false, patterns: false)
            case 4...5: return Rules(quietShift: 2, repeatUs: 3_000_000, quietFigures: true, patterns: false)
            default: return Rules(quietShift: 4, repeatUs: 6_000_000, quietFigures: true, patterns: true)
            }
        }
    }

    public let right: [HandPlace]
    public let left: [HandPlace]
    /// Each place's start time, per hand, for the binary searches.
    private let rightStarts: [Int64]
    private let leftStarts: [Int64]

    /// `names`: the score's spelling of each note by note id ("F♯"); a note without one is named from its key.
    /// `guide`: the drawn hands for the same attacks (`HandGuide.Prepared`), when already worked out; the places are
    /// read from them, so the words and the picture always agree.
    /// `chordNumbers`: as for `HandGuide.Prepared`, which is made here when `guide` is nil.
    /// `level`: the piece's level, for which changes are said as moves (`Rules.forLevel`).
    /// `preferFlats`: a key no note names (a thumb resting on a black key it does not play) is spelled with a flat, as
    /// in a piece with flats in its key signature (`Score.prefersFlats`; audit finding 5).
    public init(attacks: [ExpectedAttack], handSize: HandSize = .average, names: [String: String] = [:],
                guide: HandGuide.Prepared? = nil, level: Int? = nil, preferFlats: Bool = false,
                chordNumbers: [String: Int]? = nil) {
        let rules = Rules.forLevel(level)
        let guide = guide ?? HandGuide.Prepared(attacks: attacks, handSize: handSize, chordNumbers: chordNumbers, pictures: false)
        func build(_ hand: Hand) -> [HandPlace] {
            HandPlaces.build(hand: hand, attacks: attacks.filter { $0.hand == hand }, guide: guide, names: names,
                             preferFlats: preferFlats, rules: rules)
        }
        right = build(.right)
        left = build(.left)
        rightStarts = right.map(\.timeUs)
        leftStarts = left.map(\.timeUs)
    }

    public func places(_ hand: Hand) -> [HandPlace] { hand == .right ? right : left }

    /// Every change in the passage, both hands, in time order (left hand first at the same moment).
    public var all: [HandPlace] {
        // Each hand's places are in time order, as `build` makes them: merged, the left hand's first at the same time,
        // which is what sorting both by time and then by their place in `left + right` gives.
        func inOrder(_ list: [HandPlace]) -> Bool {
            var i = 1
            while i < list.count { if list[i].timeUs < list[i - 1].timeUs { return false }; i += 1 }
            return true
        }
        guard inOrder(left), inOrder(right) else {
            return (left + right).enumerated().sorted { ($0.element.timeUs, $0.offset) < ($1.element.timeUs, $1.offset) }.map(\.element)
        }
        var out: [HandPlace] = []
        out.reserveCapacity(left.count + right.count)
        var l = 0, r = 0
        while l < left.count || r < right.count {
            if r == right.count || (l < left.count && left[l].timeUs <= right[r].timeUs) { out.append(left[l]); l += 1 }
            else { out.append(right[r]); r += 1 }
        }
        return out
    }

    /// The place in force at a moment: the latest one started at or before it, or the first one before the hand's
    /// first note (so the start is shown before playing).
    public func place(_ hand: Hand, atUs time: Int64) -> HandPlace? {
        let list = places(hand)
        guard !list.isEmpty else { return nil }
        let i = HandPlaces.firstIndex(hand == .right ? rightStarts : leftStarts, after: time)
        return i > 0 ? list[i - 1] : list[0]
    }

    // MARK: Working it out

    /// A note's name without its octave: the score's spelling when known, else from the piece's key (B♭, not A♯, in a
    /// piece with flats).
    static func name(_ midi: Int, noteId: String?, names: [String: String], preferFlats: Bool = false) -> String {
        if let noteId, let n = names[noteId] { return n }
        return MIDINote.name(midi, preferFlats: preferFlats).filter { !$0.isNumber && $0 != "-" }
    }

    static func isBlack(_ midi: Int) -> Bool {
        switch ((midi % 12) + 12) % 12 {
        case 1, 3, 6, 8, 10: return true
        default: return false
        }
    }

    /// The key under a drawn hand's thumb: the key it plays, or the key at its place (a white key, or the black key
    /// when it rests over one). A thumb with no room of its own, tucked in beside the finger next to it because the
    /// other hand is there, is on the next white key out, never on the key that finger plays.
    public static func thumbKey(_ shape: HandShape) -> Int {
        if let k = shape.keys[0] { return k }
        let key = keyAt(shape.positions[0])
        let outward = shape.hand == .right ? -1 : 1
        guard let played = shape.keys.lazy.compactMap({ $0 }).first, (key - played) * outward <= 0 else { return key }
        return isBlack(played + outward) ? played + 2 * outward : played + outward
    }

    /// The key at a place on the white-key scale.
    private static func keyAt(_ p: Double) -> Int {
        let white = Int(p.rounded(.down))
        if abs(p - Double(white) - 0.5) < 0.26 { return HandGuide.midiOfWhite(white) }
        return HandGuide.midiOfWhite(Int(p.rounded()) - 1) + 1
    }

    /// The places of one hand, read from the drawn hands (`guide`): at each moment the hand's notes start, the drawn
    /// hand; a new place where the key under its thumb changes (the owner, 14 December 2026: the words and the
    /// picture must agree). How the hand gets there is worded from the notes either side, as before: the thumb
    /// passing under, a finger crossing over the thumb, or a move counted in white keys.
    private static func build(hand: Hand, attacks: [ExpectedAttack], guide: HandGuide.Prepared, names: [String: String],
                              preferFlats: Bool,
                              rules: Rules) -> [HandPlace] {
        struct Moment { var time: Int64; var shape: HandShape; var thumb: Int; var notes: [ExpectedAttack] }
        var moments: [Moment] = []
        var uncertainFingering = Set<String>()
        // Notes no finger number is shown on (a chord wider than a hand): the hint names no finger on them either.
        var unnumbered = Set<String>()
        let table = hand == .right ? guide.shapeTable.right : guide.shapeTable.left
        for (t, group) in ExpectedAttack.groupedByTime(attacks) {
            guard let shape = table.shape(atUs: t) else { continue }
            // The notes due now with the finger the drawn hand puts on them; a note it does not cover (a chord wider
            // than a hand) with the nearest finger.
            var fingered: [ExpectedAttack] = []
            fingered.reserveCapacity(group.count)
            for a in group {
                var n = a
                // The first finger on this key (a loop: `firstIndex(of:)` on optionals is slow, and this runs for every note).
                var onKey: Int?
                for i in 0..<shape.keys.count where shape.keys[i] == a.midi { onKey = i; break }
                if let i = onKey {
                    n.finger = i + 1
                    if let written = a.finger, written != i + 1 { uncertainFingering.insert(a.id) }
                } else {
                    uncertainFingering.insert(a.id)
                    unnumbered.insert(a.id)
                    let at = HandShape.centre(of: a.midi)
                    var best = 0
                    for f in 1..<5 where abs(shape.positions[f] - at) < abs(shape.positions[best] - at) { best = f }
                    n.finger = best + 1
                }
                fingered.append(n)
            }
            if fingered.count > 1 { fingered.sort { $0.finger! != $1.finger! ? $0.finger! < $1.finger! : $0.midi < $1.midi } }
            guard !fingered.isEmpty else { continue }
            moments.append(Moment(time: t, shape: shape, thumb: thumbKey(shape), notes: fingered))
        }
        guard !moments.isEmpty else { return [] }
        var runs: [Range<Int>] = []
        var from = 0
        for i in 1...moments.count where i == moments.count || moments[i].thumb != moments[i - 1].thumb {
            runs.append(from..<i)
            from = i
        }

        var places: [HandPlace] = []
        // A second finger's key in each place, for `markJumps`.
        var others: [Int?] = []
        var previousRun: Range<Int>?
        for run in runs {
            let opening = moments[run.lowerBound]
            // The note the place starts with: the thumb's when it plays, else the finger nearest the thumb.
            let first = opening.notes[0], f = first.finger!
            let thumbMidi = opening.thumb
            // One pass over the place's notes, in order: the thumb's note, the first note for 5, the first of the
            // highest fingers other than the thumb, and the lowest and highest keys played.
            var thumbNote: ExpectedAttack?, fifth: ExpectedAttack?, highest: ExpectedAttack?
            var lowPlayed = Int.max, highPlayed = Int.min
            for k in run {
                for n in moments[k].notes {
                    if thumbNote == nil, n.finger == 1, n.midi == thumbMidi { thumbNote = n }
                    lowPlayed = min(lowPlayed, n.midi)
                    highPlayed = max(highPlayed, n.midi)
                    if !unnumbered.isEmpty, unnumbered.contains(n.id) { continue }
                    if fifth == nil, n.finger == 5 { fifth = n }
                    if n.finger != 1, highest == nil || n.finger! > highest!.finger! { highest = n }
                }
            }
            // A second finger that shows the hand's span: 5; else the first note's; else the highest that plays here.
            var other = fifth
            if other?.midi == thumbMidi { other = nil }
            if other == nil, f != 1, !unnumbered.contains(first.id) { other = first }
            if other == nil, let top = highest { other = top }

            // A key the place starts on, with the finger on it now.
            if let o = other, let now = opening.notes.first(where: { $0.midi == o.midi }), now.finger != o.finger,
               !unnumbered.contains(now.id) { other = now.finger == 1 ? nil : now }

            var change = HandPlace.Change.start
            var repeatedKey = false
            var uncertainCrossing = false
            if let p = previousRun, let previous = places.last {
                // The last note before, the highest at its moment (the lowest for the left hand), for a thumb passing.
                let last = moments[p.upperBound - 1].notes
                let before = (hand == .right ? last.max { $0.midi < $1.midi } : last.min { $0.midi < $1.midi })!
                let interval = first.midi - before.midi
                // Bringing another finger to the same key can change the drawn position without a
                // crossover or a move the player needs to prepare. Keep the position in sync with the picture.
                repeatedKey = last.count == 1 && opening.notes.count == 1 && interval == 0 && f != before.finger
                let along = hand == .right ? interval > 0 : interval < 0
                let near = interval != 0 && abs(interval) <= 4 && first.timeUs > before.timeUs
                let crossing: HandPlace.Change?
                if near, f == 1, before.finger != 1, along {
                    crossing = .thumbUnder(after: before.finger!)
                } else if near, before.finger == 1, f != 1, !along {
                    crossing = .crossOver(finger: f)
                } else {
                    crossing = nil
                }
                // A substitution in the drawn hand cannot establish a written crossing.
                // Keep ordinary moves, which describe the change in the hand's position.
                if let crossing, !uncertainFingering.contains(first.id), !uncertainFingering.contains(before.id) {
                    change = crossing
                } else {
                    uncertainCrossing = crossing != nil
                    let step = HandGuide.whiteIndex(thumbMidi) - HandGuide.whiteIndex(previous.thumbMidi)
                    let clear = step != 0 && !isBlack(thumbMidi) && !isBlack(previous.thumbMidi)
                    let direction = step != 0 ? (step > 0 ? 1 : -1) : (thumbMidi > previous.thumbMidi ? 1 : -1)
                    change = .move(whiteKeys: clear ? abs(step) : nil, direction: direction)
                }
            }
            let thumbName = name(thumbMidi, noteId: thumbNote?.noteId, names: names, preferFlats: preferFlats)
            // The keys under the drawn hand, white keys at both ends, and every key played in the place.
            for position in opening.shape.positions {
                var tip = opening.shape
                tip.keys = [nil, nil, nil, nil, nil]
                tip.positions = [position, position, position, position, position]
                let end = thumbKey(tip)
                lowPlayed = min(lowPlayed, end)
                highPlayed = max(highPlayed, end)
            }
            // A thumb with no room of its own is said to be on the next key out (`thumbKey`), past where it is drawn.
            lowPlayed = min(lowPlayed, thumbMidi)
            highPlayed = max(highPlayed, thumbMidi)
            var keysMoved = 0
            var announced = true
            var isRepeat = false
            if let previous = places.last {
                // The thumb a short way along (`Rules.quietShift`), the same move again within a moment
                // (`Rules.repeatUs`), or, for players past the beginning, a place the hand has been in twice in that
                // time (a figure going round): not a move to call again. The first time, the first way back (Ode to Joy,
                // bar 13: back to C), and a move between phrases are.
                // The places within the window: only the last few, so a long piece stays quick.
                var from = places.count
                while from > 0, first.timeUs - places[from - 1].timeUs <= rules.repeatUs { from -= 1 }
                var movedSoBefore = false
                var visits = 0
                for k in from..<places.count {
                    if places[k].thumbMidi == thumbMidi { visits += 1 }
                    if k > from, places[k - 1].thumbMidi == previous.thumbMidi, places[k].thumbMidi == thumbMidi { movedSoBefore = true }
                }
                isRepeat = uncertainCrossing || repeatedKey || movedSoBefore || (rules.quietFigures && visits >= 2)
                if case .move = change {
                    keysMoved = abs(thumbMidi - previous.thumbMidi)
                    announced = !isRepeat && keysMoved > rules.quietShift
                }
            }
            places.append(HandPlace(
                hand: hand, change: change, attackId: first.id, noteId: first.noteId, timeUs: first.timeUs,
                thumbMidi: thumbMidi, thumbName: thumbName,
                lowMidi: whiteAtOrBelow(lowPlayed), highMidi: whiteAtOrAbove(highPlayed),
                keysMoved: keysMoved, isRepeat: isRepeat, announced: announced))
            others.append(other?.midi)
            previousRun = run
        }
        if rules.patterns { markJumps(&places, others: others) }
        return places
    }

    /// A hand jumping back and forth (three jumps or more in a row of five white keys or more, each the other way,
    /// one side always on the same thumb key: a stride left hand between bass and chord) is said once, on its first
    /// jump, as a pattern; the jumps after it are not announced while the chord side stays on its key. A new chord
    /// place starts a new pattern. `others`: a second finger's key in each place.
    static func markJumps(_ places: inout [HandPlace], others: [Int?]) {
        func jump(_ k: Int) -> Int? {
            guard case let .move(whiteKeys, direction) = places[k].change else { return nil }
            let far = whiteKeys.map { $0 >= 5 } ?? (places[k].keysMoved >= 8)
            return far ? direction : nil
        }
        var i = 1
        while i < places.count {
            guard let first = jump(i) else { i += 1; continue }
            var j = i + 1, way = first
            while j < places.count, let d = jump(j), d == -way { way = d; j += 1 }
            // Places i-1 ..< j alternate sides: i-1, i+1, … on one, i, i+2, … on the other.
            let sideA = stride(from: i - 1, to: j, by: 2).map { places[$0].thumbMidi }
            let sideB = stride(from: i, to: j, by: 2).map { places[$0].thumbMidi }
            // The chord side keeps its key from the start; the run ends where it changes.
            let chordOnA = sideA.count >= 2 && sideA[1] == sideA[0]
            let chordOnB = sideB.count >= 2 && sideB[1] == sideB[0]
            guard j - i >= 3, chordOnA || chordOnB else { i = j; continue }
            let chord = chordOnA ? sideA[0] : sideB[0]
            let chordFirst = chordOnA ? i - 1 : i
            var end = j
            for k in stride(from: chordFirst, to: j, by: 2) where places[k].thumbMidi != chord { end = k; break }
            guard end - i >= 3 else { i = end; continue }
            let name = places[chordFirst].thumbName
            places[i].change = .jumps
            places[i].announced = true
            // A bass note on the chord's own thumb key, with another finger on it: there the words say the place itself.
            guard others[i] != chord else { i += 1; continue }
            for k in i..<end {
                if others[k] != chord { places[k].pattern = HandPlace.Pattern(chordMidi: chord, chordName: name) }
                if k > i { places[k].announced = false }
            }
            i = end
        }
    }

    static func whiteAtOrBelow(_ midi: Int) -> Int { isBlack(midi) ? midi - 1 : midi }
    static func whiteAtOrAbove(_ midi: Int) -> Int { isBlack(midi) ? midi + 1 : midi }

    /// The first index whose time is strictly later than `time`. `times` is sorted.
    static func firstIndex(_ times: [Int64], after time: Int64) -> Int {
        var lo = 0, hi = times.count
        while lo < hi {
            let mid = lo + (hi - lo) / 2
            if times[mid] <= time { lo = mid + 1 } else { hi = mid }
        }
        return lo
    }
}
