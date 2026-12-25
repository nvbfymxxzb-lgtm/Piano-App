import Foundation

/// How many beats lie between taps made at chord changes. Knows nothing of chords or parts: a part's taps go in, whole
/// numbers of beats come out (docs/PLAY-FROM-CHORDS.md, "Tap the changes").
///
/// The beat and the lengths are found together. Each way of counting the part is followed from its first tap with a
/// running idea of where the beat is and how long it lasts, which a late tap moves only a little and which may drift
/// slowly, as a band does. A way costs more the further its beats lie from the taps, and the less usual its lengths are:
/// whole bars first, then halves, single beats last. The cheapest is kept, and what other ways would cost nearly as
/// little for is unsure. Costs are minus the logarithm of a likelihood, so they add up.
struct ChordLengths {
    /// Beats in a bar: 4, 3, or the 2 large ones of 6/8.
    let bar: Int
    /// The beat's length in seconds as tapped, and how far off that may be, as a share of it.
    let beat: Double
    var beatDoubt = 0.03

    struct Found: Equatable {
        /// Beats, one number for each gap between taps.
        var beats: [Int]
        /// How likely each is, from 0 to 1, as the taps and what songs do have it.
        var sureness: [Double]
        /// How far the taps lay from the beat, in seconds, of the few sizes tried.
        var scatter: Double
        var cost: Double
    }

    /// The sizes of the learner's scatter that are tried, and what each costs before a tap is seen.
    static let scatters: [(seconds: Double, cost: Double)] = [(0.02, 1.0), (0.035, 0.3), (0.055, 0), (0.08, 0.3), (0.115, 1.2)]
    /// How much the beat's length wanders with each beat, as a share of it.
    static let wander = 0.004
    /// So many times further from the beat than the learner's usual tap, and a tap fits nothing.
    static let stray = 4.0
    /// Ways of counting kept at each tap.
    private static let kept = 16

    /// One way of counting, up to one tap: where the beat is thought to be, how long it lasts, and how sure that is.
    private struct Track {
        var beats: [Int] = []
        var count = 0
        var cost = 0.0
        var time: Double, length: Double
        var vTime: Double, vBoth = 0.0, vLength: Double
    }

    private func start(_ first: Double, _ scatter: Double) -> Track {
        Track(time: first, length: beat, vTime: scatter * scatter, vLength: beat * beat * beatDoubt * beatDoubt)
    }

    /// The track `n` beats further, once the tap at `tap` has been seen.
    private func step(_ t: Track, _ n: Int, to tap: Double, _ scatter: Double) -> Track {
        var next = t
        let k = Double(n), drift = beat * beat * Self.wander * Self.wander * k
        // Where the beat would be, before looking at the tap.
        let time = t.time + k * t.length
        let vTime = t.vTime + 2 * k * t.vBoth + k * k * t.vLength + drift * k * k / 3
        let vBoth = t.vBoth + k * t.vLength + drift * k / 2
        let vLength = t.vLength + drift
        // Then as much towards the tap as the doubt allows.
        let spread = vTime + scatter * scatter, off = tap - time
        next.time = time + vTime / spread * off
        next.length = t.length + vBoth / spread * off
        next.vTime = vTime * (1 - vTime / spread)
        next.vBoth = vBoth * (1 - vTime / spread)
        next.vLength = vLength - vBoth * vBoth / spread
        next.cost += 0.5 * (off * off / spread + log(spread)) + usual(n, from: t.count % bar)
        next.count += n
        return next
    }

    /// What a length costs for being unusual: `n` beats begun `at` beats into a bar.
    func usual(_ n: Int, from at: Int) -> Double {
        let end = (at + n) % bar
        if at == 0 && end == 0 {
            switch n / bar {
            case 1: return 0
            case 2: return 0.7
            case 4: return 1.6
            case 3: return 2.5
            case 6, 8: return 3.2
            default: return 4.5
            }
        }
        let half = bar == 3 ? 2 : bar / 2
        // Off the bar line and the half: only when the taps say so.
        let odd = { (place: Int) in place != 0 && place != half }
        var cost = odd(end) ? 2.8 : end == 0 ? 0.2 : 0.8
        if n > bar { cost += n < 2 * bar ? 1.2 : 2.5 }
        if n < bar && at + n > bar { cost += 1.5 }
        return cost
    }

    /// The lengths for a part's taps, its end among them. The part begins and ends on a bar line.
    func find(_ taps: [Double]) -> Found? {
        guard taps.count >= 2, beat > 0, zip(taps.dropFirst(), taps).allSatisfy({ $0 > $1 }) else { return nil }
        // Every way still standing at the end, with the scatter it is cheapest for.
        var ways: [[Int]: (cost: Double, scatter: Double)] = [:]
        for (scatter, size) in Self.scatters {
            for t in counted(taps, scatter) where t.cost + size < ways[t.beats]?.cost ?? .infinity { ways[t.beats] = (t.cost + size, scatter) }
        }
        guard let best = ways.min(by: { ($0.value.cost, $0.key.reduce(0, +)) < ($1.value.cost, $1.key.reduce(0, +)) }) else { return nil }
        return weighed(best.key, best.value.cost, best.value.scatter, taps, ways: ways.mapValues(\.cost))
    }

    /// The cheapest ways to count the taps.
    private func counted(_ taps: [Double], _ scatter: Double) -> [Track] {
        var tracks = [start(taps[0], scatter)]
        for i in 1..<taps.count {
            var next: [Int: Track] = [:]
            for t in tracks {
                // Kept near the beat as tapped: a way gone wrong could make it next to nothing, and the lengths endless.
                let nearest = (taps[i] - t.time) / min(max(t.length, beat * 0.7), beat * 1.4)
                let reach = 1.5 + 0.1 * nearest
                for n in max(1, Int(nearest - reach))...max(1, Int((nearest + reach).rounded(.up))) {
                    if i == taps.count - 1 && (t.count + n) % bar != 0 { continue }
                    var one = step(t, n, to: taps[i], scatter)
                    // Of two ways that have counted as far, the last length the same, the cheaper is enough.
                    let key = (t.count + n) * 1024 + min(n, 1023)
                    if let same = next[key], same.cost <= one.cost { continue }
                    one.beats.append(n)
                    next[key] = one
                }
            }
            tracks = Array(next.values.sorted { ($0.cost, $0.count) < ($1.cost, $1.count) }.prefix(Self.kept))
        }
        return tracks
    }

    /// The track at every tap, for one way of counting.
    private func tracks(_ beats: [Int], _ taps: [Double], _ scatter: Double) -> [Track] {
        beats.enumerated().reduce(into: [start(taps[0], scatter)]) { $0.append(step($0[$1.offset], $1.element, to: taps[$1.offset + 1], scatter)) }
    }

    /// How sure each length is. Against it count the other ways that were still standing, and every way in which some
    /// changes next to each other come earlier or later together: that makes one chord longer and one shorter, or moves
    /// the end by whole bars. A cheaper one found so is taken instead.
    private func weighed(_ first: [Int], _ firstCost: Double, _ scatter: Double, _ taps: [Double], ways: [[Int]: Double]) -> Found {
        var beats = first, cost = firstCost
        let n = beats.count
        /// More than this and a way counts for nothing.
        let far = 9.0
        for _ in 0..<4 {
            let own = tracks(beats, taps, scatter)
            var others: [[Int]: Double] = [:]
            for from in 0..<n {
                for to in from..<n {
                    // The changes that end chords `from` to `to` move.
                    for by in to == n - 1 ? [-bar, bar] : bar == 2 ? [-1, 1] : [-2, -1, 1, 2] {
                        var other = beats
                        other[from] += by
                        if to < n - 1 { other[to + 1] -= by }
                        guard other[from] > 0, to == n - 1 || other[to + 1] > 0 else { continue }
                        var t = own[from], i = from
                        while i < n && t.cost - own[i].cost < far + 6 { t = step(t, other[i], to: taps[i + 1], scatter); i += 1 }
                        if i == n && t.cost - own[n].cost < far { others[other] = cost + t.cost - own[n].cost }
                    }
                }
            }
            if let better = others.min(by: { ($0.value, $0.key.reduce(0, +)) < ($1.value, $1.key.reduce(0, +)) }), better.value < cost - 1e-9 {
                (beats, cost) = (better.key, better.value)
                continue
            }
            others.merge(ways) { min($0, $1) }
            others[beats] = nil
            var against = [Double](repeating: 0, count: n)
            for (other, theirs) in others where theirs - cost < far {
                let share = exp(cost - theirs)
                for i in 0..<n where other[i] != beats[i] { against[i] += share }
            }
            var sureness = against.map { 1 / (1 + $0) }
            for i in strays(beats, taps) {
                for chord in [i - 1, i] where chord >= 0 && chord < n { sureness[chord] = min(sureness[chord], 0.5) }
            }
            return Found(beats: beats, sureness: sureness, scatter: scatter, cost: cost)
        }
        return Found(beats: beats, sureness: beats.map { _ in 0 }, scatter: scatter, cost: cost)
    }

    /// Taps that fit nothing: far off the line through the taps around them, when the learner is otherwise closer to it.
    /// The chords on both sides of one are unsure, however they are counted.
    private func strays(_ beats: [Int], _ taps: [Double]) -> [Int] {
        guard taps.count >= 5 else { return [] }
        let counts = beats.reduce(into: [0.0]) { $0.append($0[$0.count - 1] + Double($1)) }
        let off = taps.indices.map { i -> Double in
            let around = taps.indices.filter { $0 != i && abs($0 - i) <= 4 }, many = Double(around.count)
            let count = around.reduce(0) { $0 + counts[$1] } / many, time = around.reduce(0) { $0 + taps[$1] } / many
            let wide = around.reduce(0) { $0 + (counts[$1] - count) * (counts[$1] - count) }
            let slope = around.reduce(0) { $0 + (counts[$1] - count) * (taps[$1] - time) } / wide
            // The line is less sure away from the middle of the taps it goes through.
            let doubt = 1 + 1 / many + (counts[i] - count) * (counts[i] - count) / wide
            return abs(taps[i] - time - slope * (counts[i] - count)) / doubt.squareRoot()
        }
        let usual = max(off.sorted()[off.count / 2] / 0.67, 0.025)
        return off.indices.filter { off[$0] > Self.stray * usual }
    }
}
