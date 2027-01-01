import MusicModel

/// What a hand's line says about the notes due now, or, behind "Then", about the very next ones: the one answer that the
/// full sentences, the short symbols, VoiceOver, the hint strip and the finger number check all read.
public struct HandSay: Equatable, Hashable, Sendable {
    public enum Verb: Equatable, Hashable, Sendable {
        /// Where fingers go or are. Always true, so it is what is said when in doubt.
        case position
        case stay
        /// The hand travels. `whiteKeys`: how far, only where that is true of every finger with a key before and after.
        /// `direction`: +1 to the right (higher), -1 to the left.
        case move(whiteKeys: Int?, direction: Int)
        /// The thumb passes under `after`, the finger that played the note before.
        case thumbUnder(after: Int)
        /// `finger` crosses over the thumb.
        case crossOver(finger: Int)
        /// A hand jumping back and forth, a stride left hand between bass and chord. In time one line holds for all of it
        /// and names a finger of the steady side (`steadyIsHigh`: the chord, or the high side). Nil in Wait for me: it
        /// names one that plays now.
        case jumps(steadyIsHigh: Bool?)
        /// Notes without finger numbers: only their keys.
        case keys
        /// In time: the hand stays less than a second in one place after another.
        case quickMoves

        public var isStride: Bool { if case .jumps = self { return true }; return false }

        /// Said as a change of the hand's place, not as where the hand is.
        var isChange: Bool {
            switch self {
            case .move, .thumbUnder, .crossOver, .jumps: return true
            case .position, .stay, .keys, .quickMoves: return false
            }
        }
    }

    public struct Named: Equatable, Hashable, Sendable {
        /// Nil for a note without a number.
        public var finger: Int?
        public var midi: Int
        /// As the music spells it, without the octave.
        public var name: String
    }

    /// A move is counted in white keys up to an octave; farther than that it is only "far", as nobody counts to nine.
    public static let countedKeys = 7

    public var verb: Verb
    /// The fingers named, lowest number first: one, or both ends of the hand.
    public var named: [Named] = []
    /// Where the player puts the hand down: the finger that begins, when it is neither of the two named.
    public var startsWith: Named?

    /// Said as a change of the hand's place, not as where the hand is.
    public var isChange: Bool { verb.isChange }

    /// The thumb passes or a finger crosses: the hand does not jump, it moves along.
    public var isCrossing: Bool {
        switch verb {
        case .thumbUnder, .crossOver: return true
        default: return false
        }
    }
}

/// One hand's line above the keys.
public struct HandCueLine: Equatable, Hashable, Sendable {
    /// Where the hand is now, for the marks over the keys.
    public let place: HandPlace
    /// About the notes due now, from its first word. Nil: nothing left to play; the line is empty and keeps its room.
    public let now: HandSay?
    /// What the hand does on the very next notes. Only on a line that says "stay".
    public let then: HandSay?
    /// The words, made once when the passage is prepared: "stay.", and behind "Then" "3 white keys to the left, thumb (1)
    /// on G." (`HandCueSentences.swift`).
    public let rest: String
    /// "Start with finger 3 on E.", after the position of the whole hand; `startRestShort`, where there is little room:
    /// "Start with finger 3."
    public let startRest: String?
    public var startRestShort: String? { now?.startsWith.map { "Start with \(HandCueLine.fingerWords($0.finger ?? 0))." } }
    public let thenRest: String?
    /// The drawn hand, which plays nothing now, has gone ahead to the place of its next notes.
    let handGoesAhead: Bool

    public init(place: HandPlace, now: HandSay?, then: HandSay? = nil, handGoesAhead: Bool = false) {
        self.place = place
        self.now = now
        self.then = then
        self.handGoesAhead = handGoesAhead
        rest = now.map { HandCueLine.words($0, hand: place.hand) } ?? ""
        startRest = now?.startsWith.map { "Start with \(HandCueLine.fingerWords($0.finger ?? 0)) on \($0.name)." }
        thenRest = then.map { HandCueLine.words($0, hand: place.hand, coming: true) }
    }

    public var hand: Hand { place.hand }
    public var isEmpty: Bool { now == nil }
    /// "stay." and no more: nothing to do but play on, drawn paler than a line that asks for something.
    public var isQuiet: Bool { now?.verb == .stay && now?.named.isEmpty == true && then == nil }
    /// The finger and the key the hand goes to on the very next notes, for the dashed mark on that key.
    public var comingKey: HandSay.Named? { marksComing ? then?.named.first.flatMap { $0.finger == nil ? nil : $0 } : nil }
    /// False where a lesson leaves the keys without marks.
    public private(set) var marksComing = true
    public var withoutMark: HandCueLine { var line = self; line.marksComing = false; return line }
}

/// A change of a hand's place, for the small arrow beside its note in the music: seen well before it is time, where the
/// eyes are.
public struct HandMove: Equatable, Hashable, Sendable {
    public let hand: Hand
    public let timeUs: Int64
    /// The note the hand goes to, as the music page knows it (`ExpectedAttack.matchKey`), and its bar.
    public let matchKey: String
    public let measureIndex: Int
    /// +1 to the right on the keys (higher), -1 to the left.
    public let direction: Int
}

/// Why a hand changes its place, where the notes show it; nil where they do not. Said once, so that the next song's
/// move makes sense too. The reasons and when each may be said are those of `docs/technique/MOVING-ALONG.md`, part 1.
public struct HandWhy: Equatable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable, CaseIterable {
        /// No gap before it, and further than a hand opens from thumb to little finger, a fifth or more for every finger.
        case leap
        /// A gap comes just before (`HandLines.gap`): a rest; or a long note, and then only for three white keys or more.
        case time
        /// Joined notes run on one way, more of them than there are fingers left.
        case thumbUnder
        case crossOver
    }
    public let kind: Kind
    public let hand: Hand

    public var words: String {
        let side = hand == .right ? "right" : "left"
        switch kind {
        case .leap: return "Too far for the \(side) hand to reach: look early, go early."
        case .time: return "There is time here: lift the \(side) hand and set it down."
        case .thumbUnder: return "The run goes on: the thumb gives the \(side) hand new fingers."
        case .crossOver: return "The run goes on past the \(side) thumb: a finger steps over."
        }
    }

    /// Which reasons have been said: each kind once while the screen is open, and again after a slip on such a move.
    public struct Said: Sendable {
        private var kinds: Set<Kind> = []
        public init() {}
        public mutating func say(_ whys: [HandWhy]) -> HandWhy? {
            guard let new = whys.first(where: { !kinds.contains($0.kind) }) else { return nil }
            kinds.insert(new.kind)
            return new
        }
        public mutating func slipped(on whys: [HandWhy]) { for why in whys { kinds.remove(why.kind) } }
    }
}

/// Every line of a passage, worked out once when it is prepared; during a run a line is only looked up.
///
/// The rules are docs/CAPTION-AUDIT.md, Part 3. Most of them rest on the hand's **stays**: notes in a row, inside one
/// place (`HandPlace`), that the hand plays without travelling. Each finger has one key, the fingers are in the order
/// of the hand, and no two are further apart than at ease. `CaptionCheck` tests every line of every song against the
/// notes, their finger numbers and the picture, and knows nothing of what is here.
public struct HandCaptions: Sendable {
    /// The first notes to play, each hand's position in full: before Start.
    public let startLines: [HandCueLine]
    /// After the last note: empty lines that keep their room.
    public let endLines: [HandCueLine]
    private let hands: [HandLines]

    /// `places` and `guide`: made from the same `attacks`. `names`, `level` and `preferFlats`: as for `HandPlaces`.
    /// `barStartsUs`: when each bar of the passage starts (`PassageTimeline.measureStartsUs`), to tell a rest of a bar
    /// or more; without them there are none.
    /// `inTime`: for a run with the beat and for listening, where a line has to stay long enough to be read. The times
    /// of `attacks` are then those of the speed chosen. Wait for me has no clock: its lines change with every step.
    public init(attacks: [ExpectedAttack], places: HandPlaces, guide: HandGuide.Prepared, names: [String: String] = [:],
                level: Int? = nil, preferFlats: Bool = false, barStartsUs: [Int64] = [], inTime: Bool = false) {
        let notes = HandLines.Notes(attacks, names: names, preferFlats: preferFlats)
        let quietShift = HandPlaces.Rules.forLevel(level).quietShift
        hands = [Hand.left, .right].compactMap { hand in
            HandLines(hand: hand, notes: notes, places: places.places(hand), guide: guide, quietShift: quietShift,
                      barStartsUs: barStartsUs, inTime: inTime)
        }
        startLines = hands.map { $0.arriving(at: 0, showsNext: true, begins: true) }
        endLines = hands.map(\.end)
    }

    /// The lines while the notes at `time` are the ones to play, one for each hand that plays in the passage, left hand
    /// first. `nextAtUs`: when the notes after them start; nil when there are none, or they must not be given away (a
    /// bar hidden in Learn it by heart): then no line says "Then", or tells of those notes. `wentBackTo`: where the
    /// learner last went back to, if they did: until a hand has played from there, its position is said in full.
    /// `slipped`: a wrong key was pressed for these notes: a hand that stays is told its finger and key again.
    public func lines(atUs time: Int64, nextAtUs: Int64?, wentBackTo: Int64? = nil, slipped: Bool = false) -> [HandCueLine] {
        hands.map { $0.line(atUs: time, showsNext: nextAtUs != nil, wentBackTo: wentBackTo, slipped: slipped) }
    }

    /// Why a hand is about to change its place, at the moments whose line says "Then", left hand first. None in time: there is
    /// no time to read one; and none where the next notes are hidden (`nextAtUs` nil).
    public func whys(atUs time: Int64, nextAtUs: Int64?) -> [HandWhy] { nextAtUs == nil ? [] : hands.compactMap { $0.why(before: time) } }
    /// The same for the change on the notes at `time` themselves.
    public func whys(onUs time: Int64) -> [HandWhy] { hands.compactMap { $0.why(on: time) } }

    /// Each hand's next change of place, on the notes at `time` or later: at most one for each hand. Changes that come
    /// less than a second after the one before are left out in time, as their lines are.
    public func nextMoves(atUs time: Int64) -> [HandMove] { hands.compactMap { $0.nextMove(atUs: time) } }

    /// Whether the note `id` begins a change of place that is said here in just these words (`HandCueLine.sentence`).
    public func says(_ sentence: String, onNote id: String) -> Bool {
        hands.contains { hand in hand.changes(onNote: id).contains { $0.sentence == sentence } }
    }

    /// Every change of place said as one ("move …", "pass the thumb under …"), left hand first, each hand's in order.
    public var changes: [HandCueLine] { hands.flatMap(\.changes) }
}

/// One hand's lines.
private struct HandLines: Sendable {
    /// The passage's notes in the order of time, and how the music spells them.
    struct Notes: Sendable {
        let attacks: [ExpectedAttack]
        let names: [String: String]
        let preferFlats: Bool
        /// Each moment, and its first note's place in `attacks`; one more at the end.
        let times: [Int64]
        let starts: [Int]

        init(_ attacks: [ExpectedAttack], names: [String: String], preferFlats: Bool) {
            // Read by index: a note copied out is most of the work here.
            var inOrder = true
            for i in attacks.indices.dropFirst() where attacks[i].timeUs < attacks[i - 1].timeUs { inOrder = false }
            let ordered = inOrder ? attacks : attacks.enumerated().sorted { ($0.element.timeUs, $0.offset) < ($1.element.timeUs, $1.offset) }.map(\.element)
            var times: [Int64] = [], starts: [Int] = []
            for i in ordered.indices where i == 0 || ordered[i].timeUs != ordered[i - 1].timeUs {
                times.append(ordered[i].timeUs)
                starts.append(i)
            }
            starts.append(ordered.count)
            self.attacks = ordered
            self.names = names
            self.preferFlats = preferFlats
            self.times = times
            self.starts = starts
        }

        func name(_ k: Key) -> String {
            HandPlaces.name(k.midi, noteId: k.note < 0 ? nil : attacks[k.note].noteId, names: names, preferFlats: preferFlats)
        }

        /// `say` with its keys by name; `bare`: the keys of its step, for `.keys`.
        func made(_ say: Say?, bare: [Key] = []) -> HandSay? {
            guard let say else { return nil }
            var named: [HandSay.Named] = []
            named.reserveCapacity(2)
            func made(_ k: Key) -> HandSay.Named { HandSay.Named(finger: k.finger == 0 ? nil : k.finger, midi: k.midi, name: name(k)) }
            if say.step >= 0 { for k in bare { named.append(made(k)) } }
            if let k = say.low { named.append(made(k)) }
            if let k = say.high { named.append(made(k)) }
            return HandSay(verb: say.verb, named: named, startsWith: say.start.map(made))
        }

        func sameKey(_ a: Key?, _ b: Key?) -> Bool {
            guard let a, let b else { return a == nil && b == nil }
            return a.finger == b.finger && a.midi == b.midi && (a.note == b.note || name(a) == name(b))
        }
    }

    /// A finger (0: none known) on a key, as plain numbers: this is read many times for every note of a piece.
    struct Key: Equatable, Sendable {
        var finger: Int
        var midi: Int
        /// Which of the notes, for its name; -1 for a thumb that plays nothing.
        var note: Int
    }

    /// A `HandSay` before its keys are looked up by name, which is done only for the lines that are shown.
    struct Say: Sendable {
        var verb: HandSay.Verb
        /// The fingers named, lowest number first: none, one, or both ends of the hand.
        var low: Key?
        var high: Key?
        /// The finger that begins, when it is neither of these.
        var start: Key?
        /// For `.keys`: the step whose keys are listed.
        var step = -1

        init(_ verb: HandSay.Verb, _ low: Key? = nil, _ high: Key? = nil) { self.verb = verb; self.low = low; self.high = high }
        /// Both ends of the hand.
        init(_ verb: HandSay.Verb, ends: Stay) { self.init(verb, ends.lowest, ends.highest == ends.lowest ? nil : ends.highest) }
    }

    private func same(_ a: Say?, _ b: Say?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return a.verb == b.verb && a.step == b.step && notes.sameKey(a.low, b.low) && notes.sameKey(a.high, b.high) && notes.sameKey(a.start, b.start)
    }

    /// The notes the hand plays at one moment.
    struct Step: Sendable {
        /// Which of the passage's moments.
        var index: Int
        var timeUs: Int64
        var endUs: Int64
        /// The notes with a number, lowest finger first, and the keys without one, lowest first.
        var fingers: [Key]
        var bare: [Key]
        var place: Int
        var stay: Int
        /// The hand's first notes, or its first after a rest of a bar or more.
        var isEntry: Bool
        /// Where the drawn hand has its fingertips; nil without a picture.
        var tips: PracticeHands.Tips?

        func plays(_ f: Int) -> Key? {
            for k in fingers where k.finger == f { return k }
            return nil
        }
        func plays(key midi: Int) -> Bool {
            for k in fingers where k.midi == midi { return true }
            return false
        }
    }

    /// The key each finger has through a stay (0 is unused), or had before it in the same place where the hand only
    /// opened or closed and that key still fits.
    struct Stay: Sendable {
        /// By finger; -1: none.
        private var midis = SIMD8<Int32>(repeating: -1)
        private var notes = SIMD8<Int32>(repeating: -1)
        /// The thumb's key where it plays nothing but rests in a true five-finger position.
        var restingThumb: Key?

        subscript(f: Int) -> Key? {
            get { midis[f] < 0 ? nil : Key(finger: f, midi: Int(midis[f]), note: Int(notes[f])) }
            set { midis[f] = newValue.map { Int32($0.midi) } ?? -1; notes[f] = newValue.map { Int32($0.note) } ?? -1 }
        }

        init(_ keys: [Key] = []) { add(keys) }
        mutating func add(_ keys: [Key]) { for k in keys where midis[k.finger] < 0 { self[k.finger] = k } }
        /// The fingers with a key: the lowest, the highest, and how many.
        var lowest: Key? {
            for f in 1...5 where midis[f] >= 0 { return self[f] }
            return nil
        }
        var highest: Key? {
            for f in (1...5).reversed() where midis[f] >= 0 { return self[f] }
            return nil
        }
        var count: Int {
            var n = 0
            for f in 1...5 where midis[f] >= 0 { n += 1 }
            return n
        }
    }

    /// Which fingers play which letters, at one step or over several in a row. An idle thumb on C is not called "thumb (1)
    /// on C" while the dot is on another C, for the little finger: the learner would put the thumb there.
    struct Letters: Sendable {
        /// By key from C to B: a bit for each set of fingers that play that letter together (five fingers: 32 sets).
        private var played = SIMD16<UInt32>(repeating: 0)

        init(_ step: Step) { add(step) }
        mutating func add(_ step: Step) {
            for k in step.fingers {
                var set = 0
                for other in step.fingers where (other.midi - k.midi) % 12 == 0 { set |= 1 << (other.finger - 1) }
                played[k.midi % 12] |= 1 << UInt32(set)
            }
        }

        /// Whether `key` is clear by its letter: whenever that is played, its own finger plays it, or `named` does, which
        /// the line names too ("thumb (1) on A, little finger (5) on the A below").
        func isClear(_ key: Key, named: Key? = nil) -> Bool {
            let sets = played[key.midi % 12]
            guard sets != 0 else { return true }
            let told = 1 << (key.finger - 1) | (named.map { 1 << ($0.finger - 1) } ?? 0)
            return !(1..<32).contains { sets & (1 << UInt32($0)) != 0 && $0 & told == 0 }
        }

        /// `stay` without the fingers at its ends whose keys are not clear.
        func clear(_ stay: Stay) -> Stay {
            var out = stay
            while let low = out.lowest, let high = out.highest {
                if !isClear(low, named: high) { out[low.finger] = nil } else if !isClear(high, named: low) { out[high.finger] = nil } else { break }
            }
            return out
        }
    }

    let hand: Hand
    let notes: Notes
    let places: [HandPlace]
    private(set) var steps: [Step]
    private(set) var stays: [Stay]
    /// What is said at each step that opens a stay, worked out once.
    private var openings: [Say?] = []
    let quietShift: Int
    let inTime: Bool
    /// The different lines, and which one shows at each moment.
    private var pool: [HandCueLine] = []
    private var at: [Int] = []
    private var moves: [HandMove] = []
    private var moveTimes: [Int64] = []
    let end: HandCueLine

    private var times: [Int64] { notes.times }

    init?(hand: Hand, notes: Notes, places: [HandPlace], guide: HandGuide.Prepared, quietShift: Int, barStartsUs: [Int64],
          inTime: Bool) {
        // A hand nothing is known about (an imported tune without finger numbers) has no place, and no line.
        guard let last = places.last else { return nil }
        self.hand = hand
        self.notes = notes
        self.places = places
        self.quietShift = quietShift
        self.inTime = inTime
        end = HandCueLine(place: last, now: nil)
        var steps = HandLines.read(hand: hand, notes: notes, places: places, guide: guide, barStartsUs: barStartsUs)
        guard !steps.isEmpty else { return nil }
        stays = HandLines.stays(of: &steps, hand: hand)
        self.steps = steps
        fillOpenings()
        let late = lateOpenings()
        if !late.isEmpty {
            stays = HandLines.stays(of: &steps, breaks: late, hand: hand)
            self.steps = steps
            fillOpenings()
        }
        if inTime { fillInTime() } else { fillWaiting() }
        fillMoves()
    }

    // MARK: Reading the hand's stays

    private static func read(hand: Hand, notes: Notes, places: [HandPlace], guide: HandGuide.Prepared,
                             barStartsUs: [Int64]) -> [Step] {
        var steps: [Step] = []
        steps.reserveCapacity(notes.times.count)
        let table = hand == .right ? guide.shapeTable.right : guide.shapeTable.left
        var place = 0, soundsUntil = Int64.min, bar = 0
        for (index, time) in notes.times.enumerated() {
            let group = notes.starts[index]..<notes.starts[index + 1]
            guard group.contains(where: { notes.attacks[$0].hand == hand }) else { continue }
            while place + 1 < places.count, places[place + 1].timeUs <= time { place += 1 }
            while bar + 1 < barStartsUs.count, barStartsUs[bar + 1] <= time { bar += 1 }
            let targets = PracticeHands.targets(hand: hand, due: notes.attacks[group], shape: table.shape(atUs: time),
                                                chordNumbers: guide.chordNumbers)
            var fingers: [Key] = [], bare: [Key] = [], endUs = time
            for t in targets {
                let note = group.first { notes.attacks[$0].hand == hand && notes.attacks[$0].midi == t.midi }!
                if let f = t.finger, (1...5).contains(f) { fingers.append(Key(finger: f, midi: t.midi, note: note)) }
                else { bare.append(Key(finger: 0, midi: t.midi, note: note)) }
            }
            for i in group where notes.attacks[i].hand == hand { endUs = max(endUs, time + notes.attacks[i].durationUs) }
            if fingers.count > 1 { fingers.sort { $0.finger < $1.finger } }
            if bare.count > 1 { bare.sort { $0.midi < $1.midi } }
            let tips = PracticeHands.tips(hand: hand, thumb: places[place].thumbMidi, targets: targets)

            // A rest of a bar or more: as long as this bar, or as the one before where this is the last.
            var isEntry = steps.isEmpty
            if !isEntry, barStartsUs.count > 1 {
                let b = min(bar, barStartsUs.count - 2)
                isEntry = time - soundsUntil >= barStartsUs[b + 1] - barStartsUs[b] - 1000
            }
            soundsUntil = max(soundsUntil, endUs)
            steps.append(Step(index: index, timeUs: time, endUs: endUs, fingers: fingers, bare: bare, place: place, stay: 0,
                              isEntry: isEntry, tips: tips))
        }
        return steps
    }

    /// The stays of `steps`, each told which is its own. `breaks`: steps at which another begins in any case.
    private static func stays(of steps: inout [Step], breaks: Set<Int> = [], hand: Hand) -> [Stay] {
        var stays: [Stay] = []
        for s in steps.indices {
            let fingers = steps[s].fingers
            let goesOn = !steps[s].isEntry && !fingers.isEmpty && !breaks.contains(s) && steps[s - 1].place == steps[s].place
                && !steps[s - 1].fingers.isEmpty && fits(fingers, into: stays.last!, hand: hand)
            if !goesOn {
                // The hand opens or closes in its place: the keys its other fingers keep are still theirs.
                var stay = Stay(fingers), k = s - 1
                while !steps[s].isEntry, !fingers.isEmpty, k >= 0, steps[k].place == steps[s].place, fits(steps[k].fingers, into: stay, hand: hand) {
                    stay.add(steps[k].fingers)
                    if steps[k].isEntry { break }
                    k -= 1
                }
                stays.append(stay)
            }
            stays[stays.count - 1].add(fingers)
            steps[s].stay = stays.count - 1
        }
        for i in stays.indices { stays[i].restingThumb = restingThumb(stays[i], hand: hand) }
        return stays
    }

    /// Two fingers' reach at ease, in semitones, by `low * 6 + high`.
    private static let reach: [Int] = (0..<36).map { FingeringRules.spans($0 / 6, $0 % 6)?.maxComf ?? 0 }

    /// Whether the hand plays `notes` from where it is: each finger on the key it has, or in the order of the hand, a
    /// semitone or more for each finger between, and within reach at ease of every other.
    private static func fits(_ notes: [Key], into stay: Stay, hand: Hand) -> Bool {
        for n in notes {
            let f = n.finger
            if let own = stay[f] {
                if own.midi != n.midi { return false }
                continue
            }
            for g in 1...5 where g != f {
                guard let k = stay[g] else { continue }
                let apart = (n.midi - k.midi) * (hand == .right ? 1 : -1) * (f > g ? 1 : -1)
                if apart < abs(f - g) || apart > reach[f * 6 + g] { return false }
            }
        }
        return true
    }

    /// The thumb's key in a true five-finger position: two fingers or more play, one white key each (a black key half a
    /// key off), and the thumb would be the next one along.
    private static func restingThumb(_ stay: Stay, hand: Hand) -> Key? {
        guard stay[1] == nil else { return nil }
        let side: Double = hand == .right ? 1 : -1
        var count = 0, white: Double?, low = Double.infinity, high = -Double.infinity
        for f in 2...5 {
            guard let k = stay[f] else { continue }
            let thumb = HandShape.centre(of: k.midi) - side * Double(f - 1)
            count += 1
            low = min(low, thumb)
            high = max(high, thumb)
            if !HandPlaces.isBlack(k.midi) {
                if let white, white != thumb { return nil }
                white = thumb
            }
        }
        guard count >= 2, let white, high - white <= 0.5, white - low <= 0.5 else { return nil }
        return Key(finger: 1, midi: HandGuide.midiOfWhite(Int(white.rounded(.down))), note: -1)
    }

    // MARK: Which fingers a line may name

    private static func isShown(_ n: Key, _ tips: PracticeHands.Tips?) -> Bool {
        guard let tips else { return false }
        return abs(tips[n.finger] - HandShape.centre(of: n.midi)) < 0.15
    }

    /// The fingers a line may name at step `s`, lowest first: those that play now, and those with a key of their own in
    /// this stay that the picture `tips` shows there.
    private func mayName(_ s: Int, tips: PracticeHands.Tips?) -> Stay {
        let stay = stays[steps[s].stay]
        var out = Stay(steps[s].fingers)
        for f in 1...5 where out[f] == nil {
            guard let n = stay[f] ?? (f == 1 ? stay.restingThumb : nil), HandLines.isShown(n, tips), !steps[s].plays(key: n.midi) else { continue }
            out[f] = n
        }
        return out
    }

    /// Where the hand is at step `s`: the fingers that play now, so that words, dot and lit key point at the same keys.
    /// `ready`: while the hand waits to play them, and the picture shows it at rest in that place, both ends of all of it.
    private func position(_ s: Int, ready: Bool = false) -> Say {
        if steps[s].fingers.isEmpty { return keys(s) }
        return ready ? Say(.position, ends: Letters(steps[s]).clear(mayName(s, tips: resting(s)))) : playing(s)
    }

    /// Where the player puts the hand down, at the first notes of a passage or after going back: one note does not show where
    /// the rest of the hand goes, so both ends of all of it, and the finger that begins when that is neither.
    private func start(_ s: Int) -> Say {
        guard steps[s].fingers.count == 1, let first = steps[s].fingers.first else { return position(s) }
        var say = Say(.position, ends: Letters(steps[s]).clear(mayName(s, tips: steps[s].tips)))
        if say.low?.finger != first.finger, say.high?.finger != first.finger { say.start = first }
        return say
    }

    private func keys(_ s: Int) -> Say {
        var say = Say(.keys)
        say.step = s
        return say
    }

    /// The drawn hand at rest in the place of step `s`.
    private func resting(_ s: Int) -> PracticeHands.Tips? {
        PracticeHands.tips(hand: hand, thumb: places[steps[s].place].thumbMidi, targets: [])
    }

    /// The fingers that play now: the one, or both ends of a chord.
    private func playing(_ s: Int) -> Say { Say(.position, ends: Stay(steps[s].fingers)) }

    // MARK: How the hand gets to its next stay

    /// What is said at step `s`, the first of a stay. The rules by level (`HandPlaces.Rules`) decide which changes are
    /// called one: any other is said as a position, never left out.
    private func opening(_ s: Int) -> Say {
        guard !steps[s].isEntry, !steps[s].fingers.isEmpty else { return position(s) }
        if let jump = stride(s) { return jump }
        guard steps[s - 1].place != steps[s].place else { return playing(s) }
        if let pass = pass(s) { return pass }
        guard !places[steps[s].place].isRepeat else { return playing(s) }

        // Each finger with a key before and after, a resting thumb too: how far it goes, in white keys.
        let old = stays[steps[s - 1].stay], new = keysFrom(s)
        var far: Double?, low = Double.infinity, high = -Double.infinity, semitones = 0, agree = true
        for f in 1...5 {
            guard let a = old[f] ?? (f == 1 ? shownRestingThumb(old, s - 1) : nil),
                  let b = new[f] ?? (f == 1 ? shownRestingThumb(new, s) : nil) else { continue }
            let by = HandShape.centre(of: b.midi) - HandShape.centre(of: a.midi)
            low = min(low, by)
            high = max(high, by)
            semitones = max(semitones, abs(b.midi - a.midi))
            guard !HandPlaces.isBlack(a.midi), !HandPlaces.isBlack(b.midi) else { continue }
            if let far, far != by { agree = false }
            far = by
        }
        if low <= high {
            // Back where it was, or fingers that go different ways: the hand opens or closes.
            guard low > 0 || high < 0, semitones > quietShift else { return playing(s) }
            let direction = low > 0 ? 1 : -1
            let going = steps[s].fingers.filter { n in far.map { goes(n, $0, old, s) } ?? false }
            if agree, let far, high - far <= 0.5, far - low <= 0.5, let finger = going.first(where: { old[$0.finger] != nil }) ?? going.first {
                return Say(.move(whiteKeys: Int(abs(far)), direction: direction), finger)
            }
            // The notes are within reach from where the hand was: it opens, it does not travel.
            guard !HandLines.fits(steps[s].fingers, into: old, hand: hand), !notesGo(-direction, to: s) else { return playing(s) }
            return Say(.move(whiteKeys: nil, direction: direction), steps[s].fingers[0])
        }
        guard let direction = wayByOrder(old, new), places[steps[s].place].keysMoved > quietShift, !notesGo(-direction, to: s) else { return playing(s) }
        return Say(.move(whiteKeys: nil, direction: direction), steps[s].fingers[0])
    }

    /// Whether a finger that plays at step `s` goes `far` white keys to its key: from the one it had, or from the one the
    /// picture just showed it at rest on.
    private func goes(_ n: Key, _ far: Double, _ old: Stay, _ s: Int) -> Bool {
        guard !HandPlaces.isBlack(n.midi) else { return false }
        let from = HandShape.centre(of: n.midi) - far
        if let a = old[n.finger] { return !HandPlaces.isBlack(a.midi) && HandShape.centre(of: a.midi) == from }
        return steps[s - 1].tips.map { abs($0[n.finger] - from) < 0.15 } ?? false
    }

    /// Whether the notes themselves go that way to step `s`. "Move to the right" without a distance would puzzle on a note
    /// that goes down.
    private func notesGo(_ direction: Int, to s: Int) -> Bool {
        func middle(_ k: Int) -> Double {
            var low = Double.infinity, high = -Double.infinity
            for n in steps[k].fingers + steps[k].bare { low = min(low, HandShape.centre(of: n.midi)); high = max(high, HandShape.centre(of: n.midi)) }
            return (low + high) / 2
        }
        return (middle(s) - middle(s - 1)) * Double(direction) > 0
    }

    /// The keys the fingers have from step `s` on, in its place and for as long as they go together.
    private func keysFrom(_ s: Int) -> Stay {
        var keys = stays[steps[s].stay], k = s + 1
        while k < steps.count, steps[k].place == steps[s].place, !steps[k].isEntry {
            if steps[k].stay != steps[k - 1].stay, !HandLines.fits(steps[k].fingers, into: keys, hand: hand) { break }
            keys.add(steps[k].fingers)
            k += 1
        }
        return keys
    }

    private func shownRestingThumb(_ keys: Stay, _ s: Int) -> Key? {
        HandLines.restingThumb(keys, hand: hand).flatMap { HandLines.isShown($0, steps[s].tips) ? $0 : nil }
    }

    /// No finger has a key both before and after: the order of the fingers still shows which way the hand went, when a
    /// finger lands on or past the key of one further along, or out of reach of one it had beside it.
    private func wayByOrder(_ old: Stay, _ new: Stay) -> Int? {
        var way: Int?
        for g in 1...5 {
            guard let a = old[g] else { continue }
            for f in 1...5 where f != g {
                guard let b = new[f] else { continue }
                let out = (b.midi - a.midi) * (hand == .right ? 1 : -1), along = f > g ? out : -out
                let went: Int
                if along <= 0 { went = f > g ? -1 : 1 } else if along > HandLines.reach[f * 6 + g] { went = f > g ? 1 : -1 } else { continue }
                if let way, way != went { return nil }
                way = went
            }
        }
        return way.map { hand == .right ? $0 : -$0 }
    }

    /// The thumb passing under or a finger crossing over: from one single note to the next with no rest between, up to a
    /// major third the right way. Over keys still held, only past the outermost finger.
    private func pass(_ s: Int) -> Say? {
        guard steps[s - 1].fingers.count == 1, steps[s].fingers.count == 1 else { return nil }
        let a = steps[s - 1], b = steps[s]
        guard a.bare.isEmpty, b.bare.isEmpty, b.timeUs - a.endUs <= 20_000 else { return nil }
        let from = a.fingers[0], to = b.fingers[0], out = (to.midi - from.midi) * (hand == .right ? 1 : -1)
        guard (1...4).contains(abs(out)) else { return nil }
        var held = 0   // the outermost finger still holding a key
        for k in Swift.stride(from: s - 2, through: max(0, s - 13), by: -1) where steps[k].endUs > b.timeUs + 20_000 {
            held = max(held, steps[k].fingers.last?.finger ?? 5)
        }
        if to.finger == 1, (2...4).contains(from.finger), out > 0, held < from.finger {
            return Say(.thumbUnder(after: from.finger), to)
        }
        if from.finger == 1, (2...4).contains(to.finger), out < 0, held == 0 {
            return Say(.crossOver(finger: to.finger), to)
        }
        return nil
    }

    /// While a stride holds (`HandPlace.pattern`): in Wait for me the finger that plays, on each of its sides. In time the
    /// same line on both, naming the thumb of the steady one.
    /// On the last note before the steady side changes the thumb is left out: the hand goes to another key.
    private func stride(_ s: Int) -> Say? {
        guard let pattern = places[steps[s].place].pattern, let first = steps[s].fingers.first else { return nil }
        let near = max(0, s - 2)...min(steps.count - 1, s + 2)
        // Three notes or more in a row on one side are a run up and down, not a jump back and forth.
        for k in near where near.contains(k + 2) && steps[k].place == steps[k + 2].place { return nil }
        if !inTime { return Say(.jumps(steadyIsHigh: nil), first) }
        var thumb: Key?, other: Int?
        for k in near {
            if thumb == nil, let t = steps[k].plays(1), t.midi == pattern.chordMidi { thumb = t }
            let side = places[steps[k].place].thumbMidi
            if other == nil, side != pattern.chordMidi { other = side }
        }
        let steadyIsHigh = (other ?? 0) < pattern.chordMidi, here = places[steps[s].place].thumbMidi
        if here != pattern.chordMidi, s + 1 < steps.count, let next = steps[s + 1].plays(1), next.midi != pattern.chordMidi, (next.midi > here) == steadyIsHigh { thumb = nil }
        return Say(.jumps(steadyIsHigh: steadyIsHigh), thumb)
    }

    // MARK: Lines

    private func isOpening(_ s: Int) -> Bool { s == 0 || steps[s - 1].stay != steps[s].stay }

    private mutating func fillOpenings() {
        openings = [Say?](repeating: nil, count: steps.count)
        for s in steps.indices where isOpening(s) { openings[s] = opening(s) }
    }

    /// Further steps at which a finger leaves its key: the place began a few notes before, with a line that named no
    /// move, and this finger still had its key from the place before that.
    private func lateOpenings() -> Set<Int> {
        var out: Set<Int> = [], held = Stay()
        for s in steps.indices {
            if steps[s].isEntry || steps[s].fingers.isEmpty || openings[s]?.verb.isChange == true { held = Stay(steps[s].fingers); continue }
            if HandLines.fits(steps[s].fingers, into: held, hand: hand) { held.add(steps[s].fingers); continue }
            if !isOpening(s) { out.insert(s) }
            held = Stay(steps[s].fingers)
            for k in (0..<s).reversed() {
                guard HandLines.fits(steps[k].fingers, into: held, hand: hand) else { break }
                held.add(steps[k].fingers)
                if steps[k].isEntry || openings[k]?.verb.isChange == true { break }
            }
        }
        return out
    }

    /// Behind "Then", at moment `i` with step `s` the hand's latest: how the hand goes, when that is on the very next notes.
    private func then(after s: Int, at i: Int) -> Say? {
        guard s + 1 < steps.count, steps[s + 1].index == i + 1, let next = openings[s + 1], next.verb.isChange,
              places[steps[s].place].pattern == nil else { return nil }
        return next
    }

    /// While the other hand plays, the drawn hand goes ahead to the place of its next notes when that is news and they
    /// come next.
    private func goesAhead(_ s: Int, at i: Int) -> Bool {
        guard s + 1 < steps.count, steps[s].index != i, steps[s + 1].index == i + 1, steps[s].index < i else { return false }
        return steps[s + 1].place != steps[s].place && places[steps[s + 1].place].announced
    }

    /// Wait for me: a line for each step.
    private mutating func fillWaiting() {
        // Kept apart from `self` while they grow, or each new line would copy all of those before it.
        var pool: [HandCueLine] = [], at: [Int] = []
        pool.reserveCapacity(times.count)
        at.reserveCapacity(times.count)
        var s = -1
        var shown: (place: Int, now: Say?, then: Say?, ahead: Bool)?
        for i in times.indices {
            if s + 1 < steps.count, steps[s + 1].index == i { s += 1 }
            let k = max(0, s), plays = steps[k].index == i
            let ahead = goesAhead(k, at: i)
            var now: Say?, then: Say?
            if s < 0 {
                now = position(0, ready: true)
            } else if plays, isOpening(k) || steps[k].fingers.isEmpty {
                now = i == 0 ? start(k) : openings[k] ?? opening(k)
            } else if s == steps.count - 1, !plays, steps[k].endUs <= times[i] {
                now = nil   // the hand has played its last note
            } else if let jump = stride(k) {
                now = plays ? jump : Say(jump.verb)
            } else {
                then = self.then(after: k, at: i)
                now = Say(.stay)   // which finger and key: on the key and in the music, and here after a slip
            }
            // The words are made only when the line is a new one.
            let place = steps[k].place
            if let shown, shown.place == place, shown.ahead == ahead, same(shown.now, now), same(shown.then, then) {} else {
                pool.append(HandCueLine(place: places[place], now: notes.made(now, bare: steps[k].bare), then: notes.made(then), handGoesAhead: ahead))
            }
            at.append(pool.count - 1)
            shown = (place, now, then, ahead)
        }
        self.pool = pool
        self.at = at
    }

    // MARK: The arrows in the music, and the reasons

    private func way(_ s: Int) -> Int? {
        switch openings[s]?.verb {
        case let .move(_, direction): return direction
        case .thumbUnder: return hand == .right ? 1 : -1
        case .crossOver: return hand == .right ? -1 : 1
        default: return nil
        }
    }

    private mutating func fillMoves() {
        var moves: [HandMove] = [], before = Int64.min / 2
        for s in steps.indices where s > 0 && !steps[s].isEntry {
            guard let direction = way(s), let key = openings[s]?.low, key.note >= 0 else { continue }
            defer { before = steps[s].timeUs }
            if inTime, steps[s].timeUs - before < HandLines.readableUs { continue }
            let note = notes.attacks[key.note]
            moves.append(HandMove(hand: hand, timeUs: steps[s].timeUs, matchKey: note.matchKey, measureIndex: note.measureIndex, direction: direction))
        }
        self.moves = moves
        moveTimes = moves.map(\.timeUs)
    }

    func nextMove(atUs time: Int64) -> HandMove? {
        let i = HandPlaces.firstIndex(moveTimes, after: time - 1)
        return i < moves.count ? moves[i] : nil
    }

    func why(before time: Int64) -> HandWhy? {
        let i = HandPlaces.firstIndex(times, after: time) - 1
        guard i >= 0, times[i] == time, pool[at[i]].then != nil else { return nil }
        return why(lastStep(at: i) + 1)
    }

    func why(on time: Int64) -> HandWhy? {
        let i = HandPlaces.firstIndex(times, after: time) - 1
        guard i >= 0, times[i] == time else { return nil }
        let s = lastStep(at: i)
        return steps[s].index == i ? why(s) : nil
    }

    private enum Gap { case rest, longNote }
    /// Time to move in, just before step `s`, at the written speed: a silence of 0.3 seconds or more; or a wait of a second
    /// or more that is a half note or longer, or twice as long as the hand's wait before it. So a slow piece in quarter notes
    /// is not all gaps. The numbers are ours: a draft.
    private func gap(_ s: Int) -> Gap? {
        let last = steps[s - 1], now = steps[s], wait = now.timeUs - last.timeUs
        if now.timeUs - last.endUs >= HandLines.restUs { return .rest }
        guard wait >= 1_000_000 else { return nil }
        let written = notes.attacks[notes.starts[now.index]].position - notes.attacks[notes.starts[last.index]].position
        return written >= Rational(1, 2) || s > 1 && wait >= 2 * (last.timeUs - steps[s - 2].timeUs) ? .longNote : nil
    }
    /// As far as thumb and little finger go apart, in semitones: further is out of a hand's reach.
    private static let widest = FingeringRules.spans(1, 5)?.maxPrac ?? 15

    /// The reason for the change at step `s`, read from the notes alone.
    private func why(_ s: Int) -> HandWhy? {
        guard !inTime, steps.indices.contains(s), s > 0, !steps[s].isEntry, let direction = way(s), let verb = openings[s]?.verb else { return nil }
        let last = steps[s - 1], now = steps[s]
        let gap = gap(s)
        /// The single note of step `k` lies a step or a third from the one before, this way.
        func runs(_ k: Int) -> Bool {
            guard k > 0, k < steps.count, steps[k].bare.isEmpty, steps[k - 1].bare.isEmpty, steps[k].fingers.count == 1, steps[k - 1].fingers.count == 1 else { return false }
            return (1...4).contains((steps[k].fingers[0].midi - steps[k - 1].fingers[0].midi) * direction)
        }
        switch verb {
        case .crossOver:
            return gap == nil && runs(s) && (runs(s - 1) || runs(s + 1)) ? HandWhy(kind: .crossOver, hand: hand) : nil
        case .thumbUnder:
            guard gap == nil, runs(s) else { return nil }
            var k = s
            while runs(k + 1) { k += 1 }
            return k - s + 1 > 5 - last.fingers[0].finger ? HandWhy(kind: .thumbUnder, hand: hand) : nil
        default:
            // The gap is asked first: where there is time, the time is the reason, however far the hand goes.
            if let gap {
                // A key held on from before keeps the hand down, and a key or two along needs no lifting, unless in a rest.
                guard case let .move(whiteKeys, _) = verb, gap == .rest || (whiteKeys ?? 0) >= 3,
                      !steps[max(0, s - 12)..<s].contains(where: { $0.endUs > now.timeUs + 20_000 }) else { return nil }
                return HandWhy(kind: .time, hand: hand)
            }
            func all(_ step: Step) -> [Int] { (step.fingers + step.bare).map(\.midi) }
            let from = all(last), to = all(now), both = from + to
            guard let low = both.min(), let high = both.max(), high - low > HandLines.widest,
                  to.allSatisfy({ n in from.allSatisfy { abs($0 - n) >= 7 } }) else { return nil }
            return HandWhy(kind: .leap, hand: hand)
        }
    }

    // MARK: In time

    /// The shortest time a line may show.
    private static let readableUs: Int64 = 1_000_000
    /// A silence long enough to lift the hand in, at the written speed. Ours: a draft.
    private static let restUs: Int64 = 300_000

    /// How long a line for the moments `a..<b` shows, whichever is shorter: played on the beat, where the notes due now
    /// change as soon as the ones before are played, and listening, where they change with the music.
    private func showsUs(_ a: Int, _ b: Int) -> Int64 {
        let listening = b < times.count ? times[b] - times[a] : Int64.max
        return a == 0 ? listening : min(listening, times[b - 1] - times[a - 1])
    }

    private struct Segment { var from: Int; var to: Int; var step: Int; var say: Say }

    /// In time and listening: one line for each place of the hand, true of all of it, and none for less than a second.
    private mutating func fillInTime() {
        var segments = steadySegments()
        mergeQuick(&segments)
        var lines: [(from: Int, step: Int, now: Say?, then: Say?)] = []
        for g in segments {
            var from = g.from, to = g.to, say = g.say
            var opening: (from: Int, step: Int, now: Say?, then: Say?)?, closing = opening
            if case .position = g.say.verb {
                // How the hand gets here, and where it goes next, where there is time to read each.
                if steps[g.step].index == from, let say = openings[g.step], say.verb.isChange, showsUs(from, from + 1) >= HandLines.readableUs,
                   to == from + 1 || showsUs(from + 1, to) >= HandLines.readableUs {
                    opening = (from, g.step, say, nil)
                    from += 1
                }
                let last = lastStep(at: to - 1)
                if from < to, showsUs(to - 1, to) >= HandLines.readableUs, to - 1 == from || showsUs(from, to - 1) >= HandLines.readableUs,
                   steps[last].index < to - 1 || !isOpening(last), steps[last].index <= to - 1, let then = then(after: last, at: to - 1) {
                    closing = (to - 1, last, Say(.stay), then)
                    to -= 1
                }
                // The finger a line names plays while it is up, also where a neighbour took a moment of it.
                if from < to, g.say.high == nil, let named = g.say.low {
                    let before = lastStep(at: from), a = steps[before].index < from ? before + 1 : before, b = lastStep(at: to - 1)
                    if a <= b, !(a...b).contains(where: { steps[$0].plays(named.finger) != nil }) {
                        say = ends(a, b).say
                        if say.low == nil { say = Say(.quickMoves) }
                    }
                }
            }
            if let opening { lines.append(opening) }
            if from < to { lines.append((from, g.step, say, nil)) }
            if let closing { lines.append(closing) }
        }
        var pool: [HandCueLine] = [], at: [Int] = []
        var k = 0, shown: (line: Int, place: Int, ahead: Bool)?
        for i in times.indices {
            while k + 1 < lines.count, lines[k + 1].from <= i { k += 1 }
            let s = lastStep(at: i), place = steps[s].place, ahead = goesAhead(s, at: i)
            let same = shown.map { $0.line == k && $0.place == place && $0.ahead == ahead } ?? false
            if !same { pool.append(HandCueLine(place: places[place], now: notes.made(lines[k].now, bare: steps[lines[k].step].bare), then: notes.made(lines[k].then), handGoesAhead: ahead)) }
            at.append(pool.count - 1)
            shown = (k, place, ahead)
        }
        self.pool = pool
        self.at = at
    }

    /// The hand's latest step at moment `i`, or its first before that.
    private func lastStep(at i: Int) -> Int {
        var lo = 0, hi = steps.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if steps[mid].index <= i { lo = mid + 1 } else { hi = mid }
        }
        return max(0, lo - 1)
    }

    /// Both ends of the hand over steps `a...b` of one place: the fingers that play one key all through (`kept`: how
    /// many), or a thumb that rests all through.
    private func ends(_ a: Int, _ b: Int) -> (say: Say, kept: Int) {
        var keys = Stay(), left: Set<Int> = [], letters = Letters(steps[a])
        for s in a...b {
            for n in steps[s].fingers where keys[n.finger].map({ $0.midi != n.midi }) ?? false { left.insert(n.finger) }
            keys.add(steps[s].fingers)
            letters.add(steps[s])
        }
        let thumbRests = keys[1] == nil
        for f in left { keys[f] = nil }
        let kept = letters.clear(keys).count
        // At its end the drawn hand may have gone ahead to its next place.
        let ahead = b + 1 < steps.count && goesAhead(b, at: steps[b + 1].index - 1)
        if !ahead, thumbRests, let thumb = stays[steps[b].stay].restingThumb,
           (a...b).allSatisfy({ stays[steps[$0].stay].restingThumb == thumb && HandLines.isShown(thumb, steps[$0].tips) }) {
            keys[1] = thumb
        }
        return (Say(.position, ends: letters.clear(keys)), kept)
    }

    /// The hand's first notes are named in full.
    private func isFull(_ a: Int, _ kept: Int) -> Bool { !steps[a].isEntry || kept >= min(2, steps[a].fingers.count) }

    /// The passage cut at each new place of the hand, and inside one where no finger keeps its key.
    private func steadySegments() -> [Segment] {
        var out: [Segment] = []
        for s in steps.indices {
            let from = s == 0 ? 0 : steps[s].index, to = s + 1 < steps.count ? steps[s + 1].index : times.count
            let last = out.last.map(\.say.verb)
            if let jump = stride(s) {
                if case .jumps = last, places[steps[s - 1].place].pattern == places[steps[s].place].pattern { out[out.count - 1].to = to }
                else { out.append(Segment(from: from, to: to, step: s, say: jump)) }
                continue
            }
            guard !steps[s].fingers.isEmpty else {
                out.append(Segment(from: from, to: to, step: s, say: position(s)))
                continue
            }
            if last == .position, steps[s - 1].place == steps[s].place, !steps[s].isEntry {
                let first = out[out.count - 1].step, both = ends(first, s)
                // As long as that can be read.
                if both.kept > 0, isFull(first, both.kept) || showsUs(out[out.count - 1].from, from) < HandLines.readableUs {
                    out[out.count - 1].to = to
                    out[out.count - 1].say = both.say
                    continue
                }
            }
            out.append(Segment(from: from, to: to, step: s, say: ends(s, s).say))
        }
        return out.flatMap(naming)
    }

    /// A line that names one finger, which does not play all the time, cut into lines that each name one that does, or
    /// both ends of the hand, where every one of them can be read.
    private func naming(_ g: Segment) -> [Segment] {
        guard g.say.verb == .position else { return [g] }
        let last = lastStep(at: g.to - 1)
        func isGood(_ a: Int, _ b: Int, _ say: Say) -> Bool {
            say.high != nil || (a...b).allSatisfy { k in say.low.map { steps[k].plays($0.finger) != nil } ?? false }
        }
        if isGood(g.step, last, g.say) { return [g] }
        var out: [Segment] = [], a = g.step
        while a <= last {
            var piece = Segment(from: out.last?.to ?? g.from, to: g.to, step: a, say: ends(a, a).say), b = a
            while b < last {
                let more = ends(a, b + 1)
                guard more.kept > 0, isFull(a, more.kept), isGood(a, b + 1, more.say) else { break }
                b += 1
                piece.say = more.say
            }
            if b < last { piece.to = steps[b + 1].index }
            guard showsUs(piece.from, piece.to) >= HandLines.readableUs else { return [g] }
            out.append(piece)
            a = b + 1
        }
        return out
    }

    /// Where the hand stays less than a second in one place after another, one line for all of them.
    private func mergeQuick(_ segments: inout [Segment]) {
        func isQuick(_ g: Segment) -> Bool { g.say.verb == .quickMoves }
        func short(_ g: Segment) -> Bool { showsUs(g.from, g.to) < HandLines.readableUs }
        // A passage shorter than a second, all in one place, still says where the hand is.
        guard segments.count > 1 else { return }
        for k in segments.indices where short(segments[k]) { segments[k].say = Say(.quickMoves) }
        while true {
            var joined: [Segment] = []
            for g in segments {
                if let last = joined.last, isQuick(last), isQuick(g) { joined[joined.count - 1].to = g.to } else { joined.append(g) }
            }
            segments = joined
            guard segments.count > 1, let k = segments.firstIndex(where: { isQuick($0) && short($0) }) else { return }
            // Too short by itself: it starts a little early, or ends a little late, while its neighbours can spare it.
            if k > 0, showsUs(segments[k - 1].from, segments[k - 1].to - 1) >= HandLines.readableUs, segments[k - 1].to - 1 > segments[k - 1].from {
                segments[k - 1].to -= 1
                segments[k].from -= 1
            } else if k + 1 < segments.count, segments[k + 1].to > segments[k + 1].from + 1,
                      showsUs(segments[k + 1].from + 1, segments[k + 1].to) >= HandLines.readableUs {
                segments[k + 1].from += 1
                segments[k].to += 1
            } else {
                // The shorter neighbour goes with it.
                let before = k > 0 ? showsUs(segments[k - 1].from, segments[k - 1].to) : .max
                let after = k + 1 < segments.count ? showsUs(segments[k + 1].from, segments[k + 1].to) : .max
                segments[before <= after ? k - 1 : k + 1].say = Say(.quickMoves)
            }
        }
    }

    // MARK: Looking a line up

    /// The position at moment `i`, as if the hand had just come: of its notes now, else where it waits for its next ones.
    /// `showsNext`: false when the notes after these must not be given away. `begins`: the player starts here.
    func arriving(at i: Int, showsNext: Bool, begins: Bool) -> HandCueLine {
        let s = lastStep(at: i), waits = steps[s].index != i, place = places[steps[s].place]
        guard waits, steps[s].index < i else { return HandCueLine(place: place, now: notes.made(begins && !waits ? start(s) : position(s, ready: waits), bare: steps[s].bare)) }
        guard s + 1 < steps.count else { return end }
        // The fingers the picture of the hand at rest shows on their keys, or the ones that play next.
        let ahead = showsNext && goesAhead(s, at: i), tips = resting(s)
        var named = stays[steps[s].stay]
        if named[1] == nil { named[1] = named.restingThumb }
        for f in 1...5 { if let k = named[f], ahead || !HandLines.isShown(k, tips) { named[f] = nil } }
        if named.count == 0, !showsNext { return HandCueLine(place: place, now: HandSay(verb: .stay)) }
        if named.count == 0 { named = Stay(steps[s + 1].fingers) }
        return HandCueLine(place: place, now: notes.made(named.count == 0 ? keys(s + 1) : Say(.position, ends: named), bare: steps[s + 1].bare), handGoesAhead: ahead)
    }

    func line(atUs time: Int64, showsNext: Bool, wentBackTo: Int64?, slipped: Bool) -> HandCueLine {
        let i = max(0, HandPlaces.firstIndex(times, after: time) - 1)
        if let back = wentBackTo {
            // What the hand played last, before the notes due now.
            let s = lastStep(at: i), last = steps[s].index >= i ? s - 1 : s
            if last < 0 || steps[last].timeUs < back { return arriving(at: i, showsNext: showsNext, begins: i == 0 || times[i - 1] < back) }
        }
        let line = pool[at[i]]
        // After a slip, what is due now comes before what comes next.
        if slipped, !inTime, line.now?.verb == .stay {
            let s = lastStep(at: i)
            if steps[s].index == i, let finger = steps[s].fingers.first { return HandCueLine(place: line.place, now: notes.made(Say(.stay, finger))) }
        }
        guard !showsNext, line.then != nil || line.handGoesAhead else { return line }
        return HandCueLine(place: line.place, now: line.then == nil ? line.now : HandSay(verb: .stay))
    }

    /// Each change of place said as one, on its own notes; with `id`, only those on that note.
    var changes: [HandCueLine] { changes(onNote: nil) }
    func changes(onNote id: String?) -> [HandCueLine] {
        steps.indices.compactMap { s in
            guard s > 0, let say = openings[s], !steps[s].isEntry, id == nil || places[steps[s].place].noteId == id else { return nil }
            // A stride is said once, where it starts.
            if case .jumps = say.verb, places[steps[s - 1].place].pattern == places[steps[s].place].pattern { return nil }
            return say.verb.isChange ? HandCueLine(place: places[steps[s].place], now: notes.made(say)) : nil
        }
    }
}
