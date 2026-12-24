import Foundation
import PracticeEngine

/// The one next thing the Today card on the Songs screen offers (UX plan 1.1). Chosen in this order:
///
/// 1. **Continue practice**: the passage the last practice plan saved (`SessionPlan.continuation`).
/// 2. **A review that is due**: the piece once through at full speed, soonest due first.
/// 3. **Start here**: the lesson the saved starting point recommends, when no piece is underway.
/// 4. **The next step** of the piece being learned, else of the suggested piece.
///
/// Other due reviews, and a start-here lesson that a higher choice outranked, are listed beside it, so nothing the
/// separate Review, Continue and Start here sections used to show becomes unreachable. Pure: the view only displays it.
public struct TodayChoice: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable { case continuePractice, review, startHere, nextStep }

    /// The piece being learned, or one at the learner's level, shown as a smaller link when it is not the main choice
    /// (the earlier "A piece at your level" and "Continue" rows).
    public struct Piece: Hashable, Sendable {
        public var songId: String
        public var title: String
        /// The song page's next step. Nil only for a song with no steps.
        public var step: LearningStep?
        /// True when some steps are done: the link then continues at the next step; otherwise it opens the song's page.
        public var started: Bool
        /// The link's text: "Continue <song>: <next step>", or "A piece at your level: <song>".
        public var label: String
    }

    /// A start-here lesson shown as a smaller link when something else is the main choice.
    public struct StartHere: Hashable, Sendable {
        public var lessonId: String
        public var title: String
        public var reason: String
    }

    public var kind: Kind
    /// The button's main line.
    public var title: String
    /// What will be played or read.
    public var detail: String
    /// One line on why this is today's choice.
    public var reason: String
    /// The song to practise (all kinds except Start here).
    public var songId: String?
    /// The step to open. Nil with a song means: open the song's page (a song with no steps), or free practice for a review.
    public var step: LearningStep?
    /// The lesson to open (Start here).
    public var lessonId: String?
    /// The practice-plan item to resume (Continue practice), with its own recording rules.
    public var continuation: SessionPlan.Item?
    /// Songs whose review is due and that are not the main choice, soonest first.
    public var alsoDue: [String]
    /// The start-here lesson, when it applies but something else is the main choice.
    public var startHere: StartHere?
    /// The suggested piece, when the main choice is about something else (a different song, or a lesson).
    public var piece: Piece?
    /// The goal the 5, 10 and 20 minute plans open with: the continued piece, else the suggested one.
    public var planGoalSongId: String?

    /// Chooses today's action. `songs` must be in library order (easiest first), as the Songs screen shows them.
    /// Returns nil only when there is nothing to suggest (no songs, or every song finished with nothing due).
    public static func make(songs: [SongEntry], progress: AppProgress, lesson: (String) -> Lesson?,
                            now: Date = Date()) -> TodayChoice? {
        let songById = Dictionary(songs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let dueIds = progress.songsDueForReview(now: now).filter { songById[$0] != nil }
        let due = Set(dueIds)
        func songProgress(_ id: String) -> SongProgress { progress.songs[id] ?? SongProgress(songId: id) }
        let started: (String) -> Bool = { !songProgress($0).completedSteps.isEmpty }
        // A piece is underway when some steps are done, not all, and it is not simply waiting for its review.
        let underway = songs.filter { song in
            guard !due.contains(song.id) else { return false }
            let p = songProgress(song.id)
            return !p.completedSteps.isEmpty && p.fraction(of: song.steps) < 1
        }

        let resume = SessionPlan.continuation(songs: songs, progress: progress)
        let suggested = suggestedSong(songs: songs, underway: underway, progress: progress, started: started)
        let start = startingLesson(songs: songs, progress: progress, anyUnderway: !underway.isEmpty,
                                   started: started, lesson: lesson)

        var choice: TodayChoice
        if let resume, let id = resume.songId, let song = songById[id], let step = resume.step {
            choice = TodayChoice(kind: .continuePractice, title: "Continue practice", detail: "\(song.title): \(step.title)",
                                 reason: continuationReason(resume), songId: id, step: step, lessonId: nil,
                                 continuation: resume, alsoDue: dueIds, startHere: nil, piece: nil, planGoalSongId: id)
        } else if let id = dueIds.first, let song = songById[id] {
            choice = TodayChoice(kind: .review, title: "Review \(song.title)", detail: "Play it once through at full speed.",
                                 reason: "It is due today. Coming back after a break is what makes a piece stick.",
                                 songId: id, step: song.steps.first { $0.kind == .wholeFull }, lessonId: nil,
                                 continuation: nil, alsoDue: Array(dueIds.dropFirst()), startHere: nil, piece: nil, planGoalSongId: suggested?.id)
        } else if let start {
            choice = TodayChoice(kind: .startHere, title: "Start here: \(start.title)", detail: start.summary,
                                 reason: start.reason, songId: nil, step: nil, lessonId: start.lessonId,
                                 continuation: nil, alsoDue: [], startHere: nil, piece: nil, planGoalSongId: suggested?.id)
        } else if let song = suggested {
            let p = songProgress(song.id)
            let next = p.nextStep(in: song.steps)
            let isStarted = !p.completedSteps.isEmpty
            let reason: String
            if isStarted {
                reason = "You are part way through this piece: \(p.stepsDone(in: song.steps)) of \(song.steps.count) steps done."
            } else if let placement = progress.placement {
                if song.level == placement.startLevel {
                    reason = "The easiest piece you have not started at your starting level (level \(song.level))."
                } else if song.level > placement.startLevel {
                    reason = "You have started every piece at your starting level, so this is the easiest one above it."
                } else {
                    reason = "You have started every piece from your starting level up, so this is the easiest one left."
                }
            } else {
                reason = "The easiest piece you have not started yet."
            }
            choice = TodayChoice(kind: .nextStep, title: "\(isStarted ? "Continue" : "Start") \(song.title)",
                                 detail: next.map { "Next step: \($0.title)" } ?? "Open the piece to choose a step.",
                                 reason: reason, songId: song.id, step: next, lessonId: nil,
                                 continuation: nil, alsoDue: [], startHere: nil, piece: nil, planGoalSongId: song.id)
        } else {
            return nil
        }
        if choice.kind != .startHere, let start {
            choice.startHere = StartHere(lessonId: start.lessonId, title: start.title, reason: start.reason)
        }
        if choice.kind != .nextStep, let song = suggested, song.id != choice.songId {
            let p = songProgress(song.id)
            let next = p.nextStep(in: song.steps)
            let isStarted = !p.completedSteps.isEmpty
            choice.piece = Piece(songId: song.id, title: song.title, step: next, started: isStarted,
                                 label: isStarted ? "Continue \(song.title)\(next.map { ": \($0.title)" } ?? "")"
                                                  : "A piece at your level: \(song.title)")
        }
        return choice
    }

    /// The piece being learned (the most recently practised one underway); else the easiest one not yet started at the
    /// saved starting level; else the easiest one not yet started. The same rule the Songs screen used before the card.
    static func suggestedSong(songs: [SongEntry], underway: [SongEntry], progress: AppProgress,
                              started: (String) -> Bool) -> SongEntry? {
        func last(_ song: SongEntry) -> Date { progress.songs[song.id]?.lastPracticed ?? .distantPast }
        if let recent = underway.max(by: { last($0) < last($1) }) { return recent }
        // A song made from chords is started by the learner, never proposed. Once under way it counts like any other.
        let songs = songs.filter { $0.origin != .chords }
        if let placement = progress.placement, let song = placement.suggestedSong(songs: songs, started: started) { return song }
        return songs.first { !started($0.id) }
    }

    struct StartLesson { var lessonId: String; var title: String; var summary: String; var reason: String }

    /// The lesson the saved starting point recommends, when no piece is already underway.
    static func startingLesson(songs: [SongEntry], progress: AppProgress, anyUnderway: Bool, started: (String) -> Bool,
                               lesson: (String) -> Lesson?) -> StartLesson? {
        guard let placement = progress.placement, !anyUnderway else { return nil }
        let recommendation = placement.recommendation(songs: songs.filter { $0.origin == .bundled }, started: started)
        guard case .lesson(let id) = recommendation.action, let found = lesson(id) else { return nil }
        return StartLesson(lessonId: id, title: found.title, summary: found.summary, reason: recommendation.reason)
    }

    static func continuationReason(_ item: SessionPlan.Item) -> String {
        if item.kind == .check { return "Your last practice went well. Now play the same passage without help." }
        // A repeat keeps the saved passage's id; a step of the song means the check passed.
        if item.step?.id == "plan-passage" { return "That passage was hard last time, so try it again." }
        return "Your check passed last time, so move on to the next step."
    }
}

extension SongProgress {
    /// How many of these steps are done. Listening counts as a step, as on the song page.
    public func stepsDone(in steps: [LearningStep]) -> Int {
        steps.reduce(0) { $0 + (completedSteps.contains($1.id) ? 1 : 0) }
    }
}

/// Both entry points present this exact snapshot. A change of goal starts a new plan.
public struct TodayLesson: Identifiable, Sendable {
    public let plan: SessionPlan
    public let title: String
    public let passage: String
    public let reason: String
    public var id: String { plan.goalSongId ?? "" }

    public var passageReviewSummary: String? {
        guard let review = plan.items.first(where: { $0.kind == .review }),
              let step = review.step, step.kind == .trouble else { return nil }
        return "\(review.title) · \(step.title)"
    }

    public static func make(choice: TodayChoice?, songs: [SongEntry], progress: AppProgress,
                            now: Date = Date()) -> TodayLesson? {
        guard let choice, let goal = songs.first(where: { $0.id == (choice.planGoalSongId ?? choice.songId) }) else { return nil }
        let plan = SessionPlan.make(length: .ten, goal: goal, songs: songs, progress: progress, now: now)
        guard let focus = plan.items.first(where: { $0.kind == .focus })?.step,
              goal.score.measures.indices.contains(focus.firstMeasure),
              goal.score.measures.indices.contains(focus.lastMeasure) else { return nil }
        let a = goal.score.measures[focus.firstMeasure].number
        let b = goal.score.measures[focus.lastMeasure].number
        let bars = a == b ? "Bar \(a)" : "Bars \(a)–\(b)"
        let hand = focus.hand == .both ? "both hands" : (focus.hand == .left ? "left hand" : "right hand")
        let reason: String
        if let review = plan.items.first(where: { $0.kind == .review }), choice.kind == .review {
            let due = songs.first { $0.id == review.songId }?.title ?? goal.title
            reason = "\(due) is due for review first. Then work on this passage."
        } else if choice.kind == .review {
            reason = "This piece is due for review today."
        } else if choice.kind == .continuePractice {
            reason = "Pick up where you left off and check the passage without help."
        } else if focus.id.hasPrefix("plan-focus-") {
            reason = "This spot has caught you more than once. Take it slowly."
        } else if choice.kind == .startHere {
            reason = "This piece fits your starting point."
        } else {
            reason = choice.reason
        }
        // A trouble spot is named by its bars ("Measures 9–10"), which the line already begins with.
        // "Phrase 1: left hand" is said as "Phrase 1": the hand is already in the line.
        let handEnding = ": \(hand)"
        let step = focus.title.hasSuffix(handEnding) ? String(focus.title.dropLast(handEnding.count)) : focus.title
        let named = focus.id.hasPrefix("plan-focus-") ? "" : " · \(step)"
        return TodayLesson(plan: plan, title: goal.title, passage: "\(bars) · \(hand)\(named)", reason: reason)
    }
}
