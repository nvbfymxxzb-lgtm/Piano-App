import Foundation
import MusicModel

/// One step on the way to learning a song.
public struct LearningStep: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case listen, phrase, join, mix, trouble, wholeSlow, wholeFull, perform
        /// An easier version of the whole piece (melody only, or melody and bass). Not one of the song's own steps:
        /// its progress is kept apart and never counts towards them.
        case easier
    }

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
            return a == b ? "bar \(a)" : "bars \(a)–\(b)"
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

/// What a run earned, so the advice after a pass never sends the learner on from a step the run did not tick (audit
/// finding 2, 16 December 2026: after a free-practice pass the card said "on to the next step").
public enum RunCredit: String, Codable, Sendable {
    /// The run was the task the screen was opened on (a song's step, a plan's or a lesson's): a pass completes it.
    case step
    /// The screen is on a step, but the run's hand, mode, speed or bars were not the step's: free practice.
    case offStep
    /// No step on the screen (a loop tapped on the music, Practise bar N, free practice of the piece).
    case noStep
}

/// What the app suggests after an attempt.
public struct Suggestion: Codable, Hashable, Sendable {
    /// `backToStep`: free practice passed on a step's screen; the step's own bars, hand, mode and speed come back.
    public enum Action: String, Codable, Sendable { case nextStep, repeatSame, speedUp, slowDown, shortenLoop, oneHand, checkConnection, backToStep }
    public var action: Action
    public var message: String
    public var tempoPercent: Int?
    public var firstMeasure: Int?
    public var lastMeasure: Int?
    public var hand: HandSelection?
    /// Measures to tap the rhythm of, offered beside the main button when the trouble was timing.
    public var tapFirstMeasure: Int?
    public var tapLastMeasure: Int?

    public init(action: Action, message: String, tempoPercent: Int? = nil, firstMeasure: Int? = nil, lastMeasure: Int? = nil, hand: HandSelection? = nil,
                tapFirstMeasure: Int? = nil, tapLastMeasure: Int? = nil) {
        self.action = action; self.message = message; self.tempoPercent = tempoPercent
        self.firstMeasure = firstMeasure; self.lastMeasure = lastMeasure; self.hand = hand
        self.tapFirstMeasure = tapFirstMeasure; self.tapLastMeasure = tapLastMeasure
    }
}

/// Tracks a run of attempts on one passage and decides what to suggest next.
public struct Coach: Codable, Hashable, Sendable {
    public private(set) var consecutivePasses = 0
    public private(set) var consecutiveFails = 0
    /// Passes in a row with no mistakes and no hints (review R9: "clean" means this, not just "passed").
    public private(set) var consecutiveCleanPasses = 0
    public init() {}

    public mutating func reset() { consecutivePasses = 0; consecutiveFails = 0; consecutiveCleanPasses = 0 }

    /// `credit`: what the run earned (`RunCredit`). Only a run that was the step's own task is sent on to the next step;
    /// a free-practice pass on a step's screen is offered the step again, and one with no step simply once more.
    public mutating func record(_ report: AttemptReport, score: Score, firstMeasure: Int, lastMeasure: Int,
                                hand: HandSelection, tempoPercent: Int, credit: RunCredit = .step) -> Suggestion {
        switch report.result {
        case .interrupted:
            return Suggestion(action: .checkConnection, message: "The piano disconnected, so this run was stopped and not graded. Nothing counts against you. Reconnect and start again.")
        case .inconclusive:
            if report.rewound {
                return Suggestion(action: .repeatSame, message: "You went back in the music, so this run is practice only. It does not count as a play-through. Play it straight through when you want it to count.")
            }
            return Suggestion(action: .repeatSame, message: "Too little of this passage can be graded (it has notation the app does not check), so this run does not count either way.")
        case .pass:
            consecutivePasses += 1; consecutiveFails = 0
            consecutiveCleanPasses = report.isErrorFree ? consecutiveCleanPasses + 1 : 0
            if report.mode == .rhythm && tempoPercent < 100 && consecutiveCleanPasses >= 2 {
                let next = min(100, tempoPercent + 5)
                return Suggestion(action: .speedUp, message: "Two runs in a row with no mistakes. Try it a little faster, at \(next)%.", tempoPercent: next)
            }
            if report.mode == .rhythm && tempoPercent < 100 && consecutivePasses >= 2 {
                return Suggestion(action: .repeatSame, message: "Passed twice, with slips. Once more at this speed, aiming for no mistakes, before going faster.")
            }
            if consecutivePasses >= 2 || report.mode == .wait {
                // The headline's sentence first, so the card shows only what follows it (`ResultCardText.line`).
                let opener = report.assisted ? "You got there with hints."
                    : report.isErrorFree ? "No mistakes."
                    : "Passed, with \(report.mistakeCount) slip\(report.mistakeCount == 1 ? "" : "s")."
                switch credit {
                case .step: break
                case .offStep:
                    return Suggestion(action: .backToStep, message: "\(opener) This was free practice, so the step is not ticked yet.")
                case .noStep:
                    return Suggestion(action: .repeatSame, message: report.assisted ? "\(opener) Try once more without them."
                                      : report.isErrorFree ? "\(opener) Every note right."
                                      : "\(opener) Once more, aiming for no mistakes.")
                }
                return Suggestion(action: .nextStep, message: report.assisted ? "You got there with hints. Try once more without them, or move on."
                                  : report.isErrorFree ? "No mistakes. Every note right: on to the next step."
                                  : "Passed, with \(report.mistakeCount) slip\(report.mistakeCount == 1 ? "" : "s"). Move on, or play it once more for no mistakes.")
            }
            return Suggestion(action: .repeatSame, message: report.isErrorFree
                              ? "No mistakes. Play it once more to make it stick."
                              : "Passed, with \(report.mistakeCount) slip\(report.mistakeCount == 1 ? "" : "s"). Once more, aiming for no mistakes.")
        case .fail:
            consecutiveFails += 1; consecutivePasses = 0; consecutiveCleanPasses = 0
            let name: (Int) -> String = { score.measures.indices.contains($0) ? score.measures[$0].number : "\($0 + 1)" }
            if consecutiveFails >= 3 {
                consecutiveFails = 0
                if let worst = report.troubleMeasures.first, lastMeasure - firstMeasure >= 2 {
                    let a = max(firstMeasure, worst), b = min(lastMeasure, worst + 1)
                    return Suggestion(action: .shortenLoop, message: "Bar \(name(worst)) keeps catching you. Loop just bars \(name(a))–\(name(b)) until it settles.",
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
                    // Named as the music writes them: B♭, not A♯, in a flat key (audit finding 5).
                    let written = score.spelledName(midi, attackId: m.expectedId)
                    let text = wrong
                        ? "In bar \(name(worst)) you played \(score.spelledName(m.playedMidi!)) where \(written) is written\(m.octaveError ? " (right note, wrong octave)" : "")."
                        : "In bar \(name(worst)) the \(written) was missed."
                    return Suggestion(action: .repeatSame, message: text + " Try again.")
                }
                if let advice = TimingAdvice.advise(report: report, firstMeasure: firstMeasure, lastMeasure: lastMeasure,
                                                    tempoPercent: tempoPercent, measure: worst) {
                    let text = TimingAdvice.message(advice, name: name)
                    if let slower = advice.slowerPercent {
                        return Suggestion(action: .slowDown, message: text, tempoPercent: slower,
                                          tapFirstMeasure: advice.tapFirst, tapLastMeasure: advice.tapLast)
                    }
                    return Suggestion(action: .repeatSame, message: text, tapFirstMeasure: advice.tapFirst, tapLastMeasure: advice.tapLast)
                }
                if report.extraCount > 0 {
                    return Suggestion(action: .repeatSame, message: "There were \(report.extraCount) extra notes, most around bar \(name(worst)). Try again and play only what is written.")
                }
            }
            return Suggestion(action: .repeatSame, message: "Not quite. Try again.")
        }
    }
}

/// What was practised in one attempt, so results are only compared with like.
public struct RunContext: Codable, Hashable, Sendable {
    public var firstMeasure: Int
    public var lastMeasure: Int
    public var hand: HandSelection
    public var mode: PracticeMode
    public var tempoPercent: Int
    public var helpLevel: String
    /// Note names were on screen by setting during the run (review R8). Older records: unknown, read as false.
    public var noteNamesShown: Bool
    public init(firstMeasure: Int, lastMeasure: Int, hand: HandSelection, mode: PracticeMode, tempoPercent: Int, helpLevel: String,
                noteNamesShown: Bool = false) {
        self.firstMeasure = firstMeasure; self.lastMeasure = lastMeasure; self.hand = hand; self.mode = mode
        self.tempoPercent = tempoPercent; self.helpLevel = helpLevel; self.noteNamesShown = noteNamesShown
    }

    enum CodingKeys: String, CodingKey { case firstMeasure, lastMeasure, hand, mode, tempoPercent, helpLevel, noteNamesShown }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        firstMeasure = try c.decode(Int.self, forKey: .firstMeasure); lastMeasure = try c.decode(Int.self, forKey: .lastMeasure)
        hand = try c.decode(HandSelection.self, forKey: .hand); mode = try c.decode(PracticeMode.self, forKey: .mode)
        tempoPercent = try c.decode(Int.self, forKey: .tempoPercent); helpLevel = try c.decode(String.self, forKey: .helpLevel)
        noteNamesShown = try c.decodeIfPresent(Bool.self, forKey: .noteNamesShown) ?? false
    }
    /// Same passage, hand and mode. Tempo and help may change as the learner progresses.
    public func isComparable(to other: RunContext) -> Bool {
        firstMeasure == other.firstMeasure && lastMeasure == other.lastMeasure && hand == other.hand && mode == other.mode
    }
    public var span: Int { lastMeasure - firstMeasure + 1 }
}

/// One graded attempt, kept briefly for trends.
public struct RunRecord: Codable, Hashable, Sendable {
    public var date: Date
    public var context: RunContext?
    public var passed: Bool
    public var errorFree: Bool
    public var mistakes: Int
    /// Acquisition (practising) or retention (a later, unassisted check). Nil for runs saved before this was tracked.
    public var phase: PracticePhase?
    /// Whether a hint actually appeared. Unknown on older runs.
    public var assisted: Bool? = nil
}

/// Review T12. Immediate repeats build a passage up (acquisition); the first unassisted run on a later day shows
/// whether it stayed (retention). The two are never mixed in one ratio.
public enum PracticePhase: String, Codable, Hashable, Sendable {
    case acquisition, retention

    /// Retention, a later check (review R8, docs/GRADING.md "Later check"): no hint triggered and no note names on
    /// screen, the same passage, hand and mode as a run from an earlier calendar day, at that run's speed or faster
    /// (it is compared with the latest such run). Runs earlier the same day only matter when they would make this one
    /// a repeat: one at this speed or faster, or one that was already a later check. So a slower warm-up does not stop
    /// the full-speed run after it counting (audit finding 7). A slower or helped run is practice.
    public static func classify(assisted: Bool, context: RunContext?, previous: [RunRecord], now: Date) -> PracticePhase {
        guard !assisted, let context, !context.noteNamesShown else { return .acquisition }
        let cal = Calendar(identifier: .gregorian)
        let today = cal.startOfDay(for: now)
        var earlierDay = false
        for run in previous {
            guard let c = run.context, c.isComparable(to: context) else { continue }
            if run.date >= today {
                // Already played today at this speed or faster, or already checked today: a repeat, so practice.
                if c.tempoPercent >= context.tempoPercent || run.phase == .retention { return .acquisition }
            } else if c.tempoPercent <= context.tempoPercent {
                earlierDay = true
            }
        }
        return earlierDay ? .retention : .acquisition
    }
}

/// Saved progress on one song.
///
/// Definitions: a *graded* run passed or failed (interrupted and ungradable runs are not graded). *Passed* allows a
/// small number of slips. *Error-free* means no missed, wrong or extra notes and no hints. Progress files from before
/// November 15, 2026 recorded passes under the name "cleanRuns"; they load as passes, and error-free data for those runs
/// is reported as unknown rather than estimated.
public struct SongProgress: Codable, Hashable, Sendable {
    public static let reviewIntervalsInDays = [1, 3, 7, 14, 30]
    public static let historyLength = 40

    public var songId: String
    public var completedSteps: Set<String> = []
    public var bestFullTempoPercent: Int = 0
    public var lastPracticed: Date?
    /// Every attempt that reached a result, graded or not.
    public var attempts: Int = 0
    public var userRating: Int?         // 1 too easy … 5 too hard
    public var gradedRuns: Int = 0
    public var passedRuns: Int = 0
    public var errorFreeRuns: Int = 0
    /// Graded runs recorded before error-free runs were tracked separately (unknown whether they were error-free).
    public var legacyRunsWithoutErrorFreeData: Int = 0
    /// Attempts stopped by a disconnect. Counted separately; never graded.
    public var interruptedRuns: Int = 0
    /// Later unassisted checks (see PracticePhase), and how many of them passed.
    public var retentionChecks: Int = 0
    public var retentionPasses: Int = 0
    /// Recent graded attempts with what was practised, oldest first.
    public var recentRuns: [RunRecord] = []
    var phraseArchive: [String: PhraseRecord] = [:]
    /// Spaced review of the whole piece once it has been played at full speed. 0 means not yet scheduled.
    public var reviewBox: Int = 0
    public var nextReview: Date?
    /// The worst measures (up to three, measure indexes) of each recent graded attempt, oldest first.
    public var troubleHistory: [[Int]] = []

    public static let troubleHistoryLength = 10

    public init(songId: String) { self.songId = songId }

    enum CodingKeys: String, CodingKey {
        case songId, completedSteps, bestFullTempoPercent, lastPracticed, attempts, userRating
        case gradedRuns, passedRuns, errorFreeRuns, legacyRunsWithoutErrorFreeData, interruptedRuns, recentRuns
        case reviewBox, nextReview, troubleHistory, retentionChecks, retentionPasses, phraseArchive
        case cleanRuns   // read only: the pre-November-15 name for passed runs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        songId = try c.decode(String.self, forKey: .songId)
        completedSteps = try c.decodeIfPresent(Set<String>.self, forKey: .completedSteps) ?? []
        bestFullTempoPercent = try c.decodeIfPresent(Int.self, forKey: .bestFullTempoPercent) ?? 0
        lastPracticed = try c.decodeIfPresent(Date.self, forKey: .lastPracticed)
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        userRating = try c.decodeIfPresent(Int.self, forKey: .userRating)
        gradedRuns = try c.decodeIfPresent(Int.self, forKey: .gradedRuns) ?? 0
        if let passed = try c.decodeIfPresent(Int.self, forKey: .passedRuns) {
            passedRuns = passed
            errorFreeRuns = try c.decodeIfPresent(Int.self, forKey: .errorFreeRuns) ?? 0
            legacyRunsWithoutErrorFreeData = try c.decodeIfPresent(Int.self, forKey: .legacyRunsWithoutErrorFreeData) ?? 0
        } else {
            // Older file: its "clean" runs were passes; whether any were error-free is unknown.
            passedRuns = try c.decodeIfPresent(Int.self, forKey: .cleanRuns) ?? 0
            errorFreeRuns = 0
            legacyRunsWithoutErrorFreeData = gradedRuns
        }
        interruptedRuns = try c.decodeIfPresent(Int.self, forKey: .interruptedRuns) ?? 0
        retentionChecks = try c.decodeIfPresent(Int.self, forKey: .retentionChecks) ?? 0
        retentionPasses = try c.decodeIfPresent(Int.self, forKey: .retentionPasses) ?? 0
        phraseArchive = try c.decodeIfPresent([String: PhraseRecord].self, forKey: .phraseArchive) ?? [:]
        recentRuns = try c.decodeIfPresent([RunRecord].self, forKey: .recentRuns) ?? []
        reviewBox = try c.decodeIfPresent(Int.self, forKey: .reviewBox) ?? 0
        nextReview = try c.decodeIfPresent(Date.self, forKey: .nextReview)
        troubleHistory = try c.decodeIfPresent([[Int]].self, forKey: .troubleHistory) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(songId, forKey: .songId)
        try c.encode(completedSteps, forKey: .completedSteps)
        try c.encode(bestFullTempoPercent, forKey: .bestFullTempoPercent)
        try c.encodeIfPresent(lastPracticed, forKey: .lastPracticed)
        try c.encode(attempts, forKey: .attempts)
        try c.encodeIfPresent(userRating, forKey: .userRating)
        try c.encode(gradedRuns, forKey: .gradedRuns)
        try c.encode(passedRuns, forKey: .passedRuns)
        try c.encode(errorFreeRuns, forKey: .errorFreeRuns)
        try c.encode(legacyRunsWithoutErrorFreeData, forKey: .legacyRunsWithoutErrorFreeData)
        try c.encode(interruptedRuns, forKey: .interruptedRuns)
        try c.encode(retentionChecks, forKey: .retentionChecks)
        try c.encode(retentionPasses, forKey: .retentionPasses)
        if !phraseArchive.isEmpty { try c.encode(phraseArchive, forKey: .phraseArchive) }
        try c.encode(recentRuns, forKey: .recentRuns)
        try c.encode(reviewBox, forKey: .reviewBox)
        try c.encodeIfPresent(nextReview, forKey: .nextReview)
        try c.encode(troubleHistory, forKey: .troubleHistory)
    }

    /// Counts an attempt. Only graded runs change the run counts, trends and trouble spots.
    public mutating func record(_ report: AttemptReport, context: RunContext? = nil, now: Date = Date(),
                                phrases: [ClosedRange<Int>] = []) {
        attempts += 1
        lastPracticed = now
        if report.result == .interrupted { interruptedRuns += 1; return }
        guard report.result.isGraded else { return }
        gradedRuns += 1
        if report.result == .pass { passedRuns += 1 }
        if report.isErrorFree { errorFreeRuns += 1 }
        let phase = PracticePhase.classify(assisted: report.assisted, context: context, previous: recentRuns, now: now)
        if phase == .retention { retentionChecks += 1; if report.result == .pass { retentionPasses += 1 } }
        recentRuns.append(RunRecord(date: now, context: context, passed: report.result == .pass, errorFree: report.isErrorFree,
                                    mistakes: report.mistakeCount, phase: phase, assisted: report.assisted))
        if recentRuns.count > SongProgress.historyLength {
            let excess = recentRuns.count - SongProgress.historyLength
            for run in recentRuns.prefix(excess) { PhraseRecord.apply(run, phrases: phrases, to: &phraseArchive) }
            recentRuns.removeFirst(excess)
        }
        troubleHistory.append(Array(report.troubleMeasures.prefix(3)))
        if troubleHistory.count > SongProgress.troubleHistoryLength { troubleHistory.removeFirst(troubleHistory.count - SongProgress.troubleHistoryLength) }
    }

    /// Share of graded runs that passed, or nil before any.
    public var passRatio: Double? { gradedRuns == 0 ? nil : Double(passedRuns) / Double(gradedRuns) }

    /// Share of tracked graded runs with no mistakes and no hints. Nil when there is no evidence yet.
    public var errorFreeRatio: Double? {
        let tracked = gradedRuns - legacyRunsWithoutErrorFreeData
        return tracked <= 0 ? nil : Double(errorFreeRuns) / Double(tracked)
    }

    /// The context practised most often (ties go to the longer passage): the one worth showing a trend for.
    public var mainContext: RunContext? {
        var groups: [(RunContext, Int)] = []
        for r in recentRuns {
            guard let c = r.context else { continue }
            if let i = groups.firstIndex(where: { $0.0.isComparable(to: c) }) { groups[i].1 += 1 } else { groups.append((c, 1)) }
        }
        return groups.max { ($0.1, $0.0.span) < ($1.1, $1.0.span) }?.0
    }

    /// Average mistakes in the earlier and later halves (up to five runs each) of runs comparable with `context`.
    /// Nil until there are at least six such runs.
    public func errorTrend(for context: RunContext) -> (earlier: Double, recent: Double)? {
        let runs = recentRuns.filter { $0.context.map { $0.isComparable(to: context) } ?? false }
        guard runs.count >= 6 else { return nil }
        let n = min(5, runs.count / 2)
        let a = runs.prefix(n).map { $0.mistakes }, b = runs.suffix(n).map { $0.mistakes }
        return (Double(a.reduce(0, +)) / Double(n), Double(b.reduce(0, +)) / Double(n))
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

    /// Records a full-speed play-through of the whole piece and schedules the next review.
    /// The first pass schedules a check for tomorrow; each review passed with no mistakes spaces the next one further
    /// out; a review passed with a slip or two (`clean` false) comes back after the same gap; a failed review steps
    /// back one gap. A run before the review is due never moves the schedule, passed or failed (the owner's choice,
    /// 24 December 2026).
    public mutating func recordFullRun(passed: Bool, clean: Bool = true, now: Date = Date()) {
        if reviewBox == 0 {
            guard passed else { return }
            reviewBox = 1
        } else {
            // A piece in the schedule whose date was lost (a damaged file) gets a new one from its next full run.
            guard nextReview == nil || isReviewDue(now: now) else { return }
            if !passed { reviewBox = max(1, reviewBox - 1) }
            else if clean { reviewBox = min(reviewBox + 1, SongProgress.reviewIntervalsInDays.count) }
        }
        let days = SongProgress.reviewIntervalsInDays[reviewBox - 1]
        let cal = Calendar(identifier: .gregorian)
        nextReview = cal.date(byAdding: .day, value: days, to: cal.startOfDay(for: now))
    }

    public func isReviewDue(now: Date = Date()) -> Bool {
        guard reviewBox > 0, let nextReview else { return false }
        return nextReview <= now
    }

    /// When the next review is, counted in calendar days as the schedule is: "tomorrow", "in 3 days". Nil when none is
    /// to come.
    public func nextReviewText(now: Date = Date()) -> String? {
        guard reviewBox > 0, let nextReview else { return nil }
        let cal = Calendar(identifier: .gregorian)
        guard let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: nextReview)).day,
              days > 0 else { return nil }
        return days == 1 ? "tomorrow" : "in \(days) days"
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
