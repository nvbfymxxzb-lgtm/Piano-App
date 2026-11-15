import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Regression tests for the November 15 deep review, Batch 1 (R1–R4 / T1–T4).
final class T1FiniteDurationTests: XCTestCase {
    /// C4 half, D4 half, E4 whole at 120 bpm: 0–1 s, 1–2 s, 2–4 s.
    func setup() throws -> PassageTimeline {
        let s = try tiny("C4:h D4 | E4:w")
        return s.timeline(passage: s.wholePassage)
    }

    func graded(_ t: PassageTimeline, _ events: [PerformanceEvent]) -> (AttemptReport, TechniqueReport) {
        let e = renumber(events)
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: e)
        return (r, TechniqueMetrics.measure(timeline: t, report: r, events: e))
    }

    func notes(_ t: PassageTimeline, release: (ExpectedAttack) -> Int64?) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        for a in t.attacks(for: .right) {
            out.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
            if let off = release(a) { out.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, velocity: 0, timeUs: off)) }
        }
        return out
    }

    func pedal(_ t: Int64, _ v: Int) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .pedal, pedalValue: v, timeUs: t) }

    func testKeyUpWithPedalStillDownDoesNotCrash() throws {
        // The review's case: key released at 100 ms past its onset with the pedal down and never lifted.
        let t = try setup()
        let (r, m) = graded(t, [pedal(-200_000, 127)] + notes(t) { $0.timeUs + 100_000 })
        XCTAssertEqual(r.result, .pass)
        // Every note is held by the pedal until the recording ends; the last one cannot be judged.
        if let held = m.heldFullShare { XCTAssertTrue((0...1).contains(held)) }
    }

    func testOtherEdgeCasesAreSafe() throws {
        let t = try setup()
        _ = graded(t, notes(t) { _ in nil })                                                  // no note-off at all
        _ = graded(t, notes(t) { $0.timeUs + 60_000_000 })                                    // released long after the end
        _ = graded(t, [pedal(-3_000_000, 127)] + notes(t) { $0.timeUs - 1 + $0.durationUs }) // pedal from the count-in
        _ = graded(t, notes(t) { $0.timeUs + 50_000 } + [PerformanceEvent(seq: 0, type: .allNotesOff, timeUs: 4_100_000)])
        _ = graded(t, [pedal(0, 127)] + notes(t) { $0.timeUs + 50_000 } + [PerformanceEvent(seq: 0, type: .disconnect, timeUs: 3_000_000)])
        let far = Int64.max / 2
        _ = graded(t, [pedal(far, 127), pedal(far + 1, 0)] + notes(t) { $0.timeUs + 500_000 })
    }
}

final class T2InterruptionTests: XCTestCase {
    /// Twenty quarter notes in one hand at 120 bpm.
    func setup() throws -> PassageTimeline {
        let bar = "C4:q D4 E4 F4"
        let s = try tiny(Array(repeating: bar, count: 5).joined(separator: " | "))
        return s.timeline(passage: s.wholePassage)
    }

    func run(_ t: PassageTimeline, dropAt dropUs: Int64) -> AttemptReport {
        var events = play(t, hand: .right).filter { $0.timeUs < dropUs }
        events.append(PerformanceEvent(seq: 0, type: .disconnect, timeUs: dropUs))
        return RhythmEvaluator.evaluate(timeline: t, hand: .right, events: renumber(events))
    }

    func testAnyDisconnectInARhythmRunMeansInterrupted() throws {
        let t = try setup()
        let last = t.attacks(for: .right).last!.timeUs
        for (label, at) in [("count-in", Int64(-1_000_000)), ("first note", Int64(10)), ("half way", t.totalUs / 2),
                            ("95%", t.totalUs * 95 / 100), ("after the last onset", last + 200_000)] {
            let r = run(t, dropAt: at)
            XCTAssertEqual(r.result, .interrupted, label)
        }
    }

    func testInterruptedRunsNeverCount() throws {
        let t = try setup()
        var p = SongProgress(songId: "x")
        let r = run(t, dropAt: t.totalUs * 95 / 100)
        p.record(r, now: Date(timeIntervalSince1970: 1_800_000_000))
        p.recordFullRun(passed: r.result == .pass, now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(p.gradedRuns, 0)
        XCTAssertEqual(p.interruptedRuns, 1)
        XCTAssertEqual(p.attempts, 1)
        XCTAssertEqual(p.reviewBox, 0)
        // Notes before the drop keep their real status in the report.
        XCTAssertGreaterThan(r.evaluations.filter { $0.classification == .onTime }.count, 15)
    }

    func testWaitModeDisconnectThenReconnectGradesNormally() throws {
        let s = try tiny("C4:q D4 E4 F4")
        var w = WaitModeSession(timeline: s.timeline(passage: s.wholePassage), hand: .right)
        _ = w.handle(.noteOn(60, at: 0, seq: 1))
        _ = w.handle(PerformanceEvent(seq: 2, type: .disconnect, timeUs: 10))
        XCTAssertEqual(w.report().result, .interrupted, "still disconnected: not graded")
        XCTAssertEqual(w.handle(.noteOn(99, at: 11, seq: 3)), .paused, "input while disconnected is ignored")
        _ = w.handle(PerformanceEvent(seq: 4, type: .reconnect, timeUs: 20))
        for (i, p) in [62, 64, 65].enumerated() { _ = w.handle(.noteOn(p, at: Int64(30 + i), seq: Int64(5 + i))) }
        XCTAssertEqual(w.report().result, .pass)
    }

    func testNothingToGradeIsInconclusive() throws {
        var s = try tiny("C4:w")
        s.unscoredMeasures = [0]
        let t = s.timeline(passage: s.wholePassage)
        XCTAssertEqual(RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(t)).result, .inconclusive)
    }
}

final class T3PassVersusErrorFreeTests: XCTestCase {
    func waitRun(wrongBefore index: Int?) throws -> AttemptReport {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5 | D5:h E5")
        var w = WaitModeSession(timeline: s.timeline(passage: s.wholePassage), hand: .right)
        var seq: Int64 = 0
        for (i, p) in [60, 62, 64, 65, 67, 69, 71, 72, 74, 76].enumerated() {
            if i == index { seq += 1; _ = w.handle(.noteOn(61, at: Int64(i * 10), seq: seq)) }
            seq += 1; _ = w.handle(.noteOn(p, at: Int64(i * 10 + 5), seq: seq))
        }
        return w.report()
    }

    func testOneWrongNoteCanPassButIsNotErrorFree() throws {
        let r = try waitRun(wrongBefore: 3)
        XCTAssertEqual(r.result, .pass)
        XCTAssertFalse(r.isErrorFree)
        XCTAssertEqual(r.mistakeCount, 1)
        XCTAssertEqual(RunLabel(r).title, "Passed, with 1 slip")
        let clean = try waitRun(wrongBefore: nil)
        XCTAssertTrue(clean.isErrorFree)
        XCTAssertEqual(RunLabel(clean).title, "No mistakes")
    }

    func testOneAllowedExtraNoteInRhythmModeIsNotErrorFree() throws {
        let s = try tiny(Array(repeating: "C4:q D4 E4 F4", count: 5).joined(separator: " | "))
        let t = s.timeline(passage: s.wholePassage)
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: renumber(play(t, hand: .right) + [.noteOn(90, at: 700_000)]))
        XCTAssertEqual(r.result, .pass)
        XCTAssertEqual(r.extraCount, 1)
        XCTAssertFalse(r.isErrorFree)
    }

    func testTimingAndHintsAreSeparateFacts() throws {
        let s = try tiny(Array(repeating: "C4:q D4 E4 F4", count: 5).joined(separator: " | "))
        let t = s.timeline(passage: s.wholePassage)
        // Every note right, several noticeably late but inside the window.
        var events = play(t, hand: .right)
        var shifted = 0
        for i in events.indices where events[i].type == .noteOn && shifted < 3 { events[i].timeUs += 120_000; shifted += 1 }
        let late = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: renumber(events))
        XCTAssertEqual(late.result, .pass)
        XCTAssertTrue(late.isErrorFree, "right notes are right notes; timing is a separate fact")
        XCTAssertFalse(late.allOnTime)
        XCTAssertTrue(RunLabel(late).facts.contains { $0.contains("on the beat") })
        // A wait-mode run that needed hints is error-free only with a qualifier.
        let s2 = try tiny("C4:w")
        var tol = Tolerances(); tol.hintAfterWrongNotes = 1; tol.strictChords = true
        var w = WaitModeSession(timeline: s2.timeline(passage: s2.wholePassage), hand: .right, tolerances: tol)
        _ = w.handle(.noteOn(61, at: 0, seq: 1)); _ = w.handle(.noteOn(60, at: 10, seq: 2))
        XCTAssertTrue(w.report().assisted)
        XCTAssertFalse(w.report().isErrorFree)
    }

    func testProgressCountsPassesAndErrorFreeSeparately() throws {
        var p = SongProgress(songId: "x")
        let context = RunContext(firstMeasure: 0, lastMeasure: 2, hand: .right, mode: .wait, tempoPercent: 100, helpLevel: "some")
        p.record(try waitRun(wrongBefore: 3), context: context)
        p.record(try waitRun(wrongBefore: nil), context: context)
        XCTAssertEqual(p.gradedRuns, 2)
        XCTAssertEqual(p.passedRuns, 2)
        XCTAssertEqual(p.errorFreeRuns, 1)
        XCTAssertEqual(p.errorFreeRatio ?? -1, 0.5, accuracy: 1e-9)
    }

    func testLegacyCleanCountsBecomePassCountsNotErrorFree() throws {
        let old = #"{"songId":"ode","attempts":12,"gradedRuns":10,"cleanRuns":7,"recentErrors":[3,2,1]}"#
        let p = try JSONDecoder().decode(SongProgress.self, from: Data(old.utf8))
        XCTAssertEqual(p.passedRuns, 7, "old 'clean' runs were passes")
        XCTAssertEqual(p.errorFreeRuns, 0)
        XCTAssertNil(p.errorFreeRatio, "no evidence yet: unknown, not zero")
        XCTAssertEqual(p.legacyRunsWithoutErrorFreeData, 10)
        // Round trip keeps the new fields and never writes the ambiguous old name.
        let data = try JSONEncoder().encode(p)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("cleanRuns"))
        XCTAssertEqual(try JSONDecoder().decode(SongProgress.self, from: data), p)
    }

    func testTrendsCompareLikeWithLike() throws {
        var p = SongProgress(songId: "x")
        let whole = RunContext(firstMeasure: 0, lastMeasure: 15, hand: .both, mode: .rhythm, tempoPercent: 100, helpLevel: "some")
        let bar = RunContext(firstMeasure: 9, lastMeasure: 10, hand: .both, mode: .wait, tempoPercent: 100, helpLevel: "some")
        func r(_ mistakes: Int) -> AttemptReport {
            AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 40, matchedCount: 40 - mistakes, missedCount: mistakes, extraCount: 0, wrongCount: 0,
                          onTimeCount: 30, excludedCount: 0, assisted: false, result: mistakes == 0 ? .pass : .fail, troubleMeasures: [], meanOnsetErrorUs: nil)
        }
        for m in [6, 5, 5, 4, 4, 3] { p.record(r(m), context: whole) }
        for _ in 0..<6 { p.record(r(0), context: bar) }   // easy one-bar loops must not look like whole-piece progress
        let trend = try XCTUnwrap(p.errorTrend(for: whole))
        XCTAssertEqual(trend.earlier, 16.0 / 3, accuracy: 1e-9, "first three of six runs: 6, 5, 5")
        XCTAssertEqual(trend.recent, 11.0 / 3, accuracy: 1e-9, "last three: 4, 4, 3")
        XCTAssertEqual(p.mainContext, whole, "the trend shown is for the most practised whole-run context, not the last loop")
    }
}

final class T4LessonIntegrityTests: XCTestCase {
    var pack: ContentPack { ContentTests.pack }
    /// A lesson with assessed tasks and a checklist: p1.1 has a checklist and one question; m4.2 has three assessed tasks.
    func lesson(_ id: String) -> Lesson { pack.lesson(id)! }

    func testTheModelDecidesWhatIsRequired() {
        let l = lesson("m4.2")
        let req = LessonScoring.requiredTasks(l)
        XCTAssertEqual(req.count, 3, "a question and two generated sets")
        XCTAssertEqual(LessonScoring.selfChecks(lesson("p1.1")).count, 1)
        XCTAssertTrue(LessonScoring.requiredTasks(lesson("p4.4")).isEmpty, "a practice-advice lesson has nothing assessed")
    }

    func testNothingAnsweredIsNotASuccess() {
        let o = LessonScoring.evaluate(lesson("m4.2"), results: [:], checklistsDone: [])
        XCTAssertEqual(o.state, .viewed)
        XCTAssertEqual(o.score, 0)
        XCTAssertFalse(o.isComplete)
        XCTAssertFalse(o.earnsMastery)
    }

    func testOneAnsweredBlockOfThreeIsIncomplete() {
        let l = lesson("m4.2")
        let first = LessonScoring.requiredTasks(l)[0]
        let o = LessonScoring.evaluate(l, results: [first: TaskResult(score: 1, assisted: false)], checklistsDone: [])
        XCTAssertEqual(o.state, .attempted)
        XCTAssertEqual(o.answered, 1); XCTAssertEqual(o.required, 3)
        XCTAssertEqual(o.score, 1.0 / 3, accuracy: 1e-9, "unanswered tasks stay in the denominator")
        XCTAssertFalse(o.isComplete)
    }

    func testAllAnsweredCompletesAndRevealedAnswersCountAsAssisted() {
        let l = lesson("m4.2")
        var results: [Int: TaskResult] = [:]
        for i in LessonScoring.requiredTasks(l) { results[i] = TaskResult(score: 1, assisted: false) }
        XCTAssertTrue(LessonScoring.evaluate(l, results: results, checklistsDone: []).earnsMastery)
        results[LessonScoring.requiredTasks(l)[0]] = TaskResult(score: 0, assisted: true)   // "Show me the answer"
        let o = LessonScoring.evaluate(l, results: results, checklistsDone: [])
        XCTAssertTrue(o.isComplete)
        XCTAssertTrue(o.assisted)
        XCTAssertEqual(o.score, 2.0 / 3, accuracy: 1e-9)
        XCTAssertFalse(o.earnsMastery, "below 70% after help")
    }

    func testChecklistsAreSelfChecksNotMastery() {
        let l = lesson("p4.4")
        let check = LessonScoring.selfChecks(l)[0]
        XCTAssertFalse(LessonScoring.evaluate(l, results: [:], checklistsDone: []).isComplete)
        let done = LessonScoring.evaluate(l, results: [:], checklistsDone: [check])
        XCTAssertTrue(done.isComplete)
        XCTAssertEqual(done.state, .completed)
        XCTAssertFalse(done.earnsMastery, "ticking your own checklist is not evidence of a skill")
    }

    func testRetentionNeedsALaterDueReview() {
        let cal = Calendar(identifier: .gregorian)
        let day0 = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 18))!
        var s = SkillProgress(skillId: "m.triads")
        for minute in 0..<3 { s.record(success: true, now: day0.addingTimeInterval(Double(minute) * 60)) }
        XCTAssertEqual(s.box, 1, "three repeats in one sitting are acquisition, not retention")
        XCTAssertFalse(s.isSecure)
        XCTAssertEqual(s.nextReview, cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: day0)))
        let day1 = cal.date(byAdding: .day, value: 1, to: day0)!
        s.record(success: true, now: day1)
        XCTAssertEqual(s.box, 2)
        let day4 = cal.date(byAdding: .day, value: 3, to: day1)!
        s.record(success: true, now: day4)
        XCTAssertEqual(s.box, 3)
        XCTAssertTrue(s.isSecure, "secure only after reviews on later days")
        s.record(success: false, now: day4.addingTimeInterval(60))
        XCTAssertEqual(s.box, 2, "a failure always counts")
    }

    func testOldLessonProgressStillLoads() throws {
        let old = #"{"completed":true,"bestScore":1,"lastOpened":"2026-11-15T10:00:00Z"}"#
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        let p = try d.decode(LessonProgress.self, from: Data(old.utf8))
        XCTAssertTrue(p.completed)
        XCTAssertTrue(p.taskResults.isEmpty)
    }
}
