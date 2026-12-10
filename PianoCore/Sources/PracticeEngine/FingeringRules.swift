import MusicModel

/// The fingering rules the app's suggestions follow. See docs/FINGERING.md for the sources and the choices.
///
/// The span table is Table A of the ergonomic model of Parncutt, Sloboda, Clarke, Raekallio and Desain (1997),
/// "An Ergonomic Model of Keyboard Fingering for Melodic Fragments", Music Perception 14(4). The song generator
/// (tools/draft_fingerings.py) uses the same table for single notes. Chords use the same spans between every pair
/// of notes struck together. Automated suggestions: no teacher has checked them.
/// The hand the span table is sized for. The table is measured on adult hands; `smaller` takes about 90% of each
/// stretch (the corrected fingering guide's suggestion for smaller hands, a hypothesis to try at the keyboard).
public enum HandSize: String, Codable, CaseIterable, Hashable, Sendable {
    case average, smaller

    /// How much of each stretch this hand reaches.
    public var reach: Double { self == .smaller ? 0.9 : 1.0 }

    public var title: String { self == .smaller ? "Smaller" : "Average" }

    public var explanation: String {
        switch self {
        case .average: return "Chord fingers and stretch hints for an average adult hand."
        case .smaller: return "About 90% of the stretches, for a smaller or young hand. Chords that need a wide stretch get other fingers in the hint box and the drawn hand. The finger numbers printed in the music stay the same."
        }
    }

    /// One sentence under the setting's name in Settings (UX plan 6.2); `explanation` is the full text behind its ⓘ.
    public var shortExplanation: String {
        switch self {
        case .average: return "Chord fingers and stretch hints for an average adult hand."
        case .smaller: return "About 90% of the stretches, for a smaller or young hand."
        }
    }
}

public enum FingeringRules {
    /// Practical, comfortable and relaxed spans for a pair of fingers, in semitones, from the lower-numbered finger's
    /// note to the higher-numbered finger's note. Positive is away from the thumb side (up in the right hand, down in
    /// the left). A negative span with the thumb is the thumb passing under, or a finger crossing over it.
    public struct Spans: Equatable, Sendable {
        public let minPrac, minComf, minRel, maxRel, maxComf, maxPrac: Int
    }

    /// Table A, right hand. The left hand is the mirror image.
    static let table: [Int: Spans] = [
        12: Spans(minPrac: -5, minComf: -3, minRel: 1, maxRel: 5, maxComf: 8, maxPrac: 10),
        13: Spans(minPrac: -4, minComf: -2, minRel: 3, maxRel: 7, maxComf: 10, maxPrac: 12),
        14: Spans(minPrac: -3, minComf: -1, minRel: 5, maxRel: 9, maxComf: 12, maxPrac: 14),
        15: Spans(minPrac: -1, minComf: 1, minRel: 7, maxRel: 10, maxComf: 13, maxPrac: 15),
        23: Spans(minPrac: 1, minComf: 1, minRel: 1, maxRel: 2, maxComf: 3, maxPrac: 5),
        24: Spans(minPrac: 1, minComf: 1, minRel: 3, maxRel: 4, maxComf: 5, maxPrac: 7),
        25: Spans(minPrac: 2, minComf: 2, minRel: 5, maxRel: 6, maxComf: 8, maxPrac: 10),
        34: Spans(minPrac: 1, minComf: 1, minRel: 1, maxRel: 2, maxComf: 2, maxPrac: 4),
        35: Spans(minPrac: 1, minComf: 1, minRel: 3, maxRel: 4, maxComf: 5, maxPrac: 7),
        45: Spans(minPrac: 1, minComf: 1, minRel: 1, maxRel: 2, maxComf: 3, maxPrac: 5),
    ]

    /// The spans for two different fingers, in either order. A smaller hand's stretches are scaled: the largest
    /// spans and the thumb's reach under the hand, to the nearest semitone (a half rounds down). The smallest
    /// spans stay as they are, so two neighbouring fingers still reach neighbouring keys.
    public static func spans(_ a: Int, _ b: Int, size: HandSize = .average) -> Spans? {
        guard a != b, let s = table[min(a, b) * 10 + max(a, b)] else { return nil }
        guard size != .average else { return s }
        func scaled(_ v: Int) -> Int {
            let x = abs(Double(v)) * size.reach
            let r = x - x.rounded(.down) > 0.5 ? x.rounded(.up) : x.rounded(.down)
            return v < 0 ? -Int(r) : Int(r)
        }
        func stretch(_ v: Int) -> Int { v < 0 ? scaled(v) : v }
        return Spans(minPrac: stretch(s.minPrac), minComf: stretch(s.minComf), minRel: s.minRel,
                     maxRel: max(s.minRel, scaled(s.maxRel)), maxComf: max(s.minComf, scaled(s.maxComf)),
                     maxPrac: max(s.minPrac, scaled(s.maxPrac)))
    }

    /// The interval two fingers' notes make, as the table measures it (from the lower-numbered finger's note to the
    /// higher-numbered finger's note, mirrored for the left hand). Nil for the same finger.
    public static func span(finger a: Int, midi pa: Int, finger b: Int, midi pb: Int, hand: Hand) -> Int? {
        guard a != b else { return nil }
        let (low, high) = a < b ? (pa, pb) : (pb, pa)
        return (high - low) * (hand == .right ? 1 : -1)
    }

    /// Whether one hand can play these two notes with these fingers without moving: within the practical span.
    public static func withinReach(finger a: Int, midi pa: Int, finger b: Int, midi pb: Int, hand: Hand,
                                   size: HandSize = .average) -> Bool {
        guard let s = spans(a, b, size: size), let iv = span(finger: a, midi: pa, finger: b, midi: pb, hand: hand) else { return pa == pb }
        return iv >= s.minPrac && iv <= s.maxPrac
    }

    static func isBlack(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(((midi % 12) + 12) % 12) }

    /// Fingers for notes struck together in one hand, lowest note first. Nil for a single note, more than five notes,
    /// or a chord no fingering fits (wider than the hand can reach).
    ///
    /// Every pair of notes must lie within its fingers' practical span. Among the fingerings that fit, the cheapest by
    /// the model's span rules (Stretch on every pair; Small-Span and Large-Span between neighbouring notes), with
    /// finger 4 counted as the weak finger, the thumb kept off black keys where it can be, and the fingers spaced like
    /// the keys. This gives the usual fingerings in every key: triads 1-3-5, 1-2-5, 1-3-5 in the right hand and
    /// 5-3-1, 5-3-1, 5-2-1 in the left (root position, first and second inversion); seventh chords 1-2-3-5, 1-2-4-5,
    /// 1-2-3-5, 1-2-4-5 and 5-3-2-1, 5-3-2-1, 5-3-2-1, 5-4-2-1.
    public static func chordFingers(_ midis: [Int], hand: Hand, size: HandSize = .average) -> [Int]? {
        let lowToHigh = Array(Set(midis)).sorted()
        guard lowToHigh.count >= 2, lowToHigh.count <= 5 else { return nil }
        // Thumb side first: the lowest note in the right hand, the highest in the left.
        let notes = hand == .right ? lowToHigh : lowToHigh.reversed()
        var best: (cost: Double, fingers: [Int])?
        for fingers in combinations(of: notes.count) {
            guard let c = cost(notes: notes, fingers: fingers, hand: hand, size: size) else { continue }
            if best == nil || c < best!.cost - 1e-9 { best = (c, fingers) }
        }
        guard let chosen = best?.fingers else { return nil }
        let byMidi = Dictionary(uniqueKeysWithValues: zip(notes, chosen))
        return lowToHigh.map { byMidi[$0]! }
    }

    /// Rising finger numbers, `count` of them from 1...5, thumb-heavy first (so a tie keeps the thumb).
    static func combinations(of count: Int) -> [[Int]] {
        var out: [[Int]] = []
        func build(_ prefix: [Int], from start: Int) {
            if prefix.count == count { out.append(prefix); return }
            guard start <= 5 else { return }
            for f in start...5 { build(prefix + [f], from: f + 1) }
        }
        build([], from: 1)
        return out
    }

    /// The cost of one chord fingering. `notes` and `fingers` are thumb side first. Nil when a pair is out of reach.
    static func cost(notes: [Int], fingers: [Int], hand: Hand, size: HandSize = .average) -> Double? {
        var total = 0.0
        for i in notes.indices {
            for j in notes.indices where j > i {
                guard let s = spans(fingers[i], fingers[j], size: size),
                      let iv = span(finger: fingers[i], midi: notes[i], finger: fingers[j], midi: notes[j], hand: hand)
                else { return nil }
                if iv < s.minPrac || iv > s.maxPrac { return nil }
                total += 2.0 * Double(max(0, iv - s.maxComf))                      // Stretch
                if j == i + 1 {
                    let per = fingers[i] == 1 ? 1.0 : 2.0                          // Small-Span and Large-Span
                    total += per * Double(max(0, s.minRel - iv)) + per * Double(max(0, iv - s.maxRel))
                }
            }
        }
        for (i, f) in fingers.enumerated() {
            if f == 4 { total += 1.0 }                                              // the weak finger
            if f == 1 && isBlack(notes[i]) { total += 1.0 }                         // thumb on a black key
            if f == 5 && isBlack(notes[i]) { total += 0.5 }
        }
        // Fingers spaced like the keys under them: one white key per finger is the hand at rest.
        for i in notes.indices.dropLast() {
            let keys = abs(HandShape.centre(of: notes[i + 1]) - HandShape.centre(of: notes[i]))
            total += 0.5 * abs(keys - Double(fingers[i + 1] - fingers[i]))
        }
        return total
    }
}
