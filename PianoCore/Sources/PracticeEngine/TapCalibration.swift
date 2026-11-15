import Foundation

/// Tap-along timing correction (review T9).
///
/// The learner presses a key with each click. What this measures is the whole loop: the iPad's sound output,
/// the learner's own habit of anticipating or trailing the beat, and the piano's MIDI delay. It is a correction
/// for grading, not a measurement of the hardware, and the saved value changes only when two steady trials
/// agree and the learner confirms.
public enum TapCalibration {
    /// Taps further than this from every click are ignored.
    public static let windowUs: Int64 = 300_000
    /// The saved correction's range, in milliseconds.
    public static let range = -150...150

    public struct Trial: Hashable, Sendable {
        /// Clicks that had a tap near them.
        public var count: Int
        public var clicks: Int
        /// Median tap minus click, in milliseconds (positive: taps arrived after the click).
        public var medianMs: Int
        /// Median distance of each tap from that median, in milliseconds: how scattered the taps were.
        public var spreadMs: Int

        /// Enough taps, close together.
        public var isStable: Bool { count >= max(8, clicks * 2 / 3) && spreadMs <= 30 }
    }

    public static func trial(clicks: [Int64], taps: [Int64]) -> Trial {
        var offsets: [Int64] = []
        var used = Set<Int>()
        for click in clicks {
            // The nearest tap not already matched to another click.
            let candidates = taps.enumerated().filter { !used.contains($0.offset) && abs($0.element - click) < windowUs }
            guard let best = candidates.min(by: { abs($0.element - click) < abs($1.element - click) }) else { continue }
            used.insert(best.offset)
            offsets.append(best.element - click)
        }
        guard !offsets.isEmpty else { return Trial(count: 0, clicks: clicks.count, medianMs: 0, spreadMs: 0) }
        let median = offsets.sorted()[offsets.count / 2]
        let deviations = offsets.map { abs($0 - median) }.sorted()
        let spread = deviations[deviations.count / 2]
        return Trial(count: offsets.count, clicks: clicks.count, medianMs: Int((Double(median) / 1000).rounded()),
                     spreadMs: Int((Double(spread) / 1000).rounded()))
    }

    public enum KeepReason: String, Hashable, Sendable { case unstable, notRepeatable, alreadyClose, outOfRange }

    public enum Suggestion: Hashable, Sendable {
        case needMoreTrials
        case change(toMs: Int, fromMs: Int)
        case keep(currentMs: Int, reason: KeepReason)
    }

    /// Two steady trials whose medians agree within this many milliseconds count as repeatable.
    public static let agreementMs = 15
    /// A suggestion this close to the saved value is not worth changing.
    public static let closeEnoughMs = 5

    /// What to do with the saved correction after the trials so far. Uses the last two steady trials.
    public static func suggestion(trials: [Trial], currentMs: Int) -> Suggestion {
        let steady = trials.filter { $0.isStable }
        if steady.count < 2 {
            // Two finished trials and fewer than two steady: keep the old value rather than guess.
            return trials.count >= 2 ? .keep(currentMs: currentMs, reason: .unstable) : .needMoreTrials
        }
        let a = steady[steady.count - 2], b = steady[steady.count - 1]
        guard abs(a.medianMs - b.medianMs) <= agreementMs else { return .keep(currentMs: currentMs, reason: .notRepeatable) }
        let value = Int((Double(a.medianMs + b.medianMs) / 2).rounded())
        guard range.contains(value) else { return .keep(currentMs: currentMs, reason: .outOfRange) }
        guard abs(value - currentMs) > closeEnoughMs else { return .keep(currentMs: currentMs, reason: .alreadyClose) }
        return .change(toMs: value, fromMs: currentMs)
    }
}
