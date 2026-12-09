import Foundation
import MusicModel

/// What went wrong with the timing of an in-time run, and how to fix it, in the learner's terms.
/// Worked out from the saved evaluations only (each note's measure, where it falls in the measure, and how far off it was),
/// so a replayed recording gets the same advice.
public enum TimingAdvice {
    public enum Kind: String, Hashable, Sendable {
        /// Later and later through the run: the tempo sagged.
        case dragging
        /// Earlier and earlier through the run: the tempo ran away.
        case rushing
        /// Only the first note of the measure was late: the hand arrived late after a move.
        case lateAfterMove
        /// Most notes of the measure were late by about the same amount: finding the keys after the click.
        case lateThroughout
        /// Most notes of the measure were early.
        case earlyThroughout
        /// Some early, some late.
        case uneven
    }

    public struct Advice: Hashable, Sendable {
        public var kind: Kind
        /// The measure (index) to work on.
        public var measureIndex: Int
        /// Typical distance from the click there, in milliseconds.
        public var offMs: Int
        /// The measures to tap the rhythm of: the measure, and for a late arrival after a move, the one before it too.
        public var tapFirst: Int
        public var tapLast: Int
        /// A slower speed to try, when the advice is to slow down.
        public var slowerPercent: Int?
    }

    /// A note this far from the click counts as off (the on-time window).
    static let offUs: Int64 = 75_000
    /// How much later (or earlier) the end of a run must be than its start to call it a drift.
    static let driftUs: Int64 = 100_000

    struct Timed { let measure: Int; let onset: Rational; let errorUs: Int64 }

    /// Advice for a graded in-time report with timing slips, or nil when timing is not the story.
    /// `measure` narrows the per-measure advice to that measure (the one the result already names); the drift check uses the whole run.
    public static func advise(report: AttemptReport, firstMeasure: Int, lastMeasure: Int, tempoPercent: Int, measure: Int? = nil) -> Advice? {
        guard report.mode == .rhythm else { return nil }
        let timed: [Timed] = report.evaluations.compactMap { e in
            guard [.onTime, .early, .late].contains(e.classification), let err = e.onsetErrorUs, let m = e.measureIndex,
                  let onset = onset(fromMatchKey: e.matchKey) else { return nil }
            return Timed(measure: m, onset: onset, errorUs: err)
        }
        guard timed.count >= 4, timed.contains(where: { abs($0.errorUs) > offUs }) else { return nil }
        let slower = tempoPercent > 50 ? max(50, tempoPercent - 10) : nil
        let lo = min(firstMeasure, lastMeasure)

        // Drift across the run: compare the typical error of the first and last thirds of the measures played.
        let byMeasure = Dictionary(grouping: timed, by: \.measure)
        let measures = byMeasure.keys.sorted()
        if measures.count >= 3 {
            let third = max(1, measures.count / 3)
            let early = median(measures.prefix(third).flatMap { byMeasure[$0]!.map(\.errorUs) })
            let late = median(measures.suffix(third).flatMap { byMeasure[$0]!.map(\.errorUs) })
            if late - early >= driftUs && late >= offUs,
               let from = measures.first(where: { median(byMeasure[$0]!.map(\.errorUs)) >= offUs }) {
                return Advice(kind: .dragging, measureIndex: from, offMs: ms(late), tapFirst: from, tapLast: from, slowerPercent: nil)
            }
            if early - late >= driftUs && late <= -offUs,
               let from = measures.first(where: { median(byMeasure[$0]!.map(\.errorUs)) <= -offUs }) {
                return Advice(kind: .rushing, measureIndex: from, offMs: ms(-late), tapFirst: from, tapLast: from, slowerPercent: nil)
            }
        }

        // One measure: the named one, or the one furthest off.
        let target = measure.flatMap { byMeasure[$0] != nil ? $0 : nil }
            ?? measures.max { badness(byMeasure[$0]!) < badness(byMeasure[$1]!) }
        guard let m = target, let notes = byMeasure[m], notes.contains(where: { abs($0.errorUs) > offUs }) else { return nil }
        let firstOnset = notes.map(\.onset).min()!
        let opening = notes.filter { $0.onset == firstOnset }
        let rest = notes.filter { $0.onset != firstOnset }
        let typical = median(notes.map(\.errorUs))
        if median(opening.map(\.errorUs)) > offUs, !rest.isEmpty, abs(median(rest.map(\.errorUs))) <= offUs {
            let before = m - 1 >= lo ? m - 1 : m
            return Advice(kind: .lateAfterMove, measureIndex: m, offMs: ms(median(opening.map(\.errorUs))), tapFirst: before, tapLast: m, slowerPercent: nil)
        }
        if typical >= offUs {
            return Advice(kind: .lateThroughout, measureIndex: m, offMs: ms(typical), tapFirst: m, tapLast: m, slowerPercent: slower)
        }
        if typical <= -offUs {
            return Advice(kind: .earlyThroughout, measureIndex: m, offMs: ms(-typical), tapFirst: m, tapLast: m, slowerPercent: nil)
        }
        let worst = notes.map { abs($0.errorUs) }.max()!
        return Advice(kind: .uneven, measureIndex: m, offMs: ms(worst), tapFirst: m, tapLast: m, slowerPercent: nil)
    }

    /// The sentence for the result panel. `name` turns a measure index into its printed number.
    public static func message(_ a: Advice, name: (Int) -> String) -> String {
        let bar = name(a.measureIndex)
        switch a.kind {
        case .dragging:
            return "You fell behind the click from measure \(bar) on, about \(a.offMs) ms by the end. Keep up with the clicks rather than waiting for your fingers; tap the rhythm of measure \(bar) to feel the beat."
        case .rushing:
            return "You sped up from measure \(bar) on, about \(a.offMs) ms ahead of the click by the end. Let each click land before you play; tap the rhythm of measure \(bar) to feel the beat."
        case .lateAfterMove:
            let from = name(a.tapFirst)
            return a.tapFirst == a.measureIndex
                ? "The first note of measure \(bar) came about \(a.offMs) ms late; the rest were on time. Have your hand over its first keys before you start."
                : "The first note of measure \(bar) came about \(a.offMs) ms late; the rest were on time. Move your hand during the last note of measure \(from), and look ahead to measure \(bar) before you reach it."
        case .lateThroughout:
            let slow = a.slowerPercent.map { " Slow to \($0)% so there is time to find each key before its click, then speed up." } ?? " Look one note ahead so each key is found before its click."
            return "Most notes in measure \(bar) came about \(a.offMs) ms after the click: the keys were being found after the beat." + slow
        case .earlyThroughout:
            return "You rushed measure \(bar), about \(a.offMs) ms ahead of the click. Count the beats aloud and wait for each click."
        case .uneven:
            return "The notes in measure \(bar) were uneven: some early, some late, up to \(a.offMs) ms. Tap its rhythm first, then play it again."
        }
    }

    /// How far off a measure was: notes outside the on-time window first, then their total distance.
    static func badness(_ notes: [Timed]) -> (Int, Int64) {
        let off = notes.filter { abs($0.errorUs) > offUs }
        return (off.count, off.reduce(0) { $0 + abs($1.errorUs) })
    }

    /// "measureIndex:midi:n/d" → n/d.
    static func onset(fromMatchKey key: String?) -> Rational? {
        guard let key, let last = key.split(separator: ":").last else { return nil }
        let parts = last.split(separator: "/")
        guard parts.count == 2, let n = Int64(parts[0]), let d = Int64(parts[1]), d != 0 else { return nil }
        return Rational(n, d)
    }

    static func median(_ xs: [Int64]) -> Int64 {
        guard !xs.isEmpty else { return 0 }
        let s = xs.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }

    static func ms(_ us: Int64) -> Int { Int((Double(us) / 1000 / 10).rounded()) * 10 }
}
