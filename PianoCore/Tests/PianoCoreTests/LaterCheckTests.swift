import XCTest
import MusicModel
@testable import PracticeEngine

/// Audit finding 7: a later check is the first unhelped run of a passage on a later day, compared with the latest
/// comparable run from an earlier day at that speed or slower (docs/GRADING.md, "Later check"). A slower warm-up
/// earlier the same day must not stop the full-speed run counting.
final class LaterCheckTests: XCTestCase {
    let cal = Calendar(identifier: .gregorian)

    /// Ten in the morning, local time, on day `day` (1 = the first day), plus `minutes`.
    func at(day: Int, minutes: Int = 0) -> Date {
        let first = cal.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 10))!
        return cal.date(byAdding: .minute, value: minutes, to: cal.date(byAdding: .day, value: day - 1, to: first)!)!
    }

    func ctx(tempo: Int, first: Int = 0, last: Int = 3, hand: HandSelection = .both, mode: PracticeMode = .rhythm,
             names: Bool = false) -> RunContext {
        RunContext(firstMeasure: first, lastMeasure: last, hand: hand, mode: mode, tempoPercent: tempo, helpLevel: "little",
                   noteNamesShown: names)
    }

    /// Records the runs in order and returns each run's phase.
    func phases(_ runs: [(RunContext, Date, Bool)]) -> [PracticePhase?] {
        var p = SongProgress(songId: "x")
        for (c, d, assisted) in runs { p.record(plainReport(.pass, assisted: assisted), context: c, now: d) }
        return p.recentRuns.map(\.phase)
    }

    // The audit's scenario.

    func testDay2AtFullSpeedStraightAwayIsALaterCheck() {
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false), (ctx(tempo: 100), at(day: 2), false)]),
                       [.acquisition, .retention])
    }

    func testDay2SlowWarmUpThenFullSpeedFiveMinutesLaterIsALaterCheck() {
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false),
                               (ctx(tempo: 60), at(day: 2), false),
                               (ctx(tempo: 100), at(day: 2, minutes: 5), false)]),
                       [.acquisition, .acquisition, .retention])
    }

    // Edge cases.

    func testDay2SlowerThanDay1IsPractice() {
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false), (ctx(tempo: 80), at(day: 2), false)]),
                       [.acquisition, .acquisition])
    }

    func testDay2FasterThanDay1IsALaterCheck() {
        XCTAssertEqual(phases([(ctx(tempo: 80), at(day: 1), false), (ctx(tempo: 100), at(day: 2), false)]).last, .retention)
    }

    func testDay2MatchesASlowerRunFromDay1EvenWhenDay1EndedFaster() {
        // Day 1 at 60%, then 100%; day 2 at 80%: the latest earlier-day run at 80% or slower is day 1's 60% run.
        XCTAssertEqual(phases([(ctx(tempo: 60), at(day: 1), false), (ctx(tempo: 100), at(day: 1, minutes: 5), false),
                               (ctx(tempo: 80), at(day: 2), false)]).last, .retention)
    }

    func testOnlyTheFirstCheckOfTheDayCounts() {
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false),
                               (ctx(tempo: 100), at(day: 2), false),
                               (ctx(tempo: 100), at(day: 2, minutes: 5), false),
                               (ctx(tempo: 110), at(day: 2, minutes: 10), false)]),
                       [.acquisition, .retention, .acquisition, .acquisition])
    }

    func testAHelpedRunAtFullSpeedEarlierTheSameDayMakesItPractice() {
        // Played at full speed with help a few minutes before: the unhelped run is a repeat, not a check of what stayed.
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false),
                               (ctx(tempo: 100), at(day: 2), true),
                               (ctx(tempo: 100), at(day: 2, minutes: 5), false)]),
                       [.acquisition, .acquisition, .acquisition])
    }

    func testAHelpedSlowWarmUpDoesNotStopTheCheck() {
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false),
                               (ctx(tempo: 60), at(day: 2), true),
                               (ctx(tempo: 100), at(day: 2, minutes: 5), false)]).last, .retention)
    }

    func testFirstEverRunAndSameDayRepeatsArePractice() {
        XCTAssertEqual(phases([(ctx(tempo: 60), at(day: 1), false), (ctx(tempo: 100), at(day: 1, minutes: 5), false)]),
                       [.acquisition, .acquisition])
    }

    func testHelpOrNoteNamesOnDay2ArePractice() {
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false), (ctx(tempo: 100), at(day: 2), true)]).last, .acquisition)
        XCTAssertEqual(phases([(ctx(tempo: 100), at(day: 1), false),
                               (ctx(tempo: 100, names: true), at(day: 2), false)]).last, .acquisition)
    }

    func testOtherPassagesHandsAndModesAreNotCompared() {
        let day1 = (ctx(tempo: 100), at(day: 1), false)
        for other in [ctx(tempo: 100, first: 4, last: 7), ctx(tempo: 100, hand: .right), ctx(tempo: 100, mode: .wait)] {
            XCTAssertEqual(phases([day1, (other, at(day: 2), false)]).last, .acquisition)
        }
        // A full-speed run of another passage earlier on day 2 does not stop this passage's check.
        XCTAssertEqual(phases([day1, (ctx(tempo: 100, first: 4, last: 7), at(day: 2), false),
                               (ctx(tempo: 100), at(day: 2, minutes: 5), false)]).last, .retention)
    }

    func testDaysAreCalendarDaysNotTwentyFourHours() {
        let late = cal.date(bySettingHour: 23, minute: 30, second: 0, of: at(day: 1))!
        let early = cal.date(bySettingHour: 0, minute: 30, second: 0, of: at(day: 2))!
        XCTAssertEqual(phases([(ctx(tempo: 100), late, false), (ctx(tempo: 100), early, false)]).last, .retention)
    }

    func testSavedPhasesAreKept() {
        // Classification happens once, when a run is saved; later runs never change an earlier run's phase.
        var p = SongProgress(songId: "x")
        p.record(plainReport(.pass), context: ctx(tempo: 100), now: at(day: 1))
        p.recentRuns[0].phase = .retention   // as an old file might have it
        p.record(plainReport(.pass), context: ctx(tempo: 100), now: at(day: 2))
        XCTAssertEqual(p.recentRuns.map(\.phase), [.retention, .retention])
        XCTAssertEqual(p.retentionChecks, 1)
    }
}
