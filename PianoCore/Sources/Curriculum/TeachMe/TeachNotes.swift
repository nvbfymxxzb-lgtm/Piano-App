import MusicModel
import PracticeEngine
import TheoryKit

// "Teach me this song" (docs/TEACH-ME.md): what each hand plays, bar by bar, as a teacher would look at it.
// The notes and fingers only. What is worth saying about them is `TeachFinder`, how it is said is `TeachWords`.

/// One key a hand plays, with the finger the music shows for it.
public struct TeachKey: Hashable, Sendable {
    public var pitch: SpelledPitch
    public var finger: Int?
    public var midi: Int { pitch.midi }
    /// "F♯", without the octave.
    public var name: String { pitch.name }
    /// The place of its letter: one more for each white key to the right (a black key counts as the letter it is written as).
    var letter: Int { pitch.octave * 7 + pitch.step.rawValue }
    var isWhite: Bool { ![1, 3, 6, 8, 10].contains(((midi % 12) + 12) % 12) }
}

/// What a hand holds for a bar or half a bar: a chord when its notes spell one, else its keys.
public struct TeachShape: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        /// Three or four different notes that spell a chord: "C", "Gmaj7".
        case chord
        /// Two or more keys that spell none, called by the lowest: "A" for A and E.
        case place
        case key
    }
    public var kind: Kind
    public var label: String
    /// Low to high, each once.
    public var keys: [TeachKey]
    /// How it is struck: the keys that go down together, in order, each group once. One group for a chord played at once.
    public var strikes: [[Int]]
    /// A chord's root, 0 for C.
    public var root: Int?

    var midis: [Int] { keys.map(\.midi) }
}

/// A stretch of one hand's part with one shape: a bar, or half of one. The strip shows one box for each.
public struct TeachCell: Hashable, Sendable {
    public var bar: Int
    public var onset: Rational
    /// Up to here, from the start of the bar.
    public var end: Rational
    /// Nil where the hand rests, or plays a tune no one shape can stand for.
    public var shape: TeachShape?
    /// What the box says: "C", "E → G" for a tune that starts on E and ends on G, "rest".
    public var label: String
    public var isRest: Bool
}

/// Keys one hand strikes at one moment.
struct TeachStrike: Hashable, Sendable {
    var onset: Rational
    /// The longest of them, ties not counted.
    var length: Rational
    /// Low to high, each once.
    var keys: [TeachKey]
    var midis: [Int] { keys.map(\.midi) }
    var isSingle: Bool { keys.count == 1 }
    /// One key, or a key and its octave: a bass note.
    var isBass: Bool { keys.count == 1 || keys.count == 2 && keys[1].midi - keys[0].midi == 12 }
}

/// How a hand moves through a bar, whatever its keys are.
enum TeachMovement: Hashable, Sendable {
    /// Struck once.
    case once(keys: Int)
    /// The same keys together, so many times.
    case again(keys: Int, times: Int)
    /// Two keys in turn, low first or high first, so many times each.
    case rocking(lowFirst: Bool, times: Int)
    /// A low note and then the chord so many times, the whole so many times in a bar.
    case lowThenChord(chords: Int, rounds: Int)
    /// Three keys by height (0 low, 1 middle, 2 high), so many times in a bar.
    case heights([Int], rounds: Int)
    /// Two keys, low then high or the other way, so many times in a bar.
    case pair(lowFirst: Bool)
    /// Four or more different keys, one after another.
    case upwards(keys: Int, rounds: Int)
    case downwards(keys: Int, rounds: Int)
    /// Anything else.
    case other
}

/// One hand of a song.
struct TeachHand: Sendable {
    let hand: Hand
    /// By place in the score.
    let bars: [[TeachStrike]]
    let cells: [[TeachCell]]
    let movements: [TeachMovement]
    /// Every note of a bar with its length, to tell bars apart; notes held over from the bar before too.
    let music: [Set<Sound>]
    struct Sound: Hashable, Sendable { var onset: Rational; var midi: Int; var length: Rational; var attack: Bool }

    func plays(_ bar: Int) -> Bool { !bars[bar].isEmpty }
    /// The same keys at the same moments. How long the last one lasts, and a short last bar, are nothing to learn.
    func same(_ a: Int, _ b: Int) -> Bool { bars[a].count == bars[b].count && zip(bars[a], bars[b]).allSatisfy { $0.onset == $1.onset && $0.midis == $1.midis } }
    func strikes(_ range: some Sequence<Int>) -> [TeachStrike] { range.flatMap { bars[$0] } }

    init(_ hand: Hand, score: Score, names: [ScorePosition: String]) {
        self.hand = hand
        let count = score.measures.count
        var struck: [[Rational: [Int: ScoreNote]]] = Array(repeating: [:], count: count)
        var music: [Set<Sound>] = Array(repeating: [], count: count)
        for n in score.notes where n.hand == hand && !n.isGrace && n.measureIndex >= 0 && n.measureIndex < count {
            music[n.measureIndex].insert(Sound(onset: n.onset, midi: n.midi, length: n.duration, attack: n.isAttack))
            guard n.isAttack else { continue }
            // A key written in two voices is one key: the one with a finger, else the longer.
            let old = struck[n.measureIndex][n.onset]?[n.midi]
            if old == nil || old?.finger == nil && n.finger != nil { struck[n.measureIndex][n.onset, default: [:]][n.midi] = n }
        }
        self.music = music
        bars = struck.map { bar in
            bar.sorted { $0.key < $1.key }.map { onset, notes in
                TeachStrike(onset: onset, length: notes.values.map(\.duration).max() ?? .zero,
                            keys: notes.sorted { $0.key < $1.key }.map { TeachKey(pitch: $0.value.pitch, finger: $0.value.finger) })
            }
        }
        movements = bars.enumerated().map { TeachHand.movement($0.element, length: score.measures[$0.offset].length) }
        cells = bars.enumerated().map { i, bar -> [TeachCell] in
            // Nothing new, but a key still down from the bar before is not a rest.
            if bar.isEmpty, music[i].contains(where: { !$0.attack }) { return [TeachCell(bar: i, onset: .zero, end: score.measures[i].length, shape: nil, label: "held", isRest: true)] }
            return TeachHand.cells(bar, bar: i, length: score.measures[i].length, movement: TeachHand.movement(bar, length: score.measures[i].length), names: names)
        }
    }

    // MARK: How it moves

    /// The bar in so many equal parts, each from its own start, when something is struck at the start of every one.
    static func split(_ bar: [TeachStrike], length: Rational, into n: Int) -> [[TeachStrike]]? {
        let part = length * Rational(1, Int64(n))
        var out: [[TeachStrike]] = []
        for i in 0..<n {
            let from = part * Rational(Int64(i)), to = part * Rational(Int64(i + 1))
            let s = bar.filter { $0.onset >= from && $0.onset < to }
            guard s.first?.onset == from else { return nil }
            out.append(s.map { TeachStrike(onset: $0.onset - from, length: $0.length, keys: $0.keys) })
        }
        return out
    }

    static func movement(_ bar: [TeachStrike], length: Rational) -> TeachMovement {
        guard let first = bar.first else { return .other }
        if bar.count == 1 { return .once(keys: first.keys.count) }
        if bar.allSatisfy({ $0.midis == first.midis }) { return .again(keys: first.keys.count, times: bar.count) }
        for n in [2, 3, 4] {
            guard let parts = split(bar, length: length, into: n), parts.allSatisfy({ $0.map(\.onset) == parts[0].map(\.onset) }) else { continue }
            let moves = Set(parts.map { movement($0) })
            guard moves.count == 1 else { continue }
            switch moves.first! {
            case .lowThenChord(let c, _): return .lowThenChord(chords: c, rounds: n)
            case .heights(let h, _): return .heights(h, rounds: n)
            case .upwards(let k, _): return .upwards(keys: k, rounds: n)
            case .downwards(let k, _): return .downwards(keys: k, rounds: n)
            default: break
            }
        }
        // The same three or four keys round and round, after a rest: counted by note.
        for size in [3, 4] where bar.count % size == 0 && bar.count >= 2 * size {
            let first = Array(bar[..<size])
            guard case .heights(let h, _) = movement(first), bar.indices.allSatisfy({ bar[$0].midis == bar[$0 % size].midis }) else { continue }
            return .heights(h, rounds: bar.count / size)
        }
        return movement(bar)
    }

    static func movement(_ bar: [TeachStrike]) -> TeachMovement {
        guard bar.count > 1 else { return .other }
        // A low note, then a chord above it.
        if bar[0].isBass, bar.dropFirst().allSatisfy({ $0.keys.count >= 2 && !$0.isBass && $0.midis == bar[1].midis }),
           bar[1].midis[0] >= bar[0].midis[0], bar[1].midis.last! > bar[0].midis.last! {
            return .lowThenChord(chords: bar.count - 1, rounds: 1)
        }
        guard bar.allSatisfy(\.isSingle) else { return .other }
        let line = bar.map { $0.midis[0] }, distinct = Set(line).sorted()
        if distinct.count == 2 {
            let turns = zip(line, line.dropFirst()).allSatisfy { $0 != $1 }
            guard turns, line.count % 2 == 0 else { return .other }
            return line.count == 2 ? .pair(lowFirst: line[0] < line[1]) : .rocking(lowFirst: line[0] < line[1], times: line.count / 2)
        }
        if distinct.count == 3, line.count <= 4, zip(line, line.dropFirst()).allSatisfy({ $0 != $1 }) {
            return .heights(line.map { distinct.firstIndex(of: $0)! }, rounds: 1)
        }
        if distinct.count == line.count, line.count >= 4 {
            if line == distinct { return .upwards(keys: line.count, rounds: 1) }
            if line == distinct.reversed() { return .downwards(keys: line.count, rounds: 1) }
        }
        return .other
    }

    // MARK: What it holds

    static func cells(_ bar: [TeachStrike], bar index: Int, length: Rational, movement: TeachMovement, names: [ScorePosition: String]) -> [TeachCell] {
        func cell(_ strikes: [TeachStrike], from: Rational, to: Rational) -> TeachCell {
            let shape = TeachHand.shape(strikes, name: names[ScorePosition(measureIndex: index, onset: from)])
            return TeachCell(bar: index, onset: from, end: to, shape: shape, label: shape?.label ?? TeachHand.opening(strikes)?.name ?? TeachHand.signpost(strikes), isRest: false)
        }
        guard !bar.isEmpty else { return [TeachCell(bar: index, onset: .zero, end: length, shape: nil, label: "rest", isRest: true)] }
        /// One box for each stretch, the first from the start of the bar.
        func boxes(_ groups: [[TeachStrike]]) -> [TeachCell] {
            groups.enumerated().map { i, g in
                cell(g, from: i == 0 ? .zero : g[0].onset, to: i + 1 < groups.count ? groups[i + 1][0].onset : length)
            }
        }
        // Chords, or one key at a time held for half a bar or more: a box for each new one.
        let slow = bar.allSatisfy(\.isSingle) && bar.count == 2 && bar.allSatisfy { $0.length >= length * Rational(3, 8) }
        if slow || bar.allSatisfy({ $0.keys.count >= 2 && !$0.isBass }) || bar.allSatisfy(\.isBass) && bar.contains(where: { !$0.isSingle }) && bar.count <= 2 {
            var groups: [[TeachStrike]] = []
            for s in bar { if groups.last?.last?.midis == s.midis { groups[groups.count - 1].append(s) } else { groups.append([s]) } }
            if groups.count <= 4 { return boxes(groups) }
        }
        // The same movement again in the bar, on other keys.
        let rounds: Int
        switch movement { case .lowThenChord(_, let r), .heights(_, let r), .upwards(_, let r), .downwards(_, let r): rounds = r; default: rounds = 1 }
        if rounds >= 2, split(bar, length: length, into: rounds) != nil {
            let part = length * Rational(1, Int64(rounds))
            var groups: [[TeachStrike]] = []
            for i in 0..<rounds {
                let s = bar.filter { $0.onset >= part * Rational(Int64(i)) && $0.onset < part * Rational(Int64(i + 1)) }
                // Low notes that change under one chord are one shape: the chord is what the hand keeps.
                var one = groups.last.map { Set($0.flatMap(\.midis)) == Set(s.flatMap(\.midis)) } ?? false
                if case .lowThenChord = movement, let l = groups.last, l[1].midis == s[1].midis { one = true }
                if one { groups[groups.count - 1] += s } else { groups.append(s) }
            }
            if groups.count > 1 { return boxes(groups) }
        }
        return [cell(bar, from: .zero, to: length)]
    }

    /// The shape of these strikes, or nil when they are more of a tune: many keys, or keys no hand holds as one.
    static func shape(_ strikes: [TeachStrike], name: String?) -> TeachShape? {
        var keys: [Int: [TeachKey]] = [:]
        for s in strikes { for k in s.keys { keys[k.midi, default: []].append(k) } }
        // A key's finger is the one it mostly has here.
        let low = keys.sorted { $0.key < $1.key }.map { _, all -> TeachKey in
            var count: [Int: Int] = [:]
            for k in all { if let f = k.finger { count[f, default: 0] += 1 } }
            var key = all[0]
            key.finger = count.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
            return key
        }
        var groups: [[Int]] = []
        for s in strikes where !groups.contains(s.midis) { groups.append(s.midis) }
        guard low.count > 1 else { return TeachShape(kind: .key, label: low[0].name, keys: low, strikes: groups) }
        guard low.count <= 6, groups.count <= 5 else { return nil }
        var spellings: [Int: NoteName] = [:]
        for k in low { spellings[k.pitch.pitchClass] = NoteName(k.pitch.step, k.pitch.alter) }
        // A chord, and then notes of another: one name for all of it would be nobody's chord.
        if name == nil, !strikes.allSatisfy(\.isSingle), let first = opening(strikes), Set(strikes.flatMap(\.midis).map { $0 % 12 }) != first.classes { return nil }
        if let chord = ChordFinder.identify(pitchClasses: Set(spellings.keys), bassPitchClass: low[0].pitch.pitchClass, spellings: spellings) {
            // The name the learner typed for a song from chords, else the notes' own.
            return TeachShape(kind: .chord, label: name ?? chord.rootName.description + chord.quality.symbolSuffix, keys: low, strikes: groups, root: name.flatMap(TeachHand.root) ?? chord.rootName.pitchClass)
        }
        if let name, spellings.count >= 3 { return TeachShape(kind: .chord, label: name, keys: low, strikes: groups, root: TeachHand.root(name)) }
        // Two notes (with their octaves), or a chord struck at once that has no simple name.
        let together = strikes.allSatisfy { $0.keys.count >= 2 }
        // Two notes are the whole of a printed C5.
        if together, let name, spellings.count == 2, name.drop(while: { !$0.isNumber }) == "5", name.count <= 3 { return TeachShape(kind: .chord, label: name, keys: low, strikes: groups, root: TeachHand.root(name)) }
        // One at a time they are a place only when the hand goes round them, not when a tune passes through.
        if strikes.allSatisfy(\.isSingle), TeachHand.movement(strikes) == .other { return nil }
        guard spellings.count <= 2 || together || groups.count == 2 && groups[0].count == 1 && groups[1].count >= 2 else { return nil }
        return TeachShape(kind: .place, label: low[0].name, keys: low, strikes: groups)
    }

    /// The root of a printed name: 6 for "F♯m7".
    static func root(_ name: String) -> Int? {
        guard let first = name.first, let step = Step(letter: first) else { return nil }
        let mark = name.dropFirst().first
        return ((step.semitones + (mark == "♯" ? 1 : mark == "♭" ? -1 : 0)) % 12 + 12) % 12
    }

    /// The chord these open with: struck at once, or a low note and then the chord.
    static func opening(_ strikes: [TeachStrike]) -> (name: String, classes: Set<Int>)? {
        for n in 1...2 where strikes.count >= n && (n == 1 || strikes[0].isBass && strikes[1].keys.count >= 2) {
            var spellings: [Int: NoteName] = [:]
            let keys = strikes.prefix(n).flatMap(\.keys)
            for k in keys { spellings[k.pitch.pitchClass] = NoteName(k.pitch.step, k.pitch.alter) }
            guard spellings.count >= 3, let low = keys.min(by: { $0.midi < $1.midi }) else { continue }
            return ChordFinder.identify(pitchClasses: Set(spellings.keys), bassPitchClass: low.pitch.pitchClass, spellings: spellings)
                .map { ($0.rootName.description + $0.quality.symbolSuffix, Set(spellings.keys)) }
        }
        return nil
    }

    /// For a tune: where it starts and where it is at the end of the bar.
    static func signpost(_ strikes: [TeachStrike]) -> String {
        let a = strikes.first!.keys.last!.name, b = strikes.last!.keys.last!.name
        return a == b ? a : "\(a) → \(b)"
    }
}
