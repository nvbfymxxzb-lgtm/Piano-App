import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Difficulty
@testable import Curriculum

/// UX plan 1.1, 1.2 and 1.4: the Today card's choice, the song list's step count and tags, and "New in this piece".
final class TodayChoiceTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    lazy var songs = ContentPack.ranked(pack.songs)
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var twoDaysAgo: Date { now.addingTimeInterval(-2 * 86_400) }

    func choose(_ progress: AppProgress, songs: [SongEntry]? = nil) -> TodayChoice? {
        TodayChoice.make(songs: songs ?? self.songs, progress: progress, lesson: { self.pack.lesson($0) }, now: now)
    }

    /// A song played through cleanly two days ago, so its next-day review is due now.
    func markDue(_ song: SongEntry, in progress: inout AppProgress) {
        var p = progress.songs[song.id] ?? SongProgress(songId: song.id)
        p.completedSteps = Set(song.steps.map(\.id))
        p.lastPracticed = twoDaysAgo
        p.recordFullRun(passed: true, now: twoDaysAgo)
        progress.songs[song.id] = p
    }

    func markUnderway(_ song: SongEntry, steps: Int, lastPracticed: Date, in progress: inout AppProgress) {
        var p = SongProgress(songId: song.id)
        p.completedSteps = Set(song.steps.prefix(steps).map(\.id))
        p.lastPracticed = lastPracticed
        progress.songs[song.id] = p
    }

    func savedSession(_ song: SongEntry, in progress: inout AppProgress) {
        let phrase = song.steps.first { $0.kind == .phrase }!
        let played = AttemptSpec(songId: song.id, firstMeasure: phrase.firstMeasure, lastMeasure: phrase.lastMeasure,
                                 hand: phrase.hand, mode: phrase.mode, tempoPercent: phrase.tempoPercent, helpLevel: "little")
        progress.recordSession(SessionRecord(date: twoDaysAgo, minutes: 5, goalSongId: song.id, done: [.focus],
                                             reflection: .easy, checkPassed: nil, lastPassage: SessionRecord.passage(played: played),
                                             focusPassed: true))
    }

    // MARK: Empty

    func testNothingToSuggestWithNoSongs() {
        XCTAssertNil(choose(AppProgress(), songs: []))
    }

    func testNothingToSuggestWhenEverySongIsFinishedAndNothingIsDue() {
        var progress = AppProgress()
        for song in songs {
            var p = SongProgress(songId: song.id)
            p.completedSteps = Set(song.steps.map(\.id))
            progress.songs[song.id] = p
        }
        XCTAssertNil(choose(progress))
    }

    // MARK: 1. Continue practice

    func testContinuePracticeComesFirstAndKeepsEveryDueReviewReachable() throws {
        var progress = AppProgress()
        let goal = songs[2], dueA = songs[0], dueB = songs[1]
        savedSession(goal, in: &progress)
        markDue(dueA, in: &progress)
        markDue(dueB, in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .continuePractice)
        XCTAssertEqual(choice.continuation, SessionPlan.continuation(songs: songs, progress: progress))
        XCTAssertEqual(choice.songId, goal.id)
        XCTAssertEqual(choice.step, choice.continuation?.step)
        XCTAssertEqual(choice.title, "Continue practice")
        XCTAssertTrue(choice.detail.hasPrefix(goal.title))
        XCTAssertTrue(choice.reason.contains("without help"), "a successful focus run leads to a check")
        XCTAssertEqual(Set(choice.alsoDue), [dueA.id, dueB.id])
        XCTAssertEqual(choice.planGoalSongId, goal.id)
    }

    func testContinuePracticeSaysWhyForARetry() throws {
        var progress = AppProgress()
        let goal = songs[0]
        let phrase = try XCTUnwrap(goal.steps.first { $0.kind == .phrase })
        let played = AttemptSpec(songId: goal.id, firstMeasure: phrase.firstMeasure, lastMeasure: phrase.lastMeasure,
                                 hand: .right, mode: .rhythm, tempoPercent: 80, helpLevel: "little")
        progress.recordSession(SessionRecord(date: twoDaysAgo, minutes: 5, goalSongId: goal.id, done: [.focus],
                                             reflection: .hard, checkPassed: nil, lastPassage: SessionRecord.passage(played: played)))
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .continuePractice)
        XCTAssertEqual(choice.step?.tempoPercent, 70)
        XCTAssertTrue(choice.reason.contains("hard last time"))
    }

    // MARK: 2. Review

    func testDueReviewComesNextAndTheOthersAreListed() throws {
        var progress = AppProgress()
        let first = songs[0], second = songs[3]
        markDue(first, in: &progress)
        markDue(second, in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        let soonest = progress.songsDueForReview(now: now)
        XCTAssertEqual(choice.kind, .review)
        XCTAssertEqual(choice.songId, soonest.first)
        XCTAssertEqual(choice.step?.kind, .wholeFull, "a review is the whole piece at full speed")
        XCTAssertEqual(choice.alsoDue, Array(soonest.dropFirst()))
        XCTAssertEqual(choice.alsoDue.count, 1)
        XCTAssertNil(choice.continuation)
        XCTAssertFalse(choice.reason.isEmpty)
    }

    func testReviewOutranksStartHereButStartHereStaysReachable() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile()
        markDue(songs[0], in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .review)
        XCTAssertEqual(choice.startHere?.lessonId, PlacementProfile.readingLesson)
        XCTAssertFalse(choice.startHere?.reason.isEmpty ?? true)
    }

    func testReviewOfASongNoLongerInTheLibraryIsSkipped() {
        var progress = AppProgress()
        markDue(songs[0], in: &progress)
        let rest = Array(songs.dropFirst())
        let choice = choose(progress, songs: rest)
        XCTAssertNotEqual(choice?.kind, .review)
        XCTAssertEqual(choice?.alsoDue, [])
    }

    // MARK: 3. Start here

    func testStartHereLessonWhenNoPieceIsUnderway() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile()
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .startHere)
        XCTAssertEqual(choice.lessonId, PlacementProfile.readingLesson)
        let lesson = try XCTUnwrap(pack.lesson(PlacementProfile.readingLesson))
        XCTAssertTrue(choice.title.contains(lesson.title))
        XCTAssertNil(choice.songId)
        XCTAssertNil(choice.startHere, "not repeated as a second link")
        XCTAssertNotNil(choice.planGoalSongId, "the practice plan still has a goal")
    }

    func testStartHereStepsAsideOnceAPieceIsUnderway() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile()
        let song = songs[4]
        markUnderway(song, steps: 2, lastPracticed: twoDaysAgo, in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .nextStep)
        XCTAssertEqual(choice.songId, song.id)
        XCTAssertNil(choice.startHere)
    }

    func testStartingPointThatRecommendsASongGoesToThatLevelsNextStep() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(canDo: Set(PlacementProfile.statements.map(\.id)))
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .nextStep)
        let song = try XCTUnwrap(songs.first { $0.id == choice.songId })
        XCTAssertEqual(song.level, progress.placement?.startLevel)
        XCTAssertTrue(choice.reason.contains("starting level"))
    }

    // MARK: 4. Next step

    func testNextStepOfTheMostRecentPieceUnderway() throws {
        var progress = AppProgress()
        let older = songs[1], recent = songs[5]
        markUnderway(older, steps: 1, lastPracticed: twoDaysAgo, in: &progress)
        markUnderway(recent, steps: 3, lastPracticed: now, in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .nextStep)
        XCTAssertEqual(choice.songId, recent.id)
        XCTAssertEqual(choice.step, recent.steps[3], "the song page's next step")
        XCTAssertEqual(choice.title, "Continue \(recent.title)")
        XCTAssertTrue(choice.reason.contains("3 of \(recent.steps.count) steps"))
        XCTAssertEqual(choice.planGoalSongId, recent.id)
    }

    func testFirstTimeStartsTheEasiestPieceWithItsFirstStep() throws {
        let choice = try XCTUnwrap(choose(AppProgress()))
        XCTAssertEqual(choice.kind, .nextStep)
        XCTAssertEqual(choice.songId, songs[0].id)
        XCTAssertEqual(choice.step, songs[0].steps.first)
        XCTAssertEqual(choice.title, "Start \(songs[0].title)")
        XCTAssertTrue(choice.alsoDue.isEmpty)
        XCTAssertNil(choice.startHere)
    }

    func testStartingPointAboveTheStartLevelSaysSo() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(canDo: Set(PlacementProfile.statements.map(\.id)))
        let startLevel = try XCTUnwrap(progress.placement?.startLevel)
        for song in songs where song.level == startLevel {
            var p = SongProgress(songId: song.id)
            p.completedSteps = Set(song.steps.map(\.id))
            progress.songs[song.id] = p
        }
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .nextStep)
        let song = try XCTUnwrap(songs.first { $0.id == choice.songId })
        XCTAssertGreaterThan(song.level, startLevel)
        XCTAssertFalse(choice.reason.contains("at your starting level (level"), "never claims a higher piece is at the starting level")
        XCTAssertTrue(choice.reason.contains("above it"))
    }

    // MARK: More continuation and start-here combinations

    func testContinuePracticeAfterAPassedCheckMovesOnToTheNextStep() throws {
        let song = songs[0]
        let first = try XCTUnwrap(song.steps.first { $0.kind == .phrase })
        var progress = AppProgress()
        var p = SongProgress(songId: song.id)
        p.completedSteps = [first.id]
        progress.songs[song.id] = p
        let played = AttemptSpec(songId: song.id, firstMeasure: first.firstMeasure, lastMeasure: first.lastMeasure,
                                 hand: first.hand, mode: first.mode, tempoPercent: first.tempoPercent, helpLevel: "little")
        progress.recordSession(SessionRecord(date: twoDaysAgo, minutes: 0, goalSongId: song.id, done: [.check],
                                             reflection: nil, checkPassed: true, lastPassage: SessionRecord.passage(played: played)))
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .continuePractice)
        XCTAssertEqual(choice.step?.id, song.steps.first { $0.kind != .listen && $0.id != first.id }?.id)
        XCTAssertTrue(choice.reason.contains("check passed"))
    }

    func testContinuePracticeKeepsTheStartHereLink() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile()
        savedSession(songs[2], in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .continuePractice)
        XCTAssertEqual(choice.startHere?.lessonId, PlacementProfile.readingLesson)
    }

    func testReviewPlansAroundThePieceUnderwayAndPointsAtIt() throws {
        var progress = AppProgress()
        let due = songs[0], current = songs[4]
        markDue(due, in: &progress)
        markUnderway(current, steps: 2, lastPracticed: twoDaysAgo, in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .review)
        XCTAssertEqual(choice.songId, due.id)
        XCTAssertEqual(choice.planGoalSongId, current.id, "the plan's goal is the piece being learned, not the review")
        let piece = try XCTUnwrap(choice.piece)
        XCTAssertEqual(piece.songId, current.id)
        XCTAssertTrue(piece.started)
        XCTAssertEqual(piece.step, current.steps[2])
        XCTAssertEqual(piece.label, "Continue \(current.title): \(current.steps[2].title)")
    }

    func testContinuePracticePointsAtAPieceAtYourLevelUnlessItIsTheSameSong() throws {
        var progress = AppProgress()
        savedSession(songs[2], in: &progress)
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .continuePractice)
        let piece = try XCTUnwrap(choice.piece)
        XCTAssertEqual(piece.songId, songs[0].id, "the easiest piece not started")
        XCTAssertFalse(piece.started)
        XCTAssertEqual(piece.label, "A piece at your level: \(songs[0].title)")

        var same = AppProgress()
        savedSession(songs[0], in: &same)
        XCTAssertEqual(choose(same)?.kind, .continuePractice)
        XCTAssertNil(choose(same)?.piece, "not repeated when the main choice is already that song")
    }

    func testStartHerePointsAtAPieceButTheNextStepCardDoesNot() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile()
        let choice = try XCTUnwrap(choose(progress))
        XCTAssertEqual(choice.kind, .startHere)
        XCTAssertEqual(choice.piece?.songId, choice.planGoalSongId)
        XCTAssertNotNil(choice.piece)
        XCTAssertNil(choose(AppProgress())?.piece, "the next-step card is already about the piece")
    }

    func testStartHereIgnoresImportedSongs() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(canDo: Set(PlacementProfile.statements.map(\.id)))
        for song in songs {
            var p = SongProgress(songId: song.id)
            p.completedSteps = Set(song.steps.map(\.id))
            progress.songs[song.id] = p
        }
        let imported = SongEntry(id: "imported-test", origin: .imported, score: try tiny("C4:q D4 E4 F4 | G4:w"))
        let choice = try XCTUnwrap(choose(progress, songs: songs + [imported]))
        XCTAssertEqual(choice.kind, .startHere, "an unstarted imported file does not count as the next bundled piece")
        XCTAssertEqual(choice.lessonId, "p4.4")
        XCTAssertEqual(choice.piece?.songId, imported.id, "the imported piece is still offered as a piece to play")
    }

    // MARK: Song list rows (1.2)

    func testStepCountMatchesTheSongPage() throws {
        let song = try XCTUnwrap(songs.first { $0.steps.count > 3 })
        var p = SongProgress(songId: song.id)
        p.completedSteps = [song.steps[0].id, song.steps[2].id, "not-a-step"]
        XCTAssertEqual(p.stepsDone(in: song.steps), 2, "listening counts, unknown ids do not")
        XCTAssertEqual(Double(p.stepsDone(in: song.steps)) / Double(song.steps.count), p.fraction(of: song.steps), accuracy: 1e-9)
    }

    func testEverySongGetsAtMostTwoShortKnownTags() {
        let known: Set<String> = ["Fast notes", "Tricky rhythms", "Independent hands", "Chords", "Wide stretches", "Leaps",
                                  "Hand shifts", "Sharps and flats", "Two lines in one hand", "Long"]
        for song in songs {
            let tags = DifficultyTags.tags(for: song.difficulty)
            XCTAssertLessThanOrEqual(tags.count, 2, song.id)
            XCTAssertEqual(tags.count, min(2, Set(song.difficulty.topReasons.map(DifficultyTags.short)).count), song.id)
            for reason in song.difficulty.topReasons {
                let tag = DifficultyTags.short(reason)
                XCTAssertTrue(known.contains(tag), "\(song.id): no short tag for \"\(reason)\"")
            }
        }
        // Every reason the analyser can give, not only the ones today's songs happen to have.
        for feature in DifficultyAnalyzer.features {
            for value in [feature.low, feature.high, 13.0] {
                let reason = feature.reason(value)
                XCTAssertTrue(known.contains(DifficultyTags.short(reason)), "no short tag for \"\(reason)\"")
            }
        }
        XCTAssertEqual(DifficultyTags.short("fast notes (up to 4 a second)"), "Fast notes")
        XCTAssertEqual(DifficultyTags.short("stretches wider than an octave"), "Wide stretches")
        XCTAssertEqual(DifficultyTags.short("something new"), "Something new", "an unknown reason is shown as it is")
    }

    // MARK: New in this piece (1.4)

    func testNewInThisPieceListsOnlySkillsNotYetSecure() throws {
        let song = try XCTUnwrap(songs.first { Set($0.skillIds).count >= 3 })
        let ids = song.skillIds
        var progress = AppProgress()
        XCTAssertEqual(pack.skillsToLearn(in: song, progress: progress).map(\.id), ids.reduce(into: []) { if !$0.contains($1) { $0.append($1) } },
                       "every skill a bundled song uses has a lesson")
        var secure = SkillProgress(skillId: ids[0]); secure.box = 3
        var learning = SkillProgress(skillId: ids[1]); learning.box = 1
        progress.skills[ids[0]] = secure
        progress.skills[ids[1]] = learning
        let list = pack.skillsToLearn(in: song, progress: progress)
        XCTAssertFalse(list.contains { $0.id == ids[0] }, "secure skills are not new")
        XCTAssertEqual(list.first { $0.id == ids[1] }?.started, true)
        XCTAssertEqual(list.first { $0.id == ids[2] }?.started, false)
        for item in list { XCTAssertTrue(item.lesson.skillIds.contains(item.skill.id)) }

        for id in Set(ids) { var s = SkillProgress(skillId: id); s.box = 4; progress.skills[id] = s }
        XCTAssertTrue(pack.skillsToLearn(in: song, progress: progress).isEmpty, "the section hides when every skill is secure")
    }

    func testNewInThisPiecePointsAtALessonNotYetFinished() throws {
        let song = try XCTUnwrap(songs.first { s in s.skillIds.contains { id in pack.lessons.filter { $0.skillIds.contains(id) }.count >= 2 } })
        let id = try XCTUnwrap(song.skillIds.first { id in pack.lessons.filter { $0.skillIds.contains(id) }.count >= 2 })
        let teaching = pack.lessons.filter { $0.skillIds.contains(id) }
        var progress = AppProgress()
        XCTAssertEqual(pack.skillsToLearn(in: song, progress: progress).first { $0.id == id }?.lesson.id, teaching[0].id)
        var done = LessonProgress(); done.completed = true
        progress.lessons[teaching[0].id] = done
        XCTAssertEqual(pack.skillsToLearn(in: song, progress: progress).first { $0.id == id }?.lesson.id, teaching[1].id)
    }
}

extension TodayChoiceTests {
    func testDailySnapshot() throws {
        var p = AppProgress()
        func daily() throws -> TodayLesson {
            try XCTUnwrap(TodayLesson.make(choice: choose(p), songs: songs, progress: p, now: now))
        }
        let first = try daily()
        XCTAssertEqual(first.id, songs[0].id)
        XCTAssertEqual(first.plan.length, .ten)
        markDue(songs[0], in: &p)
        let review = try daily()
        XCTAssertEqual(review.plan.items.first?.songId, songs[0].id)
        XCTAssertEqual(review.id, songs[1].id)
        XCTAssertEqual(review.reason, "\(songs[0].title) is due for review first. Then work on this passage.")
        savedSession(songs[2], in: &p)
        let resumed = try daily()
        XCTAssertEqual(resumed.id, songs[2].id)
        XCTAssertEqual(resumed.plan.items.first { $0.kind == .focus }?.step?.firstMeasure, p.sessions.last?.lastPassage?.firstMeasure)
        XCTAssertEqual(resumed.plan, try daily().plan)
        XCTAssertEqual(first.plan.goalSongId, songs[0].id)
        XCTAssertEqual(SessionPlan.make(length: .five, goal: songs[3], songs: songs, progress: p).goalSongId, songs[3].id)
    }

    /// A trouble spot's title is its bars, which the line already begins with: they are said once.
    func testDailyPassageSaysItsBarsOnce() throws {
        var p = AppProgress()
        let choice = try XCTUnwrap(choose(p))
        let song = try XCTUnwrap(songs.first { $0.id == choice.songId })
        let step = try XCTUnwrap(TodayLesson.make(choice: choice, songs: songs, progress: p, now: now))
        XCTAssertEqual(step.passage.components(separatedBy: " · ").count, 3, step.passage)
        XCTAssertEqual(step.passage.components(separatedBy: " hand").count, 2, "the hand is said once: " + step.passage)
        let slip = AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 20, matchedCount: 19, missedCount: 1, extraCount: 0,
                                 wrongCount: 0, onTimeCount: 19, excludedCount: 0, assisted: false, result: .fail,
                                 troubleMeasures: [1], meanOnsetErrorUs: nil)
        for d in [3.0, 2.0] { p.songs[song.id, default: SongProgress(songId: song.id)].record(slip, now: now.addingTimeInterval(-86_400 * d)) }
        let spot = try XCTUnwrap(TodayLesson.make(choice: choice, songs: songs, progress: p, now: now))
        XCTAssertTrue(spot.passage.hasPrefix("Bar"), spot.passage)
        XCTAssertTrue(spot.passage.hasSuffix("both hands"), spot.passage)
        XCTAssertEqual(spot.passage.lowercased().components(separatedBy: "bar").count, 2, "the bars are said once: " + spot.passage)
    }
}
