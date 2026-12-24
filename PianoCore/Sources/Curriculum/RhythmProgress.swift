import Foundation
import PracticeEngine

/// Rhythm practice: the best result of each exercise at each speed. Kept apart from songs, skills and the practice log:
/// nothing else in the app reads it.
public struct RhythmProgress: Codable, Hashable, Sendable {
    public struct Best: Codable, Hashable, Sendable {
        /// Taps on time, of the taps the exercise has.
        public let onTime: Int
        public let taps: Int
        /// Taps missed, and taps where the rhythm has none.
        public let mistakes: Int

        public init(onTime: Int, taps: Int, mistakes: Int) { self.onTime = onTime; self.taps = taps; self.mistakes = mistakes }

        /// The result card's "Every tap in time".
        public var clean: Bool { onTime == taps && mistakes == 0 }

        /// "Every tap in time", "9 of 11 on time", "8 of 8 on time, 1 extra tap".
        public var line: String {
            if clean { return "Every tap in time" }
            let extra = onTime == taps ? ", \(mistakes) extra tap\(mistakes == 1 ? "" : "s")" : ""
            return "\(onTime) of \(taps) on time\(extra)"
        }

        fileprivate var valid: Bool { (1...1000).contains(taps) && (0...taps).contains(onTime) && (0...1_000_000).contains(mistakes) }
        fileprivate func beats(_ other: Best) -> Bool {
            if clean != other.clean { return clean }
            return (onTime - mistakes, onTime) > (other.onTime - other.mistakes, other.onTime)
        }
    }

    /// "eighths@80" (exercise and speed in beats a minute).
    private var best: [String: Best] = [:]

    public init() {}

    public var valid: Bool { best.count <= 200 && best.values.allSatisfy(\.valid) }
    public var isEmpty: Bool { best.isEmpty }

    public func best(_ exercise: String, bpm: Int) -> Best? { best["\(exercise)@\(bpm)"] }

    /// Keeps a graded run if it is the best so far at that speed. Returns whether anything changed, so that a run that
    /// changes nothing saves nothing.
    @discardableResult
    public mutating func record(_ exercise: String, bpm: Int, report: AttemptReport) -> Bool {
        guard report.result.isGraded else { return false }
        let run = Best(onTime: report.onTimeCount, taps: report.scoredCount, mistakes: report.mistakeCount)
        if let old = best(exercise, bpm: bpm), !run.beats(old) { return false }
        guard run.valid else { return false }
        best["\(exercise)@\(bpm)"] = run
        return true
    }

    public struct Next: Hashable, Sendable {
        public let exerciseID: String
        public let bpm: Int
        /// Tried before, at either speed: "Carry on"; otherwise "Start here".
        public let started: Bool
    }

    /// Where to pick up: the first exercise not yet clean at the full speed. An exercise tried only at the slower speed,
    /// and not yet clean there, carries on at the slower speed. Nil once all of them are clean.
    public func next(in exercises: [RhythmExercise] = RhythmExercise.all) -> Next? {
        for e in exercises where best(e.id, bpm: RhythmExercise.fullBPM)?.clean != true {
            let slow = best(e.id, bpm: RhythmExercise.slowBPM), full = best(e.id, bpm: RhythmExercise.fullBPM)
            let slower = full == nil && slow.map { !$0.clean } == true
            return Next(exerciseID: e.id, bpm: slower ? RhythmExercise.slowBPM : RhythmExercise.fullBPM, started: slow != nil || full != nil)
        }
        return nil
    }
}
