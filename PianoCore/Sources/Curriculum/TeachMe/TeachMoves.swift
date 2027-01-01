import MusicModel
import PracticeEngine

// What is worth remembering about the way a hand gets along the keys (docs/TEACH-ME.md, "How the hands move"). The places
// and the moves are `TeachPlaces`', the reasons `docs/technique/MOVING-ALONG.md`'s, the sentences `TeachMoveWords`'.
// `TeachMoveCheck` reads every sentence back against the notes and their finger numbers, and knows nothing of this.

/// One place of a hand: where it begins, what it plays there, and how the hand came.
public struct TeachStop: Hashable, Sendable {
    public var bar: Int
    public var onset: Rational
    /// Up to here; the bar it ends in and how far into it.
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
public struct TeachDip: Hashable, Sendable { public var bar: Int; public var key: TeachKey }

/// The pattern in a hand's moves.
public enum TeachRoutePattern: Hashable, Sendable {
    /// Every finger has one key, all the way.
    case still
    /// The thumb keeps its key and nothing is farther than an octave from it.
    case onePlace(TeachKey)
    /// Two places, out and home again. `finger`: one that plays in both; where it is at home and away.
    case home(at: TeachKey, away: TeachKey, out: [Int], back: [Int])
    /// One finger shows the way from shape to shape: how many white keys each time, more to the right, less to the left.
    /// `rounds`: the same `unit` of them so many times; 1: a list, all of it or, where `isPart`, a stretch of it.
    case leads([TeachKey], steps: [Int], unit: Int, rounds: Int, isPart: Bool)
    /// From a low note to a chord and back, over and over. `thumb`: the thumb's key in every chord, where it is one.
    case jumps(thumb: TeachKey?)
    /// The same with low notes that travel, under chords whose highest key is always one of these two.
    case stride(tops: [TeachKey], bars: [Int])
    /// After each rest the same finger begins.
    case afterRests([TeachDip])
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

/// A hand's way through some bars.
public struct TeachRoute: Hashable, Sendable {
    public var hand: Hand
    public var bars: ClosedRange<Int>
    public var stops: [TeachStop]
    public var pattern: TeachRoutePattern
    /// The little finger, say, takes the key the thumb just had: a place to find without looking.
    public var takesOver: (Takes)?
    public struct Takes: Hashable, Sendable { public var key: TeachKey; public var before: Int; public var bar: Int }
    /// What the card says of it: one or two sentences.
    public var line: TeachLine?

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
        return out
    }

    // MARK: The pattern

    func route(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoute? {
        let stops = self.stops(hand, r)
        guard !stops.isEmpty else { return nil }
        var route = TeachRoute(hand: hand, bars: r, stops: stops, pattern: .none)
        route.pattern = pattern(hand, r, stops)
        route.takesOver = takesOver(hand, r)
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
            let own = Dictionary(grouping: keys) { $0.finger! }.mapValues { Set($0.map(\.midi)) }, one = Dictionary(grouping: keys, by: \.midi).mapValues { Set($0.map(\.finger)) }
            if own.values.allSatisfy({ $0.count == 1 }), one.values.allSatisfy({ $0.count == 1 }), own.count >= 2 { return .still }
        }
        if stops.count == 1, let t = stops[0].thumb, keys.allSatisfy({ k in k.finger != 1 || k.midi == t.midi }) {
            let far = keys.map { hand == .right ? $0.midi - t.midi : t.midi - $0.midi }
            if far.min()! >= (stops[0].dips.isEmpty ? 0 : -3), far.max()! <= 12 { return .onePlace(t) }
        }
        if let l = leads(hand, r) { return l }
        if let t = ragtime(hand, r) { return t }
        if let h = home(hand, stops, mine) { return h }
        if stops.count == 2 { return .once(1) }
        if let a = afterRests(stops) { return a }
        let ways = stops.dropFirst()
        let passed = ways.allSatisfy { $0.how.isPass && $0.landing.count == 1 }
        if passed, (2...4).contains(ways.count), Set(ways.map { $0.landing[0].finger }).count == 1 {
            return .passes(ways.map { TeachDip(bar: $0.bar, key: $0.landing[0]) }, finger: ways.first!.landing[0].finger!)
        }
        // The thumb goes first into each place, the first one apart.
        if (2...4).contains(ways.count), ways.allSatisfy({ $0.landing.count == 1 && $0.landing[0].finger == 1 }) { return .thumbBegins(ways.map { TeachDip(bar: $0.bar, key: $0.landing[0]) }) }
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

    /// The hand goes from shape to shape, and one finger is on a key of its own in each.
    private func leads(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachRoutePattern? {
        let bars = finder.playing(hand, r)
        guard let o = finder.shapes(hand, bars), o.noun != .key else { return nil }
        let shapes = o.cells.map { $0.shape!.keys }
        guard shapes.allSatisfy({ $0.count >= 2 && $0.last!.midi - $0[0].midi <= 12 }) else { return nil }
        for f in hand == .left ? [5, 1] : [1, 5] {
            let all = shapes.compactMap { $0.first { $0.finger == f } }
            guard all.count == shapes.count else { continue }
            // Where it stays, the other fingers do the moving.
            let path = all.reduce(into: [TeachKey]()) { if $0.last?.midi != $1.midi { $0.append($1) } }
            let steps = zip(path, path.dropFirst()).map { $0.whites(to: $1) }
            guard steps.count >= 2, steps.allSatisfy({ $0 != nil && abs($0!) <= 7 }) else { continue }
            let s = steps.map { $0! }
            for unit in [1, 2] where s.count >= max(3, unit * 2) {
                var n = unit
                while n < s.count, s[n] == s[n - unit] { n += 1 }
                let rounds = n / unit
                // Most of the way goes like that.
                if rounds >= (unit == 1 ? 3 : 2), rounds * unit * 5 >= s.count * 3, unit == 1 || s[0] != s[1] {
                    return .leads(Array(path.prefix(rounds * unit + 1)), steps: Array(s.prefix(rounds * unit)), unit: unit, rounds: rounds, isPart: rounds * unit < s.count)
                }
            }
            if s.count <= 3 || s.count <= 5 && s.allSatisfy({ abs($0) == 1 }) { return .leads(path, steps: s, unit: s.count, rounds: 1, isPart: false) }
            // There and back and there again, after one move of another size.
            if s.count <= 5, s[3] == s[1], s[1] != s[2] { return .leads(Array(path[1...4]), steps: Array(s[1...3]), unit: 3, rounds: 1, isPart: true) }
        }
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
        guard high.count <= 2, high.allSatisfy({ k in abs(k.letter - high[0].letter) <= 2 }),
              lows.map(\.letter).max()! - lows.map(\.letter).min()! >= 4 else { return nil }
        return .stride(tops: high, bars: bars)
    }

    private func afterRests(_ stops: [TeachStop]) -> TeachRoutePattern? {
        let after = stops.filter { $0.time == .rest }
        guard (2...4).contains(after.count), after.allSatisfy({ $0.landing.count == 1 }), Set(after.map { $0.landing[0].finger }).count == 1,
              Set(after.map(\.bar)).count == after.count, Set(after.map { $0.landing[0].midi }).count > 1 else { return nil }
        return .afterRests(after.map { TeachDip(bar: $0.bar, key: $0.landing[0]) })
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
        return .home(at: at, away: away, out: out, back: back)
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

    // MARK: The places as something to play

    /// What goes down first in each place, for a hand that goes to three to six of them: a small thing to find, and then
    /// to play from memory. Nil where a place begins with more than a hand can hold, or nothing is worth the trouble.
    func landings(_ route: TeachRoute) -> (keys: [[TeachKey]], cells: [TeachCell], box: [Int])? {
        guard (3...6).contains(route.stops.count), route.stops.dropFirst().contains(where: { s in
            switch s.how { case .thumbUnder, .crossOver: return true; case .moves(let n, _): return n ?? 3 >= 2; default: return false }
        }) else { return nil }
        var cells: [TeachCell] = []
        for s in route.stops {
            let bar = finder.part(route.hand).bars[s.bar]
            guard let i = bar.firstIndex(where: { $0.onset == s.onset }), bar[i].keys.last!.midi - bar[i].keys[0].midi <= 12, let shape = TeachHand.shape([bar[i]], name: nil) else { return nil }
            cells.append(TeachCell(bar: s.bar, onset: s.onset, end: i + 1 < bar.count ? bar[i + 1].onset : score.measures[s.bar].length, shape: shape, label: shape.label, isRest: false))
        }
        // The same key again and again is nothing to find.
        guard Set(cells.map { $0.shape!.midis }).count >= 2, cells.allSatisfy({ $0.shape!.keys.count <= 4 }) else { return nil }
        return (cells.map { $0.shape!.keys }, cells, Array(cells.indices))
    }
}
