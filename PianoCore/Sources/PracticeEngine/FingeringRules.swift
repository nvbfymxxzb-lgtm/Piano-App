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
        case .smaller: return "About 90% of the stretches, for a smaller or young hand. Chords that need a wide stretch get other fingers, in the music, on the keys and in the hints. The fingers of single notes stay the same."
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
    /// finger 4 counted as the weak finger, the thumb kept off black keys where it can be, the fingers spaced like
    /// the keys, and a shape the drawn hand can hold (`outsideTheHand`). This gives the usual fingerings in every key:
    /// triads 1-3-5, 1-2-5, 1-3-5 in the right hand and 5-3-1, 5-3-1, 5-2-1 in the left (root position, first and
    /// second inversion); seventh chords 1-2-3-5, 1-2-4-5, 1-2-3-5, 1-2-4-5 and 5-3-2-1, 5-3-2-1, 5-3-2-1, 5-4-2-1.
    public static func chordFingers(_ midis: [Int], hand: Hand, size: HandSize = .average) -> [Int]? {
        let lowToHigh = Array(Set(midis)).sorted()
        guard let fingers = inReach(lowToHigh, hand: hand, size: size) else { return nil }
        return lowToHigh.map { fingers[$0]! }
    }

    /// The same for one chord of a piece, as key → finger, around the fingers the music writes on some of its keys
    /// (`given`), which stay. A chord too wide for a smaller hand takes the average hand's fingers. One too wide for that
    /// too is rolled, the hand opening along it, so each finger only has to reach from its key to the next. Where even
    /// that does not go, the thumb and the little finger are on the outer keys and the keys between have no number: a
    /// thumb on two keys, a jump, or a note for the other hand is a teacher's choice.
    static func fingers(_ midis: [Int], hand: Hand, size: HandSize = .average, given: [Int: Int] = [:]) -> [Int: Int] {
        let lowToHigh = Array(Set(midis)).sorted()
        if let fingers = inReach(lowToHigh, hand: hand, size: size, given: given)
            ?? inReach(lowToHigh, hand: hand, size: .average, given: given)
            ?? inReach(lowToHigh, hand: hand, size: .average, given: given, rolled: true) { return fingers }
        guard let low = lowToHigh.first, let high = lowToHigh.last, low != high else { return given }
        var out = given
        for (key, finger) in hand == .right ? [(low, 1), (high, 5)] : [(high, 1), (low, 5)]
        where out[key] == nil && !out.values.contains(finger) { out[key] = finger }
        return out
    }

    /// The best fingering within the table's reach, for keys low to high. A tie keeps the thumb-heavy one, and of
    /// those nearly as good (`nearlyAsGood`) one there is a picture of a hand for comes first.
    /// `rolled`: only neighbouring notes have to be in reach of each other.
    private static func inReach(_ lowToHigh: [Int], hand: Hand, size: HandSize, given: [Int: Int] = [:],
                                rolled: Bool = false) -> [Int: Int]? {
        guard (2...5).contains(lowToHigh.count) else { return nil }
        // Thumb side first: the lowest note in the right hand, the highest in the left.
        let notes = hand == .right ? lowToHigh : lowToHigh.reversed()
        var found: [(cost: Double, fingers: [Int])] = []
        for fingers in combinations(of: notes.count) {
            if !given.isEmpty, zip(notes, fingers).contains(where: { key, f in given[key].map { $0 != f } ?? false }) { continue }
            if let c = cost(notes: notes, fingers: fingers, hand: hand, size: size, rolled: rolled) { found.append((c, fingers)) }
        }
        guard let best = found.min(by: { $0.cost < $1.cost - 1e-9 }) else { return nil }
        func byKey(_ fingers: [Int]) -> [Int: Int] { Dictionary(uniqueKeysWithValues: zip(notes, fingers)) }
        let close = found.filter { $0.cost <= best.cost + nearlyAsGood }
        let pictured = close.count > 1 ? close.filter { PracticeHands.hasPicture(byKey($0.fingers), hand: hand) } : []
        return byKey((pictured.min { $0.cost < $1.cost - 1e-9 } ?? best).fingers)
    }

    /// How much more than the cheapest a chord fingering may cost and still be chosen because it has a picture.
    static let nearlyAsGood = 1.0

    /// Added to a chord fingering the drawn hand could not hold (`HandShape.holds`: thumb to index finger up to three
    /// white keys, the other neighbours up to two), or a part of it for a thumb and index finger only a little further
    /// apart (`outside`). The table measures in semitones and the hand is drawn in white
    /// keys, so they part at the edges: A E A with 1 2 5 and with 1 3 5 cost the same by the table, and only 1 3 5 is
    /// a hand at ease. With this the numbers on the music and the drawn hand cannot part.
    static let outsideTheHand = 5.5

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

    /// The cost of one chord fingering. `notes` and `fingers` are thumb side first. Nil when a pair is out of reach; of a
    /// rolled chord, a pair of neighbours. tools/draft_fingerings.py has the same sum (`chord_cost`).
    static func cost(notes: [Int], fingers: [Int], hand: Hand, size: HandSize = .average, rolled: Bool = false) -> Double? {
        var total = 0.0
        for i in notes.indices {
            for j in notes.indices where j > i && (!rolled || j == i + 1) {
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
        return rolled ? total : total + outsideTheHand * outside(notes: notes, fingers: fingers)
    }

    /// How far these keys are outside what the drawn hand holds (`HandShape.fits`), 0 to 1. The thumb and the index
    /// finger, the pair that opens furthest, count three quarters while they are less than a white key past it: D♯ A C D♯
    /// takes 1 2 4 5, not 1 3 4 5 with a stretch between the weak fingers.
    static func outside(notes: [Int], fingers: [Int]) -> Double {
        var worst = 0.0
        for i in notes.indices {
            for j in notes.indices where j > i {
                let gap = abs(HandShape.centre(of: notes[j]) - HandShape.centre(of: notes[i]))
                let steps = Double(fingers[j] - fingers[i])
                let over = gap - 2.0 * steps - (fingers[i] == 1 ? HandShape.maxStep(from: 1) - 2.0 : 0)
                guard over > 0 || gap < HandShape.minStep * steps - 0.01 else { continue }
                worst = max(worst, fingers[i] == 1 && fingers[j] == 2 && over > 0 && over < 1 ? 0.75 : 1)
            }
        }
        return worst
    }
}
