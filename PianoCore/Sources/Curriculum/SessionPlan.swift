import Foundation
import PracticeEngine
import TheoryKit

/// An optional short practice plan (review T12): one goal the learner chose, one due review, one focus loop,
/// a short unassisted check and a one-tap reflection. It can be left at any point.
public struct SessionPlan: Hashable, Sendable {
    public enum Length: Int, CaseIterable, Codable, Sendable, Identifiable {
        case five = 5, ten = 10, twenty = 20
        public var id: Int { rawValue }
    }

    /// `warmUp`: the goal's "Warm up in this key" (its scale, then its chords), before the focus loop. Nothing is saved
    /// to the song; it is ticked in the plan once played through.
    public enum Kind: String, Codable, Hashable, Sendable { case review, warmUp, focus, check, reflect }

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
        for id in progress.songsDueForReview(now: now) where id != goal?.id {
            guard let song = songs.first(where: { $0.id == id }),
                  let full = song.steps.first(where: { $0.kind == .wholeFull }) else { continue }
            items.append(Item(kind: .review, songId: id, step: full, minutes: share.review, title: "Review: \(song.title)",
                              detail: "Once through at full speed. Coming back after a break is what makes a piece stick.", unassisted: true))
            break
        }
        if let goal {
            let p = progress.songs[goal.id] ?? SongProgress(songId: goal.id)
            let resume = continuation(songs: [goal], progress: progress)
            var focus = resume?.step ?? focusStep(goal, progress: p)
            // A random order of phrases belongs to the song page. Use one fixed
            // passage for the plan and its check, without awarding the mix.
            if focus.kind == .mix, let bars = focus.segments?.first {
                focus = LearningStep(id: "plan-mix-phrase", kind: .trouble, title: "One phrase from the mix",
                                     detail: "Play this phrase before checking it without help.",
                                     firstMeasure: bars.lowerBound, lastMeasure: bars.upperBound,
                                     hand: focus.hand, mode: focus.mode, tempoPercent: focus.tempoPercent)
            }
            if resume?.kind == .check {
                focus.title = "Warm up the passage"
                focus.detail = "Play the passage once before the check."
            }
            if items.isEmpty,
               let review = PassageReview.next(songs: songs, progress: progress, goalID: goal.id, focus: focus, now: now) {
                let detail = "See how much you remember after a break. Play once with note names and hand cues hidden."
                var step = review.step
                step.id = "plan-passage-review"
                step.detail = detail
                items.append(Item(kind: .review, songId: review.songId, step: step, minutes: share.review,
                                  title: "Revisit \(review.title)", detail: detail, unassisted: true))
            }
            // The song page's warm-up, as the plan's first step on the goal: a minute taken from the focus loop.
            let first = goal.score.measures.first
            let key = Theory.keyName(fifths: first?.keyFifths ?? 0, minor: first?.minor ?? false)
            items.append(Item(kind: .warmUp, songId: goal.id, step: nil, minutes: 1, title: "Warm up in \(key)",
                              detail: "The scale, then the chords the piece uses most. Nothing is saved to the song.", unassisted: false))
            items.append(Item(kind: .focus, songId: goal.id, step: focus, minutes: share.focus - 1 + (items.count == 1 ? share.review : 0),
                              title: "Focus: \(goal.title)", detail: focus.detail, unassisted: false))
            let check = checkStep(focus)
            items.append(Item(kind: .check, songId: goal.id, step: check, minutes: share.check,
                              title: "Check: \(goal.title)", detail: check.detail, unassisted: true))
        }
        items.append(Item(kind: .reflect, songId: nil, step: nil, minutes: 0, title: "How did it go?",
                          detail: "One tap. It shapes the next suggestion; nothing else.", unassisted: false))
        return SessionPlan(length: length, goalSongId: goal?.id, items: items)
    }

    public static func continuation(songs: [SongEntry], progress: AppProgress) -> Item? {
        for record in progress.sessions.reversed() {
            // A later lesson has gone on with the song (`WholeLessonSession.record`): what waited before it is past.
            if record.lastPassage == nil, record.done.contains(.focus), record.goalSongId.map({ id in songs.contains { $0.id == id } }) ?? false { return nil }
            guard let song = songs.first(where: { $0.id == record.goalSongId }),
                  let passage = record.lastPassage,
                  song.score.measures.indices.contains(passage.firstMeasure),
                  song.score.measures.indices.contains(passage.lastMeasure),
                  passage.firstMeasure <= passage.lastMeasure,
                  (40...120).contains(passage.tempoPercent) else { continue }
            let kind: Kind
            let step: LearningStep
            if record.shouldRetry {
                kind = .focus
                var repeatStep = passage
                repeatStep.title = "Try the passage again"
                if repeatStep.mode == .rhythm {
                    repeatStep.tempoPercent = max(40, passage.tempoPercent - 10)
                    repeatStep.detail = "Play the same passage at \(repeatStep.tempoPercent)% speed."
                } else {
                    repeatStep.detail = "Take as much time as you need for the same notes."
                }
                step = repeatStep
            } else if record.checkPassed == true {
                let completed = progress.songs[song.id]?.settled(in: song) ?? []
                guard let next = song.steps.first(where: { $0.kind != .listen && !completed.contains($0.id) }) else { return nil }
                kind = .focus
                step = next
            } else {
                kind = .check
                step = checkStep(passage)
            }
            return Item(kind: kind, songId: song.id, step: step, minutes: 0, title: song.title,
                        detail: step.detail, unassisted: kind == .check)
        }
        return nil
    }

    private static func checkStep(_ focus: LearningStep) -> LearningStep {
        LearningStep(id: "plan-check", kind: .trouble, title: "Check without help",
                     detail: "Play the same passage with the finger numbers, drawn hands and note names hidden.",
                     firstMeasure: focus.firstMeasure, lastMeasure: focus.lastMeasure, hand: focus.hand,
                     mode: focus.mode, tempoPercent: focus.tempoPercent)
    }

    /// The focus loop: the trouble spot if one has shown up in two or more runs, else the next step not yet done.
    static func focusStep(_ song: SongEntry, progress: SongProgress) -> LearningStep {
        if let window = progress.focusWindow(measureCount: song.score.measures.count) {
            let a = song.score.measures[window.lowerBound].number, b = song.score.measures[window.upperBound].number
            return LearningStep(id: "plan-focus-\(window.lowerBound)-\(window.upperBound)", kind: .trouble,
                                title: "Bars \(a)–\(b)", detail: "The spot that has caught you most lately. Slowly, until it is easy, then a little faster.",
                                firstMeasure: window.lowerBound, lastMeasure: window.upperBound, hand: .both, mode: .rhythm, tempoPercent: 70)
        }
        // Review R10: the first playable step not yet done, nor made pointless by one that is (listening is not a focus loop). Only a piece whose steps
        // are all done falls back to the whole piece at full speed.
        let settled = progress.settled(in: song)
        if let next = song.steps.first(where: { $0.kind != .listen && !settled.contains($0.id) }) { return next }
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
        // A later passage check needs the same playing mode as the original.
        if kind == .review && step?.kind == .trouble && step?.mode != spec.mode { return .differentTask }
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
    public var lastPassage: LearningStep?
    public var focusPassed: Bool?

    public init(date: Date, minutes: Int, goalSongId: String?, done: [SessionPlan.Kind], reflection: SessionReflection?, checkPassed: Bool?,
                lastPassage: LearningStep? = nil, focusPassed: Bool? = nil) {
        self.date = date; self.minutes = minutes; self.goalSongId = goalSongId; self.done = done
        self.reflection = reflection; self.checkPassed = checkPassed
        self.lastPassage = lastPassage; self.focusPassed = focusPassed
    }

    /// Freeze the passage that was actually played, including a faster speed the learner chose.
    public static func passage(played spec: AttemptSpec) -> LearningStep {
        LearningStep(id: "plan-passage", kind: .trouble, title: "Practice passage", detail: "Play this passage again.",
                     firstMeasure: spec.firstMeasure, lastMeasure: spec.lastMeasure, hand: spec.hand,
                     mode: spec.mode, tempoPercent: spec.tempoPercent)
    }

    /// One next action for the end of a session.
    public var nextAction: String {
        if let lastPassage {
            if shouldRetry {
                if lastPassage.mode == .wait { return "Next time, try the same passage at your own pace." }
                if lastPassage.tempoPercent > 40 { return "Next time, try the same passage at a slower speed." }
                return "Next time, try the same passage again."
            }
            if checkPassed == true { return "Next time, try the next practice step." }
            return "Next time, try the same passage with the finger numbers and drawn hands hidden."
        }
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

    fileprivate var shouldRetry: Bool {
        reflection == .hard || (checkPassed ?? focusPassed) == false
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
