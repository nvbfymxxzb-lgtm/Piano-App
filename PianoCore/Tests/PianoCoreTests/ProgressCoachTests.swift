import XCTest
import Foundation
import PianoCore

final class ProgressCoachTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let right = RunContext(firstMeasure: 0, lastMeasure: 1, hand: .right, mode: .rhythm,
                                   tempoPercent: 80, helpLevel: "some")

    private func song(_ id: String) throws -> SongEntry {
        SongEntry(id: id, origin: .bundled, score: try tiny("C4:w | D4:w | E4:w", "C3:w | G3:w | C3:w"))
    }

    private func add(_ p: inout AppProgress, _ id: String, _ context: RunContext?, _ result: AttemptResult,
                     errors: Int = 0, daysAgo: Int = 0) {
        let r = AttemptReport(mode: context?.mode ?? .wait, evaluations: [], scoredCount: 20, matchedCount: 20 - errors,
                              missedCount: errors, extraCount: 0, wrongCount: 0, onTimeCount: 20 - errors, excludedCount: 0,
                              assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
        p.songs[id, default: SongProgress(songId: id)].record(r, context: context,
            now: now.addingTimeInterval(-86_400 * Double(daysAgo)))
    }

    private func coach(_ p: AppProgress, _ ids: [String] = ["a"]) throws -> ProgressCoach {
        let cal = Calendar(identifier: .gregorian)
        let practice = ProgressCharts.practiceCalendar(p, calendar: cal, now: now)
        return ProgressCoach(songs: try ids.map(song), progress: p, practice: practice,
                             tiles: ProgressCharts.tiles(practice, calendar: cal, now: now), now: now)
    }

    func testEmptyAndUnplayableHistory() throws {
        var p = AppProgress()
        XCTAssertNil(try coach(p).focus)
        add(&p, "a", nil, .pass)
        add(&p, "a", right, .interrupted)
        add(&p, "a", right, .inconclusive)
        var invalid = right
        invalid.lastMeasure = 9
        add(&p, "a", invalid, .fail)
        invalid = right
        invalid.tempoPercent = 0
        add(&p, "a", invalid, .pass)
        add(&p, "deleted", right, .fail)
        let c = try coach(p)
        XCTAssertNil(c.focus)
        XCTAssertNil(c.win)
        XCTAssertTrue(c.rows.isEmpty)
        XCTAssertTrue(c.checks.isEmpty)
    }

    func testWeakCheckOutranksNewerFailureAndKeepsEveryCheck() throws {
        var p = AppProgress()
        var left = right
        left.hand = .left
        left.firstMeasure = 1
        left.lastMeasure = 2
        left.tempoPercent = 65
        add(&p, "a", left, .pass, daysAgo: 5)
        add(&p, "a", left, .fail, errors: 3, daysAgo: 4)
        add(&p, "a", left, .fail, errors: 2, daysAgo: 2)
        add(&p, "b", right, .fail, errors: 4)
        let c = try coach(p, ["a", "b"])
        let focus = try XCTUnwrap(c.focus)
        XCTAssertEqual(focus.passage.songId, "a")
        XCTAssertEqual(focus.passage.context, left)
        XCTAssertEqual(c.checks.count, 2)
        XCTAssertEqual(Set(c.checks.map(\.id)).count, 2)
        XCTAssertGreaterThan(c.checks[0].date, c.checks[1].date)
        let step = focus.passage.step
        XCTAssertEqual(step.firstMeasure, 1)
        XCTAssertEqual(step.lastMeasure, 2)
        XCTAssertEqual(step.hand, .left)
        XCTAssertEqual(step.mode, .rhythm)
        XCTAssertEqual(step.tempoPercent, 65)
        XCTAssertEqual(step.kind, .trouble)
        add(&p, "a", left, .pass)
        let updated = try coach(p, ["a", "b"])
        XCTAssertEqual(updated.focus?.passage.songId, "b")
        XCTAssertEqual(updated.checks.filter { !$0.passed }.count, 2)
        XCTAssertEqual(updated.checks.first?.passed, true)
    }

    func testGettingStrongerUsesSixMatchingAttempts() throws {
        var p = AppProgress()
        for n in [5, 4, 3, 1, 1] { add(&p, "a", right, n > 1 ? .fail : .pass, errors: n) }
        for i in 0..<4 {
            var different = right
            if i == 0 { different.hand = .left }
            if i == 1 { different.tempoPercent = 70 }
            if i == 2 { different.helpLevel = "little" }
            if i == 3 { different.noteNamesShown = true }
            add(&p, "a", different, .pass, errors: 1)
        }
        XCTAssertNil(try coach(p).win)
        add(&p, "a", right, .pass, errors: 1)
        let win = try XCTUnwrap(coach(p).win)
        XCTAssertEqual(win.heading, "Fewer mistakes")
        XCTAssertTrue(win.reason.contains("had 3 mistakes in all, down from 12 in the 3 before"))
        add(&p, "a", right, .fail, errors: 4)
        XCTAssertNil(try coach(p).win)
    }

    func testTrendLinkUsesMatchingPassageAtLatestSpeed() throws {
        var p = AppProgress()
        for _ in 0..<6 { add(&p, "a", right, .pass) }
        var faster = right
        faster.tempoPercent = 95
        add(&p, "a", faster, .pass)
        var other = right
        other.hand = .both
        other.mode = .wait
        other.tempoPercent = 100
        add(&p, "a", other, .fail, errors: 3)
        let c = try coach(p)
        XCTAssertEqual(c.rows["a"]?.context, faster)
        XCTAssertEqual(c.focus?.passage.step.mode, .wait)
        XCTAssertEqual(c.focus?.passage.step.hand, .both)
    }

    func testWeekUsesSevenCalendarDaysAndDoesNotInventMinutes() throws {
        var p = AppProgress()
        p.recordPracticeTime(seconds: 3600, gradedRun: true, now: now.addingTimeInterval(-8 * 86400))
        p.recordPracticeTime(seconds: 120, gradedRun: true, now: now.addingTimeInterval(-6 * 86400))
        p.recordPracticeTime(seconds: 60, gradedRun: true, now: now)
        XCTAssertEqual(try coach(p).week, "2 days of practice · 3 min")
        var legacy = AppProgress()
        add(&legacy, "a", right, .pass, daysAgo: 1)
        XCTAssertEqual(try coach(legacy).week, "1 day of practice")
        var partial = AppProgress()
        partial.practiceSeconds = 450
        partial.recordPracticeTime(seconds: 120, gradedRun: true, now: now)
        XCTAssertTrue(try coach(partial).week.contains("at least 2 min"))
    }

    /// docs/GRADING.md, "Progress coaching": a success names only what the latest run shows; a pass with a slip is none.
    func testSuccessNamesOnlyWhatTheRunsShow() throws {
        var p = AppProgress()
        add(&p, "a", right, .pass, daysAgo: 3)
        XCTAssertEqual(try coach(p).win?.heading, "No mistakes")
        add(&p, "a", right, .pass, daysAgo: 1)
        XCTAssertEqual(p.songs["a"]?.recentRuns.last?.phase, .retention)
        let check = try XCTUnwrap(coach(p).win)
        XCTAssertEqual(check.heading, "No mistakes on a later day")
        XCTAssertEqual(check.reason, "You came back on a later day and played it without help, with no mistakes.")
        add(&p, "a", right, .pass, errors: 1)
        let c = try coach(p)
        XCTAssertNil(c.win)
        XCTAssertEqual(c.focus?.heading, "Keep it fresh")
        add(&p, "a", right, .fail, errors: 3)
        XCTAssertEqual(try coach(p).focus?.reason, "Your last run here did not pass. Aim for two clean runs in a row.")
    }

    func testOlderActivityIsNotThisWeeksWin() throws {
        var p = AppProgress()
        add(&p, "a", right, .pass, daysAgo: 10)
        let c = try coach(p)
        XCTAssertNil(c.win)
        XCTAssertEqual(c.focus?.heading, "Pick up where you left off")
        XCTAssertEqual(c.week, "No practice recorded in the last 7 days.")
    }
}
