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

    private func runs(_ c: ProgressCharts.PracticeCalendar) -> Int { c.days.reduce(0) { $0 + $1.gradedRuns } }

    private func day(_ c: ProgressCharts.PracticeCalendar, _ iso: String, in cal: Calendar) -> ProgressCharts.Day? {
        let start = cal.startOfDay(for: at(iso))
        return c.days.first { $0.start == start }
    }

    // MARK: This week (Songs row)

    func testThisWeekShowsSevenDaysEndingToday() {
        let cal = calendar("Europe/London")
        var progress = AppProgress()
        progress.songs["a"] = song("a", runs: ["2026-11-27T10:00:00Z", "2026-12-01T10:00:00Z"])
        let week = ProgressCharts.thisWeek(progress, calendar: cal, now: at("2026-12-01T12:00:00Z"))
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.last?.day, cal.startOfDay(for: at("2026-12-01T12:00:00Z")))
        XCTAssertEqual(week.first?.day, cal.startOfDay(for: at("2026-11-25T12:00:00Z")))
        XCTAssertEqual(week.map { $0.practised }, [false, false, true, false, false, false, true])
    }

    func testThisWeekIsEmptyForNewProgress() {
        let week = ProgressCharts.thisWeek(AppProgress(), calendar: calendar("UTC"), now: at("2026-12-01T12:00:00Z"))
        XCTAssertEqual(week.count, 7)
        XCTAssertFalse(week.contains { $0.practised })
    }

    // MARK: The week's bars (Progress)

    func testWeekBarsScaleToTheLongestDay() {
        let cal = calendar("UTC"), now = at("2026-12-10T12:00:00Z")
        func bars(_ minutes: [(String, Double)]) -> [ProgressCharts.WeekBar] {
            var p = AppProgress()
            for (day, m) in minutes { p.recordPracticeTime(seconds: m * 60, gradedRun: true, now: at(day + "T10:00:00Z"), calendar: cal) }
            return ProgressCharts.weekBars(ProgressCharts.practiceCalendar(p, calendar: cal, now: now))
        }
        let long = bars([("2026-11-20", 90), ("2026-12-05", 40), ("2026-12-07", 10), ("2026-12-10", 0.2)])
        XCTAssertEqual(long.count, 7)
        XCTAssertTrue(long.last?.day.isToday == true)
        XCTAssertEqual(long.map(\.fraction), [0, 1, 0, 0.25, 0, 0, 0.08])   // a short day still shows
        XCTAssertEqual(long.map(\.mark), [nil, "40", nil, "10", nil, nil, "<1"])
        // A week of short days is measured against 20 minutes, not against itself.
        XCTAssertEqual(bars([("2026-12-08", 5)]).map(\.fraction).max(), 0.25)
        XCTAssertTrue(bars([]).allSatisfy { $0.fraction == 0 && $0.mark == nil })
    }

    func testWeekBarsShowPracticeWithoutMinutesAndUnknownDays() {
        let cal = calendar("UTC"), now = at("2026-12-10T12:00:00Z")
        var p = AppProgress()
        var s = song("a", runs: ["2026-12-08T10:00:00Z"])
        s.gradedRuns = 50   // older runs were dropped, so earlier days are not known
        p.songs["a"] = s
        let bars = ProgressCharts.weekBars(ProgressCharts.practiceCalendar(p, calendar: cal, now: now))
        XCTAssertEqual(bars.map(\.mark), ["?", "?", "?", "?", "•", nil, nil])
        XCTAssertEqual(bars[4].fraction, 0.08)
    }

    func testWeekInvitationOnTheFirstDayAndAfterAQuietWeek() {
        let cal = calendar("UTC"), now = at("2026-12-10T12:00:00Z")
        func line(_ runs: [String], lesson: Bool = true) -> String? {
            var p = AppProgress()
            if !runs.isEmpty { p.songs["a"] = song("a", runs: runs) }
            return ProgressCharts.weekInvitation(ProgressCharts.practiceCalendar(p, calendar: cal, now: now), hasLesson: lesson)
        }
        XCTAssertEqual(line([]), "Each day you practise gets a bar here, starting with your first.")
        XCTAssertEqual(line(["2026-12-01T10:00:00Z"]), "No practice recorded in the last 7 days. Today’s lesson is an easy way back in.")
        XCTAssertEqual(line(["2026-12-01T10:00:00Z"], lesson: false), "No practice recorded in the last 7 days.")
        XCTAssertNil(line(["2026-12-10T10:00:00Z"]))
    }

    // MARK: Practice calendar

    func testEmptyProgressShowsAnEmptyCalendar() {
        let cal = calendar("UTC")
        let now = at("2026-12-01T10:00:00Z")
        let c = ProgressCharts.practiceCalendar(AppProgress(), calendar: cal, now: now)
        XCTAssertEqual(c.days.count, ProgressCharts.calendarDays)
        XCTAssertEqual(c.dayCount, 42)
        XCTAssertEqual(c.practisedDays, 0)
        XCTAssertEqual(runs(c), 0)
        XCTAssertFalse(c.hasAnyRecord)
        XCTAssertFalse(c.hasDaysMissingRuns)
        XCTAssertFalse(c.hasUnknownDays)
        XCTAssertNil(c.minutesFrom)
        XCTAssertNil(ProgressCharts.minutesSummary(c, fromName: "x"))
        XCTAssertTrue(c.days.allSatisfy { $0.seconds == nil && $0.mark == nil })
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
        XCTAssertEqual(runs(c), 3)
        let d = day(c, "2026-11-28T12:00:00Z", in: cal)!
        XCTAssertTrue(d.practised)
        XCTAssertEqual(d.gradedRuns, 3)
        XCTAssertEqual(d.level, 1, "no minutes kept before the log")
        XCTAssertEqual(d.mark, "•")
        XCTAssertNil(d.seconds)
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
        XCTAssertEqual(runs(c), 0)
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
        XCTAssertEqual(runs(c), 0)
        for iso in ["2026-11-20T12:00:00Z", "2026-11-21T12:00:00Z", "2026-11-24T12:00:00Z"] {
            let d = day(c, iso, in: cal)!
            XCTAssertTrue(d.practised, iso)
            XCTAssertEqual(d.level, 1, iso)
            XCTAssertEqual(ProgressCharts.dayDescription(d, dayName: "x"), "x: practised")
        }
        XCTAssertFalse(day(c, "2026-11-22T12:00:00Z", in: cal)!.practised)
        XCTAssertFalse(day(c, "2026-11-23T12:00:00Z", in: cal)!.practised)
        XCTAssertFalse(c.hasDaysMissingRuns, "inconclusive runs are not graded, so no graded run was dropped")
    }

    func testRunsBeforeTheLogComeFromTheRunHistory() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.songs["a"] = song("a", runs: Array(repeating: "2026-11-25T10:00:00Z", count: 4) + Array(repeating: "2026-11-26T10:00:00Z", count: 10))
        p.songs["b"] = song("b", runs: ["2026-11-25T11:00:00Z"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertEqual(day(c, "2026-11-25T12:00:00Z", in: cal)?.gradedRuns, 5)
        XCTAssertEqual(day(c, "2026-11-25T12:00:00Z", in: cal)?.level, 1)
        XCTAssertEqual(day(c, "2026-11-26T12:00:00Z", in: cal)?.gradedRuns, 10)
        XCTAssertEqual(runs(c), 15)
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
        XCTAssertTrue(c.hasDaysMissingRuns)
        XCTAssertTrue(c.hasUnknownDays)
        // The oldest kept run's day may also have lost runs: its count is a lower bound.
        XCTAssertTrue(day(c, "2026-11-20T12:00:00Z", in: cal)!.runsMayBeMissing)
        XCTAssertEqual(ProgressCharts.dayDescription(day(c, "2026-11-20T12:00:00Z", in: cal)!, dayName: "x"),
                       "x: practised, at least 20 graded runs")
        XCTAssertFalse(day(c, "2026-11-21T12:00:00Z", in: cal)!.runsMayBeMissing)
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
        XCTAssertFalse(later.hasDaysMissingRuns)
        XCTAssertFalse(later.days.contains { $0.mayBeMissing })
    }

    func testLegacyRunsWithoutDatesMakeEarlierDaysNotKnown() throws {
        let cal = calendar("UTC")
        let json = #"{"songId":"a","gradedRuns":7,"cleanRuns":5,"attempts":7,"lastPracticed":"2026-11-15T10:00:00Z"}"#
        var p = AppProgress()
        p.songs["a"] = try ProgressStore.decoder.decode(SongProgress.self, from: Data(json.utf8))
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertTrue(day(c, "2026-11-15T12:00:00Z", in: cal)!.runsMayBeMissing)
        XCTAssertFalse(day(c, "2026-11-16T12:00:00Z", in: cal)!.runsMayBeMissing)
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

    // MARK: Practice log

    func testPracticeLogRecordsSecondsAndGradedRunsPerDay() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.recordPracticeTime(seconds: 300, gradedRun: true, now: at("2026-11-30T10:00:00Z"), calendar: cal)
        p.recordPracticeTime(seconds: 120, gradedRun: false, now: at("2026-11-30T23:59:00Z"), calendar: cal)
        p.recordPracticeTime(seconds: 60, gradedRun: true, now: at("2026-12-01T00:00:30Z"), calendar: cal)
        XCTAssertEqual(p.practiceSeconds, 480)
        XCTAssertEqual(p.practiceLog.entries, [PracticeLog.Entry(day: "2026-11-30", seconds: 420, gradedRuns: 1),
                                               PracticeLog.Entry(day: "2026-12-01", seconds: 60, gradedRuns: 1)])
        XCTAssertFalse(p.practiceLog.firstDayMayBePartial, "a new install: nothing was practised before the log")
        // Practice from before the log (an update, not a new install) makes its first day possibly partial.
        var updated = AppProgress()
        updated.practiceSeconds = 3600
        updated.recordPracticeTime(seconds: 60, gradedRun: true, now: at("2026-11-30T10:00:00Z"), calendar: cal)
        XCTAssertTrue(updated.practiceLog.firstDayMayBePartial)
        XCTAssertEqual(updated.practiceSeconds, 3660)
        // A clock set back files the time under its own, older day, keeping the order.
        p.recordPracticeTime(seconds: 30, gradedRun: true, now: at("2026-11-29T12:00:00Z"), calendar: cal)
        XCTAssertEqual(p.practiceLog.entries.map { $0.day }, ["2026-11-29", "2026-11-30", "2026-12-01"])
        XCTAssertEqual(p.practiceLog.entry(day: "2026-11-29")?.gradedRuns, 1)
        // Nonsense durations never make the log negative.
        p.recordPracticeTime(seconds: -.infinity, gradedRun: false, now: at("2026-12-01T09:00:00Z"), calendar: cal)
        XCTAssertEqual(p.practiceLog.entry(day: "2026-12-01")?.seconds, 60)
    }

    func testPracticeLogDayFollowsTheLocalCalendar() {
        let instant = at("2026-11-30T23:30:00Z")
        XCTAssertEqual(PracticeLog.dayKey(instant, calendar: calendar("Europe/London")), "2026-11-30")
        XCTAssertEqual(PracticeLog.dayKey(instant, calendar: calendar("Asia/Tokyo")), "2026-12-01")
        XCTAssertEqual(PracticeLog.dayKey(instant, calendar: calendar("America/Los_Angeles")), "2026-11-30")
        XCTAssertEqual(PracticeLog.dayKey(at("2027-01-02T12:00:00Z"), calendar: calendar("UTC")), "2027-01-02")
        var log = PracticeLog()
        log.add(seconds: 100, gradedRun: true, now: instant, calendar: calendar("Asia/Tokyo"))
        log.add(seconds: 50, gradedRun: true, now: at("2026-11-30T16:00:00Z"), calendar: calendar("Asia/Tokyo"))
        XCTAssertEqual(log.entries, [PracticeLog.Entry(day: "2026-12-01", seconds: 150, gradedRuns: 2)])

        // The calendar finds the logged day in the same time zone: today in Tokyo.
        var p = AppProgress()
        p.recordPracticeTime(seconds: 600, gradedRun: true, now: instant, calendar: calendar("Asia/Tokyo"))
        let c = ProgressCharts.practiceCalendar(p, calendar: calendar("Asia/Tokyo"), now: at("2026-12-01T03:00:00Z"))
        XCTAssertTrue(c.days.last!.isToday && c.days.last!.practised)
        XCTAssertEqual(c.days.last!.minutes, 10)
        XCTAssertEqual(c.days[c.days.count - 2].seconds, nil, "before the log began")
    }

    func testPracticeLogKeepsNinetyDays() {
        let cal = calendar("UTC")
        var p = AppProgress()
        let start = at("2026-06-01T12:00:00Z")
        for i in 0..<95 { p.recordPracticeTime(seconds: 60, gradedRun: true, now: start.addingTimeInterval(Double(i) * 86_400), calendar: cal) }
        XCTAssertEqual(p.practiceLog.entries.count, PracticeLog.dayLimit)
        XCTAssertEqual(PracticeLog.dayLimit, 90)
        XCTAssertEqual(p.practiceLog.entries.first?.day, "2026-06-06")
        XCTAssertFalse(p.practiceLog.firstDayMayBePartial, "every kept day was logged in full")
        XCTAssertEqual(p.practiceSeconds, 95 * 60, "the running total keeps everything")
    }

    func testOlderProgressFilesLoadWithoutALog() throws {
        let old = #"{"schemaVersion":1,"songs":{},"practiceSeconds":120}"#
        let p = try ProgressStore.decodeBackup(Data(old.utf8))
        XCTAssertTrue(p.practiceLog.entries.isEmpty)
        XCTAssertTrue(p.practiceLog.firstDayMayBePartial)
        XCTAssertEqual(p.practiceSeconds, 120)

        // A damaged log is dropped; the rest of the progress stays.
        // One damaged day loses only that day, and the first day kept may then be partial.
        let oneBad = #"{"schemaVersion":1,"songs":{},"practiceLog":{"firstDayMayBePartial":false,"entries":[{"day":"2026-11-29","seconds":"x"},{"day":"2026-11-30","seconds":60,"gradedRuns":1},7]}}"#
        let b = try ProgressStore.decodeBackup(Data(oneBad.utf8))
        XCTAssertEqual(b.practiceLog.entries, [PracticeLog.Entry(day: "2026-11-30", seconds: 60, gradedRuns: 1)])
        XCTAssertTrue(b.practiceLog.firstDayMayBePartial)
        let unreadable = #"{"schemaVersion":1,"songs":{},"practiceLog":{"firstDayMayBePartial":false,"entries":"x"}}"#
        let u = try ProgressStore.decodeBackup(Data(unreadable.utf8))
        XCTAssertTrue(u.practiceLog.entries.isEmpty)
        XCTAssertTrue(u.practiceLog.firstDayMayBePartial)
        let clean = #"{"schemaVersion":1,"songs":{},"practiceLog":{"firstDayMayBePartial":false,"entries":[{"day":"2026-11-30","seconds":60,"gradedRuns":1}]}}"#
        XCTAssertFalse(try ProgressStore.decodeBackup(Data(clean.utf8)).practiceLog.firstDayMayBePartial)

        let damaged = #"{"schemaVersion":1,"songs":{},"practiceSeconds":90,"practiceLog":5}"#
        let q = try ProgressStore.decodeBackup(Data(damaged.utf8))
        XCTAssertTrue(q.practiceLog.entries.isEmpty)
        XCTAssertEqual(q.practiceSeconds, 90)

        // Out of order and repeated days are put right.
        let messy = #"{"schemaVersion":1,"songs":{},"practiceLog":{"entries":[{"day":"2026-11-30","seconds":60,"gradedRuns":1},{"day":"2026-11-29","seconds":30,"gradedRuns":0},{"day":"2026-11-30","seconds":10,"gradedRuns":2},{"day":"2026-11-28","seconds":-5,"gradedRuns":1}]}}"#
        let m = try ProgressStore.decodeBackup(Data(messy.utf8))
        XCTAssertEqual(m.practiceLog.entries, [PracticeLog.Entry(day: "2026-11-29", seconds: 30, gradedRuns: 0),
                                               PracticeLog.Entry(day: "2026-11-30", seconds: 70, gradedRuns: 3)])

        // Saved and loaded again unchanged.
        var r = AppProgress()
        r.recordPracticeTime(seconds: 75, gradedRun: true, now: at("2026-11-30T10:00:00Z"), calendar: calendar("UTC"))
        XCTAssertEqual(try ProgressStore.decodeBackup(try ProgressStore.encodeBackup(r)), r)
    }

    func testCalendarShowsMinutesFromTheLogAndRunsBeforeIt() {
        let cal = calendar("UTC")
        var p = AppProgress()
        // Before the log: runs only, some of them dropped from a full history.
        let runTimes = Array(repeating: "2026-11-10T10:00:00Z", count: 5) + Array(repeating: "2026-11-12T10:00:00Z", count: 40)
        p.songs["a"] = song("a", runs: runTimes)
        // The log starts on 20 November, after practice from before it.
        p.practiceSeconds = 3000
        p.recordPracticeTime(seconds: 600, gradedRun: true, now: at("2026-11-20T10:00:00Z"), calendar: cal)
        p.recordPracticeTime(seconds: 30, gradedRun: true, now: at("2026-11-20T11:00:00Z"), calendar: cal)
        p.recordPracticeTime(seconds: 1900, gradedRun: true, now: at("2026-11-25T10:00:00Z"), calendar: cal)
        p.recordPracticeTime(seconds: 20, gradedRun: false, now: at("2026-12-01T08:00:00Z"), calendar: cal)
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))

        let first = day(c, "2026-11-20T12:00:00Z", in: cal)!
        XCTAssertEqual(first.seconds, 630)
        XCTAssertEqual(first.minutes, 11)
        XCTAssertEqual(first.gradedRuns, 2)
        XCTAssertTrue(first.minutesMayBeMissing, "the log's first day may have had practice before the log began")
        XCTAssertEqual(first.level, 2)
        XCTAssertEqual(first.mark, "11")
        XCTAssertEqual(ProgressCharts.dayDescription(first, dayName: "x"), "x: practised at least 11 minutes, at least 2 graded runs")

        let empty = day(c, "2026-11-22T12:00:00Z", in: cal)!
        XCTAssertEqual(empty.seconds, 0)
        XCTAssertFalse(empty.practised)
        XCTAssertFalse(empty.mayBeMissing, "the log covers it: nothing was played")
        XCTAssertEqual(ProgressCharts.dayDescription(empty, dayName: "x"), "x: nothing recorded")

        let long = day(c, "2026-11-25T12:00:00Z", in: cal)!
        XCTAssertEqual(long.level, 4)
        XCTAssertEqual(long.mark, "32")
        XCTAssertFalse(long.minutesMayBeMissing)

        let today = c.days.last!
        XCTAssertEqual(today.mark, "<1")
        XCTAssertEqual(today.level, 1)
        XCTAssertEqual(ProgressCharts.dayDescription(today, dayName: "x"), "Today, x: practised under a minute")

        // Before the log: the run history, hedged where runs were dropped.
        let before = day(c, "2026-11-12T12:00:00Z", in: cal)!
        XCTAssertNil(before.seconds)
        XCTAssertEqual(before.mark, "•")
        XCTAssertTrue(before.runsMayBeMissing)
        XCTAssertTrue(day(c, "2026-11-10T12:00:00Z", in: cal)!.mayBeMissing)
        XCTAssertTrue(c.hasUnknownDays && c.hasDaysMissingRuns && c.hasDaysWithoutMinutes)
        XCTAssertFalse(c.minutesCoverAllDays)
        XCTAssertEqual(c.minutesFrom, at("2026-11-20T00:00:00Z"))
        XCTAssertEqual(c.keptSeconds, 2550)
        XCTAssertEqual(ProgressCharts.calendarSummary(c), "Practice recorded on at least 4 days in the last 6 weeks.")
        XCTAssertEqual(ProgressCharts.minutesSummary(c, fromName: "20 November"),
                       "Since 20 November, when the app began keeping minutes per day: at least 42 min of practice.")
    }

    func testAPractisedDayWithoutALogEntryHasMinutesNotKnown() {
        let cal = calendar("UTC")
        var p = AppProgress()
        p.recordPracticeTime(seconds: 600, gradedRun: true, now: at("2026-11-20T10:00:00Z"), calendar: cal)
        // Practice the log did not see (for example a progress file put together elsewhere): only the last practice date.
        var s = SongProgress(songId: "a")
        s.lastPracticed = at("2026-11-25T10:00:00Z")
        p.songs["a"] = s
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        let d = day(c, "2026-11-25T12:00:00Z", in: cal)!
        XCTAssertTrue(d.practised && d.inLog)
        XCTAssertNil(d.seconds)
        XCTAssertNil(d.minutes)
        XCTAssertEqual(d.mark, "•")
        XCTAssertEqual(d.level, 1)
        XCTAssertEqual(ProgressCharts.dayDescription(d, dayName: "x"), "x: practised")
        XCTAssertEqual(day(c, "2026-11-24T12:00:00Z", in: cal)?.seconds, 0, "covered, nothing anywhere: no practice")
        XCTAssertTrue(c.hasDaysWithoutMinutes)
        XCTAssertTrue(c.keptSecondsMayBeMissing)
        XCTAssertEqual(c.keptSeconds, 600)
        XCTAssertEqual(c.minutesFrom, at("2026-11-20T00:00:00Z"))
        XCTAssertEqual(ProgressCharts.minutesSummary(c, fromName: "20 November"),
                       "Since 20 November, when the app began keeping minutes per day: at least 10 min of practice.")
    }

    func testDayKeysAreGregorianWhateverTheLearnersCalendar() {
        func cal(_ id: Calendar.Identifier) -> Calendar {
            var c = Calendar(identifier: id); c.timeZone = TimeZone(identifier: "UTC")!; return c
        }
        XCTAssertEqual(PracticeLog.dayKey(at("2026-12-01T12:00:00Z"), calendar: cal(.japanese)), "2026-12-01")
        XCTAssertEqual(PracticeLog.dayKey(at("2026-12-01T12:00:00Z"), calendar: cal(.buddhist)), "2026-12-01")
        // 2023 had a leap second month in the Chinese calendar: these two days share month and day numbers there.
        let chinese = cal(.chinese)
        XCTAssertEqual(PracticeLog.dayKey(at("2023-02-25T12:00:00Z"), calendar: chinese), "2023-02-25")
        XCTAssertEqual(PracticeLog.dayKey(at("2023-03-27T12:00:00Z"), calendar: chinese), "2023-03-27")
        // The time zone still comes from the learner's calendar.
        var tokyo = cal(.japanese); tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        XCTAssertEqual(PracticeLog.dayKey(at("2026-11-30T23:30:00Z"), calendar: tokyo), "2026-12-01")

        // Recorded under one calendar and shown under another, the days still match.
        var p = AppProgress()
        p.recordPracticeTime(seconds: 300, gradedRun: true, now: at("2023-02-25T12:00:00Z"), calendar: chinese)
        p.recordPracticeTime(seconds: 600, gradedRun: true, now: at("2023-03-27T12:00:00Z"), calendar: cal(.gregorian))
        XCTAssertEqual(p.practiceLog.entries.map { $0.day }, ["2023-02-25", "2023-03-27"])
        let c = ProgressCharts.practiceCalendar(p, calendar: cal(.japanese), now: at("2023-03-28T10:00:00Z"))
        XCTAssertEqual(c.days.first { $0.isToday }?.seconds, 0)
        XCTAssertEqual(c.days[c.days.count - 2].seconds, 600)
        XCTAssertEqual(c.days.filter { $0.practised }.count, 2)
        XCTAssertEqual(c.keptSeconds, 900)
    }

    func testAHeavyUserOfOneSongIsNotNotKnownOnceTheLogCoversTheCalendar() {
        let cal = calendar("UTC")
        var p = AppProgress()
        // Sixty runs a day of one song: the run history only reaches back to the last day.
        var s = SongProgress(songId: "a")
        for d in 0...50 {   // 12 October to 1 December
            let date = at("2026-10-12T10:00:00Z").addingTimeInterval(Double(d) * 86_400)
            for _ in 0..<60 { s.record(report(.pass), context: passage, now: date) }
            p.recordPracticeTime(seconds: 60 * 40, gradedRun: true, now: date, calendar: cal)
            for _ in 1..<60 { p.recordPracticeTime(seconds: 0, gradedRun: true, now: date, calendar: cal) }
        }
        p.songs["a"] = s
        let c = ProgressCharts.practiceCalendar(p, calendar: cal, now: at("2026-12-01T10:00:00Z"))
        XCTAssertTrue(c.minutesCoverAllDays)
        XCTAssertFalse(c.hasUnknownDays)
        XCTAssertFalse(c.hasDaysMissingRuns)
        XCTAssertFalse(c.keptSecondsMayBeMissing, "the log's partial first day is before the calendar")
        XCTAssertEqual(c.practisedDays, 42)
        XCTAssertTrue(c.days.allSatisfy { $0.gradedRuns == 60 && $0.minutes == 40 && $0.level == 4 })
        XCTAssertEqual(ProgressCharts.calendarSummary(c), "Practice recorded on 42 days in the last 6 weeks.")
        XCTAssertEqual(ProgressCharts.minutesSummary(c, fromName: "x"), "In the last 6 weeks: 28 h 0 min of practice.")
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
        // The third step is the first phrase In time at 60%: the same bars waiting, and the two hard spots in them at 60%,
        // are not needed any more (StepNeeds).
        let far = pa.far(in: a)
        XCTAssertEqual(far.done, 2); XCTAssertEqual(far.notNeeded, 3)
        XCTAssertEqual(rowA.fraction, far.fraction, accuracy: 1e-12, "As the song's page counts")
        XCTAssertEqual(rowA.fraction, 5.0 / Double(a.steps.count), accuracy: 1e-12)
        XCTAssertEqual(rowA.text, "2 of \(a.steps.count) steps, 3 not needed")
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

    // MARK: Number tiles (UX plan 5.6)

    func testTilesCountDaysThisMonthAndMinutesInTheLastSevenDays() {
        let cal = calendar("Europe/London")
        var progress = AppProgress()
        // Log days: 28 November (last month), 2 and 8 December; today is 9 December.
        progress.recordPracticeTime(seconds: 600, gradedRun: true, now: at("2026-11-28T10:00:00Z"), calendar: cal)
        progress.recordPracticeTime(seconds: 1200, gradedRun: true, now: at("2026-12-02T10:00:00Z"), calendar: cal)
        progress.recordPracticeTime(seconds: 300, gradedRun: true, now: at("2026-12-08T10:00:00Z"), calendar: cal)
        let now = at("2026-12-09T12:00:00Z")
        let tiles = ProgressCharts.tiles(ProgressCharts.practiceCalendar(progress, calendar: cal, now: now), calendar: cal, now: now)
        XCTAssertEqual(tiles.daysThisMonth, 2)
        XCTAssertFalse(tiles.daysThisMonthAtLeast)
        // The last seven days are 3 to 9 December: only the 8th.
        XCTAssertEqual(tiles.weekSeconds, 300)
        XCTAssertFalse(tiles.weekSecondsAtLeast)
    }

    func testTilesWithoutALogHaveNoMinutes() {
        let cal = calendar("UTC")
        var progress = AppProgress()
        progress.songs["a"] = song("a", runs: ["2026-12-08T10:00:00Z"])
        let now = at("2026-12-09T12:00:00Z")
        let tiles = ProgressCharts.tiles(ProgressCharts.practiceCalendar(progress, calendar: cal, now: now), calendar: cal, now: now)
        XCTAssertEqual(tiles.daysThisMonth, 1)
        XCTAssertNil(tiles.weekSeconds)
    }

    func testTilesSayAtLeastWhenAPractisedDayHasNoMinutes() {
        let cal = calendar("UTC")
        var progress = AppProgress()
        progress.recordPracticeTime(seconds: 600, gradedRun: true, now: at("2026-12-05T10:00:00Z"), calendar: cal)
        // A run on the 7th that the log did not record (a song's run, no log entry that day).
        progress.songs["a"] = song("a", runs: ["2026-12-07T10:00:00Z"])
        let now = at("2026-12-09T12:00:00Z")
        let tiles = ProgressCharts.tiles(ProgressCharts.practiceCalendar(progress, calendar: cal, now: now), calendar: cal, now: now)
        XCTAssertEqual(tiles.daysThisMonth, 2)
        XCTAssertTrue(tiles.weekSecondsAtLeast)
    }

    func testTrendLineInPlainWords() {
        XCTAssertEqual(ProgressCharts.trendLine(passage: "Bars 1–4, right hand, In time", earlier: 1.7, recent: 0.3),
                       "Bars 1–4, right hand, In time: fewer mistakes lately")
        XCTAssertEqual(ProgressCharts.trend(earlier: 0.5, recent: 1.0), .more)
        XCTAssertEqual(ProgressCharts.trend(earlier: 1.0, recent: 1.04), .same)
        XCTAssertTrue(ProgressCharts.trendLine(passage: "Bar 3", earlier: 1, recent: 1).hasSuffix("about as many mistakes as at first"))
    }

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
