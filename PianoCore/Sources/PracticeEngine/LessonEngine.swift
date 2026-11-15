import Foundation
import MusicModel

/// One step on the way to learning a song.
public struct LearningStep: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case listen, phrase, join, mix, trouble, wholeSlow, wholeFull, perform }

    public init(id: String, kind: Kind, title: String, detail: String, firstMeasure: Int, lastMeasure: Int,
                hand: HandSelection, mode: PracticeMode, tempoPercent: Int, segments: [ClosedRange<Int>]? = nil) {
        self.id = id; self.kind = kind; self.title = title; self.detail = detail; self.firstMeasure = firstMeasure
        self.lastMeasure = lastMeasure; self.hand = hand; self.mode = mode; self.tempoPercent = tempoPercent
        self.segments = segments
    }
    public var id: String
    public var kind: Kind
    public var title: String
    public var detail: String
    public var firstMeasure: Int
    public var lastMeasure: Int
    public var hand: HandSelection
    public var mode: PracticeMode
    public var tempoPercent: Int
    /// For a mix step: the phrases to rotate through.
    public var segments: [ClosedRange<Int>]?
}

public enum LearningPath {
    /// Splits a score into phrases of about four measures. A pickup joins the first phrase.
    public static func autoPhrases(_ score: Score, size: Int = 4) -> [ClosedRange<Int>] {
        guard !score.measures.isEmpty else { return [] }
        var ranges: [ClosedRange<Int>] = []
        var start = 0
        let offset = (score.measures.first?.isPickup ?? false) ? 1 : 0
        var i = offset
        while i < score.measures.count {
            let end = min(i + size - 1, score.measures.count - 1)
            ranges.append(start...end)
            start = end + 1
            i = end + 1
        }
        if ranges.isEmpty { ranges = [0...(score.measures.count - 1)] }
        // Fold a short tail into the phrase before it.
        if ranges.count > 1, let last = ranges.last, last.count < 2 {
            ranges.removeLast()
            ranges[ranges.count - 1] = ranges[ranges.count - 1].lowerBound...last.upperBound
        }
        return ranges
    }

    public static func generate(score: Score, phrases: [ClosedRange<Int>]? = nil, troubleSpots: [ClosedRange<Int>] = []) -> [LearningStep] {
        let phrases = phrases ?? autoPhrases(score)
        guard let lastMeasure = score.measures.last?.index else { return [] }
        let hasLeft = score.notes.contains { $0.hand == .left && !$0.isGrace }
        let hasRight = score.notes.contains { $0.hand == .right && !$0.isGrace }
        let twoHands = hasLeft && hasRight
        func label(_ r: ClosedRange<Int>) -> String {
            let a = score.measures[r.lowerBound].number, b = score.measures[r.upperBound].number
            return a == b ? "measure \(a)" : "measures \(a)–\(b)"
        }
        var steps: [LearningStep] = []
        steps.append(LearningStep(id: "listen", kind: .listen, title: "Listen", detail: "Hear the whole piece and follow the notes.",
                                  firstMeasure: 0, lastMeasure: lastMeasure, hand: .both, mode: .wait, tempoPercent: 100))
        for (pi, r) in phrases.enumerated() {
            let name = "Phrase \(pi + 1)"
            if twoHands {
                steps.append(LearningStep(id: "p\(pi).rh", kind: .phrase, title: "\(name): right hand", detail: "Find the notes of \(label(r)). The music waits for you.",
                                          firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: .right, mode: .wait, tempoPercent: 100))
                steps.append(LearningStep(id: "p\(pi).lh", kind: .phrase, title: "\(name): left hand", detail: "Now the left hand of \(label(r)).",
                                          firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: .left, mode: .wait, tempoPercent: 100))
            }
            steps.append(LearningStep(id: "p\(pi).both.wait", kind: .phrase, title: twoHands ? "\(name): hands together" : "\(name): find the notes",
                                      detail: "Play \(label(r)) at your own pace.",
                                      firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: .both, mode: .wait, tempoPercent: 100))
            steps.append(LearningStep(id: "p\(pi).both.60", kind: .phrase, title: "\(name): in time, slowly", detail: "Play \(label(r)) with the beat at 60% speed.",
                                      firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: .both, mode: .rhythm, tempoPercent: 60))
            steps.append(LearningStep(id: "p\(pi).both.80", kind: .phrase, title: "\(name): nearly full speed", detail: "Play \(label(r)) with the beat at 80% speed.",
                                      firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: .both, mode: .rhythm, tempoPercent: 80))
            if pi > 0 && pi % 2 == 1 {
                let joined = phrases[pi - 1].lowerBound...r.upperBound
                steps.append(LearningStep(id: "j\(pi)", kind: .join, title: "Join phrases \(pi) and \(pi + 1)", detail: "Play \(label(joined)) without stopping, at 70% speed.",
                                          firstMeasure: joined.lowerBound, lastMeasure: joined.upperBound, hand: .both, mode: .rhythm, tempoPercent: 70))
            }
        }
        if phrases.count >= 2 {
            steps.append(LearningStep(id: "mix", kind: .mix, title: "Mix the phrases",
                                      detail: "The phrases come in a changing order, each twice, at 80% speed. It feels harder than repeating one phrase, and it tends to stick better.",
                                      firstMeasure: phrases[0].lowerBound, lastMeasure: phrases[0].upperBound, hand: .both, mode: .rhythm, tempoPercent: 80,
                                      segments: phrases))
        }
        for (ti, r) in troubleSpots.enumerated() {
            steps.append(LearningStep(id: "t\(ti)", kind: .trouble, title: "Hardest spot \(ti + 1)", detail: "Extra work on \(label(r)), slowly.",
                                      firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: .both, mode: .rhythm, tempoPercent: 60))
        }
        steps.append(LearningStep(id: "whole.70", kind: .wholeSlow, title: "Whole piece, slowly", detail: "Everything joined up at 70% speed.",
                                  firstMeasure: 0, lastMeasure: lastMeasure, hand: .both, mode: .rhythm, tempoPercent: 70))
        steps.append(LearningStep(id: "whole.100", kind: .wholeFull, title: "Whole piece, full speed", detail: "The whole piece at the written tempo.",
                                  firstMeasure: 0, lastMeasure: lastMeasure, hand: .both, mode: .rhythm, tempoPercent: 100))
        steps.append(LearningStep(id: "perform", kind: .perform, title: "Perform", detail: "Play it through once more, for the music: shape the loud and soft, and keep the melody singing.",
                                  firstMeasure: 0, lastMeasure: lastMeasure, hand: .both, mode: .rhythm, tempoPercent: 100))
        return steps
    }
}

/// What the app suggests after an attempt.
public struct Suggestion: Codable, Hashable, Sendable {
    public enum Action: String, Codable, Sendable { case nextStep, repeatSame, speedUp, slowDown, shortenLoop, oneHand, checkConnection }
    public var action: Action
    public var message: String
    public var tempoPercent: Int?
    public var firstMeasure: Int?
    public var lastMeasure: Int?
    public var hand: HandSelection?

    public init(action: Action, message: String, tempoPercent: Int? = nil, firstMeasure: Int? = nil, lastMeasure: Int? = nil, hand: HandSelection? = nil) {
        self.action = action; self.message = message; self.tempoPercent = tempoPercent
        self.firstMeasure = firstMeasure; self.lastMeasure = lastMeasure; self.hand = hand
    }
}

/// Tracks a run of attempts on one passage and decides what to suggest next.
public struct Coach: Codable, Hashable, Sendable {
    public private(set) var consecutivePasses = 0
    public private(set) var consecutiveFails = 0
    public init() {}

    public mutating func reset() { consecutivePasses = 0; consecutiveFails = 0 }

    public mutating func record(_ report: AttemptReport, score: Score, firstMeasure: Int, lastMeasure: Int,
                                hand: HandSelection, tempoPercent: Int) -> Suggestion {
        switch report.result {
        case .inconclusive:
            return Suggestion(action: .checkConnection, message: "Too much of that run could not be graded, so it does not count either way. Check the piano connection and try again.")
        case .pass:
            consecutivePasses += 1; consecutiveFails = 0
            if report.mode == .rhythm && tempoPercent < 100 && consecutivePasses >= 2 && !report.assisted {
                let next = min(100, tempoPercent + 5)
                return Suggestion(action: .speedUp, message: "Two clean runs in a row. Try it a little faster, at \(next)%.", tempoPercent: next)
            }
            if consecutivePasses >= 2 || report.mode == .wait {
                return Suggestion(action: .nextStep, message: report.assisted ? "You got there with hints. Try once more without them, or move on." : "That was secure. Move on to the next step.")
            }
            return Suggestion(action: .repeatSame, message: "Clean run. Play it once more to make sure it was not luck.")
        case .fail:
            consecutiveFails += 1; consecutivePasses = 0
            let name: (Int) -> String = { score.measures.indices.contains($0) ? score.measures[$0].number : "\($0 + 1)" }
            if consecutiveFails >= 3 {
                consecutiveFails = 0
                if let worst = report.troubleMeasures.first, lastMeasure - firstMeasure >= 2 {
                    let a = max(firstMeasure, worst), b = min(lastMeasure, worst + 1)
                    return Suggestion(action: .shortenLoop, message: "Measure \(name(worst)) keeps catching you. Loop just measures \(name(a))–\(name(b)) until it settles.",
                                      firstMeasure: a, lastMeasure: b)
                }
                if report.mode == .rhythm && tempoPercent > 50 {
                    let slower = max(50, tempoPercent - 10)
                    return Suggestion(action: .slowDown, message: "Slow down to \(slower)% and get it right before speeding up again.", tempoPercent: slower)
                }
                if hand == .both {
                    return Suggestion(action: .oneHand, message: "Go back to one hand at a time for this passage.", hand: .right)
                }
            }
            if let worst = report.troubleMeasures.first {
                let missed = report.evaluations.filter { $0.measureIndex == worst && ($0.classification == .missed || $0.classification == .wrongPitch) }
                if let m = missed.first, let midi = m.expectedMidi {
                    let wrong = m.classification == .wrongPitch && m.playedMidi != nil
                    let text = wrong
                        ? "In measure \(name(worst)) you played \(MIDINote.name(m.playedMidi!)) where \(MIDINote.name(midi)) is written\(m.octaveError ? " (right note, wrong octave)" : "")."
                        : "In measure \(name(worst)) the \(MIDINote.name(midi)) was missed."
                    return Suggestion(action: .repeatSame, message: text + " Try again.")
                }
                let timing = report.evaluations.filter { $0.measureIndex == worst && ($0.classification == .late || $0.classification == .early) }
                if !timing.isEmpty {
                    let late = timing.filter { $0.classification == .late }.count * 2 >= timing.count
                    return Suggestion(action: .repeatSame, message: "The notes were right but \(late ? "late" : "early") in measure \(name(worst)). Listen to the beat and try again.")
                }
                if report.extraCount > 0 {
                    return Suggestion(action: .repeatSame, message: "There were \(report.extraCount) extra notes, most around measure \(name(worst)). Try again and play only what is written.")
                }
            }
            return Suggestion(action: .repeatSame, message: "Not quite. Try again.")
        }
    }
}

/// Saved progress on one song.
public struct SongProgress: Codable, Hashable, Sendable {
    public static let reviewIntervalsInDays = [1, 3, 7, 14, 30]
    public static let errorHistoryLength = 30

    public var songId: String
    public var completedSteps: Set<String> = []
    public var bestFullTempoPercent: Int = 0
    public var lastPracticed: Date?
    public var attempts: Int = 0
    public var userRating: Int?         // 1 too easy … 5 too hard
    /// Attempts that could be graded (not cut short by a disconnect).
    public var gradedRuns: Int = 0
    /// Graded attempts that passed.
    public var cleanRuns: Int = 0
    /// Mistakes (missed, wrong and extra notes) in recent graded attempts, oldest first.
    public var recentErrors: [Int] = []
    /// Spaced review of the whole piece once it has been played at full speed. 0 means not yet scheduled.
    public var reviewBox: Int = 0
    public var nextReview: Date?
    /// The worst measures (up to three, measure indexes) of each recent graded attempt, oldest first.
    public var troubleHistory: [[Int]] = []

    public static let troubleHistoryLength = 10

    public init(songId: String) { self.songId = songId }

    enum CodingKeys: String, CodingKey {
        case songId, completedSteps, bestFullTempoPercent, lastPracticed, attempts, userRating
        case gradedRuns, cleanRuns, recentErrors, reviewBox, nextReview, troubleHistory
    }

    /// Reads progress saved by any earlier version of the app; fields it did not have start at their defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        songId = try c.decode(String.self, forKey: .songId)
        completedSteps = try c.decodeIfPresent(Set<String>.self, forKey: .completedSteps) ?? []
        bestFullTempoPercent = try c.decodeIfPresent(Int.self, forKey: .bestFullTempoPercent) ?? 0
        lastPracticed = try c.decodeIfPresent(Date.self, forKey: .lastPracticed)
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        userRating = try c.decodeIfPresent(Int.self, forKey: .userRating)
        gradedRuns = try c.decodeIfPresent(Int.self, forKey: .gradedRuns) ?? 0
        cleanRuns = try c.decodeIfPresent(Int.self, forKey: .cleanRuns) ?? 0
        recentErrors = try c.decodeIfPresent([Int].self, forKey: .recentErrors) ?? []
        reviewBox = try c.decodeIfPresent(Int.self, forKey: .reviewBox) ?? 0
        nextReview = try c.decodeIfPresent(Date.self, forKey: .nextReview)
        troubleHistory = try c.decodeIfPresent([[Int]].self, forKey: .troubleHistory) ?? []
    }

    /// Counts an attempt. Attempts that could not be graded change nothing but the attempt count.
    public mutating func record(_ report: AttemptReport, now: Date = Date()) {
        attempts += 1
        lastPracticed = now
        guard report.result != .inconclusive else { return }
        gradedRuns += 1
        if report.result == .pass { cleanRuns += 1 }
        recentErrors.append(report.missedCount + report.wrongCount + report.extraCount)
        if recentErrors.count > SongProgress.errorHistoryLength { recentErrors.removeFirst(recentErrors.count - SongProgress.errorHistoryLength) }
        troubleHistory.append(Array(report.troubleMeasures.prefix(3)))
        if troubleHistory.count > SongProgress.troubleHistoryLength { troubleHistory.removeFirst(troubleHistory.count - SongProgress.troubleHistoryLength) }
    }

    /// Two neighbouring measures that have caused the most trouble lately, with recent attempts counting more.
    /// Nil until a spot has caught the learner in at least two different attempts.
    public func focusWindow(measureCount: Int) -> ClosedRange<Int>? {
        guard measureCount > 0 else { return nil }
        var weight = [Double](repeating: 0, count: measureCount)
        var attempts = [Set<Int>](repeating: [], count: measureCount)
        for (age, measures) in troubleHistory.reversed().enumerated() {
            let recency = 1.0 / Double(age + 1).squareRoot()
            for (rank, m) in measures.enumerated() where m >= 0 && m < measureCount {
                weight[m] += recency * (rank == 0 ? 1.0 : 0.6)
                attempts[m].insert(age)
            }
        }
        var best: (score: Double, start: Int)? = nil
        for start in 0..<measureCount {
            let end = min(start + 1, measureCount - 1)
            let score = weight[start] + (end != start ? weight[end] : 0)
            let seen = attempts[start].union(end != start ? attempts[end] : [])
            guard seen.count >= 2, score > 0 else { continue }
            if best == nil || score > best!.score + 1e-9 { best = (score, start) }
        }
        guard let start = best?.start else { return nil }
        return start...min(start + 1, measureCount - 1)
    }

    /// Share of graded attempts that passed, or nil before any.
    public var cleanRunRatio: Double? { gradedRuns == 0 ? nil : Double(cleanRuns) / Double(gradedRuns) }

    /// Average mistakes in the first and last five recent attempts, when there are at least six.
    public var errorTrend: (earlier: Double, recent: Double)? {
        guard recentErrors.count >= 6 else { return nil }
        let n = min(5, recentErrors.count / 2)
        let a = recentErrors.prefix(n), b = recentErrors.suffix(n)
        return (Double(a.reduce(0, +)) / Double(n), Double(b.reduce(0, +)) / Double(n))
    }

    /// Records a full-speed play-through of the whole piece and schedules the next review.
    /// The first pass schedules a check for tomorrow; each passed review spaces the next one further out;
    /// a failed review brings it back to tomorrow-level spacing.
    public mutating func recordFullRun(passed: Bool, now: Date = Date()) {
        if passed {
            if reviewBox == 0 { reviewBox = 1 }
            else if isReviewDue(now: now) { reviewBox = min(reviewBox + 1, SongProgress.reviewIntervalsInDays.count) }
            else { return }   // an extra run before the review is due does not move the schedule
        } else {
            guard reviewBox > 0 else { return }
            reviewBox = max(1, reviewBox - 1)
        }
        let days = SongProgress.reviewIntervalsInDays[reviewBox - 1]
        nextReview = Calendar(identifier: .gregorian).startOfDay(for: now).addingTimeInterval(Double(days) * 86_400)
    }

    public func isReviewDue(now: Date = Date()) -> Bool {
        guard reviewBox > 0, let nextReview else { return false }
        return nextReview <= now
    }

    public func fraction(of steps: [LearningStep]) -> Double {
        steps.isEmpty ? 0 : Double(steps.filter { completedSteps.contains($0.id) }.count) / Double(steps.count)
    }
    public func nextStep(in steps: [LearningStep]) -> LearningStep? { steps.first { !completedSteps.contains($0.id) } }
}

/// The order for a mixed (interleaved) practice step: every phrase a set number of times, never the same one twice in a row.
/// Research on practice schedules found mixed order felt no better at the time but was remembered better the next day.
public struct MixPlan: Codable, Hashable, Sendable {
    public let order: [Int]           // indexes into the step's segments
    public private(set) var position = 0
    public private(set) var passes: [Int: Int] = [:]
    public private(set) var attempts = 0

    public init(segmentCount: Int, rounds: Int = 2, seed: UInt64) {
        var rng = MixRandom(seed: seed)
        var order: [Int] = []
        guard segmentCount > 0 else { self.order = []; return }
        for _ in 0..<rounds {
            var round = Array(0..<segmentCount)
            for i in stride(from: round.count - 1, to: 0, by: -1) { round.swapAt(i, Int(rng.next() % UInt64(i + 1))) }
            // Avoid repeating the phrase that ended the previous round.
            if let last = order.last, round.first == last, round.count > 1 { round.swapAt(0, 1) }
            order += round
        }
        self.order = order
    }

    public var current: Int? { position < order.count ? order[position] : nil }
    public var isFinished: Bool { position >= order.count }
    public var remaining: Int { max(0, order.count - position) }

    /// Records the result for the current phrase and moves on.
    public mutating func record(passed: Bool) {
        guard let c = current else { return }
        attempts += 1
        if passed { passes[c, default: 0] += 1 }
        position += 1
    }

    /// The step counts as done when at least 80% of the mixed runs were clean and every phrase passed at least once.
    public func succeeded(segmentCount: Int) -> Bool {
        guard isFinished, attempts > 0 else { return false }
        let clean = passes.values.reduce(0, +)
        return Double(clean) >= 0.8 * Double(attempts) && (0..<segmentCount).allSatisfy { (passes[$0] ?? 0) > 0 }
    }
}

struct MixRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
