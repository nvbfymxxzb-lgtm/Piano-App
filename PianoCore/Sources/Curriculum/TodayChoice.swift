import Foundation
import PracticeEngine
import Difficulty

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
                                 continuation: resume, alsoDue: dueIds, startHere: nil, planGoalSongId: id)
        } else if let id = dueIds.first, let song = songById[id] {
            choice = TodayChoice(kind: .review, title: "Review \(song.title)", detail: "Play it once through at full speed.",
                                 reason: "It is due today. Coming back after a break is what makes a piece stick.",
                                 songId: id, step: song.steps.first { $0.kind == .wholeFull }, lessonId: nil,
                                 continuation: nil, alsoDue: Array(dueIds.dropFirst()), startHere: nil, planGoalSongId: suggested?.id)
        } else if let start {
            choice = TodayChoice(kind: .startHere, title: "Start here: \(start.title)", detail: start.summary,
                                 reason: start.reason, songId: nil, step: nil, lessonId: start.lessonId,
                                 continuation: nil, alsoDue: [], startHere: nil, planGoalSongId: suggested?.id)
        } else if let song = suggested {
            let p = songProgress(song.id)
            let next = p.nextStep(in: song.steps)
            let isStarted = !p.completedSteps.isEmpty
            let reason: String
            if isStarted {
                reason = "You are part way through this piece: \(p.stepsDone(in: song.steps)) of \(song.steps.count) steps done."
            } else if let placement = progress.placement {
                reason = song.level >= placement.startLevel
                    ? "The easiest piece you have not started at your starting level."
                    : "The easiest piece you have not started yet."
            } else {
                reason = "The easiest piece you have not started yet."
            }
            choice = TodayChoice(kind: .nextStep, title: "\(isStarted ? "Continue" : "Start") \(song.title)",
                                 detail: next.map { "Next step: \($0.title)" } ?? "Open the piece to choose a step.",
                                 reason: reason, songId: song.id, step: next, lessonId: nil,
                                 continuation: nil, alsoDue: [], startHere: nil, planGoalSongId: song.id)
        } else {
            return nil
        }
        if choice.kind != .startHere, let start {
            choice.startHere = StartHere(lessonId: start.lessonId, title: start.title, reason: start.reason)
        }
        return choice
    }

    /// The piece being learned (the most recently practised one underway); else the easiest one not yet started at the
    /// saved starting level; else the easiest one not yet started. The same rule the Songs screen used before the card.
    static func suggestedSong(songs: [SongEntry], underway: [SongEntry], progress: AppProgress,
                              started: (String) -> Bool) -> SongEntry? {
        func last(_ song: SongEntry) -> Date { progress.songs[song.id]?.lastPracticed ?? .distantPast }
        if let recent = underway.max(by: { last($0) < last($1) }) { return recent }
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

/// Short labels for what makes a piece hard (UX plan 1.2): at most two per song in the song list.
/// The full sentence stays on the song page.
public enum DifficultyTags {
    public static let limit = 2

    /// The short tag for one of `DifficultyReport.topReasons`.
    public static func short(_ reason: String) -> String {
        let r = reason.lowercased()
        if r.hasPrefix("fast notes") { return "Fast notes" }
        if r.hasPrefix("tricky rhythm") { return "Tricky rhythms" }
        if r.hasPrefix("the hands move independently") { return "Independent hands" }
        if r.hasPrefix("chords of up to") { return "Chords" }
        if r.contains("stretches") { return "Wide stretches" }
        if r.hasPrefix("quick leaps") { return "Leaps" }
        if r.hasPrefix("frequent changes of hand position") { return "Hand shifts" }
        if r.hasPrefix("sharps or flats") { return "Sharps and flats" }
        if r.hasPrefix("two melodic lines") { return "Two lines in one hand" }
        if r.hasPrefix("length") { return "Long" }
        return reason.prefix(1).uppercased() + reason.dropFirst()
    }

    /// The first two tags, hardest first, without repeats.
    public static func tags(for report: DifficultyReport) -> [String] {
        var out: [String] = []
        for reason in report.topReasons {
            let tag = short(reason)
            if !out.contains(tag) { out.append(tag) }
            if out.count == limit { break }
        }
        return out
    }
}

/// A skill a song uses that the learner has not secured yet, with a lesson for it (UX plan 1.4).
public struct SkillToLearn: Hashable, Sendable, Identifiable {
    public var skill: Skill
    public var lesson: Lesson
    /// True when the skill has some progress ("Learning"), false when it is not started.
    public var started: Bool
    public var id: String { skill.id }
}

extension ContentPack {
    /// The song's skills that are not yet Secure on the Progress screen, in the song's order, each with a lesson that
    /// teaches it: the first such lesson not yet finished, else the first. Skills with no lesson are left out.
    public func skillsToLearn(in song: SongEntry, progress: AppProgress) -> [SkillToLearn] {
        let all = lessons
        var seen: Set<String> = []
        var out: [SkillToLearn] = []
        for id in song.skillIds where seen.insert(id).inserted {
            guard let skill = skill(id) else { continue }
            let state = progress.skills[id]
            if state?.isSecure == true { continue }
            let teaching = all.filter { $0.skillIds.contains(id) }
            guard let lesson = teaching.first(where: { !(progress.lessons[$0.id]?.completed ?? false) }) ?? teaching.first else { continue }
            out.append(SkillToLearn(skill: skill, lesson: lesson, started: state != nil))
        }
        return out
    }
}
