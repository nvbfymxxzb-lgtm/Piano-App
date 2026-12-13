import XCTest
import PianoCore

final class GuidedLessonTests: XCTestCase {
    private static let songs = ContentPack.loadBundled().songs

    private func lesson(_ length: SessionPlan.Length = .ten, review: Bool = false) -> GuidedLesson {
        let songs = Self.songs
        var progress = AppProgress()
        if review {
            var p = SongProgress(songId: songs[1].id)
            p.recordFullRun(passed: true, now: Date(timeIntervalSince1970: 0))
            progress.songs[songs[1].id] = p
        }
        return GuidedLesson(plan: .make(length: length, goal: songs[0], songs: songs, progress: progress))
    }

    @discardableResult
    private func play(_ lesson: inout GuidedLesson, _ item: SessionPlan.Item, _ result: AttemptResult = .pass,
                      wrong: Bool = false) -> SessionPlan.Item.Outcome {
        let step = item.step
        let spec = AttemptSpec(songId: wrong ? "other" : item.songId!, firstMeasure: step?.firstMeasure ?? 0,
                               lastMeasure: step?.lastMeasure ?? 0, hand: step?.hand ?? .both,
                               mode: step?.mode ?? .wait, tempoPercent: step?.tempoPercent ?? 100, helpLevel: "little")
        let report = AttemptReport(mode: spec.mode, evaluations: [], scoredCount: 10, matchedCount: 10,
                                   missedCount: 0, extraCount: 0, wrongCount: 0, onTimeCount: 10,
                                   excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
        return lesson.record(item, report: report, spec: spec)
    }

    func testEveryLengthWithAndWithoutReview() throws {
        for length in SessionPlan.Length.allCases {
            for due in [true, false] {
                var run = lesson(length, review: due)
                XCTAssertEqual(run.steps.map(\.kind), due ? [.review, .warmUp, .focus, .check] : [.warmUp, .focus, .check])
                var minutes = length.rawValue
                for item in run.steps {
                    XCTAssertEqual(run.next, item)
                    XCTAssertEqual(run.minutesIncluding(item), minutes)
                    XCTAssertFalse(run.canReflect)
                    XCTAssertNil(run.recordForHistory(reflection: .easy))
                    play(&run, item)
                    minutes -= item.minutes
                }
                XCTAssertNil(run.next)
                XCTAssertTrue(run.canReflect)
                let record = try XCTUnwrap(run.recordForHistory(reflection: .aboutRight))
                XCTAssertEqual(record.done, run.steps.map(\.kind))
                XCTAssertEqual(record.checkPassed, true)
                XCTAssertEqual(record.reflection, .aboutRight)
            }
        }
    }

    func testReplaySkipAndPartialHistory() throws {
        var run = lesson()
        let warm = run.steps[0], focus = run.steps[1], check = run.steps[2]
        play(&run, warm, .interrupted)
        XCTAssertEqual(run.next, warm)
        run.skip(warm)
        XCTAssertEqual(run.minutesIncluding(focus), 9)
        XCTAssertNil(run.recordForHistory())
        XCTAssertEqual(play(&run, focus, wrong: true), .differentTask)
        XCTAssertEqual(run.next, focus)
        play(&run, focus, .fail)
        XCTAssertEqual(run.recordForHistory()?.focusPassed, false)
        play(&run, focus)
        play(&run, focus, .inconclusive)
        XCTAssertEqual(run.completedCount, 1)
        XCTAssertEqual(run.next, check)
        run.skip(check)
        let partial = try XCTUnwrap(run.recordForHistory())
        XCTAssertEqual(partial.focusPassed, true)
        XCTAssertNil(partial.checkPassed)
        XCTAssertEqual(partial.done, [.focus])
        XCTAssertEqual(partial.lastPassage?.firstMeasure, focus.step?.firstMeasure)
        play(&run, check, .fail)
        XCTAssertFalse(run.skipped.contains(check.id))
        XCTAssertEqual(run.recordForHistory()?.checkPassed, false)
        XCTAssertEqual(run.recordForHistory()?.lastPassage?.mode, check.step?.mode)
    }

    func testAllSkippedIsNotPractice() {
        var run = lesson()
        for item in run.steps { run.skip(item) }
        XCTAssertNil(run.next)
        XCTAssertFalse(run.canReflect)
        XCTAssertNil(run.recordForHistory())
        XCTAssertNil(run.recordForHistory(reflection: .easy))
    }
}
