import Foundation
import PracticeEngine

/// An optional short practice plan (review T12): one goal the learner chose, one due review, one focus loop,
/// a short unassisted check and a one-tap reflection. It uses the app's existing steps, focus window and reviews,
/// adds no repetition of its own, and can be left at any point.
public struct SessionPlan: Hashable, Sendable {
    public enum Length: Int, CaseIterable, Codable, Sendable, Identifiable {
        case five = 5, ten = 10, twenty = 20
        public var id: Int { rawValue }
    }

    public enum Kind: String, Codable, Hashable, Sendable { case review, focus, check, reflect }

    public struct Item: Hashable, Sendable, Identifiable {
        public var kind: Kind
        public var songId: String?
        /// What to play. Nil for the reflection.
        public var step: LearningStep?
        public var minutes: Int
        public var title: String
        public var detail: String
        /// Played with the least help (no note names, no hints): the result counts as an unassisted check.
        public var unassisted: Bool
        public var id: String { "\(kind.rawValue)-\(songId ?? "")-\(step?.id ?? "")" }
    }

    public var length: Length
    public var goalSongId: String?
    public var items: [Item]

    /// Builds a plan. `goal` is the learner's choice (or the suggested song); `songs` the library;
    /// `progress` the saved progress, for due reviews and focus windows.
    public static func make(length: Length, goal: SongEntry?, songs: [SongEntry], progress: AppProgress, now: Date = Date()) -> SessionPlan {
        var items: [Item] = []
        let share: (review: Int, focus: Int, check: Int) = {
            switch length {
            case .five: return (1, 3, 1)
            case .ten: return (2, 6, 2)
            case .twenty: return (4, 12, 4)
            }
        }()
        // One due review, never the goal itself (the goal gets its own time).
        let due = progress.songsDueForReview(now: now).filter { $0 != goal?.id }
        if let id = due.first, let song = songs.first(where: { $0.id == id }), let full = song.steps.first(where: { $0.kind == .wholeFull }) {
            items.append(Item(kind: .review, songId: id, step: full, minutes: share.review, title: "Review: \(song.title)",
                              detail: "Once through at full speed. Coming back after a break is what makes a piece stick.", unassisted: true))
        }
        if let goal {
            let p = progress.songs[goal.id] ?? SongProgress(songId: goal.id)
            let focus = focusStep(goal, progress: p)
            items.append(Item(kind: .focus, songId: goal.id, step: focus, minutes: share.focus + (items.isEmpty ? share.review : 0),
                              title: "Focus: \(goal.title)", detail: focus.detail, unassisted: false))
            // The check plays the same passage once more without help, in time when the step allows.
            var check = focus
            check.id = focus.id + "#check"
            check.title = "Check without help"
            check.detail = "One run of the same passage, with no note names or hints. It does not need to be perfect."
            items.append(Item(kind: .check, songId: goal.id, step: check, minutes: share.check,
                              title: "Check: \(goal.title)", detail: check.detail, unassisted: true))
        }
        items.append(Item(kind: .reflect, songId: nil, step: nil, minutes: 0, title: "How did it go?",
                          detail: "One tap. It shapes the next suggestion; nothing else.", unassisted: false))
        return SessionPlan(length: length, goalSongId: goal?.id, items: items)
    }

    /// The focus loop: the trouble spot if one has shown up in two or more runs, else the next step not yet done.
    static func focusStep(_ song: SongEntry, progress: SongProgress) -> LearningStep {
        if let window = progress.focusWindow(measureCount: song.score.measures.count) {
            let a = song.score.measures[window.lowerBound].number, b = song.score.measures[window.upperBound].number
            return LearningStep(id: "plan-focus-\(window.lowerBound)-\(window.upperBound)", kind: .trouble,
                                title: "Measures \(a)–\(b)", detail: "The spot that has caught you most lately. Slowly, until it is easy, then a little faster.",
                                firstMeasure: window.lowerBound, lastMeasure: window.upperBound, hand: .both, mode: .rhythm, tempoPercent: 70)
        }
        // Review R10: the first playable step not yet done (listening is not a focus loop). Only a piece whose steps
        // are all done falls back to the whole piece at full speed.
        if let next = song.steps.first(where: { $0.kind != .listen && !progress.completedSteps.contains($0.id) }) { return next }
        return song.steps.first { $0.kind == .wholeFull } ?? song.steps.last ?? LearningStep(
            id: "plan-whole", kind: .wholeSlow, title: "The whole piece", detail: "Slowly, from the start.", firstMeasure: 0,
            lastMeasure: max(0, song.score.measures.count - 1), hand: .both, mode: .wait, tempoPercent: 100)
    }
}

extension SessionPlan.Item {
    /// What this item asks to be played. Nil for the reflection.
    public var assignment: TaskAssignment? {
        guard let songId, let step else { return nil }
        return TaskAssignment(songId: songId, step: step)
    }

    /// Review R7: an item's result comes from the exact run launched for it, never from a song's last run.
    public enum Outcome: String, Hashable, Sendable { case passed, notYet, notGraded, differentTask }

    public func outcome(of report: AttemptReport, playing spec: AttemptSpec) -> Outcome {
        guard assignment?.isSatisfied(by: spec) == true else { return .differentTask }
        switch report.result {
        case .pass: return .passed
        case .fail: return .notYet
        case .interrupted, .inconclusive: return .notGraded
        }
    }
}

/// How the session felt, in one tap.
public enum SessionReflection: String, Codable, CaseIterable, Hashable, Sendable {
    case easy, aboutRight, hard

    public var title: String {
        switch self {
        case .easy: return "Easy"
        case .aboutRight: return "About right"
        case .hard: return "Hard"
        }
    }
}

/// A finished (or left) session, kept briefly so the next one can follow on.
public struct SessionRecord: Codable, Hashable, Sendable {
    public var date: Date
    public var minutes: Int
    public var goalSongId: String?
    public var done: [SessionPlan.Kind]
    public var reflection: SessionReflection?
    public var checkPassed: Bool?

    public init(date: Date, minutes: Int, goalSongId: String?, done: [SessionPlan.Kind], reflection: SessionReflection?, checkPassed: Bool?) {
        self.date = date; self.minutes = minutes; self.goalSongId = goalSongId; self.done = done
        self.reflection = reflection; self.checkPassed = checkPassed
    }

    /// One next action for the end of a session.
    public var nextAction: String {
        switch (reflection, checkPassed) {
        case (.hard, _), (_, .some(false)):
            return "Next time: the same focus again, a little slower. That is normal: most passages take several sessions."
        case (.easy, .some(true)):
            return "Next time: move on to the next step of the piece."
        case (_, .some(true)):
            return "Next time: the same focus once more, then the next step."
        default:
            return "Next time: pick up where you left off."
        }
    }
}

/// The learner says a grade seemed wrong. Points at the exact recording on this iPad; it is only ever shared if the
/// learner exports diagnostics themselves (review T12).
public struct GradeFeedback: Codable, Hashable, Sendable {
    public var date: Date
    public var songId: String
    /// The recording's file name in the app's recordings folder.
    public var traceFile: String
    public var result: AttemptResult
    public var note: String

    public init(date: Date, songId: String, traceFile: String, result: AttemptResult, note: String = "") {
        self.date = date; self.songId = songId; self.traceFile = traceFile; self.result = result; self.note = note
    }
}
