import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The numbers behind the Progress screen's pictures (UX plan step 1.5).
final class ProgressChartsTests: XCTestCase {

    private func calendar(_ zone: String, firstWeekday: Int = 2) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        c.firstWeekday = firstWeekday
        return c
    }

    private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    private func report(_ result: AttemptResult, mistakes: Int = 0, assisted: Bool = false) -> AttemptReport {
        AttemptReport(mode: .wait, evaluations: [], scoredCount: 20, matchedCount: 20 - mistakes, missedCount: mistakes, extraCount: 0,
                      wrongCount: 0, onTimeCount: 20, excludedCount: 0, assisted: assisted, result: result,
                      troubleMeasures: mistakes > 0 ? [1] : [], meanOnsetErrorUs: nil)
    }

    private let passage = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .right, mode: .wait, tempoPercent: 80, helpLevel: "some")

    /// A song with graded runs at the given times.
    private func song(_ id: String, runs: [String]) -> SongProgress {
        var p = SongProgress(songId: id)
        for t in runs { p.record(report(.pass), context: passage, now: at(t)) }
        return p
    }

    private func day(_ c: ProgressCharts.PracticeCalendar, _ iso: String, in cal: Calendar) -> ProgressCharts.Day? {
        let start = cal.startOfDay(for: at(iso))
        return c.days.first { $0.start == start }
    }

    // MARK: Practice calendar

    func testEmptyProgressShowsAnEmptyCalendar() {
        let cal = calendar("UTC")
        let now = at("2026-12-01T10:00:00Z")
        let c = ProgressCharts.practiceCalendar(AppProgress(), calendar: cal, now: now)
        XCTAssertEqual(c.days.count, ProgressCharts.calendarDays)
        XCTAssertEqual(c.dayCount, 42)
        XCTAssertEqual(c.practisedDays, 0)
        XCTAssertEqual(c.gradedRuns, 0)
        XCTAssertFalse(c.hasAnyRecord)
        XCTAssertNil(c.fullRecordsFrom)
        XCTAssertTrue(c.days.allSatisfy { !$0.practised && !$0.mayBeMissing && $0.level == 0 })
        XCTAssertEqual(c.days.filter { $0.isToday }.count, 1)
        XCTAssertTrue(c.days.last!.isToday)
        XCTAssertEqual(c.days.last!.start, cal.startOfDay(for: now))
        XCTAssertEqual(ProgressCharts.calendarSummary(c), "The days you practise will show here.")

        let checks = ProgressCharts.laterChecks(AppProgress(), calendar: cal, now: now)
        XCTAssertTrue(checks.weeks.isEmpty)
        XCTAssertEqual(checks.totalChecks, 0)
        XCTAssertNil(ProgressCharts.laterChecksNote(checks))
        XCTAssertEqual(ProgressCharts.durationText(seconds: 0), "0 min")
    }

    func testSingleDayCountsItsRunsOnce() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.songs["a"] = song("a", runs: ["2026-11-28T09:00:00Z", "2026-11-28T09:05:00Z", "2026-11-28T21:40:00Z"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(c.practisedDays, 1)
        XCTAssertEqual(c.gradedRuns, 3)
        let d = day(c, "2026-11-28T12:00:00Z", in: cal)!
        XCTAssertTrue(d.practised)
        XCTAssertEqual(d.gradedRuns, 3)
        XCTAssertEqual(d.level, 2)
        XCTAssertFalse(d.isToday)
        XCTAssertEqual(ProgressCharts.calendarSummary(c), "Practice recorded on 1 day in the last 6 weeks.")
        XCTAssertEqual(ProgressCharts.dayDescription(d, dayName: "Saturday 28 November"), "Saturday 28 November: practised, 3 graded runs")
        let ten = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"), dayCount: 10)
        XCTAssertEqual(ten.days.count, 10)
        XCTAssertEqual(ProgressCharts.calendarSummary(ten), "Practice recorded on 1 day in the last 10 days.")
        let today = c.days.last!
        XCTAssertEqual(ProgressCharts.dayDescription(today, dayName: "Tuesday 1 December"), "Today, Tuesday 1 December: nothing recorded")
    }

    func testDaysAcrossAMonthBoundaryStaySeparate() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.songs["a"] = song("a", runs: ["2026-10-31T22:00:00Z", "2026-11-01T08:00:00Z", "2026-11-01T08:10:00Z"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-11-10T12:00:00Z"))
        // 42 days ending 10 November start on Wednesday 30 September; with Monday first, two blanks come before it.
        XCTAssertEqual(c.days.first!.start, at("2026-09-30T00:00:00Z"))
        XCTAssertEqual(c.leadingBlanks, 2)
        XCTAssertEqual(c.firstWeekday, 2)
        XCTAssertEqual(day(c, "2026-10-31T12:00:00Z", in: cal)?.gradedRuns, 1)
        XCTAssertEqual(day(c, "2026-11-01T12:00:00Z", in: cal)?.gradedRuns, 2)
        XCTAssertEqual(c.practisedDays, 2)
        // Consecutive days, no gaps or repeats across the month change.
        for (a, b) in zip(c.days, c.days.dropFirst()) {
            XCTAssertEqual(cal.dateComponents([.day], from: a.start, to: b.start).day, 1)
        }
        // Sunday first: Wednesday is the fourth column.
        let sundayFirst = ProgressCharts.practiceCalendar(p, calendar: calendar("UTC", firstWeekday: 1), now: at("2026-11-10T12:00:00Z"))
        XCTAssertEqual(sundayFirst.leadingBlanks, 3)
    }

    func testTheInjectedTimeZoneDecidesTheDay() {
        var p = AppProgress()
        p.songs["a"] = song("a", runs: ["2026-11-30T23:30:00Z"])
        let now = at("2026-12-01T03:00:00Z")
        // London (UTC in winter): the run was yesterday evening.
        let london = calendar("Europe/London")
        let c1 = ProgressCharts.practiceCalendar(p, calendar: london, now: now)
        XCTAssertFalse(c1.days.last!.practised)
        XCTAssertTrue(c1.days[c1.days.count - 2].practised)
        // Tokyo (UTC+9): the run was this morning, 1 December.
        let tokyo = calendar("Asia/Tokyo")
        let c2 = ProgressCharts.practiceCalendar(p, calendar: tokyo, now: now)
        XCTAssertTrue(c2.days.last!.practised)
        XCTAssertEqual(c2.days.last!.gradedRuns, 1)
        XCTAssertEqual(c2.days.last!.start, at("2026-11-30T15:00:00Z"))
        // Los Angeles (UTC-8): both the run and now fall on 30 November, which is today there.
        let la = calendar("America/Los_Angeles")
        let c3 = ProgressCharts.practiceCalendar(p, calendar: la, now: now)
        XCTAssertTrue(c3.days.last!.isToday && c3.days.last!.practised)
        XCTAssertEqual(c3.days.last!.start, at("2026-11-30T08:00:00Z"))
        XCTAssertEqual([c1, c2, c3].map { $0.practisedDays }, [1, 1, 1])
    }

    func testDaylightSavingChangeKeepsOneCellPerDay() {
        // Clocks in New York go back on 1 November 2026: that day has 25 hours.
        let ny = calendar("America/New_York")
        let c = ProgressCharts.practiceCalendar(AppProgress(), calendar: ny, now: at("2026-11-20T15:00:00Z"))
        XCTAssertEqual(c.days.count, 42)
        XCTAssertEqual(Set(c.days.map { $0.start }).count, 42)
        for d in c.days { XCTAssertEqual(ny.startOfDay(for: d.start), d.start) }
    }

    func testFutureAndOlderRecordsStayOutOfTheCalendar() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.songs["a"] = song("a", runs: ["2026-09-01T10:00:00Z", "2026-12-02T10:00:00Z"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(c.practisedDays, 0)
        XCTAssertEqual(c.gradedRuns, 0)
        XCTAssertTrue(c.hasAnyRecord)
        XCTAssertEqual(ProgressCharts.calendarSummary(c), "No practice recorded in the last 6 weeks.")
    }

    func testOtherRecordsShowPracticeWithoutRuns() throws {
        let cal = calendar("UTC")
        var p = AppProgress()
        // An ungraded attempt only moves the song's last practice date.
        var s = SongProgress(songId: "a")
        s.record(report(.inconclusive), now: at("2026-11-20T10:00:00Z"))
        p.songs["a"] = s
        p.recordSession(SessionRecord(date: at("2026-11-21T10:00:00Z"), minutes: 10, goalSongId: "a", done: [.focus], reflection: nil, checkPassed: nil))
        // A session with only the reflection done is not practice.
        p.recordSession(SessionRecord(date: at("2026-11-22T10:00:00Z"), minutes: 10, goalSongId: "a", done: [.reflect], reflection: .easy, checkPassed: nil))
        p.recordSession(SessionRecord(date: at("2026-11-23T10:00:00Z"), minutes: 10, goalSongId: "a", done: [], reflection: nil, checkPassed: nil))
        let sample = try ProgressStore.decoder.decode(AppProgress.TechniqueSample.self,
                                                      from: Data(#"{"date":"2026-11-24T10:00:00Z","songId":"a"}"#.utf8))
        p.techniqueHistory.append(sample)
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(c.practisedDays, 3)
        XCTAssertEqual(c.gradedRuns, 0)
        for iso in ["2026-11-20T12:00:00Z", "2026-11-21T12:00:00Z", "2026-11-24T12:00:00Z"] {
            let d = day(c, iso, in: cal)!
            XCTAssertTrue(d.practised, iso)
            XCTAssertEqual(d.level, 1, iso)
            XCTAssertEqual(ProgressCharts.dayDescription(d, dayName: "x"), "x: practised")
        }
        XCTAssertFalse(day(c, "2026-11-22T12:00:00Z", in: cal)!.practised)
        XCTAssertFalse(day(c, "2026-11-23T12:00:00Z", in: cal)!.practised)
        XCTAssertNil(c.fullRecordsFrom, "inconclusive runs are not graded, so no graded run was dropped")
    }

    func testShadesFollowGradedRuns() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.songs["a"] = song("a", runs: Array(repeating: "2026-11-25T10:00:00Z", count: 4) + Array(repeating: "2026-11-26T10:00:00Z", count: 10))
        p.songs["b"] = song("b", runs: ["2026-11-25T11:00:00Z"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(day(c, "2026-11-25T12:00:00Z", in: cal)?.gradedRuns, 5)
        XCTAssertEqual(day(c, "2026-11-25T12:00:00Z", in: cal)?.level, 3)
        XCTAssertEqual(day(c, "2026-11-26T12:00:00Z", in: cal)?.level, 4)
        XCTAssertEqual(c.gradedRuns, 15)
    }

    func testDroppedRunsMakeOlderDaysNotKnown() {
        let cal = calendar("UTC")
        var p = AppProgress()
        // 45 runs: the first five (14 November) are dropped from the history of 40.
        let runs = Array(repeating: "2026-11-14T10:00:00Z", count: 5) + Array(repeating: "2026-11-20T10:00:00Z", count: 20)
            + Array(repeating: "2026-11-25T10:00:00Z", count: 20)
        p.songs["a"] = song("a", runs: runs)
        XCTAssertEqual(p.songs["a"]!.recentRuns.count, SongProgress.historyLength)
        p.songs["b"] = song("b", runs: ["2026-11-10T10:00:00Z"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(c.fullRecordsFrom, at("2026-11-21T00:00:00Z"))
        XCTAssertTrue(day(c, "2026-11-14T12:00:00Z", in: cal)!.mayBeMissing)
        XCTAssertFalse(day(c, "2026-11-14T12:00:00Z", in: cal)!.practised)
        XCTAssertEqual(ProgressCharts.dayDescription(day(c, "2026-11-14T12:00:00Z", in: cal)!, dayName: "x"), "x: not known")
        // A day with a record before the cut-off still shows as practised.
        XCTAssertTrue(day(c, "2026-11-10T12:00:00Z", in: cal)!.practised)
        XCTAssertFalse(day(c, "2026-11-10T12:00:00Z", in: cal)!.mayBeMissing)
        XCTAssertEqual(day(c, "2026-11-20T12:00:00Z", in: cal)?.gradedRuns, 20)
        XCTAssertFalse(day(c, "2026-11-22T12:00:00Z", in: cal)!.mayBeMissing)
        XCTAssertEqual(ProgressCharts.calendarSummary(c), "Practice recorded on at least 3 days in the last 6 weeks.")

        // When the cut-off is before the calendar, every day shown is complete.
        let later = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2027-01-20T10:00:00Z"))
        XCTAssertNil(later.fullRecordsFrom)
        XCTAssertFalse(later.days.contains { $0.mayBeMissing })
    }

    func testLegacyRunsWithoutDatesMakeEarlierDaysNotKnown() throws {
        let cal = calendar("UTC")
        let json = #"{"songId":"a","gradedRuns":7,"cleanRuns":5,"attempts":7,"lastPracticed":"2026-11-15T10:00:00Z"}"#
        var p = AppProgress()
        p.songs["a"] = try ProgressStore.decoder.decode(SongProgress.self, from: Data(json.utf8))
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(c.fullRecordsFrom, at("2026-11-16T00:00:00Z"))
        XCTAssertTrue(day(c, "2026-11-15T12:00:00Z", in: cal)!.practised)
        XCTAssertTrue(day(c, "2026-11-14T12:00:00Z", in: cal)!.mayBeMissing)
        XCTAssertEqual(c.practisedDays, 1)
    }

    func testDurationText() {
        XCTAssertEqual(ProgressCharts.durationText(seconds: 59), "0 min")
        XCTAssertEqual(ProgressCharts.durationText(seconds: 25 * 60), "25 min")
        XCTAssertEqual(ProgressCharts.durationText(seconds: 3 * 3600 + 25 * 60 + 30), "3 h 25 min")
        XCTAssertEqual(ProgressCharts.durationText(seconds: -5), "0 min")
    }

    // MARK: Steps per song

    func testSongStepsCountLikeTheSongPage() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5 | C5 B4 A4 G4 | F4 E4 D4 C4 | C4:w | D4:w | E4:w | F4:w")
        let a = SongEntry(id: "a", origin: .bundled, score: score)
        let b = SongEntry(id: "b", origin: .bundled, score: score)
        let c = SongEntry(id: "c", origin: .bundled, score: score)
        let d = SongEntry(id: "d", origin: .bundled, score: score)
        XCTAssertGreaterThan(a.steps.count, 3)
        var p = AppProgress()
        var pa = SongProgress(songId: "a")
        pa.completedSteps = [a.steps[0].id, a.steps[2].id, "a-step-that-no-longer-exists"]
        p.songs["a"] = pa
        var pb = SongProgress(songId: "b")
        pb.record(report(.fail, mistakes: 2), now: at("2026-11-20T10:00:00Z"))
        p.songs["b"] = pb
        p.songs["c"] = SongProgress(songId: "c")   // opened but never played: not started
        var pd = SongProgress(songId: "d")
        pd.completedSteps = Set(d.steps.map { $0.id })
        p.songs["d"] = pd

        let rows = ProgressCharts.songSteps(songs: [d, c, b, a], progress: p)
        XCTAssertEqual(rows.map { $0.id }, ["d", "b", "a"], "started songs only, in the order given")
        let rowA = rows.first { $0.id == "a" }!
        XCTAssertEqual(rowA.done, 2)
        XCTAssertEqual(rowA.total, a.steps.count)
        XCTAssertEqual(rowA.fraction, pa.fraction(of: a.steps), accuracy: 1e-12)
        XCTAssertEqual(rowA.text, "2 of \(a.steps.count) steps")
        XCTAssertEqual(rowA.title, score.title)
        let rowB = rows.first { $0.id == "b" }!
        XCTAssertEqual(rowB.done, 0)
        XCTAssertFalse(rowB.isFinished)
        let rowD = rows.first { $0.id == "d" }!
        XCTAssertTrue(rowD.isFinished)
        XCTAssertEqual(rowD.fraction, 1)
        XCTAssertEqual(rowD.text, "All \(d.steps.count) steps done")
        XCTAssertTrue(ProgressCharts.songSteps(songs: [a, b], progress: AppProgress()).isEmpty)

        XCTAssertEqual(ProgressCharts.SongSteps(id: "x", title: "x", done: 0, total: 1).text, "0 of 1 step")
        XCTAssertEqual(ProgressCharts.SongSteps(id: "x", title: "x", done: 1, total: 1).text, "The only step is done")
        XCTAssertEqual(ProgressCharts.SongSteps(id: "x", title: "x", done: 0, total: 0).fraction, 0)
    }

    // MARK: Later checks over time

    func testLaterChecksAreCountedByWeek() {
        let cal = calendar("UTC")
        var s = SongProgress(songId: "a")
        s.record(report(.pass), context: passage, now: at("2026-11-02T12:00:00Z"))      // Monday: first time, practice
        s.record(report(.pass), context: passage, now: at("2026-11-03T12:00:00Z"))      // a later day: held up
        s.record(report(.fail, mistakes: 3), context: passage, now: at("2026-11-04T12:00:00Z")) // a later day: did not
        s.record(report(.pass), context: passage, now: at("2026-11-04T13:00:00Z"))      // same day: practice
        s.record(report(.pass, assisted: true), context: passage, now: at("2026-11-12T12:00:00Z")) // helped: practice
        s.record(report(.pass), context: passage, now: at("2026-11-19T12:00:00Z"))      // held up
        XCTAssertEqual(s.retentionChecks, 3)
        XCTAssertEqual(s.retentionPasses, 2)
        var p = AppProgress()
        p.songs["a"] = s

        let c = ProgressCharts.laterChecks(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        // Weeks from Monday 2 November to this week (Monday 30 November), with empty weeks kept.
        XCTAssertEqual(c.weeks.map { $0.weekStart }, ["2026-11-02", "2026-11-09", "2026-11-16", "2026-11-23", "2026-11-30"].map { at($0 + "T00:00:00Z") })
        XCTAssertEqual(c.weeks.map { $0.checks }, [2, 0, 1, 0, 0])
        XCTAssertEqual(c.weeks.map { $0.heldUp }, [1, 0, 1, 0, 0])
        XCTAssertEqual(c.shownChecks, 3)
        XCTAssertEqual(c.shownHeldUp, 2)
        XCTAssertEqual(c.totalChecks, p.totalRetentionChecks)
        XCTAssertNil(ProgressCharts.laterChecksNote(c))
        XCTAssertEqual(ProgressCharts.weekDescription(c.weeks[0], weekName: "2 November"), "Week of 2 November: 1 of 2 held up")
        XCTAssertEqual(ProgressCharts.weekDescription(c.weeks[1], weekName: "9 November"), "Week of 9 November: no later checks")

        // Sunday-first weeks move the boundary: 2 to 4 November still share the week of Sunday 1 November.
        let sunday = ProgressCharts.laterChecks(p, calendar: calendar("UTC", firstWeekday: 1), now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(sunday.weeks.first?.weekStart, at("2026-11-01T00:00:00Z"))
        XCTAssertEqual(sunday.weeks.first?.checks, 2)
    }

    func testLaterChecksOutsideTheChartAreExplained() {
        let cal = calendar("UTC")
        var s = SongProgress(songId: "a")
        s.record(report(.pass), context: passage, now: at("2026-06-01T12:00:00Z"))
        s.record(report(.pass), context: passage, now: at("2026-06-02T12:00:00Z"))   // held up, long ago
        s.record(report(.pass), context: passage, now: at("2026-11-24T12:00:00Z"))   // held up, recent
        var p = AppProgress()
        p.songs["a"] = s
        let c = ProgressCharts.laterChecks(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(c.weeks.count, 2, "from the week of the oldest check shown to this week")
        XCTAssertEqual(c.shownChecks, 1)
        XCTAssertEqual(c.totalChecks, 2)
        XCTAssertEqual(ProgressCharts.laterChecksNote(c),
                       "The chart shows 1 of your 2 later checks: those from the last 12 weeks that are still kept by date.")

        // Counted, but no longer in the run history at all.
        var old = SongProgress(songId: "b")
        old.retentionChecks = 4
        old.retentionPasses = 3
        var q = AppProgress()
        q.songs["b"] = old
        let none = ProgressCharts.laterChecks(q, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertTrue(none.weeks.isEmpty)
        XCTAssertEqual(none.totalChecks, 4)
        XCTAssertEqual(ProgressCharts.laterChecksNote(none),
                       "The chart shows later checks from the last 12 weeks that are still kept by date. There are none to show.")
    }

    func testLaterCheckWeeksCrossTheYearEnd() {
        let cal = calendar("UTC")
        var s = SongProgress(songId: "a")
        s.record(report(.pass), context: passage, now: at("2026-12-30T12:00:00Z"))
        s.record(report(.pass), context: passage, now: at("2026-12-31T12:00:00Z"))   // held up, Thursday
        s.record(report(.pass), context: passage, now: at("2027-01-02T12:00:00Z"))   // held up, Saturday of the same week
        s.record(report(.fail, mistakes: 2), context: passage, now: at("2027-01-05T12:00:00Z")) // next week
        var p = AppProgress()
        p.songs["a"] = s
        let c = ProgressCharts.laterChecks(p, calendar: cal, now: at("2027-01-06T10:00:00Z"))
        XCTAssertEqual(c.weeks.map { $0.weekStart }, [at("2026-12-28T00:00:00Z"), at("2027-01-04T00:00:00Z")])
        XCTAssertEqual(c.weeks.map { $0.checks }, [2, 1])
        XCTAssertEqual(c.weeks.map { $0.heldUp }, [2, 0])
    }
}
