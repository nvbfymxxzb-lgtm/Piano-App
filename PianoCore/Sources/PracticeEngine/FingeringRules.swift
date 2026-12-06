import MusicModel

/// The fingering rules the app's suggestions follow. See docs/FINGERING.md for the sources and the choices.
///
/// The span table is Table A of the ergonomic model of Parncutt, Sloboda, Clarke, Raekallio and Desain (1997),
/// "An Ergonomic Model of Keyboard Fingering for Melodic Fragments", Music Perception 14(4). The song generator
/// (tools/draft_fingerings.py) uses the same table for single notes. Chords use the same spans between every pair
/// of notes struck together. Automated suggestions: no teacher has checked them.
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

    /// The spans for two different fingers, in either order.
    public static func spans(_ a: Int, _ b: Int) -> Spans? {
        guard a != b else { return nil }
        return table[min(a, b) * 10 + max(a, b)]
    }

    /// The interval two fingers' notes make, as the table measures it (from the lower-numbered finger's note to the
    /// higher-numbered finger's note, mirrored for the left hand). Nil for the same finger.
    public static func span(finger a: Int, midi pa: Int, finger b: Int, midi pb: Int, hand: Hand) -> Int? {
        guard a != b else { return nil }
        let (low, high) = a < b ? (pa, pb) : (pb, pa)
        return (high - low) * (hand == .right ? 1 : -1)
    }

    /// Whether one hand can play these two notes with these fingers without moving: within the practical span.
    public static func withinReach(finger a: Int, midi pa: Int, finger b: Int, midi pb: Int, hand: Hand) -> Bool {
        guard let s = spans(a, b), let iv = span(finger: a, midi: pa, finger: b, midi: pb, hand: hand) else { return pa == pb }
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
    public static func chordFingers(_ midis: [Int], hand: Hand) -> [Int]? {
        let lowToHigh = Array(Set(midis)).sorted()
        guard lowToHigh.count >= 2, lowToHigh.count <= 5 else { return nil }
        // Thumb side first: the lowest note in the right hand, the highest in the left.
        let notes = hand == .right ? lowToHigh : lowToHigh.reversed()
        var best: (cost: Double, fingers: [Int])?
        for fingers in combinations(of: notes.count) {
            guard let c = cost(notes: notes, fingers: fingers, hand: hand) else { continue }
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
    static func cost(notes: [Int], fingers: [Int], hand: Hand) -> Double? {
        var total = 0.0
        for i in notes.indices {
            for j in notes.indices where j > i {
                guard let s = spans(fingers[i], fingers[j]),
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
