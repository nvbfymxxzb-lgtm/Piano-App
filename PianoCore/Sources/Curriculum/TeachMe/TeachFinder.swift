import MusicModel

/// Something worth telling about some bars, as data. Every one is true of the notes as they stand; `TeachWords` says it.
public struct TeachFinding: Hashable, Sendable {
    public enum Noun: String, Hashable, Sendable { case chord, place, key }

    /// From one shape to the next.
    public enum Trick: Hashable, Sendable {
        /// These fingers stay on their keys and the others all go one way. `keys`: how many white keys, when all go as far.
        case fingersStay(stay: [TeachKey], move: [Move], keys: Int?, right: Bool, back: Bool)
        /// The key stays, though other fingers play the rest: "The bottom note stays, F."
        case noteStays(TeachKey, bottom: Bool, others: Int, right: Bool, to: [TeachKey])
        /// The whole hand goes, with the same fingers.
        case handMoves(keys: Int, right: Bool)
        /// One finger on one key in every shape.
        case anchor(TeachKey)
        /// Two keys that are always this many white keys apart.
        case sameGap(between: Int)
        public struct Move: Hashable, Sendable { public var finger: Int; public var from: TeachKey; public var to: TeachKey }
    }

    public struct Run: Hashable, Sendable { public var from: TeachKey; public var to: TeachKey; public var count: Int; public var bar: Int }

    public enum What: Hashable, Sendable {
        /// The shapes in playing order, repeats run together. `perBar`: how many in each bar, when always as many.
        /// `turned`: with two in every bar, the bars that start with the other one.
        case order([String], noun: Noun, perBar: Int?, busier: [Int], turned: [Int])
        /// The order comes round this many times, then `rest` (empty when it ends with the last round).
        case cycle([String], noun: Noun, rounds: Int, rest: [String])
        case movement(Movement, in: Int, of: Int)
        /// From the first of these shapes to the second. Nil names: true from each to the next.
        case trick(Trick, from: String?, to: String?, inChord: Bool)
        /// Keys side by side. `fingers`: one finger each. `except`: the few notes outside, all in one bar.
        case neighbours(low: TeachKey, high: TeachKey, count: Int, fingers: Bool, except: Outside?)
        /// Where the tune turns. `steps`: it never skips a key.
        case contour([Point], steps: Bool)
        case runs([Run])
        /// The second bars are the first again; `differs`: but for these.
        case again(ClosedRange<Int>, of: ClosedRange<Int>, differs: [Int])
        /// Every bar the same.
        case everyBarSame
        /// The bar is the other bar moved so many letters.
        case moved(ClosedRange<Int>, of: ClosedRange<Int>, steps: Int)
        /// Each note as long, steady (one beat) or quick. `even`: all of them exactly as long as each other.
        case sameRhythm(all: Bool, [Length], even: Bool)
        /// Two keys side by side in turn, so many notes.
        case rocks(TeachKey, TeachKey, notes: Int)
        /// The last three notes of each of these bars go one way, a key or more between them.
        case threeAtEnd([[TeachKey]], up: Bool)
        /// The highest note of each bar never turns back.
        case peaks([TeachKey], up: Bool)
        /// Every move but these goes to the same key or the next.
        case stepsBut([Skip])
        /// One key at a time, each next to the last, after a chord at the start or not.
        case byStep([TeachKey], afterChord: Bool)
        /// Bars next to each other, each the one before moved so many letters; `whole`: all of it, not only its start.
        case chain(by: Int, whole: Bool)
        /// Only notes of each bar's chord.
        case chordTones([String])
        /// Each of these bars is only these two keys, in turn.
        case barsRock(TeachKey, TeachKey)
        /// Each of these bars ends with a note and then the same an octave away: which.
        case octavePairs([TeachKey], up: Bool)
        /// Two different notes in each bar.
        case pairs(lowFirst: Bool)
        /// `fingers`: thumb and little finger every time; false when the music has no numbers for them.
        case octaves(fingers: Bool)
        /// One note at a time, always so many steps one way and so many the other, `rounds` times from the start; `rest`: what comes after.
        case zigzag([TeachKey], first: Int, second: Int, rounds: Int, rest: [TeachKey])
        /// From chord to chord never more than one key changes.
        case oneKeyChanges(changes: Int)
        case bassWalks([String], down: Bool)
        case lowestStays(TeachKey)
        /// So few different bars for this hand in all of them.
        case differentBars(Int, of: Int)
        case playsOnly
        case silent
        // Both hands.
        /// The left hand strikes only on the first beat, with the right hand.
        case leftOnFirstBeat(withRight: Bool, more: [Int])
        /// The left hand's one key is the root of the chord the right hand has, but in these bars.
        case leftNamesChord(but: [Int])
        case alwaysTogether
        /// Both hands the same notes, an octave apart.
        case unison
        case rightWithLeft
        case turns
        case nothing
    }

    public typealias Movement = TeachMove
    public enum Length: String, Hashable, Sendable { case long, steady, quick }
    public struct Skip: Hashable, Sendable { public var from: TeachKey; public var to: TeachKey; public var bar: Int }
    public struct Outside: Hashable, Sendable { public var bar: Int; public var keys: [TeachKey] }
    public struct Point: Hashable, Sendable { public var key: TeachKey; public var up: Bool }

    /// Nil: both hands.
    public var hand: Hand?
    /// The bars it is true of, in order.
    public var bars: [Int]
    public var what: What
}

/// A movement worth a name.
public enum TeachMove: Hashable, Sendable {
    case together(times: Int)
    case sameKey(times: Int)
    case rocking(lowFirst: Bool, times: Int)
    case lowThenChord(chords: Int, rounds: Int)
    case heights([Int], rounds: Int)
    case upwards(keys: Int, rounds: Int)
    case downwards(keys: Int, rounds: Int)

    init?(_ m: TeachMovement) {
        switch m {
        case .once, .pair, .other: return nil
        case .again(let keys, let times): self = keys == 1 ? .sameKey(times: times) : .together(times: times)
        case .rocking(let low, let times): self = .rocking(lowFirst: low, times: times)
        case .lowThenChord(let c, let r): self = .lowThenChord(chords: c, rounds: r)
        case .heights(let h, let r): self = .heights(h, rounds: r)
        case .upwards(let k, let r): self = .upwards(keys: k, rounds: r)
        case .downwards(let k, let r): self = .downwards(keys: k, rounds: r)
        }
    }
}

/// Works out what can be said about one hand, or both, in some bars. Nothing is chosen here: each function gives what
/// it finds or nil.
struct TeachFinder: Sendable {
    let score: Score
    let right: TeachHand
    let left: TeachHand

    func part(_ hand: Hand) -> TeachHand { hand == .right ? right : left }
    func playing(_ hand: Hand, _ r: ClosedRange<Int>) -> [Int] { r.filter(part(hand).plays) }

    // MARK: Which shape follows which

    struct Order { var cells: [TeachCell]; var merged: [TeachCell]; var noun: TeachFinding.Noun; var labels: [String] { merged.map(\.label) }; var distinct: [String] }

    /// The shapes of these bars, when every bar has them and they are of one kind.
    func shapes(_ hand: Hand, _ bars: [Int]) -> Order? {
        let h = part(hand), cells = bars.flatMap { h.cells[$0] }
        guard !cells.isEmpty, cells.allSatisfy({ $0.shape != nil }) else { return nil }
        let kinds = Set(cells.map { $0.shape!.kind })
        let noun: TeachFinding.Noun
        switch kinds {
        case [.chord]: noun = .chord
        case [.key]: noun = .key
        default:
            // Two keys here, one there, a chord in between: places, while there are only a few.
            noun = .place
            guard Set(cells.map(\.label)).count <= 4 || bars.count > 8 else { return nil }
        }
        // Single notes that make a chord or two are only shapes when the whole stretch moves alike.
        if noun == .place, bars.contains(where: { h.bars[$0].count > 1 && h.bars[$0].allSatisfy(\.isSingle) }) {
            let moves = Set(bars.compactMap { h.bars[$0].count > 1 ? h.movements[$0] : nil })
            guard moves.count == 1, moves.first != .other else { return nil }
        }
        // Two places that share their lowest key would have one name: C and E, then C and G, are not one place.
        // The same place with a key more or less is.
        if noun == .place, Dictionary(grouping: cells, by: \.label).values.contains(where: { same in
            let sets = same.map { Set($0.shape!.midis) }, widest = sets.max { $0.count < $1.count }!
            return !sets.allSatisfy(widest.isSuperset)
        }) { return nil }
        var merged: [TeachCell] = [], distinct: [String] = []
        for c in cells {
            if merged.last?.label != c.label { merged.append(c) }
            if !distinct.contains(c.label) { distinct.append(c.label) }
        }
        return Order(cells: cells, merged: merged, noun: noun, distinct: distinct)
    }

    func order(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r)
        guard let o = shapes(hand, bars) else { return nil }
        // "The same keys all the way" means every one of them.
        if o.noun == .place, o.distinct.count == 1, Set(bars.map { b in Set(part(hand).bars[b].flatMap(\.midis)) }).count > 1 { return nil }
        // A chord that goes on, or turns over, is not a new one.
        let counts = bars.map { bar in o.cells.filter { $0.bar == bar }.map(\.label).reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } }.count }
        let per = Set(counts).count == 1 ? counts[0] : nil
        let busier = per == nil && counts.contains(1) ? zip(bars, counts).filter { $1 > 1 }.map(\.0) : []
        var turned: [Int] = []
        if o.distinct.count == 2, per == 2 {
            let first = o.cells[0].label
            turned = bars.filter { bar in o.cells.first { $0.bar == bar }!.label != first }
        }
        return TeachFinding(hand: hand, bars: bars, what: .order(o.labels, noun: o.noun, perBar: per, busier: busier, turned: turned))
    }

    /// An order of two or more shapes that comes round at least twice. Counted by box, so that a shape kept for two bars
    /// counts twice.
    func cycle(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r)
        guard let o = shapes(hand, bars), o.distinct.count >= 3 else { return nil }
        let labels = o.labels
        for size in 2...6 where labels.count >= size * 2 {
            let unit = Array(labels.prefix(size))
            guard Set(unit).count >= 3 || size == 2, unit.first != unit.last || size > 3 else { continue }
            var rounds = 0
            while (rounds + 1) * size <= labels.count, Array(labels[(rounds * size)..<((rounds + 1) * size)]) == unit { rounds += 1 }
            let rest = Array(labels.dropFirst(rounds * size))
            guard rounds >= (size == 2 ? 3 : 2), rest.count <= size else { continue }
            return TeachFinding(hand: hand, bars: bars, what: .cycle(unit, noun: o.noun, rounds: rounds, rest: rest))
        }
        return nil
    }

    // MARK: How the hand moves

    /// The movement most of these bars share.
    func movement(_ hand: Hand, _ r: ClosedRange<Int>, atLeast share: Double = 0.7) -> TeachFinding? {
        let h = part(hand), bars = playing(hand, r)
        guard bars.count >= 2 else { return nil }
        // The movement, and that it falls on the same beats.
        struct Key: Hashable { var move: TeachMove?; var onsets: [Rational] }
        var count: [Key: [Int]] = [:]
        for b in bars { count[Key(move: TeachMove(h.movements[b]), onsets: h.bars[b].map(\.onset)), default: []].append(b) }
        guard let best = count.max(by: { ($0.value.count, $1.value[0]) < ($1.value.count, $0.value[0]) }),
              let move = best.key.move, Double(best.value.count) >= share * Double(bars.count) else { return nil }
        return TeachFinding(hand: hand, bars: best.value, what: .movement(move, in: best.value.count, of: bars.count))
    }

    /// All the bars of the same named movement, when it is not most of them.
    func someMove(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand), bars = playing(hand, r)
        var groups: [TeachMovement: [Int]] = [:]
        for b in bars { groups[h.movements[b], default: []].append(b) }
        let best = groups.filter { m, b in
            guard b.count >= 2, let m = TeachMove(m) else { return false }
            switch m { case .heights, .upwards, .downwards, .rocking, .lowThenChord: return true; default: return false }
        }.values.max { ($0.count, $1[0]) < ($1.count, $0[0]) } ?? []
        guard let first = best.first, let m = TeachMove(h.movements[first]) else { return nil }
        return TeachFinding(hand: hand, bars: best, what: .movement(m, in: best.count, of: bars.count))
    }

    /// Every bar whose movement is said in the same words.
    func movesLike(_ m: TeachMove, _ hand: Hand, _ r: ClosedRange<Int>) -> [Int] {
        let h = part(hand)
        return playing(hand, r).filter { TeachMove(h.movements[$0]).map(TeachWords.move) == TeachWords.move(m) }
    }

    // MARK: From one shape to the next

    /// The trick of the change that comes most often here, true each time it comes.
    func trick(_ hand: Hand, _ r: ClosedRange<Int>) -> [TeachFinding] {
        let bars = playing(hand, r)
        guard let o = shapes(hand, bars), o.distinct.count >= 2, o.noun != .key else { return [] }
        func made(_ t: TeachFinding.Trick, _ from: String? = nil, _ to: String? = nil, inChord: Bool = false) -> TeachFinding {
            TeachFinding(hand: hand, bars: bars, what: .trick(t, from: from, to: to, inChord: inChord))
        }
        // The hand's own keys: for a low note and a chord, the chord.
        let wide = o.cells.allSatisfy { isLowThenChord($0.shape!) }
        func held(_ s: TeachShape) -> [TeachKey] {
            guard wide else { return s.keys }
            return s.keys.filter { s.strikes[1].contains($0.midi) }
        }
        let shapes = o.cells.map { held($0.shape!) }
        guard shapes.allSatisfy({ $0.count >= 2 && $0.allSatisfy { $0.finger != nil } && Set($0.map(\.finger)).count == $0.count }) else { return [] }

        // Two keys, always as far apart.
        if o.distinct.count >= 3, shapes.allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isWhite) }) {
            let gaps = Set(shapes.map { $0[1].letter - $0[0].letter })
            if gaps.count == 1, let g = gaps.first, g >= 2 { return [made(.sameGap(between: g - 1), inChord: wide)] }
        }

        var changes: [(from: String, to: String)] = [], tricks: [[String]: Set<TeachFinding.Trick?>] = [:], count: [[String]: Int] = [:]
        for (a, b) in zip(zip(o.cells, shapes), zip(o.cells.dropFirst(), shapes.dropFirst())) where a.0.label != b.0.label {
            let pair = [a.0.label, b.0.label]
            if count[pair] == nil { changes.append((pair[0], pair[1])) }
            count[pair, default: 0] += 1
            tricks[pair, default: []].insert(TeachFinder.change(a.1, b.1))
        }
        func one(_ pair: [String]) -> TeachFinding.Trick? { tricks[pair].flatMap { $0.count == 1 ? $0.first! : nil } }
        var found: [(finding: TeachFinding, count: Int)] = []
        for c in changes {
            let pair = [c.from, c.to], back = [c.to, c.from]
            guard var t = one(pair), !found.contains(where: { if case .trick(_, let f, let to, _) = $0.finding.what { return f == c.to && to == c.from }; return false }) else { continue }
            // And back the same way, when it does go back and the keys are the same ones.
            if case .fingersStay(let stay, let move, let keys, let right, _) = t, let b = one(back), case .fingersStay(let s2, let m2, let k2, let r2, _) = b {
                t = .fingersStay(stay: stay, move: move, keys: keys, right: right, back: s2 == stay && k2 == keys && r2 != right && Set(m2.map(\.finger)) == Set(move.map(\.finger)))
            }
            // Every change from one to the next in these bars, when there are only these two.
            let only = o.distinct.count == 2 && c == changes[0]
            found.append((made(t, only ? nil : c.from, only ? nil : c.to, inChord: wide), (count[pair] ?? 0) + (count[back] ?? 0)))
        }
        // One finger on one key all the way says it for every change at once.
        if o.distinct.count >= 3, let first = shapes.first, let key = first.first(where: { k in shapes.allSatisfy { $0.contains(k) } }) {
            return [made(.anchor(key), inChord: wide)]
        }
        func value(_ f: TeachFinding) -> Int {
            guard case .trick(let t, _, _, _) = f.what else { return 0 }
            switch t { case .fingersStay: return 2; case .noteStays: return 1; case .handMoves: return 1; default: return 0 }
        }
        return found.sorted { (value($0.finding), $0.count) > (value($1.finding), $1.count) }.map(\.finding)
    }

    func isLowThenChord(_ s: TeachShape) -> Bool { s.strikes.count == 2 && s.strikes[0].count == 1 && s.strikes[1].count >= 2 && s.strikes[1].min()! > s.strikes[0][0] }

    static func change(_ a: [TeachKey], _ b: [TeachKey]) -> TeachFinding.Trick? {
        guard a.count == b.count else { return nil }
        let to = Dictionary(uniqueKeysWithValues: b.map { ($0.finger!, $0) })
        if Set(a.map(\.finger)) == Set(b.map(\.finger)) {
            let stay = a.filter { to[$0.finger!]!.midi == $0.midi }
            let move = a.filter { to[$0.finger!]!.midi != $0.midi }.map { TeachFinding.Trick.Move(finger: $0.finger!, from: $0, to: to[$0.finger!]!) }
            guard !move.isEmpty else { return nil }
            let right = move[0].to.midi > move[0].from.midi
            guard move.allSatisfy({ ($0.to.midi > $0.from.midi) == right }) else { return nil }
            let far = Set(move.map { abs($0.to.letter - $0.from.letter) }), white = move.allSatisfy { $0.from.isWhite && $0.to.isWhite }
            let keys = far.count == 1 && white ? far.first : nil
            if stay.isEmpty { return keys.flatMap { $0 <= 7 ? .handMoves(keys: $0, right: right) : nil } }
            guard move.allSatisfy({ abs($0.to.letter - $0.from.letter) <= 4 }) else { return nil }
            return .fingersStay(stay: stay, move: move, keys: keys, right: right, back: false)
        }
        // The lowest or the highest key stays under other fingers, and the rest go one way.
        for bottom in [true, false] {
            guard let k = bottom ? a.first : a.last, (bottom ? b.first : b.last)?.midi == k.midi, a.count >= 3 else { continue }
            let old = bottom ? Array(a.dropFirst()) : Array(a.dropLast()), new = bottom ? Array(b.dropFirst()) : Array(b.dropLast())
            let ways = zip(old, new).map { $1.midi - $0.midi }
            guard let w = ways.first, w != 0, ways.allSatisfy({ ($0 > 0) == (w > 0) && $0 != 0 && abs($0) <= 4 }) else { continue }
            return .noteStays(k, bottom: bottom, others: new.count, right: w > 0, to: new)
        }
        return nil
    }

    /// Chords struck together of which each new one changes one key.
    func oneKeyChanges(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r), strikes = part(hand).strikes(bars)
        guard strikes.count >= 4, strikes.allSatisfy({ $0.keys.count >= 3 }) else { return nil }
        var changes = 0
        for (a, b) in zip(strikes, strikes.dropFirst()) where a.midis != b.midis {
            guard a.keys.count == b.keys.count, Set(a.midis).intersection(b.midis).count == a.keys.count - 1 else { return nil }
            changes += 1
        }
        return changes >= 3 ? TeachFinding(hand: hand, bars: bars, what: .oneKeyChanges(changes: changes)) : nil
    }

    func bassWalks(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r)
        guard let o = shapes(hand, bars) else { return nil }
        var low: [TeachKey] = []
        for c in o.cells { if low.last?.midi != c.shape!.keys[0].midi { low.append(c.shape!.keys[0]) } }
        guard low.count >= 4 else { return nil }
        let steps = zip(low, low.dropFirst()).map { $1.midi - $0.midi }
        guard steps.allSatisfy({ abs($0) <= 2 && ($0 > 0) == (steps[0] > 0) }) else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .bassWalks(low.map(\.name), down: steps[0] < 0))
    }

    func lowestStays(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r), h = part(hand)
        guard bars.count >= 3, let first = h.bars[bars[0]].first?.keys.first,
              bars.allSatisfy({ b in h.bars[b][0].onset == .zero && h.bars[b][0].keys[0].midi == first.midi && h.bars[b].allSatisfy { $0.midis[0] >= first.midi } }),
              bars.contains(where: { h.bars[$0].contains { $0.midis != [first.midi] } }) else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .lowestStays(first))
    }

    // MARK: The tune

    /// One key at a time all through, in order. Nil when chords come between.
    func line(_ hand: Hand, _ r: ClosedRange<Int>) -> [(bar: Int, key: TeachKey)]? {
        let h = part(hand)
        var out: [(bar: Int, key: TeachKey)] = []
        for b in playing(hand, r) { for s in h.bars[b] { guard s.isSingle else { return nil }; out.append((b, s.keys[0])) } }
        return out.count >= 4 ? out : nil
    }

    /// "Down three steps, up one, and again": a line of single notes that goes by two moves in turn.
    func zigzag(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        guard let line = line(hand, r)?.map(\.key), line.count >= 5 else { return nil }
        let steps = zip(line, line.dropFirst()).map { $1.letter - $0.letter }
        guard steps[0] * steps[1] < 0, abs(steps[0]) != abs(steps[1]), steps.prefix(2).allSatisfy({ abs($0) <= 7 }) else { return nil }
        var n = 2
        while n < steps.count, steps[n] == steps[n - 2] { n += 1 }
        let rounds = n / 2, count = rounds * 2 + 1
        guard rounds >= 2, count * 5 >= line.count * 3, count <= 13 else { return nil }
        return TeachFinding(hand: hand, bars: playing(hand, r), what: .zigzag(Array(line.prefix(count)), first: steps[0], second: steps[1], rounds: rounds, rest: Array(line.dropFirst(count))))
    }

    func neighbours(_ hand: Hand, _ r: ClosedRange<Int>, exceptions: Int = 2) -> TeachFinding? {
        guard let line = line(hand, r) else { return nil }
        let letters = Set(line.map(\.key.letter)).sorted()
        var best: (low: Int, outside: [(bar: Int, key: TeachKey)])?
        for low in letters {
            let out = line.filter { $0.key.letter < low || $0.key.letter > low + 4 }
            if best == nil || out.count < best!.outside.count { best = (low, out) }
        }
        guard let best, best.outside.count <= exceptions, Set(best.outside.map(\.bar)).count <= 1,
              Double(best.outside.count) <= 0.1 * Double(line.count) else { return nil }
        let inside = line.filter { $0.key.letter >= best.low && $0.key.letter <= best.low + 4 }.map(\.key)
        let keys = Dictionary(grouping: inside, by: \.midi)
        let low = inside.min { $0.midi < $1.midi }!, high = inside.max { $0.midi < $1.midi }!
        let count = high.letter - low.letter + 1
        // Each letter one key, and every one of them played.
        guard count >= 3, keys.count == count, Set(inside.map(\.letter)).count == count else { return nil }
        let own = keys.values.allSatisfy { k in k[0].finger != nil && Set(k.map(\.finger)).count == 1 } && Set(keys.values.map { $0[0].finger }).count == count
        let outside = best.outside.isEmpty ? nil : TeachFinding.Outside(bar: best.outside[0].bar, keys: best.outside.map(\.key))
        return TeachFinding(hand: hand, bars: playing(hand, r), what: .neighbours(low: low, high: high, count: count, fingers: own, except: outside))
    }

    func contour(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        guard let line = line(hand, r) else { return nil }
        var keys: [TeachKey] = []
        for (_, k) in line where keys.last?.midi != k.midi { keys.append(k) }
        guard keys.count >= 4 else { return nil }
        var points = [TeachFinding.Point(key: keys[0], up: false)]
        for i in 1..<keys.count {
            let up = keys[i].midi > keys[i - 1].midi
            if points.count > 1, points[points.count - 1].up == up { points[points.count - 1].key = keys[i] } else { points.append(.init(key: keys[i], up: up)) }
        }
        guard points.count <= 5, points.count * 2 <= line.count + 1 else { return nil }
        // Every way it goes is a way worth following, but for the last step home.
        guard zip(points, points.dropFirst()).dropLast().allSatisfy({ abs($0.key.letter - $1.key.letter) >= 2 }) else { return nil }
        let steps = zip(keys, keys.dropFirst()).allSatisfy { abs($0.letter - $1.letter) <= 1 }
        return TeachFinding(hand: hand, bars: playing(hand, r), what: .contour(points, steps: steps))
    }

    /// Five or more keys in a row, side by side, one way.
    func runs(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        guard let line = line(hand, r) else { return nil }
        var runs: [TeachFinding.Run] = [], start = 0
        func close(_ end: Int) {
            if end - start >= 4 { runs.append(.init(from: line[start].key, to: line[end].key, count: end - start + 1, bar: line[start].bar)) }
        }
        for i in 1..<line.count {
            let step = line[i].key.letter - line[i - 1].key.letter
            let before = i - 1 > start ? line[i - 1].key.letter - line[i - 2].key.letter : step
            if abs(step) != 1 { close(i - 1); start = i } else if step != before { close(i - 1); start = i - 1 }
        }
        close(line.count - 1)
        guard !runs.isEmpty, runs.count <= 4 else { return nil }
        return TeachFinding(hand: hand, bars: playing(hand, r), what: .runs(runs))
    }

    func rocks(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        guard let line = line(hand, r) else { return nil }
        var i = 0, best: (Int, Int)?
        while i + 1 < line.count {
            var n = 2
            while i + n < line.count, line[i + n].key.midi == line[i + n - 2].key.midi { n += 1 }
            if abs(line[i + 1].key.letter - line[i].key.letter) == 1, n >= 4, n > best?.1 ?? 0 { best = (i, n) }
            i += max(n - 1, 1)
        }
        guard let (at, n) = best else { return nil }
        // Most of the notes in the bars it names, or it is only a turn on the way.
        guard n * 2 > part(hand).strikes(Set(line[at..<(at + n)].map(\.bar))).count else { return nil }
        return TeachFinding(hand: hand, bars: Array(Set(line[at..<(at + n)].map(\.bar))).sorted(), what: .rocks(line[at].key, line[at + 1].key, notes: n))
    }

    /// Bars next to each other that end with a rising (or falling) broken chord.
    func threeAtEnd(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand)
        func end(_ b: Int) -> [TeachKey]? {
            guard h.bars[b].count >= 4, h.bars[b].allSatisfy(\.isSingle) else { return nil }
            let k = h.bars[b].suffix(3).map { $0.keys[0] }
            let a = k[1].letter - k[0].letter, c = k[2].letter - k[1].letter
            return abs(a) >= 2 && abs(c) >= 2 && abs(a) <= 4 && abs(c) <= 4 && (a > 0) == (c > 0) ? k : nil
        }
        var best: [Int] = [], now: [Int] = []
        for b in r {
            guard let k = end(b) else { now = []; continue }
            if let l = now.last, let m = end(l), (m[1].midi > m[0].midi) != (k[1].midi > k[0].midi) { now = [] }
            now.append(b)
            if now.count > best.count { best = now }
        }
        guard (2...3).contains(best.count) else { return nil }
        let ends = best.map { end($0)! }
        // The same three every time: the bars themselves are the same, or nearly, which is said another way.
        guard Set(ends.map { $0.map(\.midi) }).count == ends.count else { return nil }
        return TeachFinding(hand: hand, bars: best, what: .threeAtEnd(ends, up: ends[0][1].midi > ends[0][0].midi))
    }

    /// The highest note of each bar only goes up, or only down.
    func peaks(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r).filter { !score.measures[$0].isPickup }
        // One note at a time and not many of them, or the highest note is not what the ear or the hand follows.
        guard bars.count >= 4, bars.count <= 6, bars.allSatisfy({ b in part(hand).bars[b].count <= 6 && part(hand).bars[b].allSatisfy(\.isSingle) }) else { return nil }
        let tops = bars.map { b in part(hand).bars[b].flatMap(\.keys).max { $0.midi < $1.midi }! }
        let ways = zip(tops, tops.dropFirst()).map { $1.midi - $0.midi }
        guard Set(tops.map(\.midi)).count >= 3, ways.allSatisfy({ $0 >= 0 }) || ways.allSatisfy({ $0 <= 0 }) else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .peaks(tops, up: tops.last!.midi > tops[0].midi))
    }

    func stepsBut(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        guard let line = line(hand, r), line.count >= 8 else { return nil }
        let skips = zip(line, line.dropFirst()).filter { abs($0.key.letter - $1.key.letter) > 1 }.map { TeachFinding.Skip(from: $0.key, to: $1.key, bar: $1.bar) }
        guard skips.count <= 2, skips.count * 6 <= line.count else { return nil }
        return TeachFinding(hand: hand, bars: playing(hand, r), what: .stepsBut(skips))
    }

    func byStep(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r)
        var strikes = part(hand).strikes(bars), chord = false
        if let first = strikes.first, first.keys.count >= 3 { strikes.removeFirst(); chord = true }
        guard (4...8).contains(strikes.count), strikes.allSatisfy(\.isSingle) else { return nil }
        let keys = strikes.map { $0.keys[0] }
        guard zip(keys, keys.dropFirst()).allSatisfy({ abs($0.letter - $1.letter) == 1 }) else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .byStep(keys, afterChord: chord))
    }

    // MARK: Again

    /// Bars of this hand that come back inside these bars: the second half is the first, or nearly.
    func again(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand), bars = playing(hand, r)
        guard bars.count >= 2, bars.last! - bars.first! == bars.count - 1 else { return nil }
        if bars.count >= 3, bars.dropFirst().allSatisfy({ h.same($0, bars[0]) }), h.bars[bars[0]].count > 1 {
            return TeachFinding(hand: hand, bars: bars, what: .everyBarSame)
        }
        guard bars.count % 2 == 0, bars.count >= 4 else { return nil }
        let k = bars.count / 2, a = bars[0]...bars[k - 1], b = bars[k]...bars[bars.count - 1]
        let differs = zip(a, b).filter { !h.same($0, $1) }.map(\.1)
        guard differs.isEmpty || differs == [b.upperBound] else { return nil }
        // Rests and one held note are no news.
        guard zip(a, b).contains(where: { h.same($0, $1) && h.bars[$0].count > 1 }) else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .again(b, of: a, differs: differs))
    }

    /// A bar, or two, that is an earlier one here moved up or down.
    func moved(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand), bars = playing(hand, r)
        func shift(_ a: Int, _ b: Int) -> Int? { if case .shifted(let d)? = h.link(a, b) { return d }; return nil }
        for size in [2, 1] {
            for a in bars where a + 2 * size - 1 <= r.upperBound {
                let shifts = (0..<size).map { shift(a + $0, a + size + $0) }
                if let s = shifts[0], shifts.allSatisfy({ $0 == s }) {
                    let first = a...(a + size - 1), second = (a + size)...(a + 2 * size - 1)
                    return TeachFinding(hand: hand, bars: Array(first) + Array(second), what: .moved(second, of: first, steps: s))
                }
            }
        }
        return nil
    }

    func rhythm(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand), bars = playing(hand, r)
        struct Beat: Hashable { var onset: Rational; var length: Rational }
        let beats = bars.map { h.bars[$0].map { Beat(onset: $0.onset, length: $0.length) } }
        var groups: [[Beat]: [Int]] = [:]
        for (b, k) in zip(bars, beats) { groups[k, default: []].append(b) }
        guard let best = groups.max(by: { ($0.value.count, $1.value[0]) < ($1.value.count, $0.value[0]) }), best.key.count >= 3,
              best.value.count >= 3, best.value.count >= bars.count - 1 else { return nil }
        let all = best.value.count == bars.count, beat = score.measures[best.value[0]].time.beatLength
        let lengths = best.key.map { $0.length == beat ? TeachFinding.Length.steady : $0.length > beat ? .long : .quick }
        guard all || best.value.last! - best.value.first! == best.value.count - 1 else { return nil }
        return TeachFinding(hand: hand, bars: best.value, what: .sameRhythm(all: all, lengths, even: Set(best.key.map(\.length)).count == 1))
    }

    func octaves(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let bars = playing(hand, r), s = part(hand).strikes(bars)
        guard s.count >= 3, s.allSatisfy({ $0.keys.last!.midi - $0.keys[0].midi == 12 }), Set(s.map(\.midis)).count >= 2 else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .octaves(fingers: s.allSatisfy { Set([$0.keys[0].finger, $0.keys.last!.finger]) == [1, 5] }))
    }

    /// How few different bars this hand has in all.
    func differentBars(_ hand: Hand, _ r: ClosedRange<Int>) -> TeachFinding? {
        let h = part(hand), bars = playing(hand, r).filter { !score.measures[$0].isPickup }
        let n = bars.indices.filter { i in !bars[..<i].contains { h.same($0, bars[i]) } }.count
        guard bars.count >= 6, n * 2 <= bars.count, n <= 8 else { return nil }
        return TeachFinding(hand: hand, bars: bars, what: .differentBars(n, of: bars.count))
    }

    /// These bars of this hand, each with the same bar earlier in the song: runs of bars that go together.
    func known(_ hand: Hand, _ r: ClosedRange<Int>) -> [(here: ClosedRange<Int>, there: ClosedRange<Int>)] {
        let h = part(hand)
        var out: [(here: ClosedRange<Int>, there: ClosedRange<Int>)] = []
        var b = r.lowerBound
        while b <= r.upperBound {
            var best: (Int, Int)?
            if h.plays(b) {
                for a in 0..<r.lowerBound where h.same(a, b) {
                    var n = 1
                    while b + n <= r.upperBound, a + n < r.lowerBound, h.same(a + n, b + n) { n += 1 }
                    if n > best?.1 ?? 0 { best = (a, n) }
                }
            }
            if let (a, n) = best { out.append((b...(b + n - 1), a...(a + n - 1))); b += n } else { b += 1 }
        }
        return out
    }

    // MARK: The two hands

    func hands(_ r: ClosedRange<Int>) -> TeachFinding? {
        let both = r.filter { right.plays($0) && left.plays($0) }
        let same = both.filter { b in
            right.bars[b].count >= 4 && right.bars[b].map(\.onset) == left.bars[b].map(\.onset)
                && zip(right.bars[b], left.bars[b]).allSatisfy { $0.isSingle && $1.isSingle && $0.midis[0] == $1.midis[0] + 12 }
        }
        if !same.isEmpty { return TeachFinding(hand: nil, bars: same, what: .unison) }
        guard both.count >= 2, both.count == Array(r).filter({ right.plays($0) || left.plays($0) }).count else { return nil }
        func made(_ w: TeachFinding.What) -> TeachFinding { TeachFinding(hand: nil, bars: both, what: w) }
        func at(_ h: TeachHand, _ b: Int) -> Set<Rational> { Set(h.bars[b].map(\.onset)) }
        let named = both.filter { b in
            let l = left.cells[b], r = right.cells[b]
            return l.count == r.count && zip(l, r).allSatisfy { a, c in
                guard let k = a.shape, k.kind == .key, let s = c.shape, s.kind == .chord, a.onset == c.onset else { return false }
                return s.root == ((k.keys[0].midi % 12) + 12) % 12
            }
        }
        if both.count >= 3, both.count - named.count <= (both.count >= 4 ? 1 : 0) { return made(.leftNamesChord(but: both.filter { !named.contains($0) })) }
        if both.allSatisfy({ at(right, $0) == at(left, $0) }) { return made(.alwaysTogether) }
        let more = both.filter { at(left, $0) != [.zero] }
        if both.allSatisfy({ at(left, $0).contains(.zero) }), more.isEmpty || more.count == 1 && both.count >= 4 && at(left, more[0]).count == 2 {
            return made(.leftOnFirstBeat(withRight: both.allSatisfy { at(right, $0).contains(.zero) }, more: more))
        }
        if both.allSatisfy({ at(right, $0).isSubset(of: at(left, $0)) }) { return made(.rightWithLeft) }
        let turns = both.allSatisfy { b in
            let r = at(right, b).subtracting([.zero]), l = at(left, b)
            return !r.isEmpty && l.count > 1 && r.min()! > l.max()!
        }
        return turns ? made(.turns) : nil
    }
}
