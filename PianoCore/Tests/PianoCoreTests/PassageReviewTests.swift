import XCTest
import PianoCore
@testable import Curriculum

final class PassageReviewTests: XCTestCase {
    private static let songs = ContentPack.loadBundled().songs
    private let context = RunContext(firstMeasure: 2, lastMeasure: 4, hand: .both,
                                     mode: .rhythm, tempoPercent: 80, helpLevel: "little")

    private func day(_ offset: Int) -> Date {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        return calendar.date(byAdding: .day, value: offset, to: start)!.addingTimeInterval(3600 * 12)
    }

    private func report(_ result: AttemptResult = .pass, missed: Int = 0) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 8, matchedCount: 8 - missed,
                      missedCount: missed, extraCount: 0, wrongCount: 0, onTimeCount: 8 - missed,
                      excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    func testReviewWaitsUntilLaterDayAndSpreadsOutAfterCleanChecks() throws {
        let song = try XCTUnwrap(Self.songs.first { $0.id == "ode-to-joy" })
        let goal = try XCTUnwrap(Self.songs.first { $0.id == "when-the-saints" })
        var progress = AppProgress()
        var saved = SongProgress(songId: song.id)
        func plan(_ offset: Int) -> SessionPlan {
            progress.songs[song.id] = saved
            return SessionPlan.make(length: .ten, goal: goal, songs: [song, goal], progress: progress, now: day(offset))
        }
        func review(_ offset: Int) -> SessionPlan.Item? { plan(offset).items.first { $0.kind == .review } }

        saved.record(report(), context: context, now: day(0))
        XCTAssertNil(review(0))
        let item = try XCTUnwrap(review(1))
        XCTAssertEqual(item.songId, song.id)
        XCTAssertTrue(item.unassisted)
        XCTAssertEqual(item.step?.firstMeasure, 2)
        XCTAssertEqual(item.step?.lastMeasure, 4)
        XCTAssertEqual(item.step?.tempoPercent, 80)
        XCTAssertEqual(plan(1).items.reduce(0) { $0 + $1.minutes }, 10)
        var waitReview = item
        waitReview.step?.mode = .wait
        let spec = AttemptSpec(songId: song.id, firstMeasure: 2, lastMeasure: 4, hand: .both,
                               mode: .rhythm, tempoPercent: 80, helpLevel: "little")
        XCTAssertEqual(waitReview.outcome(of: report(), playing: spec), .differentTask)

        var slower = context
        slower.tempoPercent = 60
        saved.record(report(), context: slower, now: day(1))
        XCTAssertEqual(review(1)?.step?.tempoPercent, 80, "today’s slower warm-up leaves the faster recall check due")
        saved.record(report(), context: context, now: day(1))
        XCTAssertEqual(saved.recentRuns.last?.phase, .retention)
        XCTAssertNil(review(1))
        XCTAssertNil(review(3))
        XCTAssertNotNil(review(4))

        saved.record(report(.fail, missed: 3), context: context, now: day(4))
        saved.record(report(), context: context, now: day(4))
        XCTAssertNil(review(4))
        XCTAssertNotNil(review(5), "a difficult check brings the passage back the next day")
    }

    func testReviewAvoidsOverlapAndKeepsWholeSongReviewFirst() throws {
        let goal = try XCTUnwrap(Self.songs.first { $0.id == "ode-to-joy" })
        let other = try XCTUnwrap(Self.songs.first { $0.id == "when-the-saints" })
        var saved = SongProgress(songId: goal.id)
        var names = context
        names.noteNamesShown = true
        saved.record(report(), context: names, now: day(0))
        var progress = AppProgress()
        let unrelated = LearningStep(id: "other-hand", kind: .phrase, title: "", detail: "", firstMeasure: 2,
                                     lastMeasure: 4, hand: .right, mode: .rhythm, tempoPercent: 80)
        func suggestion(focus: LearningStep) -> ProgressCoach.Passage? {
            progress.songs[goal.id] = saved
            return PassageReview.next(songs: [goal], progress: progress, goalID: goal.id, focus: focus, now: day(2))
        }
        XCTAssertNil(suggestion(focus: unrelated), "notes named on screen do not establish readiness")
        saved.record(report(), context: context, now: day(0))
        XCTAssertNotNil(suggestion(focus: unrelated))
        var overlap = unrelated
        overlap.hand = .both
        overlap.lastMeasure = 5
        XCTAssertNil(suggestion(focus: overlap))
        var removed = SongProgress(songId: "removed")
        removed.recordFullRun(passed: true, now: day(-2))
        progress.songs[removed.songId] = removed
        var due = SongProgress(songId: other.id)
        due.recordFullRun(passed: true, now: day(0))
        progress.songs[other.id] = due
        let plan = SessionPlan.make(length: .five, goal: goal, songs: [goal, other], progress: progress, now: day(2))
        XCTAssertEqual(plan.items.filter { $0.kind == .review }.map(\.songId), [other.id])
        XCTAssertEqual(plan.items.first?.step?.kind, .wholeFull)
    }
}
