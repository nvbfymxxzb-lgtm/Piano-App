import Foundation
import PracticeEngine

/// How far the new bars have grown for this learner: one small step of `SightReading.steps` at a time (docs/WHOLE-LESSON.md,
/// "Reading grows by itself"). Today's lesson and the Songs page's sight-reading count alike, and only the first time
/// through new bars. The numbers are guesses, not research. Read leniently: a damaged part loses only itself.
public struct ReadingProgress: Codable, Hashable, Sendable {
    /// Up after so many days with bars read without a slip; down after so many readings running with this many slips.
    static let cleanDays = 3, hardRuns = 2, manySlips = 5

    /// Nil until something was read: then the learner begins at the hardest step their level allows.
    var step: Int?
    /// The days new bars went without a slip at this step, and the readings running with many slips.
    var clean: [String] = []
    var hard = 0
    /// The day the step last changed, and the one before it: the day keeps its step, so that bars on the screen never change
    /// under the hands.
    var moved: String?
    var was = 1
    /// The bars counted last (`SightReading.Piece.mark`): the same bars again are no longer new.
    var marks: [Int] = []
    static let mostMarks = 20

    public init() {}

    /// Some new bars have been counted.
    public var hasBegun: Bool { step != nil }

    enum CodingKeys: String, CodingKey { case step, clean, hard, moved, was, marks }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ otherwise: T) -> T { (try? c.decodeIfPresent(T.self, forKey: key)) ?? otherwise }
        func inside(_ n: Int) -> Int { min(max(n, 1), SightReading.steps) }
        step = (read(.step, nil) as Int?).map(inside); was = inside(read(.was, 1)); moved = read(.moved, nil)
        clean = Array(read(.clean, []).suffix(ReadingProgress.cleanDays)); hard = min(max(read(.hard, 0), 0), ReadingProgress.hardRuns)
        marks = Array(read(.marks, []).suffix(ReadingProgress.mostMarks))
    }

    /// The step to read at on this day; `most` is the hardest the learner's own level allows.
    public func step(on day: String, most: Int) -> Int { min(moved == day ? was : step ?? most, most) }

    /// New bars were read. `most`: the hardest step the learner's level allows today.
    public mutating func record(_ piece: SightReading.Piece, _ report: AttemptReport, day: String, most: Int) {
        guard report.result.isGraded, !marks.contains(piece.mark) else { return }
        marks = marks.suffix(ReadingProgress.mostMarks - 1) + [piece.mark]
        // After a step up or down the day is over; bars of another step say nothing about this one.
        let here = step(on: day, most: most)
        guard moved != day, piece.step == here else { return }
        if step != here { step = here; clean = []; hard = 0 }
        func move(to new: Int) { was = here; step = new; moved = day; clean = []; hard = 0 }
        if report.mistakeCount >= ReadingProgress.manySlips {
            hard += 1; clean = []
            if hard >= ReadingProgress.hardRuns { if here > 1 { move(to: here - 1) } else { hard = 0 } }
        } else {
            hard = 0
            guard report.result == .pass, report.isErrorFree else { return }
            // At the hardest step allowed the days are kept: once the level is higher, one more clean reading is enough.
            if !clean.contains(day) { clean = clean.suffix(ReadingProgress.cleanDays - 1) + [day] }
            if clean.count >= ReadingProgress.cleanDays, here < most { move(to: here + 1) }
        }
    }
}
