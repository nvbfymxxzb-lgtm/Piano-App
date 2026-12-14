import MusicModel

/// The hand-position hints (owner's request, 13 December): for each hand, where it sits at the start of a passage and
/// each time it changes place, in the usual piano words (fingers 1 to 5, 1 = the thumb):
/// "Left hand: thumb (1) on G, 5 on C", "Move left hand 2 white keys to the right: thumb (1) on E, 5 on B",
/// "Right hand: thumb (1) passes under to F".
///
/// Worked out once per passage from the score's finger numbers, the same ones the drawn hands and the move cue use
/// (`HandGuide`): a move here is exactly a shift of `HandGuide.shiftIds`. A hand whose notes have no finger numbers at
/// all (chords only, as in Ode to Joy's left hand) takes the suggested chord fingers. Advice from the music only: the
/// app cannot see the hands, and the finger numbers are drafts nobody has checked at the piano (docs/FINGERING.md).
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

    var who: String { hand == .right ? "right hand" : "left hand" }
    var Who: String { hand == .right ? "Right hand" : "Left hand" }

    /// "thumb (1) on E, 5 on B"
    public var fingersText: String {
        var s = "thumb (1) on \(thumbName)"
        if let otherFinger, let otherName { s += ", \(otherFinger) on \(otherName)" }
        return s
    }

    /// Where the hand is: "Left hand: thumb (1) on G, 5 on C".
    public var positionText: String { "\(Who): \(fingersText)" }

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
    public let right: [HandPlace]
    public let left: [HandPlace]
    /// Times of the hand's notes that count for its place, sorted: to tell whether a change is the hand's next note.
    private let rightTimes: [Int64]
    private let leftTimes: [Int64]
    /// Each place's start time, per hand, for the binary searches.
    private let rightStarts: [Int64]
    private let leftStarts: [Int64]

    /// `names`: the score's spelling of each note by note id ("F♯"); a note without one is named from its key.
    public init(attacks: [ExpectedAttack], handSize: HandSize = .average, names: [String: String] = [:]) {
        var built: [Hand: ([HandPlace], [Int64])] = [:]
        for hand in [Hand.right, .left] {
            built[hand] = HandPlaces.build(hand: hand, attacks: attacks.filter { $0.hand == hand }, size: handSize, names: names)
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
        (left + right).enumerated().sorted { ($0.element.timeUs, $0.offset) < ($1.element.timeUs, $1.offset) }.map(\.element)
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
            if i > 0, list[i - 1].change != .start, dueIds.contains(list[i - 1].attackId) {
                out.append(HandCueLine(place: list[i - 1], kind: .now))
                continue
            }
            let t = HandPlaces.firstIndex(times, after: now)
            if i > 0, i < list.count, t < times.count, times[t] == list[i].timeUs, nextAtUs.map({ $0 == list[i].timeUs }) ?? true {
                out.append(HandCueLine(place: list[i], kind: .next))
            } else {
                out.append(HandCueLine(place: i > 0 ? list[i - 1] : list[0], kind: .position, staying: true))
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

    /// A note's name without its octave: the score's spelling when known.
    static func name(_ midi: Int, noteId: String?, names: [String: String]) -> String {
        if let noteId, let n = names[noteId] { return n }
        return MIDINote.name(midi).filter { !$0.isNumber && $0 != "-" }
    }

    static func isBlack(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(((midi % 12) + 12) % 12) }

    private static func build(hand: Hand, attacks: [ExpectedAttack], size: HandSize, names: [String: String])
        -> ([HandPlace], [Int64]) {
        // As the move cue always did (`HandGuide.shiftIds`): the lowest note at each moment places the hand, when it
        // has a finger; a chord's other fingered notes only help name the fingers. A hand with no finger numbers at all
        // (chords only) takes the suggested chord fingers, as the drawn hands do, and each chord's thumb places it.
        var notes: [ExpectedAttack] = []
        var members: [[ExpectedAttack]] = []
        let sorted = attacks.sorted { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }
        // Chords with suggested fingers, by time: an unfingered chord before the hand's first fingered note places the
        // hand at the start (the Minuet in G's left hand begins on G B D, 5 3 1: thumb on D).
        let suggested = Dictionary(grouping: HandShapeTable.fingeredNotes(attacks, hand: hand, size: size).notes, by: \.timeUs)
        var i = 0
        while i < sorted.count {
            var j = i
            while j < sorted.count && sorted[j].timeUs == sorted[i].timeUs { j += 1 }
            if let f = sorted[i].finger, (1...5).contains(f) {
                notes.append(sorted[i])
                members.append(sorted[i..<j].filter { $0.finger.map { (1...5).contains($0) } ?? false })
            } else if notes.isEmpty, j - i >= 2, let chord = suggested[sorted[i].timeUs], chord.count == j - i,
                      let thumb = chord.first(where: { $0.finger == 1 }) ?? chord.first {
                notes.append(thumb)
                members.append(chord)
            }
            i = j
        }
        if notes.isEmpty {
            let all = HandShapeTable.fingeredNotes(attacks, hand: hand, size: size).notes
            for (_, group) in Dictionary(grouping: all, by: \.timeUs).sorted(by: { $0.key < $1.key }) {
                guard let thumb = group.first(where: { $0.finger == 1 }) ?? group.first else { continue }
                notes.append(thumb)
                members.append(group)
            }
        }
        guard !notes.isEmpty else { return ([], []) }
        let chordsOnly = attacks.allSatisfy { $0.finger == nil }
        // Chords (suggested fingers, which change from chord to chord) stay one place while all their keys fit in an
        // octave: A–E then A–C is one place, the hand does not move.
        let number = chordsOnly ? chordPlaceNumbers(members) : placeNumbers(notes, hand: hand)
        var runs: [Range<Int>] = []
        var from = 0
        for i in 1...notes.count where i == notes.count || number[i] != number[i - 1] {
            runs.append(from..<i)
            from = i
        }

        var places: [HandPlace] = []
        var previousRun: Range<Int>?
        for run in runs {
            let mine = members[run].flatMap { $0 }
            let first = notes[run.lowerBound], f = first.finger!
            // Chords only: the thumb takes the place's top key (the bottom one for the right hand), so every chord of
            // the place is under the hand; the little finger the first chord's other end.
            let thumbNote = chordsOnly ? (hand == .right ? mine.min { $0.midi < $1.midi } : mine.max { $0.midi < $1.midi })
                : mine.first { $0.finger == 1 }
            let thumbMidi = thumbNote?.midi
                ?? HandGuide.midiOfWhite(HandGuide.positionWhite(midi: first.midi, finger: f, hand: hand) + (hand == .right ? 0 : 4))
            // The second finger to name: 5, so the span is clear; else the first note's; else the highest that plays here.
            let firstChord = members[run.lowerBound]
            var other = chordsOnly ? (hand == .right ? firstChord.max { $0.midi < $1.midi } : firstChord.min { $0.midi < $1.midi })
                .map { var n = $0; n.finger = 5; return n }
                : mine.first { $0.finger == 5 }
            if other?.midi == thumbNote?.midi { other = nil }
            if other == nil, f != 1 { other = first }
            if other == nil, let top = mine.filter({ $0.finger != 1 }).max(by: { $0.finger! < $1.finger! }) {
                other = mine.first { $0.finger == top.finger }
            }

            var change = HandPlace.Change.start
            if let p = previousRun, let previous = places.last {
                // The last note before, the highest at its moment (the lowest for the left hand), for a thumb passing.
                let lastTime = notes[p.upperBound - 1].timeUs
                let atLast = notes[p].filter { $0.timeUs == lastTime }
                let before = (hand == .right ? atLast.last : atLast.first)!
                let up = first.midi > before.midi
                let along = hand == .right ? up : !up       // the way a thumb passes under
                let near = abs(first.midi - before.midi) <= 4 && first.timeUs > before.timeUs
                if near, f == 1, before.finger != 1, along {
                    change = .thumbUnder(after: before.finger!)
                } else if near, before.finger == 1, f != 1, !along {
                    change = .crossOver(finger: f)
                } else {
                    let step = HandGuide.whiteIndex(thumbMidi) - HandGuide.whiteIndex(previous.thumbMidi)
                    let clear = step != 0 && !isBlack(thumbMidi) && !isBlack(previous.thumbMidi)
                    let direction = step != 0 ? (step > 0 ? 1 : -1)
                        : (first.midi == before.midi ? 0 : (up ? 1 : -1))
                    change = .move(whiteKeys: clear ? abs(step) : nil, direction: direction)
                }
            }
            var otherName = other.map { name($0.midi, noteId: $0.noteId, names: names) }
            let thumbName = name(thumbMidi, noteId: thumbNote?.noteId, names: names)
            // An octave: "thumb (1) on G, 5 on the G below".
            if otherName == thumbName, let o = other { otherName = "the \(thumbName) \(o.midi > thumbMidi ? "above" : "below")" }
            // Nothing to say when the hand changes shape but the thumb stays on its key (4 on E, then 5 on G).
            if case .move = change, let previous = places.last, previous.thumbMidi == thumbMidi {
                previousRun = run
                continue
            }
            let position = HandGuide.positionWhite(midi: first.midi, finger: f, hand: hand)
            let spanLow = HandGuide.midiOfWhite(position), spanHigh = HandGuide.midiOfWhite(position + 4)
            let played = mine.map(\.midi)
            var keysMoved = 0
            if case .move = change, let previous = places.last { keysMoved = abs(thumbMidi - previous.thumbMidi) }
            places.append(HandPlace(
                hand: hand, change: change, attackId: first.id, noteId: first.noteId, timeUs: first.timeUs,
                firstFinger: f, firstName: name(first.midi, noteId: first.noteId, names: names),
                thumbMidi: thumbMidi, thumbName: thumbName,
                otherFinger: other?.finger, otherMidi: other?.midi, otherName: otherName,
                lowMidi: min(spanLow, whiteAtOrBelow(played.min()!)), highMidi: max(spanHigh, whiteAtOrAbove(played.max()!)),
                keysMoved: keysMoved))
            previousRun = run
        }
        var times: [Int64] = []
        for n in notes where times.last != n.timeUs { times.append(n.timeUs) }
        return (places, times)
    }

    /// The widest comfortable gap, in white keys, from each finger to the next: thumb to 2 a fourth (C to F), the
    /// others a white key and a half, so thumb to 5 reaches an octave. Tighter than the drawn hands' reach
    /// (`HandShape.maxStep`), which also draws a hand at full stretch: a hint says "move" where a beginner would.
    static func step(from finger: Int) -> Double { finger == 1 ? 3.0 : 1.5 }

    /// The place of each note, numbered from 0. A place lasts while each new note fits the fingers placed since it
    /// began: in order, room for the fingers between, within `step`; and a finger already placed may move one white key
    /// at most (Für Elise's 4 on D♯ then D). Otherwise the hand has moved, or the thumb has passed under.
    static func placeNumbers(_ notes: [ExpectedAttack], hand: Hand) -> [Int] {
        let sign: Double = hand == .right ? 1 : -1
        var out = [Int](repeating: 0, count: notes.count)
        var placed = [Double?](repeating: nil, count: 6)
        var current = 0
        for (i, note) in notes.enumerated() {
            let f = note.finger!, here = sign * HandShape.centre(of: note.midi)
            var fits = placed[f].map { abs($0 - here) <= 1.0 } ?? true
            for g in 1...5 where g != f && fits {
                guard let other = placed[g] else { continue }
                let low = min(f, g), high = max(f, g)
                let reach = (low..<high).map(step(from:)).reduce(0, +)
                let gap = g > f ? other - here : here - other
                if gap < HandShape.minStep * Double(high - low) - 0.01 || gap > reach + 0.01 { fits = false }
            }
            if !fits {
                current += 1
                placed = [Double?](repeating: nil, count: 6)
            }
            placed[f] = here
            out[i] = current
        }
        return out
    }

    /// The place of each chord of a hand that has only chords: one place while every key since it began lies within
    /// an octave (eight white keys from end to end).
    static func chordPlaceNumbers(_ chords: [[ExpectedAttack]]) -> [Int] {
        var out = [Int](repeating: 0, count: chords.count)
        var current = 0
        var low = Int.max, high = Int.min
        for (i, chord) in chords.enumerated() {
            let whites = chord.map { HandGuide.whiteIndex($0.midi) }
            let newLow = min(low, whites.min()!), newHigh = max(high, whites.max()!)
            if newHigh - newLow > 7 {
                current += 1
                low = whites.min()!; high = whites.max()!
            } else {
                low = newLow; high = newHigh
            }
            out[i] = current
        }
        return out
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
