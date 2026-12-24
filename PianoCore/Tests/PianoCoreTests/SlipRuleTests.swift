import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// eval-2 (owner's choice, December 8): a slip or two passes, but it shows in the grade. The pass is named
/// "Passed, with N slips", is never "No mistakes", and a review passed with slips keeps its gap.
final class SlipRuleTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    static func score(_ id: String) -> Score { pack.songs.first { $0.id == id }!.score }

    func testAllowanceIsASlipOrTwoAndGrowsOnlyForLongPieces() {
        XCTAssertEqual(Evaluator.slipAllowance(scoredNotes: 4), 1)
        XCTAssertEqual(Evaluator.slipAllowance(scoredNotes: 19), 1)
        XCTAssertEqual(Evaluator.slipAllowance(scoredNotes: 20), 2)
        XCTAssertEqual(Evaluator.slipAllowance(scoredNotes: 299), 2)
        XCTAssertEqual(Evaluator.slipAllowance(scoredNotes: 2621), 26, "The Entertainer: one slip per 100 notes")
    }

    /// The whole of Ode to Joy in time (131 notes), with some notes left out.
    private func inTime(leavingOut count: Int, grader: String = Evaluator.version) -> AttemptReport {
        let s = Self.score("ode-to-joy")
        let t = s.timeline(passage: s.wholePassage)
        var events = play(t).filter { $0.type == .noteOn }
        for k in 0..<count { events.remove(at: 10 + k * 20) }
        return RhythmEvaluator.evaluate(timeline: t, hand: .both, events: renumber(events), grader: grader)
    }

    func testInTimeASlipOrTwoPassesButIsNamed() {
        let one = inTime(leavingOut: 1), two = inTime(leavingOut: 2), three = inTime(leavingOut: 3)
        XCTAssertEqual(one.result, .pass); XCTAssertEqual(RunLabel(one).title, "Passed, with 1 slip")
        XCTAssertEqual(two.result, .pass); XCTAssertEqual(RunLabel(two).title, "Passed, with 2 slips")
        XCTAssertFalse(two.isErrorFree)
        XCTAssertTrue(RunLabel(two).facts.contains("2 mistakes (missed, wrong or extra notes)"))
        XCTAssertEqual(three.result, .fail)
        XCTAssertEqual(inTime(leavingOut: 0).result, .pass); XCTAssertTrue(inTime(leavingOut: 0).isErrorFree)
    }

    func testEval1RecordingsKeepTheirGrade() throws {
        XCTAssertEqual(inTime(leavingOut: 1, grader: "eval-1").result, .fail)
        // A recording made by the eval-1 grader replays with the eval-1 rule and matches its saved grade.
        let s = Self.score("ode-to-joy")
        let t = s.timeline(passage: s.wholePassage)
        var events = play(t).filter { $0.type == .noteOn }
        events.remove(at: 10)
        events = renumber(events)
        let old = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events, grader: "eval-1")
        var header = TraceHeader(songId: "ode-to-joy", passage: s.wholePassage, hand: .both, mode: .rhythm, tempoPercent: 100,
                                 tolerances: Tolerances(), score: s, originalReport: old)
        header.evaluatorVersion = "eval-1"
        let trace = try PerformanceTrace(jsonLines: PerformanceTrace(header: header, events: events).jsonLines())
        let replay = try XCTUnwrap(Replay.run(trace, fallbackScore: nil))
        XCTAssertEqual(replay.report.result, .fail)
        XCTAssertEqual(replay.matchesOriginal, true)
    }

    func testWaitForMeAllowsTwoStrayKeysFromTwentyNotes() {
        let s = Self.score("ode-to-joy")
        func run(lastMeasure: Int, wrong: Int) -> AttemptReport {
            let t = s.timeline(passage: s.passage(measures: 0, lastMeasure))
            var w = WaitModeSession(timeline: t, hand: .right)
            var seq: Int64 = 0, left = wrong
            while let g = w.currentGroup {
                for p in g.pitches.sorted() {
                    if left > 0 { left -= 1; seq += 1; _ = w.handle(.noteOn(p + 1, at: seq * 1_000, seq: seq)) }
                    seq += 1; _ = w.handle(.noteOn(p, at: seq * 1_000, seq: seq))
                }
            }
            return w.report()
        }
        let short = run(lastMeasure: 3, wrong: 2), long = run(lastMeasure: 7, wrong: 2)
        XCTAssertLessThan(short.scoredCount, 20); XCTAssertEqual(short.result, .fail, "under 20 notes, one slip")
        XCTAssertGreaterThanOrEqual(long.scoredCount, 20); XCTAssertEqual(long.result, .pass)
        XCTAssertEqual(RunLabel(long).title, "Passed, with 2 slips")
        XCTAssertEqual(run(lastMeasure: 7, wrong: 3).result, .fail)
    }

    func testAReviewPassedWithSlipsKeepsItsGap() {
        let day0 = Date(timeIntervalSince1970: 1_800_000_000)
        var p = SongProgress(songId: "x")
        p.recordFullRun(passed: true, clean: false, now: day0)
        XCTAssertEqual(p.reviewBox, 1, "the first pass starts the schedule, slips or not")
        let day1 = day0.addingTimeInterval(86_400 * 1.5)
        p.recordFullRun(passed: true, clean: false, now: day1)
        XCTAssertEqual(p.reviewBox, 1, "passed with slips: back after the same gap")
        XCTAssertFalse(p.isReviewDue(now: day1))
        let day3 = day1.addingTimeInterval(86_400 * 1.5)
        p.recordFullRun(passed: true, clean: true, now: day3)
        XCTAssertEqual(p.reviewBox, 2, "no mistakes: the next review moves further out")
    }

    /// The owner's choice (24 December 2026): playing a piece before its review is due never moves the review.
    func testARunBeforeTheReviewIsDueNeverMovesIt() throws {
        let cal = Calendar(identifier: .gregorian)
        let noon = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 12))!
        func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: noon)! }
        var p = SongProgress(songId: "x")
        p.recordFullRun(passed: true, now: day(0)); p.recordFullRun(passed: true, now: day(1)); p.recordFullRun(passed: true, now: day(4))
        XCTAssertEqual(p.reviewBox, 3)
        let due = cal.startOfDay(for: day(11))
        XCTAssertEqual(p.nextReview, due)
        for (n, passed, clean) in [(4, false, false), (5, false, false), (6, true, true), (7, true, false), (10, false, false)] {
            p.recordFullRun(passed: passed, clean: clean, now: day(n))
            XCTAssertEqual(p.reviewBox, 3, "day \(n)"); XCTAssertEqual(p.nextReview, due, "day \(n)")
        }
        // On the day it is due, a failed review steps back one gap, once.
        p.recordFullRun(passed: false, now: day(11))
        XCTAssertEqual(p.reviewBox, 2); XCTAssertEqual(p.nextReview, cal.startOfDay(for: day(14)))
        p.recordFullRun(passed: false, now: day(11))
        XCTAssertEqual(p.reviewBox, 2, "trying again the same day costs nothing more")
        XCTAssertEqual(p.nextReview, cal.startOfDay(for: day(14)))
        // A date lost from a damaged file comes back with the next full run.
        p.nextReview = nil
        p.recordFullRun(passed: false, now: day(12))
        XCTAssertEqual(p.nextReview, cal.startOfDay(for: day(13)))
    }

    func testTheNextReviewIsNamedInCalendarDays() {
        let cal = Calendar(identifier: .gregorian)
        let evening = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 23, minute: 30))!
        func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: evening)! }
        var p = SongProgress(songId: "x")
        XCTAssertNil(p.nextReviewText(now: evening))
        p.recordFullRun(passed: true, now: evening)
        XCTAssertEqual(p.nextReviewText(now: evening), "tomorrow", "half an hour before midnight it is still tomorrow")
        XCTAssertNil(p.nextReviewText(now: day(1)), "due now")
        p.recordFullRun(passed: true, now: day(1))
        XCTAssertEqual(p.nextReviewText(now: day(1)), "in 3 days")
        p.recordFullRun(passed: true, now: day(4))
        p.recordFullRun(passed: false, now: day(11))
        XCTAssertEqual(p.nextReviewText(now: day(11)), "in 3 days", "a failed review after the 7-day gap")
    }
}
