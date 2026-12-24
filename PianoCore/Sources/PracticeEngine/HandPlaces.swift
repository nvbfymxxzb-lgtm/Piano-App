import MusicModel

/// The hand-position hints (owner's request, 13 December): for each hand, where it sits at the start of a passage and
/// each time it changes place, in the usual piano words (fingers 1 to 5, 1 = the thumb):
/// "Left hand: thumb (1) on G, 5 on C", "Move left hand 2 white keys to the right: thumb (1) on E, 5 on B",
/// "Right hand: thumb (1) passes under to F".
///
/// Read from the drawn hands (`HandGuide.Prepared`), so the words always say what the picture shows: a hand's place
/// changes where the key under the drawn thumb changes (the owner, 14 December 2026). The drawn hands come from the
/// score's finger numbers, with the app's suggestions where it has none (chords, as in Ode to Joy's left hand).
/// Advice from the music only: the app cannot see the hands, and the finger numbers are drafts nobody has checked at
/// the piano (docs/FINGERING.md).
public struct HandPlace: Equatable, Hashable, Sendable {
    public enum Change: Equatable, Hashable, Sendable {
        /// The first place of the hand in the passage.
        case start
        /// The hand moves along the keyboard. `whiteKeys`: how far the thumb goes, counted in white keys; nil when a
        /// black key under the thumb makes a count unclear. `direction`: +1 to the right (higher), -1 to the left.
        case move(whiteKeys: Int?, direction: Int)
        /// The thumb passes under the hand to the place's first note, after `after`.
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
    /// The note the place starts with (`ExpectedAttack.id` and `noteId`), its time, its finger and its name.
    public var attackId: String
    public var noteId: String
    public var timeUs: Int64
    public var firstFinger: Int
    public var firstName: String
    /// The thumb's key: the note the thumb plays in this place, or the key it rests on (a white key).
    public var thumbMidi: Int
    public var thumbName: String
    /// A second finger to name so the span is clear: 5 when it plays in this place, otherwise the place's first note
    /// when the thumb does not play it, otherwise the highest finger used. Nil when only the thumb plays.
    public var otherFinger: Int?
    public var otherMidi: Int?
    public var otherName: String?
    /// The keys the hand covers, white keys at both ends (five white keys, or more for a stretch): for the bracket
    /// drawn over the keyboard.
    public var lowMidi: Int
    public var highMidi: Int
    /// For a move: how far the thumb goes counting every key, black and white (semitones), always positive; 0 otherwise.
    /// The full-sentence hints say "4 keys" with it when a black key makes a count of white keys unclear.
    public var keysMoved: Int = 0
    /// Whether the change is said as one ("Move…", "Next: …"). The thumb shifting a third or less, or a move the hand
    /// made a moment ago made again (a stride left hand between bass and chord, after the first time) is not news to
    /// the player: the place changes, so the words still say where the drawn hand is, but as its position.
    public var announced: Bool = true
    /// The back-and-forth this place is part of, if any (`Change.jumps`).
    public var pattern: Pattern?

    var who: String { hand == .right ? "right hand" : "left hand" }
    var Who: String { hand == .right ? "Right hand" : "Left hand" }

    /// "thumb (1) on E, 5 on B"
    public var fingersText: String {
        var s = "thumb (1) on \(thumbName)"
        if let otherFinger, let otherName { s += ", \(otherFinger) on \(otherName)" }
        return s
    }

    /// Where the hand is: "Left hand: thumb (1) on G, 5 on C"; in a back-and-forth, the pattern.
    public var positionText: String { pattern != nil ? "\(Who): \(jumpText)" : "\(Who): \(fingersText)" }

    /// "jump between bass and chord (thumb (1) on C)"; the right hand's: "jump between low and high (thumb (1) on C)".
    public var jumpText: String {
        let sides = hand == .left ? "bass and chord" : "low and high"
        return "jump between \(sides) (thumb (1) on \(pattern?.chordName ?? thumbName))"
    }

    /// How far, as words: "2 white keys to the right", "an octave to the left", "to the right".
    public static func distanceText(whiteKeys: Int?, direction: Int) -> String {
        let way = direction < 0 ? "to the left" : "to the right"
        guard let n = whiteKeys, n > 0 else { return way }
        if n % 7 == 0 { return n == 7 ? "an octave \(way)" : "\(n / 7) octaves \(way)" }
        return "\(n) white key\(n == 1 ? "" : "s") \(way)"
    }

    /// How the hand gets here: "Move left hand 2 white keys to the right: thumb (1) on E, 5 on B",
    /// "Right hand: thumb (1) passes under to F", "Right hand: 3 crosses over the thumb to E".
    /// For the start of a passage, the position.
    public var changeText: String {
        switch change {
        case .start: return positionText
        case let .move(n, direction):
            return "Move \(who) \(HandPlace.distanceText(whiteKeys: n, direction: direction)): \(fingersText)"
        case .thumbUnder: return "\(Who): thumb (1) passes under to \(firstName)"
        case let .crossOver(finger): return "\(Who): \(finger) crosses over the thumb to \(firstName)"
        case .jumps: return "\(Who): \(jumpText)"
        }
    }

    /// The thumb passes or a finger crosses: the hand does not jump, it moves along.
    public var isCrossing: Bool {
        switch change {
        case .thumbUnder, .crossOver: return true
        default: return false
        }
    }
}

/// One line of the hand cue: a hand's place, and whether it is where the hand is (`position`), the change being made
/// on the notes due now (`now`), or the next change, shown early so there is time to get ready (`next`).
public struct HandCueLine: Equatable, Hashable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable { case position, now, next }
    public var place: HandPlace
    public var kind: Kind
    /// A `position` line shown while playing (the hand stays where it is), not before the first note or after going
    /// back: the full sentences then say "stay" instead of naming both fingers again.
    public var staying: Bool

    public init(place: HandPlace, kind: Kind, staying: Bool = false) { self.place = place; self.kind = kind; self.staying = staying }

    public var hand: Hand { place.hand }

    /// The sentence: "Left hand: thumb (1) on G, 5 on C", "Move left hand 2 white keys to the right: thumb (1) on E",
    /// "Next: right hand: thumb (1) passes under to F".
    public var text: String {
        switch kind {
        case .position: return place.positionText
        case .now: return place.changeText
        case .next:
            let words = place.changeText
            return "Next: " + words.prefix(1).lowercased() + words.dropFirst()
        }
    }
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
    /// Times of the hand's notes that count for its place, sorted: to tell whether a change is the hand's next note.
    private let rightTimes: [Int64]
    private let leftTimes: [Int64]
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
        var built: [Hand: ([HandPlace], [Int64])] = [:]
        for hand in [Hand.right, .left] {
            built[hand] = HandPlaces.build(hand: hand, attacks: attacks.filter { $0.hand == hand }, guide: guide, names: names,
                                           preferFlats: preferFlats, rules: rules)
        }
        right = built[.right]?.0 ?? []
        rightTimes = built[.right]?.1 ?? []
        left = built[.left]?.0 ?? []
        leftTimes = built[.left]?.1 ?? []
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

    /// The lines to show while `due` are the notes to play: one per hand that plays in the passage, left hand first.
    /// Before the first note (`due` empty), each hand's starting position.
    ///
    /// For each hand: the change its notes due now make (`now`); otherwise its next change when the hand's next note
    /// starts it (`next`, shown during the note before, as the move cue always was); otherwise where it is
    /// (`position`). When the hints show and how long ahead is the hint timing's work (docs/FINGERING.md).
    /// `nextAtUs`: the time of the passage's next notes after `due` (the hint timing's lookahead, `DueNow`): a "next"
    /// change shows only when it starts there, so a hand's change is never announced past other notes (The
    /// Entertainer's unfingered octaves). Nil: the hand's own next fingered note decides.
    public func lines(due: [ExpectedAttack], nextAtUs: Int64? = nil) -> [HandCueLine] {
        guard let now = due.map(\.timeUs).max() else { return startLines }
        let dueIds = Set(due.map(\.id))
        var out: [HandCueLine] = []
        for hand in [Hand.left, .right] {
            let list = places(hand)
            guard !list.isEmpty else { continue }
            let times = hand == .right ? rightTimes : leftTimes
            let i = HandPlaces.firstIndex(hand == .right ? rightStarts : leftStarts, after: now)
            if i > 0, list[i - 1].change != .start, list[i - 1].announced, dueIds.contains(list[i - 1].attackId) {
                out.append(HandCueLine(place: list[i - 1], kind: .now))
                continue
            }
            let t = HandPlaces.firstIndex(times, after: now)
            if i > 0, i < list.count, list[i].announced, t < times.count, times[t] == list[i].timeUs,
               nextAtUs.map({ $0 == list[i].timeUs }) ?? true {
                out.append(HandCueLine(place: list[i], kind: .next))
            } else {
                // Where the hand is; "stay" while it stays in a place it was told about, its position when it has just
                // changed place without a move to announce.
                let here = i > 0 ? list[i - 1] : list[0]
                out.append(HandCueLine(place: here, kind: .position, staying: here.announced || here.change == .start))
            }
        }
        return out
    }

    /// Where each hand sits at a moment (after going back mid-run, say), left hand first.
    public func positions(atUs time: Int64) -> [HandCueLine] {
        [Hand.left, .right].compactMap { hand in place(hand, atUs: time).map { HandCueLine(place: $0, kind: .position) } }
    }

    /// Each hand's starting position, left hand first.
    public var startLines: [HandCueLine] {
        [left.first, right.first].compactMap { $0.map { HandCueLine(place: $0, kind: .position) } }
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
                              rules: Rules) -> ([HandPlace], [Int64]) {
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
        guard !moments.isEmpty else { return ([], []) }
        var runs: [Range<Int>] = []
        var from = 0
        for i in 1...moments.count where i == moments.count || moments[i].thumb != moments[i - 1].thumb {
            runs.append(from..<i)
            from = i
        }

        var places: [HandPlace] = []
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
            // The second finger to name: 5, so the span is clear; else the first note's; else the highest that plays here.
            var other = fifth
            if other?.midi == thumbMidi { other = nil }
            if other == nil, f != 1, !unnumbered.contains(first.id) { other = first }
            if other == nil, let top = highest { other = top }

            // The place's words are said as it starts: a key it starts on is named with the finger on it now.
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
            var otherName = other.map { name($0.midi, noteId: $0.noteId, names: names, preferFlats: preferFlats) }
            let thumbName = name(thumbMidi, noteId: thumbNote?.noteId, names: names, preferFlats: preferFlats)
            // An octave: "thumb (1) on G, 5 on the G below".
            if otherName == thumbName, let o = other { otherName = "the \(thumbName) \(o.midi > thumbMidi ? "above" : "below")" }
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
            if case .move = change, let previous = places.last {
                keysMoved = abs(thumbMidi - previous.thumbMidi)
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
                announced = !uncertainCrossing && !repeatedKey && keysMoved > rules.quietShift && !movedSoBefore
                    && !(rules.quietFigures && visits >= 2)
            }
            places.append(HandPlace(
                hand: hand, change: change, attackId: first.id, noteId: first.noteId, timeUs: first.timeUs,
                firstFinger: f, firstName: name(first.midi, noteId: first.noteId, names: names, preferFlats: preferFlats),
                thumbMidi: thumbMidi, thumbName: thumbName,
                otherFinger: other?.finger, otherMidi: other?.midi, otherName: otherName,
                lowMidi: whiteAtOrBelow(lowPlayed), highMidi: whiteAtOrAbove(highPlayed),
                keysMoved: keysMoved, announced: announced))
            previousRun = run
        }
        if rules.patterns { markJumps(&places) }
        return (places, moments.map(\.time))
    }

    /// A hand jumping back and forth (three jumps or more in a row of five white keys or more, each the other way,
    /// one side always on the same thumb key: a stride left hand between bass and chord) is said once, on its first
    /// jump, as a pattern; the jumps after it are not announced while the chord side stays on its key. A new chord
    /// place starts a new pattern.
    static func markJumps(_ places: inout [HandPlace]) {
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
            guard places[i].otherMidi != chord else { i += 1; continue }
            for k in i..<end {
                if places[k].otherMidi != chord { places[k].pattern = HandPlace.Pattern(chordMidi: chord, chordName: name) }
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
