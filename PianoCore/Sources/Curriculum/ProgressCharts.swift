import Foundation
import PracticeEngine

/// The numbers behind the pictures on the Progress screen, worked out only from what the app already saves.
///
/// Pure functions: the calendar (time zone, first weekday) and "now" are passed in, so tests can fix both. Each function
/// is one pass over the saved records. The app works them out once per change of progress, never per key press.
///
/// What is saved, and so what can be shown honestly:
/// - Graded runs keep their date, but only the last `SongProgress.historyLength` of each song. Older runs are dropped,
///   so days before the oldest kept run of a song with dropped runs may be missing practice.
/// - Minutes are saved only as one total (`AppProgress.practiceSeconds`), not per day, so the calendar shows days and
///   runs, and the minutes as a total.
public enum ProgressCharts {

    // MARK: Practice days

    /// How many days the practice calendar covers, ending today.
    public static let calendarDays = 42

    public struct Day: Hashable, Sendable {
        /// The start of the day, in the calendar the days were worked out with.
        public var start: Date
        /// Graded runs on this day that are still in the saved history.
        public var gradedRuns: Int
        /// Something on this day shows practice: a graded run, a technique sample, a practice-plan item, or the song's
        /// last practice.
        public var practised: Bool
        public var isToday: Bool
        /// Nothing is recorded, but the day is before every song's run history is complete, so practice may have been
        /// dropped from the record. Shown as "not known" rather than "no practice".
        public var mayBeMissing: Bool

        /// Shade from 0 (nothing recorded) to 4: 1 practised with no graded run kept, 2 one to three runs,
        /// 3 four to nine, 4 ten or more.
        public var level: Int {
            guard practised else { return 0 }
            switch gradedRuns {
            case 0: return 1
            case 1...3: return 2
            case 4...9: return 3
            default: return 4
            }
        }
    }

    public struct PracticeCalendar: Hashable, Sendable {
        /// The last `calendarDays` days, oldest first, ending with today.
        public var days: [Day]
        /// Empty cells before the first day, so each column of seven is one weekday.
        public var leadingBlanks: Int
        /// The calendar's first weekday, 1 = Sunday … 7 = Saturday, so the app can label its columns.
        public var firstWeekday: Int
        /// Days in the calendar with practice recorded.
        public var practisedDays: Int
        /// Graded runs in the calendar that are still in the saved history.
        public var gradedRuns: Int
        /// Set when it falls inside the calendar: days before it may be missing runs that are no longer kept.
        public var fullRecordsFrom: Date?
        /// Any practice is recorded at all, inside the calendar or before it.
        public var hasAnyRecord: Bool

        /// The number of days the summary counts over.
        public var dayCount: Int { days.count }
    }

    /// Practice days for the last `dayCount` days, ending on the day that contains `now`.
    public static func practiceCalendar(_ progress: AppProgress, calendar: Calendar, now: Date,
                                        dayCount: Int = ProgressCharts.calendarDays) -> PracticeCalendar {
        let count = max(1, dayCount)
        let today = calendar.startOfDay(for: now)
        let first = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -(count - 1), to: today) ?? today)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        func inWindow(_ d: Date) -> Bool { d >= first && d < tomorrow }

        var runs: [Date: Int] = [:]
        var practised = Set<Date>()
        var hasAnyRecord = false
        var fullFrom: Date? = nil
        for song in progress.songs.values {
            for r in song.recentRuns {
                hasAnyRecord = true
                guard inWindow(r.date) else { continue }
                let d = calendar.startOfDay(for: r.date)
                runs[d, default: 0] += 1
                practised.insert(d)
            }
            if let last = song.lastPracticed {
                hasAnyRecord = true
                if inWindow(last) { practised.insert(calendar.startOfDay(for: last)) }
            }
            // Runs were dropped (history full, or saved before dates were kept): only days after the oldest kept run
            // are complete.
            if song.gradedRuns > song.recentRuns.count, let anchor = song.recentRuns.first?.date ?? song.lastPracticed {
                let after = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: anchor)) ?? anchor
                fullFrom = max(fullFrom ?? after, after)
            }
        }
        for sample in progress.techniqueHistory {
            hasAnyRecord = true
            if inWindow(sample.date) { practised.insert(calendar.startOfDay(for: sample.date)) }
        }
        for session in progress.sessions where session.done.contains(where: { $0 != .reflect }) {
            hasAnyRecord = true
            if inWindow(session.date) { practised.insert(calendar.startOfDay(for: session.date)) }
        }

        var days: [Day] = []
        days.reserveCapacity(count)
        for i in 0..<count {
            guard let d = calendar.date(byAdding: .day, value: i, to: first) else { continue }
            let start = calendar.startOfDay(for: d)
            if let last = days.last, last.start == start { continue }   // a time zone change can repeat a day
            let isPractised = practised.contains(start)
            days.append(Day(start: start, gradedRuns: runs[start] ?? 0, practised: isPractised, isToday: start == today,
                            mayBeMissing: !isPractised && fullFrom.map { start < $0 } == true))
        }
        let firstWeekday = calendar.firstWeekday
        let leading = ((days.first.map { calendar.component(.weekday, from: $0.start) } ?? firstWeekday) - firstWeekday + 7) % 7
        let recordsFrom = fullFrom.flatMap { $0 > first ? $0 : nil }
        return PracticeCalendar(days: days, leadingBlanks: leading, firstWeekday: firstWeekday,
                                practisedDays: days.filter { $0.practised }.count,
                                gradedRuns: days.reduce(0) { $0 + $1.gradedRuns },
                                fullRecordsFrom: recordsFrom, hasAnyRecord: hasAnyRecord)
    }

    /// One plain sentence for the calendar. "Recorded", because runs that end without a grade leave no date behind;
    /// "at least" when older days may be missing runs.
    public static func calendarSummary(_ c: PracticeCalendar) -> String {
        guard c.hasAnyRecord else { return "The days you practise will show here." }
        let span = c.dayCount % 7 == 0 ? (c.dayCount == 7 ? "the last week" : "the last \(c.dayCount / 7) weeks")
                                       : (c.dayCount == 1 ? "today" : "the last \(c.dayCount) days")
        if c.practisedDays == 0 { return "No practice recorded in \(span)." }
        let days = c.practisedDays == 1 ? "1 day" : "\(c.practisedDays) days"
        return "Practice recorded on \(c.fullRecordsFrom == nil ? "" : "at least ")\(days) in \(span)."
    }

    /// What one day of the calendar shows, in words (for VoiceOver and the legend). `dayName` is the formatted date.
    public static func dayDescription(_ day: Day, dayName: String) -> String {
        let prefix = day.isToday ? "Today, \(dayName)" : dayName
        if day.practised {
            switch day.gradedRuns {
            case 0: return "\(prefix): practised"
            case 1: return "\(prefix): practised, 1 graded run"
            default: return "\(prefix): practised, \(day.gradedRuns) graded runs"
            }
        }
        return day.mayBeMissing ? "\(prefix): not known" : "\(prefix): nothing recorded"
    }

    /// "3 h 25 min", or "25 min" under an hour.
    public static func durationText(seconds: Double) -> String {
        let minutes = Int(max(0, seconds) / 60)
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }

    // MARK: Steps per song

    public struct SongSteps: Hashable, Sendable, Identifiable {
        public var id: String
        public var title: String
        public var done: Int
        public var total: Int
        public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
        public var isFinished: Bool { total > 0 && done >= total }

        /// "4 of 9 steps", or "All 9 steps done".
        public var text: String {
            if isFinished { return total == 1 ? "The only step is done" : "All \(total) steps done" }
            return "\(done) of \(total) step\(total == 1 ? "" : "s")"
        }
    }

    /// Steps done for every started song (a step ticked, or any attempt), in the order given. A step counts the same
    /// way as on the song page: one of the song's current steps that is in the song's completed steps.
    public static func songSteps(songs: [SongEntry], progress: AppProgress) -> [SongSteps] {
        songs.compactMap { song in
            guard let p = progress.songs[song.id], !p.completedSteps.isEmpty || p.attempts > 0 else { return nil }
            let done = song.steps.reduce(0) { $0 + (p.completedSteps.contains($1.id) ? 1 : 0) }
            return SongSteps(id: song.id, title: song.title, done: done, total: song.steps.count)
        }
    }

    // MARK: Later checks over time

    public struct WeekChecks: Hashable, Sendable, Identifiable {
        /// The start of the week, in the calendar the weeks were worked out with.
        public var weekStart: Date
        /// Later checks (see `PracticePhase.retention`) that week, and how many of them passed: the passage held up.
        public var checks: Int
        public var heldUp: Int
        public var id: Date { weekStart }
    }

    public struct LaterChecksOverTime: Hashable, Sendable {
        /// From the week of the oldest kept check (at most `maxWeeks` back) to this week, oldest first. Empty when no
        /// check is in the saved history.
        public var weeks: [WeekChecks]
        /// Checks shown in `weeks`.
        public var shownChecks: Int
        public var shownHeldUp: Int
        /// Every later check ever counted, including those no longer kept in detail.
        public var totalChecks: Int
        /// The longest span the chart covers, in weeks.
        public var maxWeeks: Int
    }

    public static let laterCheckWeeks = 12

    /// Later checks per week from the saved run history.
    public static func laterChecks(_ progress: AppProgress, calendar: Calendar, now: Date,
                                   maxWeeks: Int = ProgressCharts.laterCheckWeeks) -> LaterChecksOverTime {
        func weekStart(_ d: Date) -> Date { calendar.dateInterval(of: .weekOfYear, for: d)?.start ?? calendar.startOfDay(for: d) }
        let thisWeek = weekStart(now)
        let nextWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: thisWeek) ?? now
        let oldestShown = weekStart(calendar.date(byAdding: .weekOfYear, value: -(max(1, maxWeeks) - 1), to: thisWeek) ?? thisWeek)

        var buckets: [Date: (checks: Int, heldUp: Int)] = [:]
        var oldest: Date? = nil
        for song in progress.songs.values {
            for r in song.recentRuns where r.phase == .retention && r.date < nextWeek {
                let w = weekStart(r.date)
                guard w >= oldestShown else { continue }
                buckets[w, default: (0, 0)].checks += 1
                if r.passed { buckets[w, default: (0, 0)].heldUp += 1 }
                oldest = min(oldest ?? w, w)
            }
        }
        var weeks: [WeekChecks] = []
        if let oldest {
            var w = oldest
            while w <= thisWeek {
                let b = buckets[w] ?? (0, 0)
                weeks.append(WeekChecks(weekStart: w, checks: b.checks, heldUp: b.heldUp))
                guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: w) else { break }
                let start = weekStart(next)
                guard start > w else { break }
                w = start
            }
        }
        let shown = weeks.reduce(0) { $0 + $1.checks }
        return LaterChecksOverTime(weeks: weeks, shownChecks: shown, shownHeldUp: weeks.reduce(0) { $0 + $1.heldUp },
                                   totalChecks: max(progress.totalRetentionChecks, shown), maxWeeks: max(1, maxWeeks))
    }

    /// Said under the chart when it shows fewer checks than the sentence above it counts. Nil when they match.
    public static func laterChecksNote(_ c: LaterChecksOverTime) -> String? {
        guard c.shownChecks < c.totalChecks else { return nil }
        let scope = "from the last \(c.maxWeeks) weeks that are still kept by date"
        if c.shownChecks == 0 { return "The chart shows later checks \(scope). There are none to show." }
        return "The chart shows \(c.shownChecks) of your \(c.totalChecks) later checks: those \(scope)."
    }

    /// One week in words, for VoiceOver. `weekName` is the formatted week start.
    public static func weekDescription(_ w: WeekChecks, weekName: String) -> String {
        if w.checks == 0 { return "Week of \(weekName): no later checks" }
        return "Week of \(weekName): \(w.heldUp) of \(w.checks) held up"
    }
}
