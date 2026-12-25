import MusicModel
import PracticeEngine
import TheoryKit

/// What a bar of one hand has to do with an earlier one: any earlier bar of the song, not only the one before it.
/// Compared by what the hand does (which keys, when), not by how long the last note is held.
public struct TeachLink: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case same
        /// Every note so many letters away; 7 is an octave, and only when every key is exactly that far.
        case shifted(Int)
        /// Octaves there, and here only one key of each.
        case oneOfOctave(lower: Bool)
        /// Single keys there, octaves here.
        case inOctaves
        case ending(new: TeachKey, old: TeachKey)
        case oneNote(new: TeachKey, old: TeachKey)
        /// The same first notes, so many letters away, then another way.
        case opens(by: Int)
    }
    public var kind: Kind
    /// So many bars as there, one for one; or, when that is one bar, each of these is it.
    public var here: ClosedRange<Int>
    public var there: ClosedRange<Int>
    /// Only the start of it is known.
    var isOpening: Bool { if case .opens = kind { return true }; return false }
}

extension TeachHand {
    /// Nil when there is nothing to hold on to between them.
    func link(_ a: Int, _ b: Int) -> TeachLink.Kind? {
        let x = bars[a], y = bars[b]
        guard !x.isEmpty, !y.isEmpty else { return nil }
        if same(a, b) { return .same }
        if x.count == y.count, y.count >= 3, zip(x, y).allSatisfy({ $0.onset == $1.onset }) {
            if Set(y.map(\.midis)).count >= 2 {
                if let d = TeachHand.shift(x[...], y[...]), d != 0 { return .shifted(d) }
                func octaves(_ s: [TeachStrike]) -> Bool { s.allSatisfy { $0.keys.count == 2 && $0.isBass } }
                if octaves(x), y.allSatisfy(\.isSingle) {
                    if zip(x, y).allSatisfy({ $0.midis[0] == $1.midis[0] }) { return .oneOfOctave(lower: true) }
                    if zip(x, y).allSatisfy({ $0.midis[1] == $1.midis[0] }) { return .oneOfOctave(lower: false) }
                }
                if octaves(y), x.allSatisfy(\.isSingle), zip(x, y).allSatisfy({ $1.midis.contains($0.midis[0]) }), Set(zip(x, y).map { $1.midis[0] == $0.midis[0] }).count == 1 { return .inOctaves }
            }
            let other = y.indices.filter { x[$0].midis != y[$0].midis }
            if other.count == 1, let i = other.first, x[i].keys.count == y[i].keys.count {
                let new = y[i].keys.filter { !x[i].midis.contains($0.midi) }, old = x[i].keys.filter { !y[i].midis.contains($0.midi) }
                if new.count == 1, i == y.count - 1 { return .ending(new: new[0], old: old[0]) }
                if new.count == 1, y.count >= 4 { return .oneNote(new: new[0], old: old[0]) }
            }
        }
        // From the start, any earlier bar; moved, only the bar before: farther off nobody would notice.
        if let (_, d) = opening(a, b), d == 0 || b == a + 1 { return .opens(by: d) }
        return nil
    }

    /// How far all these keys are from those, in letters; nil when not all as far.
    static func shift(_ x: ArraySlice<TeachStrike>, _ y: ArraySlice<TeachStrike>) -> Int? {
        var by: Int?, exact: Set<Int> = []
        for (p, q) in zip(x, y) {
            guard p.onset == q.onset, p.keys.count == q.keys.count else { return nil }
            for (k, l) in zip(p.keys, q.keys) {
                let d = l.letter - k.letter
                guard by == nil || by == d else { return nil }
                by = d; exact.insert(l.midi - k.midi)
            }
        }
        guard let by, abs(by) < 7 || exact == [12 * by / 7] && abs(by) % 7 == 0 && abs(by) <= 14 else { return nil }
        // The same letter with another sign is not the same key.
        return by == 0 && exact != [0] ? nil : by
    }

    /// The first notes of the second bar are the first notes of the first one, moved or not: at least three, on two keys
    /// or more, and at least half of the bar.
    func opening(_ a: Int, _ b: Int) -> (count: Int, by: Int)? {
        let x = bars[a], y = bars[b]
        var best: (Int, Int)?
        for n in stride(from: 3, through: min(x.count, y.count), by: 1) {
            guard let d = TeachHand.shift(x.prefix(n), y.prefix(n)) else { break }
            best = (n, d)
        }
        guard let (n, d) = best, n * 2 >= y.count, Set(y.prefix(n).map(\.midis)).count >= 2 else { return nil }
        return (n, d)
    }

    /// Two keys in turn, four notes or more, and nothing else in the bar.
    func rocks(_ b: Int) -> (TeachKey, TeachKey)? {
        let s = bars[b]
        guard s.count >= 4, s.allSatisfy(\.isSingle), s[0].midis != s[1].midis, s.indices.allSatisfy({ s[$0].midis == s[$0 % 2].midis }) else { return nil }
        return (s[0].keys[0], s[1].keys[0])
    }
    /// The last two of two or three notes are one key and the key an octave away.
    func octavePair(_ b: Int) -> Bool? {
        let s = bars[b]
        guard (2...3).contains(s.count), s.allSatisfy(\.isSingle) else { return nil }
        let far = s[s.count - 1].midis[0] - s[s.count - 2].midis[0]
        return abs(far) == 12 ? far > 0 : nil
    }
}

extension TeachFinder {
    /// Each bar's best tie to an earlier one, bars that go together in one. Simple ties before clever ones.
    func links(_ hand: Hand, _ r: ClosedRange<Int>) -> [TeachLink] {
        let h = part(hand)
        func cost(_ k: TeachLink.Kind, _ far: Int) -> Int {
            switch k {
            case .same: return 0
            case .shifted(let d) where abs(d) >= 7: return 1
            case .oneOfOctave, .inOctaves: return 1
            case .ending: return 2
            case .shifted(let d): return abs(d) <= 2 && far <= 2 ? 2 : 4
            case .oneNote: return 3
            case .opens: return 5
            }
        }
        var out: [TeachLink] = [], b = r.lowerBound
        while b <= r.upperBound {
            var best: (kind: TeachLink.Kind, a: Int, n: Int, cost: Int)?, all: (a: Int, n: Int)?
            for a in 0..<b {
                guard let k = h.link(a, b) else { continue }
                var n = 1
                switch k {
                case .same, .shifted, .oneOfOctave, .inOctaves: while b + n <= r.upperBound, a + n < b, h.link(a + n, b + n) == k { n += 1 }
                default: break
                }
                // The same bar over and over is that one bar, not a row of bars.
                if k == .same, all == nil { var m = 1; while b + m <= r.upperBound, h.same(a, b + m) { m += 1 }; if m > 1 { all = (a, m) } }
                let c = cost(k, b - a)
                // The first time it comes is where it is learned; a bar that is moved is heard against the nearest.
                var isShift = false
                if case .shifted = k { isShift = true }
                if best == nil || c < best!.cost || c == best!.cost && (n > best!.n || n == best!.n && isShift) { best = (k, a, n, c) }
            }
            if let all, all.n >= best!.n { out.append(TeachLink(kind: .same, here: b...(b + all.n - 1), there: all.a...all.a)); b += all.n }
            else if let t = best { out.append(TeachLink(kind: t.kind, here: b...(b + t.n - 1), there: t.a...(t.a + t.n - 1))); b += t.n } else { b += 1 }
        }
        return out
    }

    /// Bars that are like no earlier one: other keys, or at other moments. A bar that only starts like another is new.
    func new(_ hand: Hand, _ r: ClosedRange<Int>, _ links: [TeachLink]) -> [Int] {
        let known = Set(links.filter { !$0.isOpening }.flatMap { Array($0.here) })
        return playing(hand, r).filter { !known.contains($0) }
    }

    /// Three bars or more, each the one before it moved the same way.
    func chain(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand)
        func longest(_ by: (Int) -> Int?) -> (bars: ClosedRange<Int>, by: Int)? {
            var best: (ClosedRange<Int>, Int)?, b = r.lowerBound + 1
            while b <= r.upperBound {
                guard let d = by(b) else { b += 1; continue }
                var end = b
                while end + 1 <= r.upperBound, by(end + 1) == d { end += 1 }
                if end - b >= 1, end - b + 2 > best?.0.count ?? 0 { best = ((b - 1)...end, d) }
                b = end + 1
            }
            return best
        }
        if let (b, d) = longest({ if case .shifted(let d)? = h.link($0 - 1, $0) { return d }; return nil }) {
            return TeachFinding(hand: hand, bars: Array(b), what: .chain(by: d, whole: true))
        }
        if let (b, d) = longest({ h.opening($0 - 1, $0)?.by }) { return TeachFinding(hand: hand, bars: Array(b), what: .chain(by: d, whole: false)) }
        return nil
    }

    /// In every bar this hand plays only notes of the chord the two hands make together: a plain chord, or one with a seventh.
    func chordTones(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r), h = part(hand), other = part(hand == .right ? .left : .right)
        guard bars.count >= 3, bars.filter({ h.bars[$0].count >= 3 }).count * 2 >= bars.count else { return nil }
        var names: [String] = []
        for b in bars {
            // The other hand has to say which chord it is.
            let keys = (h.bars[b] + other.bars[b]).flatMap(\.keys)
            guard Set(h.bars[b].flatMap(\.midis)).count >= 2, other.plays(b), let low = keys.min(by: { $0.midi < $1.midi }) else { return nil }
            var spellings: [Int: NoteName] = [:]
            for k in keys { spellings[k.pitch.pitchClass] = NoteName(k.pitch.step, k.pitch.alter) }
            guard spellings.count >= 3, let c = ChordFinder.identify(pitchClasses: Set(spellings.keys), bassPitchClass: low.pitch.pitchClass, spellings: spellings),
                  ["", "m", "7", "dim"].contains(c.quality.symbolSuffix) else { return nil }
            let n = c.rootName.description + c.quality.symbolSuffix
            if names.last != n { names.append(n) }
        }
        return TeachFinding(hand: hand, bars: bars, what: .chordTones(names))
    }

    /// Bars that are two keys in turn from start to end.
    func rockingBars(_ hand: Hand, _ r: [Int]) -> TeachFinding? {
        let h = part(hand)
        guard let first = r.first(where: { h.rocks($0) != nil }), let (x, y) = h.rocks(first) else { return nil }
        let bars = r.filter { b in h.rocks(b).map { [$0.midi, $1.midi] == [x.midi, y.midi] } ?? false }
        return TeachFinding(hand: hand, bars: bars, what: .barsRock(x, y))
    }

    func octavePairs(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand)
        guard let up = r.lazy.compactMap({ h.octavePair($0) }).first else { return nil }
        let bars = r.filter { h.octavePair($0) == up }
        return TeachFinding(hand: hand, bars: bars, what: .octavePairs(bars.map { h.bars[$0].last!.keys[0] }, up: up))
    }

    /// Two different keys in each of these bars, always low first, or always high first.
    func pairs(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand), low = r.filter { h.movements[$0] == .pair(lowFirst: true) }, high = r.filter { h.movements[$0] == .pair(lowFirst: false) }
        let best = low.count >= high.count ? low : high
        guard best.count >= 3 || best.count == 2 && playing(hand, r).count == 2, best.count * 2 >= playing(hand, r).count else { return nil }
        return TeachFinding(hand: hand, bars: best, what: .pairs(lowFirst: best == low))
    }

    /// The longest stretch both hands play again later, with how often it comes back.
    func comesBack(atLeast: Int = 4) -> (bars: ClosedRange<Int>, again: [ClosedRange<Int>])? {
        let n = score.measures.count
        func same(_ a: Int, _ b: Int) -> Bool { right.same(a, b) && left.same(a, b) && (right.plays(a) || left.plays(a)) }
        var best: (a: Int, n: Int)?
        for a in 0..<n where !score.measures[a].isPickup {
            for b in (a + 1)..<max(n, a + 1) where a == 0 || !same(a - 1, b - 1) {
                var k = 0
                while b + k < n, a + k < b, same(a + k, b + k) { k += 1 }
                if k > best?.n ?? atLeast - 1 { best = (a, k) }
            }
        }
        guard let best else { return nil }
        var again: [ClosedRange<Int>] = [], b = best.a + best.n
        while b + best.n <= n {
            if (0..<best.n).allSatisfy({ same(best.a + $0, b + $0) }) { again.append(b...(b + best.n - 1)); b += best.n } else { b += 1 }
        }
        return (best.a...(best.a + best.n - 1), again)
    }
}
