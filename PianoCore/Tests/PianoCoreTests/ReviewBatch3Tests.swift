import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum
@testable import TheoryKit

/// Review T10: a transparent, saved, reversible starting point.
final class T10PlacementTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    func profile(_ ids: String...) -> PlacementProfile { PlacementProfile(canDo: Set(ids)) }
    func rec(_ p: PlacementProfile, started: Set<String> = []) -> PlacementProfile.Recommendation {
        p.recommendation(songs: pack.songs, started: { started.contains($0) })
    }
    func assertExists(_ r: PlacementProfile.Recommendation, file: StaticString = #filePath, line: UInt = #line) {
        switch r.action {
        case .lesson(let id): XCTAssertNotNil(pack.lesson(id), "lesson \(id)", file: file, line: line)
        case .song(let id): XCTAssertNotNil(pack.songs.first { $0.id == id }, "song \(id)", file: file, line: line)
        }
        XCTAssertFalse(r.reason.isEmpty, file: file, line: line)
    }

    func testNoExperienceStartsWithReading() {
        let p = profile()
        XCTAssertEqual(p.startLevel, 1)
        let r = rec(p)
        XCTAssertEqual(r.action, .lesson(PlacementProfile.readingLesson))
        assertExists(r)
    }

    func testGoodReaderWithWeakChordsStartsWithTriads() {
        let p = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "hands.held")
        XCTAssertEqual(p.weakestArea, .chords)
        XCTAssertEqual(p.startLevel, 1, "the weakest area sets the level")
        XCTAssertEqual(rec(p).action, .lesson("p3.1"))
        assertExists(rec(p))
    }

    func testChordPlayerWithWeakReadingStartsWithReading() {
        let p = profile("chords.triads", "chords.inversions", "hands.held", "hands.independent", "rhythm.basic")
        XCTAssertEqual(p.weakestArea, .reading)
        XCTAssertEqual(rec(p).action, .lesson(PlacementProfile.readingLesson))
    }

    func testPedalOnlyDoesNotRaiseTheLevel() {
        // The old placement put this learner at level 4.
        let p = profile("pedal.use")
        XCTAssertEqual(p.startLevel, 1)
        XCTAssertEqual(rec(p).action, rec(profile()).action)
    }

    func testReturningPlayerStartsWithASongAtLevelThree() throws {
        let all = PlacementProfile.statements.map { $0.id }
        let p = PlacementProfile(canDo: Set(all))
        XCTAssertNil(p.weakestArea)
        XCTAssertEqual(p.startLevel, 3, "a self-report never places above level 3")
        guard case .song(let id) = rec(p).action else { return XCTFail("expected a song") }
        XCTAssertEqual(pack.songs.first { $0.id == id }?.level, 3)
        // Once that song is started, the next unstarted one is offered: a stable continuation.
        guard case .song(let next) = rec(p, started: [id]).action else { return XCTFail("expected a song") }
        XCTAssertNotEqual(next, id)
    }

    func testSecondStatementAloneCountsAsTheBasics() {
        XCTAssertEqual(profile("hands.independent").score(.coordination), 1)
        XCTAssertEqual(profile("hands.held", "hands.independent").score(.coordination), 2)
    }

    func testHandIndependenceNoLongerPointsAtThePracticeLesson() {
        // The old question sent "two hands with different rhythms" to p4.4, "How to practise".
        for area in PlacementArea.allCases {
            for score in 0...1 { XCTAssertNotEqual(PlacementProfile.bridgeLesson(for: area, score: score), "p4.4") }
        }
        let p = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "chords.triads", "chords.inversions", "hands.held")
        XCTAssertEqual(rec(p).action, .lesson("p3.4"), "a left hand that moves on its own: broken chords under a tune")
        // Hands together from nothing starts at the piano with an easy song, not a lesson.
        let q = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "chords.triads", "chords.inversions")
        guard case .song(let id) = rec(q).action else { return XCTFail("expected a song") }
        XCTAssertEqual(pack.songs.first { $0.id == id }?.level, 1)
    }

    func testEasierAndHarderOverride() {
        var p = PlacementProfile(canDo: Set(PlacementProfile.statements.map { $0.id }))
        p.adjustment = -1
        XCTAssertEqual(p.startLevel, 2)
        p.adjustment = 5
        XCTAssertEqual(p.startLevel, 5, "clamped to the library")
        p.adjustment = -9
        XCTAssertEqual(p.startLevel, 1)
    }

    func testSavedProfileSurvivesARestartAndGrantsNoMastery() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(canDo: ["read.landmarks", "chords.triads"], adjustment: 1, savedAt: Date(timeIntervalSince1970: 1_000))
        let back = try ProgressStore.decodeBackup(try ProgressStore.encodeBackup(progress))
        XCTAssertEqual(back.placement, progress.placement)
        XCTAssertTrue(back.skills.isEmpty, "placement never marks skills as learned")
        XCTAssertTrue(back.lessons.isEmpty)
        // Older progress files have no placement and still load.
        let old = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1}"#.utf8))
        XCTAssertNil(old.placement)
        // A damaged placement does not lose the rest.
        let damaged = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1,"practiceSeconds":12,"placement":{"canDo":7}}"#.utf8))
        XCTAssertNil(damaged.placement)
        XCTAssertEqual(damaged.practiceSeconds, 12)
    }
}

/// Review T11: reading and rhythm bridges, with rhythm-only practice that ignores pitch.
final class T11BridgeTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func taps(_ t: PassageTimeline, shift: [Int: Int64] = [:], skip: Set<Int> = [], extra: [Int64] = [], pitch: (Int) -> Int = { 40 + $0 % 30 }) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        for (i, a) in t.attacks.enumerated() where !skip.contains(i) {
            let at = a.timeUs + (shift[i] ?? 0)
            out.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: pitch(i), velocity: 64, timeUs: at))
            out.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: pitch(i), velocity: 0, timeUs: at + 100_000))
        }
        for x in extra { out.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 50, velocity: 64, timeUs: x)) }
        return renumber(out)
    }

    func song(_ id: String) throws -> SongEntry { try XCTUnwrap(pack.songs.first { $0.id == id }) }

    func phrase(_ id: String, _ a: Int, _ b: Int, tempo: Int = 100) throws -> (Score, PassageTimeline, PassageTimeline) {
        let s = try song(id).score
        let t = s.timeline(passage: s.passage(measures: a, b), tempoPercent: tempo)
        return (s, t, RhythmOnly.timeline(t, hand: .right))
    }

    func testAnyKeysInTimePassAndPitchIsIgnored() throws {
        let (_, t, taps_) = try phrase("ode-to-joy", 0, 1, tempo: 80)
        XCTAssertEqual(taps_.attacks.count, 8, "Ode to Joy, measures 1–2: eight quarter notes")
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_))
        XCTAssertEqual(r.result, .pass)
        XCTAssertTrue(r.isErrorFree)
    }

    func testChordsCountAsOneTap() throws {
        let s = try tiny(twoHandPiece.rh, twoHandPiece.lh)
        let t = s.timeline(passage: s.passage(measures: 0, 0))
        let both = RhythmOnly.timeline(t, hand: .both)
        XCTAssertEqual(both.attacks.count, 4, "melody and chord on the same beat are one tap")
        // Two keys pressed together count once, not as an extra tap.
        var events = taps(both)
        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 48, velocity: 64, timeUs: both.attacks[0].timeUs + 20_000))
        XCTAssertEqual(RhythmOnly.evaluate(timeline: t, hand: .both, events: renumber(events)).extraCount, 0)
    }

    func testPickupInThreeFourIsBeatThree() throws {
        let (score, t, taps_) = try phrase("amazing-grace", 0, 2)
        XCTAssertEqual(RhythmOnly.position(onset: taps_.attacks[0].onsetInMeasure, in: score.measures[0]), "beat 3")
        // Late on the pickup: the remark names measure, beat and the amount, from the saved evaluation.
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, shift: [0: 120_000]))
        let remarks = RhythmOnly.remarks(report: r, timeline: taps_, score: score)
        XCTAssertEqual(remarks.count, r.evaluations.filter { [.early, .late, .missed, .extra].contains($0.classification) }.count)
        let late = try XCTUnwrap(remarks.first { $0.kind == .late })
        XCTAssertEqual(late.position, "beat 3")
        XCTAssertEqual(late.measureNumber, score.measures[0].number)
        let saved = try XCTUnwrap(r.evaluations.first { $0.classification == .late }?.onsetErrorUs)
        XCTAssertEqual(late.offMs, Int((Double(saved) / 1000).rounded()), "the explanation agrees with the saved events")
    }

    func testSixEightCountsInDottedQuarters() throws {
        let (score, _, taps_) = try phrase("greensleeves", 0, 2)
        XCTAssertEqual(RhythmOnly.position(onset: taps_.attacks[0].onsetInMeasure, in: score.measures[0]), "between beats 2 and 3",
                       "the pickup eighth is the last third of beat 2")
        let m1 = taps_.attacks.filter { $0.measureIndex == 1 }.map { RhythmOnly.position(onset: $0.onsetInMeasure, in: score.measures[1]) }
        XCTAssertEqual(m1.first, "beat 1")
        XCTAssertTrue(m1.contains("beat 2"), "\(m1)")
    }

    func testRestsMeanNoTapAndADelayedStartIsHeard() throws {
        let (score, t, taps_) = try phrase("when-the-saints", 2, 3)
        XCTAssertEqual(RhythmOnly.position(onset: taps_.attacks[0].onsetInMeasure, in: score.measures[2]), "beat 2", "the line starts after a rest")
        XCTAssertEqual(RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_)).result, .pass)
        // Tapping on the rest is an extra tap, named as such.
        let onRest = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, extra: [t.measureStartsUs[0]]))
        XCTAssertEqual(onRest.extraCount, 1)
        XCTAssertTrue(RhythmOnly.remarks(report: onRest, timeline: taps_, score: score).contains { $0.kind == .extra })
        // Coming in late on the first tap is reported against beat 2.
        let lateStart = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, shift: [0: 150_000]))
        XCTAssertEqual(RhythmOnly.remarks(report: lateStart, timeline: taps_, score: score).first { $0.kind == .late }?.position, "beat 2")
    }

    func testTiedNotesAreOneTap() throws {
        let (_, t, taps_) = try phrase("amazing-grace", 7, 8)
        // D5 dotted half tied to D5 half, then B4: two taps, not three.
        XCTAssertEqual(taps_.attacks.count, 2)
        let tapOnTie = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, extra: [t.measureStartsUs[1]]))
        XCTAssertEqual(tapOnTie.extraCount, 1, "re-striking a tied note is a tap the music does not have")
    }

    func testFourFourMissedTapIsNamed() throws {
        let (score, t, taps_) = try phrase("ode-to-joy", 0, 1)
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, skip: [2]))
        let missed = RhythmOnly.remarks(report: r, timeline: taps_, score: score).filter { $0.kind == .missed }
        XCTAssertEqual(missed.map { "\($0.measureNumber) \($0.position)" }, ["1 beat 3"])
    }

    func testBridgeLessonsLoadAndStartWithAOneStaffFirstSuccess() throws {
        XCTAssertTrue(pack.problems.isEmpty, "\(pack.problems)")
        let first = try XCTUnwrap(pack.lesson("b1.1"))
        let phraseBlock = try XCTUnwrap(first.blocks.first { $0.type == .phrase })
        XCTAssertEqual(phraseBlock.hand, .right, "the first success reads one staff only")
        XCTAssertEqual(phraseBlock.phraseMode, .wait)
        let m = try XCTUnwrap(phraseBlock.measures)
        XCTAssertLessThanOrEqual(m[1] - m[0] + 1, 2)
        // Every bridge lesson says it can be skipped, and phrases count as tasks.
        for id in ["b1.1", "b1.2", "b1.3"] {
            let lesson = try XCTUnwrap(pack.lesson(id))
            XCTAssertTrue(lesson.blocks.first?.text?.contains("Skip") == true, id)
            XCTAssertTrue(LessonScoring.requiredTasks(lesson).contains { lesson.blocks[$0].type == .phrase }, id)
        }
        // Rhythm-only covers 4/4, 3/4 with a pickup, a rest start, a tie and 6/8.
        let rhythm = try XCTUnwrap(pack.lesson("b1.3")).blocks.filter { $0.phraseMode == .rhythmOnly }
        XCTAssertEqual(Set(rhythm.compactMap { $0.songId }), ["ode-to-joy", "amazing-grace", "when-the-saints", "greensleeves"])
        // Placement sends new readers and new counters here.
        XCTAssertEqual(PlacementProfile.bridgeLesson(for: .reading, score: 0), "b1.1")
        XCTAssertEqual(PlacementProfile.bridgeLesson(for: .rhythm, score: 0), "b1.3")
    }

    func testStaffQuestionsAskForTheNoteShown() {
        for clef in ["treble", "bass"] {
            let notes = clef == "treble" ? ["C4", "G4", "C5"] : ["C3", "F3", "C4"]
            for e in ExerciseGenerator.make(GeneratorSpec(kind: .staffNote, count: 6, notes: notes, clef: clef), seed: 3) {
                XCTAssertEqual(e.kind, .playNote)
                XCTAssertEqual(SpelledPitch(e.staffNotes![0])?.midi, e.rootMidi)
                XCTAssertEqual(ExerciseChecker.note(held: [e.rootMidi!], midi: e.rootMidi!), .correct)
                XCTAssertEqual(ExerciseChecker.note(held: [e.rootMidi! + 12], midi: e.rootMidi!), .wrongNotes(extra: [e.rootMidi! + 12]), "the octave shown matters")
            }
        }
        // Landmark positions.
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("G4")!, clef: "treble"), 2, "second line")
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("C4")!, clef: "treble"), -2, "ledger line below")
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("F3")!, clef: "bass"), 6, "fourth line")
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("C4")!, clef: "bass"), 10, "ledger line above")
    }

    func testStepSkipAnswersMatchTheStaff() {
        for e in ExerciseGenerator.make(GeneratorSpec(kind: .stepSkip, count: 20), seed: 9) {
            let a = SpelledPitch(e.staffNotes![0])!, b = SpelledPitch(e.staffNotes![1])!
            let gap = abs(Exercise.staffStep(a, clef: nil) - Exercise.staffStep(b, clef: nil))
            XCTAssertEqual(e.answer, [0: 0, 1: 1, 2: 2][gap], "\(a) → \(b)")
        }
    }
}

/// Review T12: a small session plan, and acquisition kept apart from retention.
final class T12SessionPlanTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    let day: TimeInterval = 86_400
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func report(pass: Bool, assisted: Bool = false) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 10, matchedCount: 10, missedCount: 0, extraCount: 0, wrongCount: 0,
                      onTimeCount: 10, excludedCount: 0, assisted: assisted, result: pass ? .pass : .fail, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    func testAShortPlanNeedsNoSetup() throws {
        let goal = try XCTUnwrap(pack.songs.first)
        let plan = SessionPlan.make(length: .five, goal: goal, songs: pack.songs, progress: AppProgress(), now: start)
        XCTAssertEqual(plan.items.map { $0.kind }, [.warmUp, .focus, .check, .reflect], "nothing due: warm-up, focus, check, reflect")
        XCTAssertEqual(plan.items.map { $0.minutes }.reduce(0, +), 5)
        XCTAssertTrue(plan.items.first { $0.kind == .check }!.unassisted)
        XCTAssertFalse(plan.items.first { $0.kind == .focus }!.unassisted)
        // Without any goal it still works: just the reflection, nothing invented.
        XCTAssertEqual(SessionPlan.make(length: .ten, goal: nil, songs: pack.songs, progress: AppProgress()).items.map { $0.kind }, [.reflect])
    }

    func testOneDueReviewAndTheChosenGoal() throws {
        var progress = AppProgress()
        let reviewSong = pack.songs[1], goal = pack.songs[2]
        var p = SongProgress(songId: reviewSong.id)
        p.recordFullRun(passed: true, now: start)
        progress.songs[reviewSong.id] = p
        var other = SongProgress(songId: pack.songs[3].id)
        other.recordFullRun(passed: true, now: start)
        progress.songs[pack.songs[3].id] = other
        let plan = SessionPlan.make(length: .twenty, goal: goal, songs: pack.songs, progress: progress, now: start.addingTimeInterval(3 * day))
        XCTAssertEqual(plan.items.filter { $0.kind == .review }.count, 1, "one review, even when two are due")
        XCTAssertEqual(plan.items.map { $0.kind }, [.review, .warmUp, .focus, .check, .reflect])
        XCTAssertEqual(plan.goalSongId, goal.id)
        XCTAssertEqual(plan.items.map { $0.minutes }.reduce(0, +), 20)
        // Changing the goal is just making the plan again with another song.
        let changed = SessionPlan.make(length: .twenty, goal: pack.songs[4], songs: pack.songs, progress: progress, now: start.addingTimeInterval(3 * day))
        XCTAssertEqual(changed.items.first { $0.kind == .focus }?.songId, pack.songs[4].id)
    }

    /// The song page's warm-up as a step of the plan: on the goal, before the focus loop, a minute taken from it.
    func testTheWarmUpComesBeforeTheFocusLoop() throws {
        let goal = try XCTUnwrap(pack.songs.first { $0.id == "fur-elise" })
        for length in SessionPlan.Length.allCases {
            let plan = SessionPlan.make(length: length, goal: goal, songs: pack.songs, progress: AppProgress(), now: start)
            let warm = try XCTUnwrap(plan.items.first { $0.kind == .warmUp })
            XCTAssertEqual(warm.songId, goal.id)
            XCTAssertNil(warm.step, "played from WarmUp.entry, not from a step of the song")
            XCTAssertNil(warm.assignment)
            XCTAssertEqual(warm.title, "Warm up in A minor")
            XCTAssertEqual(warm.minutes, 1)
            XCTAssertGreaterThanOrEqual(plan.items.first { $0.kind == .focus }!.minutes, 1)
            XCTAssertEqual(plan.items.map { $0.minutes }.reduce(0, +), length.rawValue)
        }
    }

    func testFocusUsesTheTroubleSpotOnceItRepeats() throws {
        let goal = try XCTUnwrap(pack.songs.first { $0.score.measures.count > 6 })
        var p = SongProgress(songId: goal.id)
        p.troubleHistory = [[3], [3, 4], [4]]
        var progress = AppProgress(); progress.songs[goal.id] = p
        let focus = try XCTUnwrap(SessionPlan.make(length: .ten, goal: goal, songs: pack.songs, progress: progress).items.first { $0.kind == .focus }?.step)
        XCTAssertEqual(focus.firstMeasure...focus.lastMeasure, 3...4)
    }

    func testImmediateRepeatsAreAcquisitionLaterUnassistedRunsAreRetention() {
        let context = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .both, mode: .rhythm, tempoPercent: 100, helpLevel: "little")
        var p = SongProgress(songId: "x")
        p.record(report(pass: true), context: context, now: start)
        p.record(report(pass: true), context: context, now: start.addingTimeInterval(60))
        XCTAssertEqual(p.recentRuns.map { $0.phase }, [.acquisition, .acquisition])
        // The next day, unassisted: retention.
        p.record(report(pass: false), context: context, now: start.addingTimeInterval(day))
        XCTAssertEqual(p.recentRuns.last?.phase, .retention)
        // Straight after: practising again.
        p.record(report(pass: true), context: context, now: start.addingTimeInterval(day + 60))
        XCTAssertEqual(p.recentRuns.last?.phase, .acquisition)
        // A later day but with help: still practising, not a check.
        p.record(report(pass: true, assisted: true), context: context, now: start.addingTimeInterval(3 * day))
        XCTAssertEqual(p.recentRuns.last?.phase, .acquisition)
        // A different passage the next day is not a check of this one.
        let other = RunContext(firstMeasure: 4, lastMeasure: 7, hand: .both, mode: .rhythm, tempoPercent: 100, helpLevel: "little")
        p.record(report(pass: true), context: other, now: start.addingTimeInterval(4 * day))
        XCTAssertEqual(p.recentRuns.last?.phase, .acquisition)
        XCTAssertEqual(p.retentionChecks, 1)
        XCTAssertEqual(p.retentionPasses, 0)
        var progress = AppProgress(); progress.songs["x"] = p
        XCTAssertEqual(progress.totalRetentionChecks, 1)
    }

    func testSessionEndGivesOneNextAction() {
        let hard = SessionRecord(date: start, minutes: 10, goalSongId: "x", done: [.focus, .check], reflection: .hard, checkPassed: true)
        let easy = SessionRecord(date: start, minutes: 10, goalSongId: "x", done: [.focus, .check], reflection: .easy, checkPassed: true)
        let failed = SessionRecord(date: start, minutes: 10, goalSongId: "x", done: [.focus, .check], reflection: .easy, checkPassed: false)
        let left = SessionRecord(date: start, minutes: 10, goalSongId: "x", done: [.focus], reflection: nil, checkPassed: nil)
        XCTAssertTrue(hard.nextAction.contains("slower"))
        XCTAssertTrue(easy.nextAction.contains("next step"))
        XCTAssertTrue(failed.nextAction.contains("slower"), "a failed check outweighs feeling easy")
        XCTAssertTrue(left.nextAction.contains("where you left off"), "leaving early is fine")
        for r in [hard, easy, failed, left] { XCTAssertEqual(r.nextAction.components(separatedBy: "Next time").count, 2, "exactly one action") }
    }

    func testContinuationReopensThePlayedPassageSlowerAndSurvivesSaving() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.score.measures.count > 4 })
        let played = AttemptSpec(songId: song.id, firstMeasure: 2, lastMeasure: 4, hand: .left,
                                 mode: .rhythm, tempoPercent: 85, helpLevel: "little")
        var progress = AppProgress()
        progress.recordSession(SessionRecord(date: start, minutes: 5, goalSongId: song.id, done: [.focus],
            reflection: .hard, checkPassed: nil, lastPassage: SessionRecord.passage(played: played), focusPassed: true))
        let restored = try JSONDecoder().decode(AppProgress.self, from: JSONEncoder().encode(progress))
        let resume = try XCTUnwrap(SessionPlan.continuation(songs: pack.songs, progress: restored))
        let step = try XCTUnwrap(resume.step)
        XCTAssertEqual(step.firstMeasure...step.lastMeasure, 2...4)
        XCTAssertEqual(step.hand, .left)
        XCTAssertEqual(step.mode, .rhythm)
        XCTAssertEqual(step.tempoPercent, 75)
        XCTAssertFalse(resume.unassisted)
        XCTAssertEqual(SessionPlan.make(length: .five, goal: song, songs: pack.songs, progress: restored)
            .items.first { $0.kind == .focus }?.step, step)
    }

    func testContinuationOffersACheckAfterSuccessfulFocusAndAdvancesAfterTheCheck() throws {
        let song = try XCTUnwrap(pack.songs.first)
        let first = try XCTUnwrap(song.steps.first { $0.kind == .phrase })
        let played = AttemptSpec(songId: song.id, firstMeasure: first.firstMeasure, lastMeasure: first.lastMeasure,
                                 hand: first.hand, mode: first.mode, tempoPercent: first.tempoPercent, helpLevel: "little")
        let passage = SessionRecord.passage(played: played)
        var progress = AppProgress()
        progress.recordSession(SessionRecord(date: start, minutes: 5, goalSongId: song.id, done: [.focus],
            reflection: .easy, checkPassed: nil, lastPassage: passage, focusPassed: true))
        let check = try XCTUnwrap(SessionPlan.continuation(songs: pack.songs, progress: progress))
        XCTAssertEqual(check.kind, .check)
        XCTAssertTrue(check.unassisted)
        XCTAssertEqual(check.step?.tempoPercent, played.tempoPercent)
        XCTAssertEqual(check.step?.hand, first.hand)
        XCTAssertNil(SessionPlan.continuation(songs: pack.songs.filter { $0.id != song.id }, progress: progress))

        var songProgress = SongProgress(songId: song.id)
        songProgress.completedSteps.insert(first.id)
        progress.songs[song.id] = songProgress
        progress.recordSession(SessionRecord(date: start, minutes: 0, goalSongId: song.id, done: [.check],
            reflection: nil, checkPassed: true, lastPassage: passage))
        let next = try XCTUnwrap(SessionPlan.continuation(songs: pack.songs, progress: progress))
        XCTAssertEqual(next.kind, .focus)
        XCTAssertEqual(next.step, song.steps.first { $0.kind != .listen && $0.id != first.id })
    }

    func testLegacySessionWithoutAPassageStillDecodes() throws {
        let data = Data("""
            {"date":0,"minutes":5,"goalSongId":"old-song","done":["focus"],"reflection":"hard"}
            """.utf8)
        let record = try JSONDecoder().decode(SessionRecord.self, from: data)
        XCTAssertEqual(record.reflection, .hard)
        XCTAssertNil(record.lastPassage)
        XCTAssertNil(record.focusPassed)
    }

    func testUnfairGradeFeedbackPointsAtTheExactRecordingAndKeepsIt() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("t12-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = TraceStore(folder: folder)
        let header = TraceHeader(songId: "s", passage: Passage(firstOccurrence: 0, lastOccurrence: 0), hand: .both, mode: .rhythm, tempoPercent: 100)
        let first = try store.save(PerformanceTrace(header: header, events: []), songId: "s", at: start)
        var progress = AppProgress()
        progress.recordFeedback(GradeFeedback(date: start, songId: "s", traceFile: first.lastPathComponent, result: .fail, note: "I played it right"))
        // Many later recordings: the flagged one survives pruning.
        for i in 1...(TraceStore.keepPerSong + 3) {
            _ = try store.save(PerformanceTrace(header: header, events: []), songId: "s", at: start.addingTimeInterval(Double(i)),
                               protecting: Set(progress.gradeFeedback.map { $0.traceFile }))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path))
        // It is only shared inside a diagnostics export the learner makes.
        let bundle = DiagnosticsBundle.collect(from: store, appVersion: "t", device: "d", system: "s", midiInputs: [], midiOutputs: [],
                                               settings: AppSettings(), feedback: progress.gradeFeedback)
        XCTAssertEqual(bundle.feedback?.first?.traceFile, first.lastPathComponent)
        XCTAssertTrue(bundle.recordings.contains { $0.fileName == first.lastPathComponent })
        // Old progress files load without sessions or feedback.
        let old = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1}"#.utf8))
        XCTAssertTrue(old.sessions.isEmpty && old.gradeFeedback.isEmpty)
    }
}

/// Review T13: three pieces with a checking record, a badge only with a sign-off, and demos cancelled on leaving.
final class T13CheckedPiecesTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func testRecordedPiecesCarryTheirRecordAndNoneClaimsToBeChecked() {
        let recorded = pack.songs.filter { $0.provenance != nil }
        let original: Set<String> = ["ode-to-joy", "when-the-saints", "amazing-grace"]
        let converted: Set<String> = ["the-entertainer", "maple-leaf-rag", "the-easy-winners", "solace", "clair-de-lune", "rondo-alla-turca", "traumerei", "march-of-the-wooden-soldiers",
                                      "old-french-song", "morning-prayer", "gluckes-genug", "burgmuller-arabesque",
                                      "minuet-in-g-complete", "musette-in-d", "fur-elise-complete"]
        let beginnerClassics: Set<String> = ["schumann-foreign-lands", "grieg-mountain-king", "chopin-prelude-e-minor", "holst-mars",
                                                      "hatikvah", "satie-gnossienne-1", "tchaikovsky-swan-lake-theme",
                                                      "bizet-habanera", "saint-saens-the-swan",
                                                      "gershwin-rhapsody-highlights-easier", "gershwin-rhapsody-highlights-fuller",
                                                      "pachelbel-canon-in-d", "bach-toccata-d-minor", "beethoven-moonlight-sonata",
                                                      "beethoven-moonlight-sonata-simplified"]
        let recordedIds = Set(recorded.map { $0.id })
        XCTAssertTrue(original.isSubset(of: recordedIds))
        XCTAssertTrue(converted.isSubset(of: recordedIds))
        XCTAssertTrue(beginnerClassics.isSubset(of: recordedIds))
        for song in recorded {
            let p = song.provenance!
            XCTAssertFalse(p.melodySource.isEmpty, song.id)
            XCTAssertFalse(p.arrangementChanges.isEmpty, song.id)
            XCTAssertFalse(song.rights.isEmpty, song.id)
            XCTAssertEqual(Set(p.checks.keys), Set(SongProvenance.checkNames), song.id)
            // Nobody has signed any of these off, whatever the source.
            XCTAssertNil(p.signedOffBy, song.id)
            XCTAssertFalse(p.isChecked, song.id)
            XCTAssertEqual(p.pendingChecks, SongProvenance.checkNames, song.id)
            XCTAssertEqual(song.reviewState, .draft)
            if original.contains(song.id) {
                // Written for this app: no edition, and an easy level.
                XCTAssertLessThanOrEqual(song.level, 2, song.id)
                XCTAssertNil(p.referenceEdition, song.id); XCTAssertNil(p.measureMap, song.id)
            } else if converted.contains(song.id) || beginnerClassics.contains(song.id) {
                // Pieces based on a published score carry its edition and measure numbering.
                XCTAssertNotNil(p.referenceEdition, song.id); XCTAssertNotNil(p.measureMap, song.id)
                let source = song.id == "holst-mars" ? "Goodwin & Tabb (1921)" : song.id == "hatikvah" ? "Zion Songs (S. Schenker, 1910)"
                    : ["satie-gnossienne-1", "tchaikovsky-swan-lake-theme", "bizet-habanera"].contains(song.id) ? "vivace-music.org"
                    : song.id == "saint-saens-the-swan" ? "Durand & Schoenewerk"
                    : song.id.hasPrefix("gershwin-rhapsody-highlights") ? "New World Music"
                    : song.id == "beethoven-moonlight-sonata" ? "pianomi.app"
                    : song.id == "beethoven-moonlight-sonata-simplified" ? "own-arrangements" : "Mutopia"
                XCTAssertTrue(p.referenceEdition?.contains(source) == true, song.id)
            } else {
                // Another piece written for this app (rock pieces), not a published edition.
                XCTAssertNil(p.referenceEdition, song.id); XCTAssertNil(p.measureMap, song.id)
            }
        }
    }

    func testTheBadgeNeedsASignOffAnEditionAndEveryCheck() throws {
        var p = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" }?.provenance)
        for name in SongProvenance.checkNames { p.checks[name] = .checked }
        XCTAssertFalse(p.isChecked, "no sign-off yet")
        p.signedOffBy = "A. Teacher"
        XCTAssertFalse(p.isChecked, "no reference edition")
        p.referenceEdition = "Example edition"
        XCTAssertTrue(p.isChecked)
        p.checks["ties"] = .needsChange
        XCTAssertFalse(p.isChecked)
    }

    func testAReviewStateAboveDraftWithoutSignOffIsAContentError() throws {
        var pack = self.pack
        let i = try XCTUnwrap(pack.songs.firstIndex { $0.id == "ode-to-joy" })
        pack.songs[i].reviewState = .crossChecked
        XCTAssertTrue(pack.validate().contains { $0.file == "ode-to-joy" && $0.message.contains("sign-off") })
    }

    func testDemosScheduledBeforeLeavingNeverSound() {
        var schedule = DemoSchedule()
        let before = schedule.token
        XCTAssertTrue(schedule.isCurrent(before))
        schedule.cancel()
        XCTAssertFalse(schedule.isCurrent(before), "a note queued before leaving is dropped")
        XCTAssertTrue(schedule.isCurrent(schedule.token), "new demos after returning play")
    }
}
