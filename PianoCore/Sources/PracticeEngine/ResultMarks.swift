import Foundation

/// The colours put on the written notes when an in-time run ends, in the order to draw them.
///
/// The music page draws a chord as one shape, which takes the last colour it is given; so does a repeated bar, drawn once
/// but played twice. The worst therefore comes last, or a chord with one missed note could be shown all green.
public enum ResultMarks {
    public struct Group: Equatable, Sendable {
        /// The music page's name for the mark.
        public let state: String
        public let keys: [String]
    }

    public static func make(_ report: AttemptReport) -> [Group] {
        var correct: [String] = [], late: [String] = [], missed: [String] = []
        for e in report.evaluations {
            guard let key = e.matchKey else { continue }
            switch e.classification {
            case .onTime, .hit: correct.append(key)
            case .early, .late: late.append(key)
            case .missed, .wrongPitch: missed.append(key)
            case .extra, .excluded: break
            }
        }
        return [Group(state: "correct", keys: correct), Group(state: "late", keys: late), Group(state: "missed", keys: missed)]
            .filter { !$0.keys.isEmpty }
    }
}
