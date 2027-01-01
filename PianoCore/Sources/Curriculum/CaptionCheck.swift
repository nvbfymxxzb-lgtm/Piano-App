import Foundation
import MusicModel
import PracticeEngine

/// Whether the hand lines above the keys are true and about now ("Right hand: move 3 white keys to the right, thumb
/// (1) on C."): the checker behind `CaptionTests` and `pianotool captions` (docs/CAPTION-AUDIT.md, Part 5).
///
/// It reads the words on the screen, as the learner does, and compares them with the notes to play, their finger
/// numbers and the drawn hand. On purpose it knows nothing of how the lines are worked out (`HandPlaces`,
/// `HandCaptions`): the last audit asked the app's own idea of a hand's place, and agreed with every mistake.
public struct CaptionCheck {
    public struct Note: Equatable, Sendable {
        public var finger: Int?
        public var midi: Int
        /// As the music spells it, without the octave: "F♯".
        public var name: String
        public var endUs: Int64

        public init(finger: Int?, midi: Int, name: String, endUs: Int64) {
            self.finger = finger; self.midi = midi; self.name = name; self.endUs = endUs
        }
    }

    /// One hand at one moment some notes come due: its own notes (none while only the other hand plays), the drawn hand,
    /// and its line.
    public struct Moment: Sendable {
        public var bar: String
        public var timeUs: Int64
        /// How long the bar is, to tell a rest of a bar or more.
        public var barUs: Int64
        public var notes: [Note]
        /// The key the drawn hand is set on by its thumb (the marks over the keys show it too), and where the picture has
        /// its fingertips (thumb first, on the scale of `HandShape.centre`; nil: no picture for these notes).
        public var thumb: Int?
        public var tips: [Double]?
        public var line: String
        /// Where in the music, in whole notes from its start; nil where that is not known.
        public var at: Double?

        public init(bar: String, timeUs: Int64, barUs: Int64, notes: [Note], thumb: Int?, tips: [Double]?, line: String) {
            self.bar = bar; self.timeUs = timeUs; self.barUs = barUs; self.notes = notes
            self.thumb = thumb; self.tips = tips; self.line = line
        }
    }

    public enum Fault: String, CaseIterable, Sendable {
        case words = "words the checker does not know"
        case long = "longer than 65 characters"
        case onlyNext = "says only what comes next, nothing about the notes due now"
        case nothing = "nothing about the notes due now"
        case wrongKey = "names a finger that plays now on another key"
        case takenKey = "names a finger on a key another finger plays now"
        case sameLetter = "names an idle finger's key by a letter that another key to play now has too"
        case notShown = "names an idle finger where the picture does not show it"
        case notItsKey = "names an idle finger on a key that is not its own here"
        case noNumber = "names fingers for notes without numbers, or the wrong keys"
        case notFull = "the first notes, or after a rest, without the position in full"
        case stayAtStart = "stay, at the hand's first notes or after a rest"
        case stayButMoves = "stay, but a finger that plays now has to go to another key"
        case distance = "a distance that is not true of the fingers"
        case way = "a way the fingers do not go"
        case against = "a way without a distance, while the notes themselves go the other way"
        case idleFinger = "names a finger that does not play, while the hand has notes to play now"
        case start = "says which finger begins where nobody begins, or not the finger that plays"
        case pass = "a thumb passing under or a finger crossing over that does not happen"
        case then = "what comes behind Then is not true of the very next notes"
        case stride = "a jump between bass and chord that is not there, or not with that key"
        case idle = "a hand that does not play now, told to do something"
        case left = "still says something with nothing left to play"
        case quick = "quick moves, where there are none"
        case brief = "in time: up for less than a second"
        case symbols = "the short symbols say something else than the sentence"
        case slip = "after a wrong key, a hand that stays is not told the finger and the key that are due"
        case why = "a reason for a move that the notes do not show"
        case arrow = "an arrow in the music where the hand's line tells of no such move, or a move without its arrow"
    }

    public struct Finding: Sendable {
        public var fault: Fault
        public var index: Int
    }

    /// What a passage's lines come to for one hand.
    public struct Result: Sendable {
        /// The moments at which the hand plays.
        public var played = 0
        /// Of those, the ones at which a finger has to go to another key, or the drawn thumb does.
        public var changes = 0
        public var faults: [Finding] = []
        /// To see that the lines still say something: lines with a distance that is true, "stay" where the hand stays,
        /// and the moments at which it stays.
        public var distances = 0
        public var stays = 0
        public var couldStay = 0

        public init() {}
    }

    // MARK: Reading a line

    enum Clause: Equatable {
        case position, stay, move(whiteKeys: Int?, direction: Int), under(String), over(Int, String), stride, keys([String]), quick
    }
    struct Named: Equatable { var finger: Int; var key: String; var octave: Int = 0 }
    struct Line: Equatable {
        var now: Clause
        var names: [Named]
        var then: Clause?
        /// The finger and key it goes to, behind "Then".
        var thenName: Named?
        /// "Start with finger 3 on E."
        var start: Named?
        /// A stride that names a finger of one side, "(chord: …)": whether that is the higher one.
        var namesHighSide: Bool?
    }

    private static func dropping(_ prefix: String, _ s: Substring) -> Substring? { s.hasPrefix(prefix) ? s.dropFirst(prefix.count) : nil }

    private static func named(_ s: Substring) -> Named? {
        guard let on = s.range(of: " on ") else { return nil }
        let who = s[..<on.lowerBound]
        var key = s[on.upperBound...], octave = 0
        if let k = dropping("the ", key) {
            if k.hasSuffix(" above") { octave = 1; key = k.dropLast(6) } else if k.hasSuffix(" below") { octave = -1; key = k.dropLast(6) } else { return nil }
        }
        guard (1...2).contains(key.count), let letter = key.first, "ABCDEFG".contains(letter) else { return nil }
        switch who {
        case "thumb (1)": return Named(finger: 1, key: String(key), octave: octave)
        case "little finger (5)": return Named(finger: 5, key: String(key), octave: octave)
        case "finger 2", "finger 3", "finger 4", "finger 5": return Named(finger: Int(who.suffix(1))!, key: String(key), octave: octave)
        default: return nil
        }
    }

    /// "far": the same true distance for the fingers, but more than an octave, which nobody counts.
    private static let far = Int.max

    private static func way(_ s: Substring) -> (Int?, Int)? {
        for (words, direction) in [("to the right", 1), ("to the left", -1)] where s.hasSuffix(words) {
            let how = s.dropLast(words.count)
            if how.isEmpty { return (nil, direction) }
            if how == "an octave " { return (7, direction) }
            if how == "far " { return (far, direction) }
            let parts = how.split(separator: " ")
            guard let first = parts.first, let n = Int(first), n > 0 else { return nil }
            if n <= 7, parts.count == 3, parts[1] == "white", parts[2] == (n == 1 ? "key" : "keys") { return (n, direction) }
        }
        return nil
    }

    /// The claims of a sentence without its lead and its full stop; nil for words no rule of the plan gives.
    static func read(_ s: Substring, hand: Hand) -> Line? {
        let sides = hand == .left ? "bass and chord" : "low and high"
        if let r = s.range(of: ". Then ") {
            guard s[..<r.lowerBound] == "stay" else { return nil }
            let rest = s[r.upperBound...]
            if rest == "jump between \(sides)" { return Line(now: .stay, names: [], then: .stride) }
            if let next = read(rest, hand: hand), next.names.count == 1 {
                switch next.now {
                case .under, .over: return Line(now: .stay, names: [], then: next.now, thenName: next.names[0])
                default: return nil
                }
            }
            let parts = rest.split(separator: ",", maxSplits: 1)
            if parts.count == 2, let w = way(parts[0]), let n = named(parts[1].dropFirst()) {
                return Line(now: .stay, names: [], then: .move(whiteKeys: w.0, direction: w.1), thenName: n)
            }
            return nil
        }
        if let r = s.range(of: ". Start with ") {
            guard var line = read(s[..<r.lowerBound], hand: hand), line.now == .position, line.names.count == 2, let first = named(s[r.upperBound...]) else { return nil }
            line.start = first
            return line
        }
        if s == "stay" { return Line(now: .stay, names: [], then: nil) }
        if s == "quick moves here, follow the finger numbers" { return Line(now: .quick, names: [], then: nil) }
        if let n = dropping("stay, ", s).flatMap(named) { return Line(now: .stay, names: [n], then: nil) }
        if let m = dropping("move ", s) {
            let parts = m.split(separator: ",", maxSplits: 1)
            guard parts.count == 2, let w = way(parts[0]), let n = named(parts[1].dropFirst()) else { return nil }
            return Line(now: .move(whiteKeys: w.0, direction: w.1), names: [n], then: nil)
        }
        if let k = dropping("pass the thumb (1) under to ", s) { return Line(now: .under(String(k)), names: [Named(finger: 1, key: String(k))], then: nil) }
        if let c = dropping("cross finger ", s), let f = c.first?.wholeNumberValue, let k = dropping(" over the thumb to ", c.dropFirst()) {
            return Line(now: .over(f, String(k)), names: [Named(finger: f, key: String(k))], then: nil)
        }
        if let j = dropping("jump between \(sides)", s) {
            guard !j.isEmpty else { return Line(now: .stride, names: [], then: nil) }
            if let n = dropping(", ", j).flatMap(named) { return Line(now: .stride, names: [n], then: nil) }
            guard j.hasPrefix(" ("), j.hasSuffix(")"), let colon = j.range(of: ": "),
                  let side = sides.components(separatedBy: " and ").firstIndex(of: String(j[..<colon.lowerBound].dropFirst(2))),
                  let n = named(j[colon.upperBound...].dropLast()) else { return nil }
            return Line(now: .stride, names: [n], then: nil, namesHighSide: side == 1)
        }
        if let k = dropping("play ", s) {
            let keys = k.replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", ")
            return keys.allSatisfy { (1...2).contains($0.count) } ? Line(now: .keys(keys), names: [], then: nil) : nil
        }
        let names = s.components(separatedBy: ", ").map { named(Substring($0)) }
        guard (1...2).contains(names.count), names.allSatisfy({ $0 != nil }) else { return nil }
        return Line(now: .position, names: names.compactMap { $0 }, then: nil)
    }

    /// What the short symbols are drawn from says the same as the sentence.
    static func symbolsAgree(_ line: HandCueLine) -> Bool {
        func clause(_ say: HandSay, _ named: [HandSay.Named]) -> Clause {
            switch say.verb {
            case .position: return .position
            case .stay: return .stay
            case let .move(n, d): return .move(whiteKeys: n.map { $0 > 7 ? far : $0 }, direction: d)
            case .thumbUnder: return .under(named.first?.name ?? "")
            case let .crossOver(f): return .over(f, named.first?.name ?? "")
            case .jumps: return .stride
            case .keys: return .keys(named.map(\.name))
            case .quickMoves: return .quick
            }
        }
        guard let now = line.now else { return line.sentence.isEmpty }
        guard let words = read(line.sentence.dropFirst(line.lead.count + 1).dropLast(), hand: line.hand) else { return false }
        return words.now == clause(now, now.named) && words.start?.finger == now.startsWith?.finger && words.start?.key == now.startsWith?.name && words.then == line.then.map { clause($0, $0.named) }
            && (line.then == nil || line.then?.verb.isStride == true || words.thenName?.finger == line.then?.named.first?.finger && words.thenName?.key == line.then?.named.first?.name)
            && (now.verb == .keys || words.names.map(\.finger) == now.named.map(\.finger) && words.names.map(\.key) == now.named.map(\.name))
    }

    // MARK: What the hand does, from the notes and their fingers alone

    /// Which key each finger has, over notes in a row that the hand plays without travelling.
    private typealias Keys = [Int: Note]

    private static func white(_ midi: Int) -> Bool { [0, 2, 4, 5, 7, 9, 11].contains(((midi % 12) + 12) % 12) }
    private static func at(_ midi: Int) -> Double { HandShape.centre(of: midi) }

    /// `more`, played together, goes with `keys`: no finger on two keys, all in the order of the hand, none further
    /// from the others than at ease.
    private static func merged(_ keys: Keys, _ more: [Note], _ hand: Hand) -> Keys? {
        var out = keys
        for n in more {
            guard let f = n.finger else { continue }
            if let mine = keys[f] {
                if mine.midi != n.midi { return nil }
                continue
            }
            for (g, k) in keys where g != f {
                let reach = (n.midi - k.midi) * (hand == .right ? 1 : -1) * (f > g ? 1 : -1)
                guard reach >= abs(f - g), reach <= FingeringRules.spans(f, g)!.maxComf else { return nil }
            }
            if out[f] == nil { out[f] = n }
        }
        return out
    }

    /// Steps `from`, `from + by`, … while they go together with `keys` and the drawn thumb is on the key it has at step
    /// `home`; no `home`: wherever the drawn hand is. Up to step `end`.
    private static func gather(_ keys: Keys, _ steps: [Moment], from: Int, by: Int, home: Int?, before end: Int = .max, rests: Set<Int>, _ hand: Hand) -> Keys {
        var out = keys, k = from
        while steps.indices.contains(k), k < end, home.map({ steps[k].thumb == steps[$0].thumb }) ?? true {
            if by > 0, rests.contains(k) { break }
            guard let more = merged(out, steps[k].notes, hand) else { break }
            out = more
            if by < 0, rests.contains(k) { break }
            k += by
        }
        return out
    }

    /// The key of a thumb that rests in a true five-finger position: two fingers or more, one white key each (a black
    /// key half a key off), and the picture shows the thumb there.
    private static func restingThumb(_ keys: Keys, tips: [Double]?, _ hand: Hand) -> Double? {
        guard keys[1] == nil, keys.count >= 2, let tips else { return nil }
        let side: Double = hand == .right ? 1 : -1
        let thumbs = keys.map { (white($0.value.midi), at($0.value.midi) - side * Double($0.key - 1)) }
        guard let place = thumbs.first(where: \.0)?.1 else { return nil }
        for t in thumbs where abs(t.1 - place) > (t.0 ? 0.01 : 0.51) { return nil }
        return abs(tips[0] - place) < 0.2 ? place : nil
    }

    private static func letter(at place: Double) -> String {
        let white = Int(place.rounded(.down))
        return ["C", "D", "E", "F", "G", "A", "B"][((white % 7) + 7) % 7]
    }

    private let hand: Hand
    private let steps: [Moment]
    private let rests: Set<Int>
    private let moved: Set<Int>
    /// Whether the hand plays each step from where it is, and where it next does not.
    private var staying: [Bool] = []
    private var nextMove: [Int] = []

    /// `again`: the hand's first notes after going back: it comes to them from anywhere.
    private init(hand: Hand, steps: [Moment], again: Int?) {
        self.hand = hand
        self.steps = steps
        var rests: Set<Int> = [], end: Int64 = 0
        for (s, m) in steps.enumerated() {
            if s > 0, m.timeUs - end >= m.barUs - 1000 { rests.insert(s) }
            for n in m.notes { end = max(end, n.endUs) }
        }
        self.rests = rests
        moved = Set(steps.indices.filter { k in [": move ", ": pass ", ": cross ", ": jump "].contains { steps[k].line.contains($0) } || k == again })
        staying = steps.indices.map(playsFromHere)
        nextMove = Array(repeating: steps.count, count: steps.count + 1)
        for s in steps.indices.reversed() { nextMove[s] = staying[s] ? nextMove[s + 1] : s }
    }

    private func isRest(_ s: Int) -> Bool { s == 0 || rests.contains(s) }
    /// The keys the hand has just before step `s`, and from it on.
    private func before(_ s: Int) -> Keys { isRest(s) ? [:] : CaptionCheck.gather([:], steps, from: s - 1, by: -1, home: s - 1, rests: rests, hand) }
    private func after(_ s: Int) -> Keys { CaptionCheck.gather([:], steps, from: s, by: 1, home: s, rests: rests.subtracting([s]), hand) }

    /// Whether the hand plays step `s` from where it is: no finger that plays leaves its key, and the picture stays too.
    private func playsFromHere(_ s: Int) -> Bool {
        guard !isRest(s) else { return false }
        // Back to where a line last told the hand to go somewhere else (whether that was true is tested there).
        let keys = CaptionCheck.gather([:], steps, from: s - 1, by: -1, home: nil, rests: rests.union(moved), hand)
        guard CaptionCheck.merged(keys, steps[s].notes, hand) != nil else { return false }
        return steps[s].thumb == steps[s - 1].thumb
    }

    private func stays(_ s: Int) -> Bool { staying[s] }

    /// How far each finger goes to step `s`, in white keys, for the fingers with a key both before and after.
    private func shifts(_ s: Int) -> [(finger: Int, by: Double, exact: Bool)] {
        let old = before(s), new = after(s)
        var out: [(finger: Int, by: Double, exact: Bool)] = []
        for f in 1...5 {
            if let a = old[f], let b = new[f] {
                out.append((f, CaptionCheck.at(b.midi) - CaptionCheck.at(a.midi), CaptionCheck.white(a.midi) && CaptionCheck.white(b.midi)))
            } else if f == 1 {
                let a = old[1].map { CaptionCheck.at($0.midi) } ?? CaptionCheck.restingThumb(old, tips: steps[s - 1].tips, hand)
                let b = new[1].map { CaptionCheck.at($0.midi) } ?? CaptionCheck.restingThumb(new, tips: steps[s].tips, hand)
                if let a, let b { out.append((1, b - a, a != a.rounded() && b != b.rounded())) }
            }
        }
        return out
    }

    /// The fingers for which "move N white keys" is true at step `s`: from a white key to a white key exactly that far,
    /// and every other finger goes the same, half a key more or less where one of its keys is black.
    private func fingersGoing(_ n: Int, _ direction: Int, at s: Int) -> Set<Int> {
        guard !isRest(s) else { return [] }
        let all = shifts(s)
        let want = n == CaptionCheck.far ? all.first(where: \.exact)?.by ?? 0 : Double(n * direction)
        guard n != CaptionCheck.far || want * Double(direction) > 7 else { return [] }
        guard all.allSatisfy({ abs($0.by - want) <= ($0.exact ? 0.01 : 0.51) }) else { return [] }
        return Set(all.filter(\.exact).map(\.finger))
    }

    /// Finger `f`, which plays at step `s`, goes that far to its key: from the one it had, or from the one the picture
    /// just showed it at rest on, with another finger to show that the hand does.
    private func goesThatFar(_ f: Int, _ n: Int, _ direction: Int, at s: Int) -> Bool {
        let going = fingersGoing(n, direction, at: s)
        guard !going.contains(f) else { return true }
        guard let other = shifts(s).first(where: { going.contains($0.finger) }), before(s)[f] == nil, let tips = steps[s - 1].tips,
              let note = steps[s].notes.first(where: { $0.finger == f }), CaptionCheck.white(note.midi) else { return false }
        return abs(tips[f - 1] + other.by - CaptionCheck.at(note.midi)) < 0.2
    }

    /// The notes go the other way to step `s`.
    private func isAgainst(_ direction: Int, at s: Int) -> Bool { s > 0 && (middle(s) - middle(s - 1)) * Double(direction) < 0 }

    /// The hand goes that way to step `s`: every finger with a key before and after does. With none, the order of the
    /// fingers shows it: a finger further in lands further out, or one lands beyond the hand's reach.
    private func goes(_ direction: Int, at s: Int) -> Bool {
        guard !isRest(s) else { return false }
        let all = shifts(s)
        if !all.isEmpty { return all.allSatisfy { $0.by * Double(direction) > 0.01 } }
        var seen = Set<Int>()
        for (g, k) in before(s) { for (f, n) in after(s) where f != g {
            let up = hand == .right ? f > g : f < g   // f plays higher keys than g while the hand rests
            let gap = n.midi - k.midi
            let far = FingeringRules.spans(f, g)!.maxComf
            if up { if gap > far { seen.insert(1) } else if gap <= 0 { seen.insert(-1) } }
            else { if gap >= 0 { seen.insert(1) } else if -gap > far { seen.insert(-1) } }
        } }
        return seen == [direction]
    }

    /// One single note to the next, the thumb passing under (`finger` nil) or `finger` crossing over it.
    private func passes(_ finger: Int?, at s: Int) -> Bool {
        guard s > 0, steps[s].notes.count == 1, steps[s - 1].notes.count == 1,
              let new = steps[s].notes.first, let old = steps[s - 1].notes.first, let f = new.finger, let g = old.finger else { return false }
        let out = (new.midi - old.midi) * (hand == .right ? 1 : -1)
        guard steps[s].timeUs - old.endUs <= 20_000, (1...4).contains(abs(out)) else { return false }
        // Keys still held: the finger the thumb passes must be the outer one.
        let held = steps[..<(s - 1)].suffix(12).flatMap(\.notes).filter { $0.endUs > steps[s].timeUs + 20_000 }
        if finger == nil { return f == 1 && (2...4).contains(g) && out > 0 && held.allSatisfy { ($0.finger ?? 0) < g } }
        return g == 1 && f == finger && (2...4).contains(f) && out < 0 && held.isEmpty
    }

    /// The middle of what the hand plays at step `s`, in white keys.
    private func middle(_ s: Int) -> Double { let p = steps[s].notes.map { CaptionCheck.at($0.midi) }; return (p.min()! + p.max()!) / 2 }

    /// The finger a stride names has that key on that side: the next time it plays there, these notes included, or if it
    /// does not again, the last time. `inTime`: some time near by, since the line holds for all of the stride.
    private func isInStride(_ n: Named, high: Bool, at s: Int, inTime: Bool) -> Bool {
        let near = max(0, s - 2)...min(steps.count - 1, s + 2)
        let there = near.filter { k in
            guard steps[k].notes.contains(where: { $0.finger == n.finger }) else { return false }
            let jumps = [k - 1, k + 1].filter(steps.indices.contains).map { middle(k) - middle($0) }.filter { abs($0) >= 3 }
            return !jumps.isEmpty && jumps.allSatisfy { ($0 > 0) == high }
        }
        func isTrue(_ k: Int) -> Bool { steps[k].notes.contains { $0.finger == n.finger && $0.name == n.key } }
        if inTime { return there.contains(where: isTrue) }
        return (there.first { $0 >= s } ?? there.last).map(isTrue) ?? false
    }

    /// The hand is in the middle of jumping back and forth, five white keys or more each time.
    private func strides(_ s: Int) -> Bool {
        func jumps(_ k: Int) -> Bool {
            guard k > 0, k < steps.count else { return false }
            return abs(middle(k) - middle(k - 1)) >= 3
        }
        return (max(1, s - 2)...min(steps.count - 1, max(1, s + 2))).contains { jumps($0) }
    }

    /// `inTime`: the line holds for a whole place of the hand, so it may name a finger that plays that key somewhere in
    /// it, with no other key of that finger in between.
    private func names(_ line: Line, at s: Int, tips: [Double]?, playing: [Note], inTime: Bool) -> [Fault] {
        var out: [Fault] = []
        let here = CaptionCheck.merged([:], playing, hand) ?? [:]
        let from = playing.isEmpty ? CaptionCheck.gather([:], steps, from: s, by: -1, home: s, rests: rests, hand) : here
        let back = isRest(s) ? from : CaptionCheck.gather(from, steps, from: s - 1, by: -1, home: s, rests: rests, hand)
        let on = CaptionCheck.gather(from, steps, from: s + 1, by: 1, home: s, before: inTime ? .max : nextMove[s + 1], rests: rests, hand)
        for n in line.names {
            if let mine = playing.first(where: { $0.finger == n.finger }) {
                if mine.name != n.key { out.append(.wrongKey) }
                continue
            }
            // "thumb (1) on C" while the dot is on another C, for another finger the line does not name: it would send the
            // thumb there. (With both named, "the C below" tells them apart.)
            if let other = playing.first(where: { $0.name == n.key }), !line.names.contains(where: { $0.finger == other.finger }) { out.append(.sameLetter) }
            if inTime, playsInPlace(n, at: s) { continue }
            let own = [back[n.finger], on[n.finger]].compactMap { $0 }.first { $0.name == n.key }
            var place = own.map { CaptionCheck.at($0.midi) }
            if place == nil, n.finger == 1 {
                place = [back, on].compactMap { CaptionCheck.restingThumb($0, tips: tips, hand) }.first { CaptionCheck.letter(at: $0) == n.key }
            }
            guard let place else { out.append(.notItsKey); continue }
            if playing.contains(where: { CaptionCheck.at($0.midi) == place }) { out.append(.takenKey) }
            else if let tips, abs(tips[n.finger - 1] - place) > 0.2 { out.append(.notShown) }
        }
        // "the A below": an octave or more from the first key named.
        if line.names.count == 2, line.names[1].octave != 0 {
            let two = line.names.map { n in
                playing.first { $0.finger == n.finger } ?? [back[n.finger], on[n.finger]].compactMap { $0 }.first { $0.name == n.key }
            }
            if let a = two[0], let b = two[1], (b.midi - a.midi) * line.names[1].octave <= 0 || a.name != b.name { out.append(.wrongKey) }
        } else if line.names.count == 2, line.names[0].key == line.names[1].key { out.append(.words) }
        return Array(Set(out))
    }

    /// Whether the finger plays that key before or after step `s`, with the drawn thumb where it is, and no other key first.
    private func playsInPlace(_ n: Named, at s: Int) -> Bool {
        for by in [-1, 1] {
            var k = by < 0 ? s : s + 1
            while steps.indices.contains(k), steps[k].thumb == steps[s].thumb {
                if let note = steps[k].notes.first(where: { $0.finger == n.finger }) {
                    if note.name == n.key { return true }
                    break
                }
                k += by
            }
        }
        return false
    }

    /// Whether what comes behind "Then" is true of step `s`.
    private func isTrue(_ clause: Clause, at s: Int) -> Bool {
        switch clause {
        case let .move(n?, d): return !fingersGoing(n, d, at: s).isEmpty
        case let .move(nil, d): return goes(d, at: s) && !isAgainst(d, at: s)
        case .under: return passes(nil, at: s)
        case let .over(f, _): return passes(f, at: s)
        case .stride: return strides(s)
        default: return false
        }
    }

    /// Whether the notes show the reason `why` gives for the hand's change to the notes at `steps[at]`. Like the lines, it
    /// is read from its words. `steps`: the moments at which the hand plays.
    static func isTrue(_ why: String, of hand: Hand, _ steps: [Moment], at s: Int) -> Bool {
        guard s > 0, s < steps.count else { return false }
        let side = hand == .right ? "right" : "left", now = steps[s].notes, last = steps[s - 1].notes
        // A third of a second's silence or so; or a wait of a second that is a half note, or twice the one before.
        let wait = steps[s].timeUs - steps[s - 1].timeUs, rest = steps[s].timeUs - (last.map(\.endUs).max() ?? 0) >= 300_000
        let half = (steps[s].at ?? 0) - (steps[s - 1].at ?? .infinity) > 0.499
        let gap = rest || wait >= 1_000_000 && (half || s > 1 && wait >= 2 * (steps[s - 1].timeUs - steps[s - 2].timeUs))
        func isOne(_ k: Int) -> Int? { steps.indices.contains(k) && steps[k].notes.count == 1 ? steps[k].notes[0].midi : nil }
        func goes(_ k: Int, _ direction: Int) -> Bool {
            guard let a = isOne(k - 1), let b = isOne(k) else { return false }
            return (b - a) * direction >= 1 && (b - a) * direction <= 4
        }
        switch why {
        case "Too far for the \(side) hand to reach: look early, go early.":
            // No time before it, no one hand could hold both, and every finger leaves its key by a fifth or more.
            let keys = (last + now).map(\.midi)
            return !gap && keys.max()! - keys.min()! > FingeringRules.spans(1, 5)!.maxPrac
                && now.allSatisfy { n in last.allSatisfy { abs($0.midi - n.midi) >= 7 } }
        case "There is time here: lift the \(side) hand and set it down.":
            return gap && steps[s].line.range(of: rest ? ": move " : ": move ([3-9] white|an octave|far )", options: .regularExpression) != nil && !steps[max(0, s - 8)..<s].contains { $0.notes.contains { $0.endUs > steps[s].timeUs + 20_000 } }
        case "The run goes on: the thumb gives the \(side) hand new fingers.":
            let way = hand == .right ? 1 : -1
            guard !gap, goes(s, way), now[0].finger == 1, let f = last[0].finger, f != 1 else { return false }
            // More notes that way than the fingers that are left.
            return (s...(s + 5 - f)).allSatisfy { goes($0, way) }
        case "The run goes on past the \(side) thumb: a finger steps over.":
            let way = hand == .right ? -1 : 1
            return !gap && goes(s, way) && last[0].finger == 1 && now[0].finger != 1 && (goes(s - 1, way) || goes(s + 1, way))
        default: return false
        }
    }

    /// Every line of one hand through a passage, in order: the last one after the last note, with nothing left to play.
    /// `inTime`: the lines of a run with the beat, where a line holds for a whole place of the hand. `wentBackTo`: the
    /// moment the learner went back to; the hand's next notes are its first ones again.
    public static func check(_ moments: [Moment], hand: Hand, inTime: Bool = false, wentBackTo: Int? = nil) -> Result {
        let index = moments.indices.filter { !moments[$0].notes.isEmpty }
        let again = wentBackTo.flatMap { b in index.firstIndex { $0 >= b } }
        let c = CaptionCheck(hand: hand, steps: index.map { moments[$0] }, again: again)
        var out = Result()
        guard !index.isEmpty else { return out }
        let who = hand == .right ? "Right hand: " : "Left hand: "
        var s = -1
        for (i, m) in moments.enumerated() {
            let plays = !m.notes.isEmpty
            /// Before the hand's first notes, or its first after going back: which ones those are.
            let waitsFor = plays ? nil : s < 0 ? 0 : wentBackTo.map { i >= $0 } == true && again == s + 1 ? again : nil
            if plays { s += 1; out.played += 1 }
            func add(_ f: Fault) { out.faults.append(Finding(fault: f, index: i)) }
            let numbered = m.notes.contains { $0.finger != nil }
            if plays, numbered {
                if c.stays(s) { out.couldStay += 1 } else if s > 0 { out.changes += 1 }
            }
            if i == moments.count - 1, !plays {
                if !m.line.isEmpty { add(.left) }
                continue
            }
            if m.line.isEmpty {
                // Quiet only once the hand has played its last note.
                if plays || s < index.count - 1 { add(.nothing) }
                continue
            }
            // The finger that begins is a second sentence: it has a line of its own, or leaves out its key.
            let sentences = m.line.components(separatedBy: " Start with ")
            if sentences[0].count > 65 || sentences.count > 1 && sentences[1].count > 15 { add(.long) }
            if m.line.hasPrefix("Next: ") { if plays { add(.onlyNext) }; continue }
            guard m.line.hasPrefix(who), m.line.hasSuffix("."),
                  let line = read(m.line.dropFirst(who.count).dropLast(), hand: hand) else { add(.words); continue }
            if case .quick = line.now {
                // True where the hand does change place, three seconds before or after at most.
                let moves = (1..<max(1, index.count)).contains { abs(c.steps[$0].timeUs - m.timeUs) <= 3_000_000 && !c.stays($0) }
                if !inTime || !moves { add(.quick) }
                continue
            }
            if plays, !numbered {
                let keys = m.notes.sorted { $0.midi < $1.midi }.map(\.name)
                if line.now != .keys(keys) { add(.noNumber) }
                continue
            }
            var wrong = c.names(line, at: waitsFor ?? s, tips: m.tips, playing: waitsFor.map { c.steps[$0].notes } ?? m.notes, inTime: inTime)
            // After going back a hand at rest may be told where it is, or where its next notes are.
            let rests = waitsFor != nil && s >= 0 && (!wrong.isEmpty || line.names.count < 2)
            if rests, !wrong.isEmpty { wrong = c.names(line, at: s, tips: m.tips, playing: [], inTime: inTime) }
            if line.now != .stride || line.namesHighSide == nil { wrong.forEach(add) }
            // The dot and the lit key show the notes due: a line that names another finger on another key sends it there.
            // In time a line holds for longer: the one finger it names plays at some time while it is up.
            // Only where the player puts the hand down may a waiting finger be named, and then the one that begins is too.
            let begins = plays && !inTime && (i == 0 || i == wentBackTo)
            if let first = line.start, !begins || !m.notes.contains(where: { $0.finger == first.finger && $0.name == first.key })
                || line.names.contains(where: { $0.finger == first.finger }) { add(.start) }
            if plays, !inTime {
                let playing = line.names.filter { n in m.notes.contains { $0.finger == n.finger } }
                if playing.count < line.names.count, !(begins && line.now == .position && (!playing.isEmpty || line.start != nil)) { add(.idleFinger) }
            } else if plays, line.names.count == 1, line.namesHighSide == nil {
                func plays(_ k: Int) -> Bool { moments[k].notes.contains { $0.finger == line.names[0].finger } }
                if !moments[..<i].indices.reversed().prefix(while: { moments[$0].line == m.line }).contains(where: plays),
                   !moments[i...].indices.prefix(while: { moments[$0].line == m.line }).contains(where: plays) { add(.idleFinger) }
            }
            if waitsFor != nil || c.isRest(s) && plays || again == s && plays {
                switch line.now {
                case .position:
                    // In time only what is still so a second later can be said, and still clear by its letter.
                    let now = c.steps[waitsFor ?? s]
                    let soon = inTime ? c.steps[max(0, s)...].prefix { $0.timeUs <= now.timeUs + 1_000_000 }.filter { $0.timeUs > now.timeUs }.flatMap(\.notes) : []
                    let fingers = now.notes.filter { n in n.finger != nil && !soon.contains { $0.finger == n.finger ? $0.midi != n.midi : $0.name == n.name } }
                    if fingers.count > 1, line.names.count < 2, !rests { add(.notFull) }
                case .stay: add(.stayAtStart)
                case .stride where waitsFor ?? s == 0: break
                default: add(.notFull)
                }
            } else {
                switch line.now {
                case .position: if !plays, !inTime { add(.idle) }
                case .stay:
                    if plays, !c.stays(s) { add(.stayButMoves) }
                case let .move(n?, d):
                    if !plays { add(.idle) }
                    else if let f = line.names.first?.finger, c.goesThatFar(f, n, d, at: s) { out.distances += 1 }
                    else { add(.distance) }
                case let .move(nil, d):
                    if !plays { add(.idle) } else if !c.goes(d, at: s) { add(.way) } else if c.isAgainst(d, at: s) { add(.against) }
                case .under, .over:
                    if !plays { add(.idle) } else if !c.isTrue(line.now, at: s) { add(.pass) }
                case .stride:
                    if !c.strides(s) || !line.names.allSatisfy({ n in line.namesHighSide.map { c.isInStride(n, high: $0, at: s, inTime: inTime) } ?? !inTime }) { add(.stride) }
                case .keys, .quick: add(.noNumber)
                }
            }
            if case .stay = line.now, plays { out.stays += 1 }
            if let then = line.then {
                let next = s + 1
                // The finger it names plays that key there, and goes that far.
                let lands = line.thenName.map { n in next < index.count && c.steps[next].notes.contains { $0.finger == n.finger && $0.name == n.key } } ?? (then == .stride)
                var far = true
                if case let .move(n?, d) = then, lands, next > 0, next < index.count, index[next] == i + 1 { far = c.goesThatFar(line.thenName!.finger, n, d, at: next) }
                if next > 0, next < index.count, index[next] == i + 1, lands, far, c.isTrue(then, at: next) {
                    if case .move(_?, _) = then { out.distances += 1 }
                } else { add(.then) }
            }
        }
        return out
    }
}
