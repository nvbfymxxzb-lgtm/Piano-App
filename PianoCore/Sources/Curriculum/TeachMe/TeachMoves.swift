import MusicModel
import PracticeEngine

// What is worth remembering about the way a hand gets along the keys (docs/TEACH-ME.md, "How the hands move"). The places
// and the moves are `TeachPlaces`', the reasons `docs/technique/MOVING-ALONG.md`'s, the sentences `TeachMoveWords`'.
// `TeachMoveCheck` reads every sentence back against the notes and their finger numbers, and knows nothing of this.

/// One place of a hand: where it begins, what it plays there, and how the hand came.
public struct TeachStop: Hashable, Sendable {
    public var bar: Int
    public var onset: Rational
    /// The bar it ends in.
    public var lastBar: Int
    /// What goes down first, low to high.
    public var landing: [TeachKey]
    /// Every key it plays here, each once, low to high, with the finger it first has.
    public var keys: [TeachKey]
    public var how: TeachHow
    /// The thumb's own key, where the thumb plays here.
    public var thumb: TeachKey?
    /// Why there is time to get here, if there is.
    public var time: TeachTime?
    public var why: TeachWhy?
    /// The key a sentence says the hand lands on: of a chord, the one of the finger at the outside of the hand.
    public var named: TeachKey? { landing.count == 1 ? landing[0] : landing.first { $0.finger == 5 } ?? landing.first { $0.finger == 1 } }
    /// Keys outside the place for which a finger only crosses over and comes back.
    public var dips: [TeachDip] = []
    /// The key under the thumb, played or not.
    var under: Int
}
public enum TeachTime: Hashable, Sendable {
    case rest
    /// The note before it is a long one.
    case long
}
/// What the notes themselves give as a reason for a move (`docs/technique/MOVING-ALONG.md`).
public enum TeachWhy: Hashable, Sendable {
    /// Three notes or more go on the same way, by steps or thirds, and the pass is among them.
    case runGoesOn
    /// From here each finger has one key for as long as the hand stays.
    case underFingers
    /// No hand holds the key before and this one.
    case tooFar
}
public struct TeachDip: Hashable, Sendable { public var bar: Int; public var key: TeachKey }

/// The pattern in a hand's moves.
public enum TeachRoutePattern: Hashable, Sendable {
    /// Every finger has one key, all the way.
    case still
    /// The thumb keeps its key and nothing is farther than an octave from it.
    case onePlace(TeachKey?)
    /// Two places, out and home again. `isEasy`: in each of them every finger has one key.
    case home(at: TeachKey, away: TeachKey, out: [Int], back: [Int], isEasy: Bool)
    /// One finger shows the way from shape to shape: how many white keys each time, more to the right, less to the left.
    /// `rounds`: the same `unit` of them so many times; 1: a list, all of it or, where `isPart`, a stretch of it.
    /// `isLow`: it is the low note at the start of each shape, with whichever finger.
    case leads([TeachKey], steps: [Int], unit: Int, rounds: Int, isPart: Bool, isLow: Bool)
    /// One finger has two keys, in turn.
    case rocks(TeachKey, TeachKey)
    /// From a low note to a chord and back, over and over. `thumb`: the thumb's key in every chord, where it is one.
    case jumps(thumb: TeachKey?)
    /// The same with low notes that travel, under chords with one key, or two close together, at the top: the thumb's, mostly.
    case stride(tops: [TeachKey], bars: [Int], isThumb: Bool)
    /// The same finger begins after a rest, each time in another place. `each`: after every rest there is.
    case afterRests([TeachDip], each: Bool)
    /// Bars with the same notes on the same fingers, each so many steps farther on.
    case again([Int], steps: Int, isWhite: Bool)
    /// Nothing but thumbs passing under, or nothing but one finger crossing over.
    case passes([TeachDip], finger: Int)
    /// The thumb begins each new place.
    case thumbBegins([TeachDip])
    /// One place change, and no other. Its place among the stops.
    case once(Int)
    /// A few changes with no pattern in them: the one to know about.
    case main(Int)
    /// Nothing simple to say.
    case none
}

/// One place on the way, in the picture and in the exercise: a key, and when it is played first.
public struct TeachMark: Hashable, Sendable {
    public var bar: Int
    public var onset: Rational
    public var key: TeachKey
}

/// What "How the hands move" says of one part of the song.
public struct TeachWayPart: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case way
        /// Bars of it came before, as part of a longer stretch.
        case same
        /// No pattern to remember, and it says so.
        case none
        /// The notes have no finger numbers.
        case unknown
    }
    public var kind: Kind
    /// Everywhere it is so: music that comes back is said once, and so is everything with no pattern.
    public var bars: [Int]
    public var line: TeachLine
    public var route: TeachRoute?
}

/// A hand's way through some bars.
public struct TeachRoute: Hashable, Sendable {
    public var hand: Hand
    public var bars: ClosedRange<Int>
    public var stops: [TeachStop]
    public var pattern: TeachRoutePattern
    /// The little finger, say, takes the key the thumb just had: a place to find without looking.
    public var takesOver: (Takes)?
    public struct Takes: Hashable, Sendable { public var key: TeachKey; public var before: Int; public var bar: Int }
    public var marks: [TeachMark] = []

    /// How often the hand goes to another place.
    public var changes: Int { max(0, stops.count - 1) }
}

extension TeachKey {
    /// White keys from here to there, more to the right; nil when one of them is black, where a count is unclear.
    func whites(to b: TeachKey) -> Int? { isWhite && b.isWhite ? b.letter - letter : nil }
}

struct TeachMovesFinder {
    let score: Score
    let moments: [Hand: [TeachMoment]]
    let finder: TeachFinder

    /// How long a silence has to be to count as a rest to move in: a sixteenth note.
    static let restUs: (Score, Int) -> Int64 = { score, bar in Int64(240_000_000 / Double(max(score.tempo(atMeasure: bar), 1)) / 16 * 0.99) }

    // MARK: Places

    func stops(_ hand: Hand, _ r: ClosedRange<Int>) -> [TeachStop] {
        let mine = (moments[hand] ?? []).filter { r.contains($0.bar) }
        guard !mine.isEmpty else { return [] }
        let waits = zip(mine, mine.dropFirst()).map { $1.timeUs - $0.timeUs }
        // The commonest time from one note to the next here.
        var often: [Int64: Int] = [:]
        for w in waits { often[(w + 5_000) / 10_000, default: 0] += 1 }
        let most = often.values.max() ?? 0
        let usual: Int64 = (often.filter { $0.value == most }.keys.min() ?? 0) * 10_000
        var out: [TeachStop] = []
        for m in mine {
            let isNew: Bool
            switch m.how { case .moves, .thumbUnder, .crossOver, .shifts, .begins: isNew = true; case .reaches, .stays: isNew = false }
            if out.isEmpty || isNew {
                var time: TeachTime?
                if !out.isEmpty {
                    let wait = m.timeUs - m.beforeUs, beat = TeachMovesFinder.restUs(score, m.bar) * 4
                    if m.timeUs - m.silentUs >= TeachMovesFinder.restUs(score, m.bar) { time = .rest }
                    else if wait >= usual * 2 - 10_000, wait >= beat { time = .long }
                }
                out.append(TeachStop(bar: m.bar, onset: m.onset, lastBar: m.bar, landing: m.keys, keys: [], how: out.isEmpty ? .begins : m.how, thumb: nil, time: time, under: m.thumb))
            }
            let i = out.count - 1
            out[i].lastBar = m.bar
            for k in m.keys where !out[i].keys.contains(where: { $0.midi == k.midi }) { out[i].keys.append(k) }
            out[i].keys.sort { $0.midi < $1.midi }
            if out[i].thumb == nil, let t = m.keys.first(where: { $0.finger == 1 && $0.midi == m.thumb }) { out[i].thumb = t }
        }
        // A finger that crosses over the thumb for one key, and the thumb is back at once: the hand has not gone anywhere.
        var i = 1
        while i + 1 < out.count {
            if case .crossOver = out[i].how, out[i].keys.count == 1, case .thumbUnder = out[i + 1].how, out[i + 1].under == out[i - 1].under {
                let gone = out.remove(at: i), back = out.remove(at: i)
                out[i - 1].dips += [TeachDip(bar: gone.bar, key: gone.keys[0])] + back.dips
                out[i - 1].lastBar = back.lastBar
                for k in back.keys where !out[i - 1].keys.contains(where: { $0.midi == k.midi }) { out[i - 1].keys.append(k) }
                out[i - 1].keys.sort { $0.midi < $1.midi }
                out[i - 1].thumb = out[i - 1].thumb ?? back.thumb
            } else { i += 1 }
        }
        for i in out.indices.dropFirst() { out[i].why = why(out[i], mine, until: i + 1 < out.count ? (out[i + 1].bar, out[i + 1].onset) : nil) }
        return out
    }

    private func why(_ s: TeachStop, _ mine: [TeachMoment], until: (bar: Int, onset: Rational)?) -> TeachWhy? {
        guard let i = mine.firstIndex(where: { $0.bar == s.bar && $0.onset == s.onset }), i > 0 else { return nil }
        switch s.how {
        case .thumbUnder, .crossOver:
            func step(_ j: Int) -> Int? {
                guard j > 0, j < mine.count, mine[j - 1].keys.count == 1, mine[j].keys.count == 1, mine[j].timeUs - mine[j].silentUs < TeachMovesFinder.restUs(score, mine[j].bar) else { return nil }
                let n = mine[j].keys[0].letter - mine[j - 1].keys[0].letter
                return (1...2).contains(abs(n)) ? n.signum() : nil
            }
            guard let way = step(i), step(i - 1) == way || step(i + 1) == way else { return nil }
            return .runGoesOn
        case .moves:
            let here = mine[i...].prefix { m in until.map { m.bar < $0.bar || m.bar == $0.bar && m.onset < $0.onset } ?? true }.flatMap(\.keys)
            let to = mine[i].keys, from = mine[i - 1].keys
            let near = to.flatMap { a in from.map { abs(a.letter - $0.letter) } }.min()!
            if near >= 4, max(to.last!.midi, from.last!.midi) - min(to[0].midi, from[0].midi) > 12 { return .tooFar }
            return Set(here.map(\.midi)).count >= 3 && isOneEach(here) ? .underFingers : nil
        default: return nil
        }
    }

    /// In each place the fingers lie side by side in their order, and none goes more than two keys along: nothing there that
    /// a learner could take for another move.
    private func isQuiet(_ hand: Hand, _ mine: [TeachMoment], _ stops: [TeachStop]) -> Bool {
        var at = 0, places: [[TeachKey]] = [[]]
        for m in mine {
            if at + 1 < stops.count, m.bar == stops[at + 1].bar, m.onset == stops[at + 1].onset { at += 1; places.append([]) }
            places[at] += m.keys
        }
        return places.allSatisfy { keys in
            keys.allSatisfy { a in
                keys.allSatisfy { b in
                    guard let f = a.finger, let g = b.finger else { return false }
                    return f == g ? abs(a.letter - b.letter) <= 2 : f > g || (hand == .right ? a.midi < b.midi : a.midi > b.midi)
                }
            }
        }
    }

    /// Every finger has one key and every key one finger.
    private func isOneEach(_ keys: [TeachKey]) -> Bool {
        let own = Dictionary(grouping: keys, by: \.finger), one = Dictionary(grouping: keys, by: \.midi)
        return own[nil] == nil && own.values.allSatisfy { Set($0.map(\.midi)).count == 1 } && one.values.allSatisfy { Set($0.map(\.finger)).count == 1 }
    }

    // MARK: The pattern

    func route(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoute? {
        let stops = self.stops(hand, r)
        guard !stops.isEmpty else { return nil }
        var route = TeachRoute(hand: hand, bars: r, stops: stops, pattern: .none)
        route.pattern = pattern(hand, r, stops)
        route.takesOver = takesOver(hand, r)
        route.marks = marks(route)
        return route
    }

    /// All of a hand's moments in these bars have a number on every key.
    private func numbered(_ hand: Hand, _ r: ClosedRange<Int>) -> Bool {
        (moments[hand] ?? []).filter { r.contains($0.bar) }.allSatisfy { m in m.keys.allSatisfy { $0.finger != nil } }
    }

    private func pattern(_ hand: Hand, _ r: ClosedRange<Int>, _ stops: [TeachStop]) -> TeachRoutePattern {
        let mine = (moments[hand] ?? []).filter { r.contains($0.bar) }, keys = mine.flatMap(\.keys)
        // A note or two are no way along the keys.
        guard mine.count >= 3, numbered(hand, r) else { return .none }
        if let j = jumps(hand, r) { return j }
        if stops.count == 1, stops[0].dips.isEmpty {
            if isOneEach(keys), Set(keys.map(\.midi)).count >= 2 { return .still }
        }
        // The drawn thumb leans over a key or two, no line above the keys calls it a move, and each finger has one key all along.
        let called = stops.dropFirst().contains { if case .shifts = $0.how { return false } else { return true } }
        if !called, isOneEach(keys), Set(keys.map(\.midi)).count >= 2, isQuiet(hand, mine, Array(stops.prefix(1))), keys.map(\.midi).max()! - keys.map(\.midi).min()! <= 12 { return .still }
        if stops.count == 1, let t = stops[0].thumb, keys.allSatisfy({ k in k.finger != 1 || k.midi == t.midi }) {
            let far = keys.map { hand == .right ? $0.midi - t.midi : t.midi - $0.midi }
            if far.min()! >= (stops[0].dips.isEmpty ? 0 : -3), far.max()! <= 12 { return .onePlace(t) }
        }
        if stops.count == 1, stops[0].dips.isEmpty, !keys.contains(where: { $0.finger == 1 }), isQuiet(hand, mine, stops), keys.map(\.midi).max()! - keys.map(\.midi).min()! <= 12 { return .onePlace(nil) }
        if let l = leads(hand, r) { return l }
        if let t = ragtime(hand, r) { return t }
        if let h = home(hand, stops, mine) { return h }
        // A finger that crosses over for one key is no change of place, but a list of them all would have to name it.
        let isPlain = stops.allSatisfy { $0.dips.isEmpty }, isQuiet = self.isQuiet(hand, mine, stops)
        if isQuiet, stops.count == 2, isPlain { return .once(1) }
        if let a = again(hand, r) { return a }
        if let a = afterRests(stops, mine) { return a }
        let ways = stops.dropFirst()
        let passed = isPlain && Set(ways.map(\.bar)).count == ways.count && ways.allSatisfy { $0.how.isPass && $0.landing.count == 1 }
        if passed, (2...4).contains(ways.count), Set(ways.map { $0.landing[0].finger }).count == 1 {
            return .passes(ways.map { TeachDip(bar: $0.bar, key: $0.landing[0]) }, finger: ways.first!.landing[0].finger!)
        }
        // The thumb goes first into each place, the first one apart.
        if isPlain, isQuiet, (2...4).contains(ways.count), Set(ways.map(\.bar)).count == ways.count, ways.allSatisfy({ $0.landing.count == 1 && $0.landing[0].finger == 1 }) { return .thumbBegins(ways.map { TeachDip(bar: $0.bar, key: $0.landing[0]) }) }
        // A few changes, and one of them worth knowing: a pass, or else the farthest move there is time for.
        guard stops.count <= 5 else { return .none }
        let single = stops.indices.dropFirst().filter { stops[$0].landing.count == 1 }
        if let i = single.first(where: { stops[$0].how.isPass }) { return .main(i) }
        func worth(_ i: Int) -> Int { if case .moves(let n, _) = stops[i].how { return (n ?? 3) + (stops[i].time == nil ? 0 : 3) }; return 0 }
        if let i = single.max(by: { (worth($0), $1) < (worth($1), $0) }), worth(i) >= 3 { return .main(i) }
        return .none
    }

    /// A low note and then its chord, each time too far apart to hold as one.
    private func jumps(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoutePattern? {
        let h = finder.part(hand), bars = finder.playing(hand, r)
        guard bars.count >= 2, bars.allSatisfy({ b in if case .lowThenChord(_, _) = h.movements[b] { return true }; return false }) else { return nil }
        let strikes = h.strikes(bars), chords = strikes.filter { !$0.isBass }, lows = strikes.filter(\.isBass)
        guard let low = lows.map({ $0.midis[0] }).max(), let chord = chords.map({ $0.midis[0] }).min(), chord - low >= 7,
              chords.allSatisfy({ c in lows.allSatisfy { c.midis.last! - $0.midis[0] > 12 } }) else { return nil }
        let thumbs = chords.compactMap { $0.keys.first { $0.finger == 1 } }
        return .jumps(thumb: thumbs.count == chords.count && Set(thumbs.map(\.midi)).count == 1 ? thumbs[0] : nil)
    }

    /// The hand goes from shape to shape, and one finger, or the low note of each, shows the way.
    private func leads(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoutePattern? {
        let bars = finder.playing(hand, r), h = finder.part(hand)
        guard let o = finder.shapes(hand, bars), o.noun != .key else { return nil }
        let shapes = o.cells.map { $0.shape!.keys }
        guard shapes.allSatisfy({ $0.count >= 2 && $0.last!.midi - $0[0].midi <= 12 }) else { return nil }
        func compact(_ k: [TeachKey]) -> [TeachKey] { k.reduce(into: []) { if $0.last?.midi != $1.midi { $0.append($1) } } }
        var found: [(pattern: TeachRoutePattern, worth: Int)] = []
        let strikes = h.strikes(bars)
        for f in hand == .left ? [5, 1] : [1, 5] where shapes.allSatisfy({ s in s.contains { $0.finger == f } }) {
            if let l = lead(compact(strikes.compactMap { s in s.keys.first { $0.finger == f } }), isLow: false) { found.append(l) }
        }
        // The low notes show it where the finger that has them goes on to the chord.
        if hand == .left {
            let lows = o.cells.compactMap { c in h.bars[c.bar].first { $0.onset == c.onset } }.filter { $0.midis.count == 1 }.map { $0.keys[0] }
            if lows.count == o.cells.count, zip(lows, shapes).allSatisfy({ $0.midi == $1[0].midi }), let l = lead(compact(lows), isLow: true) { found.append((l.pattern, l.worth - 1)) }
        }
        return found.reduce(nil as (pattern: TeachRoutePattern, worth: Int)?) { a, b in a.map { $0.worth >= b.worth ? $0 : b } ?? b }?.pattern
    }

    private func lead(_ path: [TeachKey], isLow: Bool) -> (pattern: TeachRoutePattern, worth: Int)? {
        let steps = zip(path, path.dropFirst()).map { $0.whites(to: $1) }
        guard steps.count >= 2, steps.allSatisfy({ $0 != nil && abs($0!) <= 7 }) else { return nil }
        let s = steps.map { $0! }
        if s.count >= 3, Set(path.map(\.midi)).count == 2, !isLow { return (.rocks(path[0], path[1]), 8) }
        for unit in [1, 2] where s.count >= max(3, unit * 2) {
            var n = unit
            while n < s.count, s[n] == s[n - unit] { n += 1 }
            let rounds = n / unit
            // Most of the way goes like that.
            if rounds >= (unit == 1 ? 3 : 2), rounds * unit * 5 >= s.count * 3, unit == 1 || s[0] != s[1] {
                return (.leads(Array(path.prefix(rounds * unit + 1)), steps: Array(s.prefix(rounds * unit)), unit: unit, rounds: rounds, isPart: rounds * unit < s.count, isLow: isLow), 8)
            }
        }
        if s.count <= 3 || s.count <= 5 && s.allSatisfy({ abs($0) == 1 }) {
            return (.leads(path, steps: s, unit: s.count, rounds: 1, isPart: false, isLow: isLow), s.allSatisfy { abs($0) == 1 } ? 6 : path[0].midi == path.last!.midi ? 5 : 4)
        }
        // There and back and there again, after one move of another size.
        if s.count == 4, s[3] == s[1], s[1] != s[2], path[1].name != path[0].name { return (.leads(Array(path[1...4]), steps: Array(s[1...3]), unit: 3, rounds: 1, isPart: true, isLow: isLow), 3) }
        return nil
    }

    /// Low note, chord, low note, chord, as in a rag: the chords lie close together and the low notes do the travelling.
    private func ragtime(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoutePattern? {
        let h = finder.part(hand), all = finder.playing(hand, r)
        let bars = all.filter { b in
            let s = h.bars[b]
            return s.count >= 4 && s.count % 2 == 0 && s.indices.allSatisfy { i in i % 2 == 0 ? s[i].isBass : !s[i].isBass && s[i].midis[0] > s[i - 1].midis[0] }
        }
        guard bars.count >= 2, bars.count * 2 >= all.count else { return nil }
        let strikes = h.strikes(bars), tops = strikes.filter { !$0.isBass }.map { $0.keys.last! }, lows = strikes.filter(\.isBass).map { $0.keys[0] }
        let high = tops.reduce(into: [TeachKey]()) { l, k in if !l.contains(where: { $0.midi == k.midi }) { l.append(k) } }
        guard high.count <= 2, strikes.allSatisfy({ $0.isBass || $0.keys.count >= 2 }), high.allSatisfy({ k in abs(k.letter - high[0].letter) <= 2 }),
              lows.map(\.letter).max()! - lows.map(\.letter).min()! >= 4 else { return nil }
        return .stride(tops: high, bars: bars, isThumb: strikes.allSatisfy { $0.isBass || $0.keys.last!.finger == 1 })
    }

    /// Bar after bar the same notes on the same fingers, each time as far along: only the place changes.
    private func again(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoutePattern? {
        let h = finder.part(hand)
        func far(_ a: Int, _ b: Int) -> Int? {
            let p = h.bars[a], q = h.bars[b]
            guard p.count >= 3, p.count == q.count, Set(p.map(\.midis)).count > 1, zip(p, q).allSatisfy({ $0.onset == $1.onset && $0.keys.map(\.finger) == $1.keys.map(\.finger) && !$0.keys.contains { $0.finger == nil } }) else { return nil }
            let by = Set(zip(p, q).flatMap { zip($0.keys, $1.keys).map { $1.letter - $0.letter } })
            return by.count == 1 && abs(by.first!) < 7 && by.first! != 0 ? by.first! : nil
        }
        var best: ClosedRange<Int>?, steps = 0, a = r.lowerBound
        while a < r.upperBound {
            guard let n = far(a, a + 1) else { a += 1; continue }
            var b = a + 1
            while b < r.upperBound, far(b, b + 1) == n { b += 1 }
            if b - a > (best.map { $0.upperBound - $0.lowerBound } ?? 0) { best = a...b; steps = n }
            a = b
        }
        guard let best else { return nil }
        return .again(Array(best), steps: steps, isWhite: h.strikes(Array(best)).allSatisfy { $0.keys.allSatisfy(\.isWhite) })
    }

    private func afterRests(_ stops: [TeachStop], _ mine: [TeachMoment]) -> TeachRoutePattern? {
        let after = stops.filter { $0.time == .rest }
        guard (2...4).contains(after.count), after.allSatisfy({ $0.landing.count == 1 }), Set(after.map { $0.landing[0].finger }).count == 1,
              Set(after.map(\.bar)).count == after.count, Set(after.map { $0.landing[0].midi }).count > 1 else { return nil }
        // The same finger on the same key again after the next rest counts too, or "twice" would not be so.
        let all = mine.dropFirst().filter { $0.timeUs - $0.silentUs >= TeachMovesFinder.restUs(score, $0.bar) }
        let same = all.filter { $0.keys.count == 1 && $0.keys[0].finger == after[0].landing[0].finger }
        guard same.count <= 4, Set(same.map(\.bar)).count == same.count else { return nil }
        return .afterRests(same.map { TeachDip(bar: $0.bar, key: $0.keys[0]) }, each: all.count == same.count)
    }

    /// Two places in turn, ending where it began, with one finger that plays in both.
    private func home(_ hand: Hand, _ stops: [TeachStop], _ mine: [TeachMoment]) -> TeachRoutePattern? {
        guard stops.count % 2 == 1, (3...7).contains(stops.count), stops.indices.allSatisfy({ stops[$0].under == stops[$0 % 2].under }) else { return nil }
        // The thumb, when it plays in every one of them, and nowhere else.
        let thumbs = stops.map(\.thumb)
        guard let at = thumbs[0], let away = thumbs[1], thumbs.allSatisfy({ $0 != nil }), at.whites(to: away) != nil || !at.isWhite || !away.isWhite else { return nil }
        let out = stride(from: 1, to: stops.count, by: 2).map { $0 }, back = stride(from: 2, to: stops.count, by: 2).map { $0 }
        // Bars name them, so each has to begin in a bar of its own, and the thumb has to be there in that bar.
        guard Set((out + back).map { stops[$0].bar }).count == out.count + back.count, mine.allSatisfy({ m in m.keys.allSatisfy { $0.finger != 1 || [at.midi, away.midi].contains($0.midi) } }) else { return nil }
        // The thumb comes to each in the bar that is named.
        guard stops.indices.dropFirst().allSatisfy({ i in mine.contains { m in m.bar == stops[i].bar && m.keys.contains { $0.finger == 1 && $0.midi == (i % 2 == 0 ? at : away).midi } } }) else { return nil }
        var place = 0, here: [[TeachKey]] = [[]]
        for m in mine {
            if place + 1 < stops.count, m.bar == stops[place + 1].bar, m.onset == stops[place + 1].onset { place += 1; here.append([]) }
            here[place] += m.keys
        }
        return .home(at: at, away: away, out: out, back: back, isEasy: here.allSatisfy { isOneEach($0) } && here.contains { Set($0.map(\.midi)).count >= 3 })
    }

    /// The outside finger of a new shape goes to the key the finger at the other side of the hand has just struck.
    private func takesOver(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoute.Takes? {
        let bars = finder.playing(hand, r), h = finder.part(hand)
        guard let o = finder.shapes(hand, bars), o.noun != .key else { return nil }
        func strikes(_ c: TeachCell) -> [TeachStrike] { h.bars[c.bar].filter { $0.onset >= c.onset && $0.onset < c.end } }
        for (a, b) in zip(o.cells, o.cells.dropFirst()) where a.label != b.label {
            let old = a.shape!.keys, new = b.shape!.keys
            for (m, other) in [(new.first!.midi, old.last!.midi), (new.last!.midi, old.first!.midi)] where m == other {
                guard let was = strikes(a).last(where: { $0.midis.contains(m) })?.keys.first(where: { $0.midi == m }), let now = strikes(b).first(where: { $0.midis.contains(m) })?.keys.first(where: { $0.midi == m }),
                      let f = now.finger, let g = was.finger, f != g, [1, 5].contains(f), [1, 5].contains(g) else { continue }
                return .init(key: now, before: g, bar: b.bar)
            }
        }
        return nil
    }

    // MARK: The places one after the other

    /// One key for each place the sentence is about, in order: the finger that shows the way, or the one that lands first.
    /// None where there is nothing to draw, or more than a picture holds.
    private func marks(_ route: TeachRoute) -> [TeachMark] {
        let hand = route.hand, mine = (moments[hand] ?? []).filter { route.bars.contains($0.bar) }, stops = route.stops
        func walk(_ finger: Int) -> [TeachMark] {
            mine.reduce(into: []) { l, m in if let k = m.keys.first(where: { $0.finger == finger }), l.last?.key.midi != k.midi { l.append(TeachMark(bar: m.bar, onset: m.onset, key: k)) } }
        }
        func landing(_ s: TeachStop) -> TeachMark? {
            s.named.map { TeachMark(bar: s.bar, onset: s.onset, key: $0) }
        }
        func all(_ s: some Sequence<TeachStop>) -> [TeachMark] { let m = s.map(landing); return m.contains { $0 == nil } ? [] : m.compactMap { $0 }.reduce(into: []) { if $0.last?.key.midi != $1.key.midi { $0.append($1) } } }
        /// The one move the sentence is about, from key to key: the note before a pass and the one it lands on, else one finger
        /// before and after, as far as the sentence says.
        func pair(_ i: Int) -> [TeachMark] {
            let s = stops[i]
            guard let at = mine.firstIndex(where: { $0.bar == s.bar && $0.onset == s.onset }), at > 0 else { return [] }
            if s.how.isPass { return [mine[at - 1], mine[at]].compactMap { m in m.keys.count == 1 ? TeachMark(bar: m.bar, onset: m.onset, key: m.keys[0]) : nil } }
            func first(_ m: some Sequence<TeachMoment>, _ f: Int) -> TeachMark? { for m in m { if let k = m.keys.first(where: { $0.finger == f }) { return TeachMark(bar: m.bar, onset: m.onset, key: k) } }; return nil }
            let before = mine[..<at].filter { m in i < 2 || m.bar > stops[i - 1].bar || m.bar == stops[i - 1].bar && m.onset >= stops[i - 1].onset }.reversed()
            let after = mine[at...].prefix { m in i + 1 >= stops.count || m.bar < stops[i + 1].bar || m.bar == stops[i + 1].bar && m.onset < stops[i + 1].onset }
            // The finger the sentence names, and for a landing its very key.
            var finger = 1, far: Int?, right: Bool, key: Int?
            switch s.how {
            case .moves(let keys, let way): finger = s.named?.finger ?? 0; key = s.named?.midi; far = (keys ?? 8) > 7 ? nil : keys; right = way
            case .shifts(let way): right = way; key = s.thumb?.midi
            default: return []
            }
            guard let a = first(before, finger), let b = first(after, finger), b.bar == s.bar, b.key.midi == key, a.key.midi != b.key.midi, (b.key.midi > a.key.midi) == right else { return [] }
            return far == nil || a.key.whites(to: b.key).map(abs) == far ? [a, b] : []
        }
        let out: [TeachMark]
        switch route.pattern {
        case .still, .onePlace, .again, .stride, .none: out = []
        case .home: out = walk(1)
        case .rocks(let a, _): out = Array(walk(a.finger!).prefix(4))
        case .leads(let path, _, _, _, let isPart, let isLow):
            var way = walk(path[0].finger ?? 0)
            if isLow {
                way = route.bars.flatMap { finder.part(hand).cells[$0] }.compactMap { c in finder.part(hand).bars[c.bar].first { $0.onset == c.onset }.map { TeachMark(bar: c.bar, onset: c.onset, key: $0.keys[0]) } }
                    .reduce(into: []) { if $0.last?.key.midi != $1.key.midi { $0.append($1) } }
            }
            // The stretch of the way the sentence names.
            let at = isPart && way.first?.key.midi != path[0].midi ? 1 : 0
            out = way.count >= at + path.count && zip(way[at...], path).allSatisfy({ $0.key.midi == $1.midi }) ? Array(way[at..<(at + path.count)]) : []
        case .jumps:
            out = mine.prefix(4).compactMap { m in (m.keys.count == 1 ? m.keys[0] : m.keys.first { $0.finger == 1 } ?? m.keys.last).map { TeachMark(bar: m.bar, onset: m.onset, key: $0) } }
        case .afterRests(let named, _): out = stops.count <= 6 ? all(stops) : all(stops.filter { s in named.contains { $0.bar == s.bar && s.landing == [$0.key] } })
        case .passes, .thumbBegins: out = all(stops)
        case .once(let i), .main(let i): out = pair(i)
        }
        guard (2...7).contains(out.count), Set(out.map(\.key.midi)).count > 1, out.allSatisfy({ $0.key.finger != nil }) else { return [] }
        return out
    }

    /// The places as something to play: one key for each, in order, then again from memory. Only where the hand really goes
    /// from place to place, three times to six, and a pattern holds them together.
    func drill(_ route: TeachRoute) -> (keys: [[TeachKey]], cells: [TeachCell], box: [Int])? {
        switch route.pattern { case .home, .afterRests, .passes, .thumbBegins: break; default: return nil }
        let marks = route.marks
        guard (3...6).contains(marks.count) else { return nil }
        let cells = marks.map { m -> TeachCell in
            let next = finder.part(route.hand).bars[m.bar].first { $0.onset > m.onset }?.onset
            return TeachCell(bar: m.bar, onset: m.onset, end: next ?? score.measures[m.bar].length, shape: TeachShape(kind: .key, label: m.key.name, keys: [m.key], strikes: [[m.key.midi]]), label: m.key.name, isRest: false)
        }
        return (marks.map { [$0.key] }, cells, Array(cells.indices))
    }

    // MARK: The whole song

    /// How a hand gets along from the first bar to the last, part by part: what it says of each, music that comes back once.
    func whole(_ hand: Hand, _ parts: [ClosedRange<Int>], words: TeachWords, trick: (ClosedRange<Int>) -> TeachLine?) -> [TeachWayPart] {
        var out: [TeachWayPart] = [], rest: [TeachWayPart] = []
        func line(_ text: String, _ r: ClosedRange<Int>) -> TeachLine { TeachLine(kind: .move, text: text, hand: hand, bars: r) }
        /// One line for all of a kind, after the others.
        func add(_ kind: TeachWayPart.Kind, _ r: ClosedRange<Int>) {
            if let i = rest.firstIndex(where: { $0.kind == kind }) {
                rest[i].bars += r; rest[i].line.bars = rest[i].line.bars.lowerBound...r.upperBound
            } else {
                rest.append(.init(kind: kind, bars: Array(r), line: line(kind == .none ? "The moves have no simple pattern here. The lines above the keys show each one." : "The music has too few finger numbers here to say how the hand moves.", r)))
            }
        }
        for r in parts {
            let mine = (moments[hand] ?? []).filter { r.contains($0.bar) }
            guard mine.count >= 3, Set(mine.flatMap(\.keys).map(\.midi)).count > 1 else { continue }
            let known = finder.known(hand, r)
            if known.count == 1, known[0].here == r {
                let there = known[0].there
                if let i = out.firstIndex(where: { $0.line.bars == there && $0.kind == .way }) { out[i].bars += r }
                else if let p = rest.first(where: { $0.bars.contains(there.lowerBound) }) { add(p.kind, r) }
                else { out.append(.init(kind: .same, bars: Array(r), line: line("The same notes as \(words.bars(there)).", r))) }
                continue
            }
            if !numbered(hand, r) { add(.unknown, r); continue }
            let route = self.route(hand, r)
            // Nothing to move in this part and the one before: said once.
            if let last = out.last, case .still? = last.route?.pattern, last.bars == Array(last.line.bars), last.line.bars.upperBound + 1 == r.lowerBound, case let all = last.line.bars.lowerBound...r.upperBound,
               let both = self.route(hand, all), case .still = both.pattern, let text = words.line(both) { out[out.count - 1] = .init(kind: .way, bars: Array(all), line: line(text, all), route: both); continue }
            if let t = trick(r) { out.append(.init(kind: .way, bars: Array(r), line: t, route: nil)) }
            else if let route, let text = words.line(route) {
                // The thumb over the same key in another part too, and nothing else to say: one line for both.
                if case .onePlace(let t?) = route.pattern, route.stops[0].dips.isEmpty, let i = out.firstIndex(where: { p in
                    if case .onePlace(let o?)? = p.route?.pattern { return o.midi == t.midi && p.route!.stops[0].dips.isEmpty && p.line.text == text } else { return false }
                }) { out[i].bars = (out[i].bars + r).sorted(); continue }
                out.append(.init(kind: .way, bars: Array(r), line: line(text, r), route: route))
            }
            // One key for each finger, and yet the lines above the keys call a move (an odd chord in an imported song): neither
            // is said.
            else if !isOneEach(mine.flatMap(\.keys)) { add(.none, r) }
        }
        return out + rest
    }
}
