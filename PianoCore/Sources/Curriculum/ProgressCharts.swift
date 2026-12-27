import Foundation
import PracticeEngine

/// The numbers behind the pictures on the Progress screen, worked out only from what the app saves.
///
/// Pure functions: the calendar (time zone, first weekday) and "now" are passed in, so tests can fix both. Each function
/// is one pass over the saved records. The app works them out once per change of progress, never per key press.
///
/// What is saved, and so what can be shown honestly:
/// - The practice log (`AppProgress.practiceLog`) keeps minutes and graded runs per day, from the version that added
///   it. Days it covers are complete, apart from its first day, which may also have had practice before the log began.
/// - Before the log, only graded runs keep their date, and only the last `SongProgress.historyLength` of each song.
///   Days before the oldest kept run of a song with dropped runs may be missing practice, and are said to be.
public enum ProgressCharts {

    // MARK: Practice days

    /// How many days the practice calendar covers, ending today.
    public static let calendarDays = 42

    public struct Day: Hashable, Sendable {
        /// The start of the day, in the calendar the days were worked out with.
        public var start: Date
        /// Seconds practised, when known: the day is covered by the practice log and has an entry (0 for a covered day
        /// with no practice at all). Nil before the log began, and for a covered day that shows practice elsewhere
        /// (say a song's last practice) but has no log entry: its minutes are not known.
        public var seconds: Double?
        /// The practice log covers this day (it is on or after the log's first day).
        public var inLog: Bool
        /// Graded runs on this day: from the log where it covers the day, otherwise those still in the run history.
        public var gradedRuns: Int
        /// Something on this day shows practice: a log entry, a graded run, a technique sample, a practice-plan item,
        /// or the song's last practice.
        public var practised: Bool
        public var isToday: Bool
        /// The day is before the log and before every song's run history is complete: runs may have been dropped, so
        /// `gradedRuns` is a lower bound and an empty day is "not known" rather than "no practice".
        public var runsMayBeMissing: Bool
        /// The first day of the log, which may also hold practice from before the log began: `seconds` is a lower bound.
        public var minutesMayBeMissing: Bool

        /// Nothing is recorded, and practice on this day may have been dropped from the record.
        public var mayBeMissing: Bool { !practised && runsMayBeMissing }
        public var minutesKept: Bool { seconds != nil }
        /// Whole minutes, rounded; nil when not known.
        public var minutes: Int? { seconds.map { Int(($0 / 60).rounded()) } }

        /// Shade from 0 (nothing recorded) to 4. With minutes kept: 1 under 5 minutes, 2 under 15, 3 under 30,
        /// 4 for 30 or more. A practised day whose minutes are not known is 1.
        public var level: Int {
            guard practised else { return 0 }
            guard let seconds else { return 1 }
            switch seconds / 60 {
            case ..<5: return 1
            case ..<15: return 2
            case ..<30: return 3
            default: return 4
            }
        }

        /// What the square shows: minutes ("12", "<1") where they are known, a dot for practice with minutes not known.
        public var mark: String? {
            guard practised else { return nil }
            guard let minutes else { return "•" }
            return minutes == 0 ? "<1" : "\(minutes)"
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
        /// Any practice is recorded at all, inside the calendar or before it.
        public var hasAnyRecord: Bool

        /// The number of days the summary counts over.
        public var dayCount: Int { days.count }
        /// Some empty day may have had practice that is no longer recorded: counts of days are "at least".
        public var hasUnknownDays: Bool { days.contains { $0.mayBeMissing } }
        /// Some day may be missing runs that are no longer kept (the footnote).
        public var hasDaysMissingRuns: Bool { days.contains { $0.runsMayBeMissing } }
        /// Some practised day shown has minutes not known (shown with a dot).
        public var hasDaysWithoutMinutes: Bool { days.contains { $0.practised && !$0.minutesKept } }
        /// The first day in the calendar the log covers; nil when it covers none of it.
        public var minutesFrom: Date? { days.first { $0.inLog }?.start }
        /// The log covers every day shown.
        public var minutesCoverAllDays: Bool { !days.isEmpty && days.allSatisfy { $0.inLog } }
        /// Seconds practised on the days with minutes known.
        public var keptSeconds: Double { days.reduce(0) { $0 + ($1.seconds ?? 0) } }
        /// The kept seconds are a lower bound: the log's possibly partial first day is shown, or a day the log covers
        /// shows practice without a log entry.
        public var keptSecondsMayBeMissing: Bool {
            days.contains { $0.minutesMayBeMissing || ($0.inLog && $0.practised && $0.seconds == nil) }
        }
    }

    /// The last seven days, oldest first, each with whether practice was recorded on it (the Songs week row).
    /// Uses the same rule as the Progress calendar, so the two screens always agree.
    public static func thisWeek(_ progress: AppProgress, calendar: Calendar, now: Date) -> [(day: Date, practised: Bool)] {
        practiceCalendar(progress, calendar: calendar, now: now, dayCount: 7).days.map { ($0.start, $0.practised) }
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
        var hasAnyRecord = !progress.practiceLog.entries.isEmpty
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

        let log = progress.practiceLog
        let logFrom = log.entries.first?.day
        var days: [Day] = []
        days.reserveCapacity(count)
        for i in 0..<count {
            guard let d = calendar.date(byAdding: .day, value: i, to: first) else { continue }
            let start = calendar.startOfDay(for: d)
            if let last = days.last, last.start == start { continue }   // a time zone change can repeat a day
            let key = PracticeLog.dayKey(start, calendar: calendar)
            let covered = logFrom.map { key >= $0 } ?? false
            let entry = covered ? log.entry(day: key) : nil
            let kept = runs[start] ?? 0
            let otherEvidence = practised.contains(start)
            days.append(Day(start: start,
                            seconds: covered ? (entry?.seconds ?? (otherEvidence ? nil : 0)) : nil,
                            inLog: covered,
                            gradedRuns: covered ? max(entry?.gradedRuns ?? 0, kept) : kept,
                            practised: entry != nil || otherEvidence, isToday: start == today,
                            runsMayBeMissing: !covered && fullFrom.map { start < $0 } == true,
                            minutesMayBeMissing: covered && log.firstDayMayBePartial && key == logFrom))
        }
        let firstWeekday = calendar.firstWeekday
        let leading = ((days.first.map { calendar.component(.weekday, from: $0.start) } ?? firstWeekday) - firstWeekday + 7) % 7
        return PracticeCalendar(days: days, leadingBlanks: leading, firstWeekday: firstWeekday,
                                practisedDays: days.filter { $0.practised }.count, hasAnyRecord: hasAnyRecord)
    }

    private static func span(_ dayCount: Int) -> String {
        if dayCount % 7 == 0 { return dayCount == 7 ? "the last week" : "the last \(dayCount / 7) weeks" }
        return dayCount == 1 ? "today" : "the last \(dayCount) days"
    }

    /// One plain sentence for the calendar. "Recorded", because attempts stopped before a result leave nothing behind;
    /// "at least" when an older day may have lost its record.
    public static func calendarSummary(_ c: PracticeCalendar) -> String {
        guard c.hasAnyRecord else { return "The days you practise will show here." }
        if c.practisedDays == 0 { return "No practice recorded in \(span(c.dayCount))." }
        let days = c.practisedDays == 1 ? "1 day" : "\(c.practisedDays) days"
        return "Practice recorded on \(c.hasUnknownDays ? "at least " : "")\(days) in \(span(c.dayCount))."
    }

    /// The minutes in the calendar, or nil when none of its days has minutes kept. `fromName` is the formatted first
    /// day with minutes kept.
    public static func minutesSummary(_ c: PracticeCalendar, fromName: String) -> String? {
        guard c.minutesFrom != nil else { return nil }
        let time = (c.keptSecondsMayBeMissing ? "at least " : "") + durationText(seconds: c.keptSeconds)
        if c.minutesCoverAllDays { return "In \(span(c.dayCount)): \(time) of practice." }
        return "Since \(fromName), when the app began keeping minutes per day: \(time) of practice."
    }

    /// What one day of the calendar shows, in words (for VoiceOver). `dayName` is the formatted date.
    public static func dayDescription(_ day: Day, dayName: String) -> String {
        let prefix = day.isToday ? "Today, \(dayName)" : dayName
        guard day.practised else { return day.mayBeMissing ? "\(prefix): not known" : "\(prefix): nothing recorded" }
        var parts = ["practised"]
        if let minutes = day.minutes {
            let amount = minutes == 0 ? "under a minute" : (minutes == 1 ? "1 minute" : "\(minutes) minutes")
            parts[0] = "practised \(day.minutesMayBeMissing ? "at least " : "")\(amount)"
        }
        if day.gradedRuns > 0 {
            let runs = day.gradedRuns == 1 ? "1 graded run" : "\(day.gradedRuns) graded runs"
            parts.append((day.runsMayBeMissing || day.minutesMayBeMissing ? "at least " : "") + runs)
        }
        return "\(prefix): " + parts.joined(separator: ", ")
    }

    /// "3 h 25 min", or "25 min" under an hour.
    public static func durationText(seconds: Double) -> String {
        let minutes = Int(max(0, seconds) / 60)
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }

    // MARK: The week's bars (UX plan 9)

    /// One of the last seven days as a bar on the Progress screen's week card.
    public struct WeekBar: Hashable, Sendable, Identifiable {
        public var day: Day
        /// The bar's height from 0 to 1. A day with practice is never 0, so it always shows a bar.
        public var fraction: Double
        /// Over the bar: the calendar's own mark (minutes, "<1", or a dot when they are not known), "?" for a day
        /// whose record may be missing, nothing for a day without practice.
        public var mark: String? { day.mark ?? (day.mayBeMissing ? "?" : nil) }
        public var id: Date { day.start }
    }

    /// The last seven days of the calendar, oldest first. The tallest bar is the longest day, or `weekBarMinutes` when
    /// every day was shorter, so a week of a few minutes a day does not look like hours.
    public static func weekBars(_ practice: PracticeCalendar) -> [WeekBar] {
        let days = practice.days.suffix(7)
        let top = max(weekBarMinutes * 60, days.compactMap(\.seconds).max() ?? 0)
        return days.map { day in
            guard day.practised else { return WeekBar(day: day, fraction: 0) }
            return WeekBar(day: day, fraction: max(0.08, min(1, (day.seconds ?? 0) / top)))
        }
    }

    public static let weekBarMinutes = 20.0

    /// What the week card says instead of a count when no day of the seven has practice: how the bars work before the
    /// first practice, and a way back in after a quiet week. Nil when there is practice to count.
    public static func weekInvitation(_ practice: PracticeCalendar, hasLesson: Bool) -> String? {
        guard !practice.days.suffix(7).contains(where: \.practised) else { return nil }
        guard practice.hasAnyRecord else { return "Each day you practise gets a bar here, starting with your first." }
        return "No practice recorded in the last 7 days." + (hasLesson ? " Today’s lesson is an easy way back in." : "")
    }

    // MARK: Number tiles (UX plan 5.6)

    /// The numbers at the top of the Progress screen, from the practice calendar.
    public struct Tiles: Hashable, Sendable {
        /// Days with practice recorded so far this calendar month.
        public var daysThisMonth: Int
        /// Some earlier day of this month may be missing its record (older runs no longer kept): "at least".
        public var daysThisMonthAtLeast: Bool
        /// Seconds practised in the last seven days, counting the days whose minutes are known; nil when none of the
        /// seven days is covered by the practice log.
        public var weekSeconds: Double?
        /// Some practised day of the seven has minutes not known, or only in part: "at least".
        public var weekSecondsAtLeast: Bool
    }

    /// The tiles' numbers. `practice` is the calendar for the same `calendar` and `now`; it covers more than a month, so
    /// every day of this month so far is in it.
    public static func tiles(_ practice: PracticeCalendar, calendar: Calendar, now: Date) -> Tiles {
        let month = practice.days.filter { calendar.isDate($0.start, equalTo: now, toGranularity: .month) }
        let week = practice.days.suffix(7)
        let covered = week.contains { $0.inLog }
        let seconds = week.reduce(0.0) { $0 + ($1.seconds ?? 0) }
        let partial = week.contains { ($0.practised && $0.seconds == nil) || $0.minutesMayBeMissing }
        return Tiles(daysThisMonth: month.filter { $0.practised }.count,
                     daysThisMonthAtLeast: month.contains { $0.mayBeMissing },
                     weekSeconds: covered ? seconds : nil,
                     weekSecondsAtLeast: covered && partial)
    }

    /// Which way a passage's mistakes per run went, comparing the first runs with the latest.
    public enum Trend: Sendable, Equatable { case fewer, more, same }

    /// Fewer or more when the mistakes per run moved by more than 0.05; otherwise about the same.
    public static func trend(earlier: Double, recent: Double) -> Trend {
        if recent < earlier - 0.05 { return .fewer }
        if recent > earlier + 0.05 { return .more }
        return .same
    }

    /// One plain line for a song's practised passage: "Measures 1–4, right hand, In time: fewer mistakes lately".
    /// `passage` is the passage in words, starting with a capital.
    public static func trendLine(passage: String, earlier: Double, recent: Double) -> String {
        switch trend(earlier: earlier, recent: recent) {
        case .fewer: return "\(passage): fewer mistakes lately"
        case .more: return "\(passage): more mistakes lately"
        case .same: return "\(passage): about as many mistakes as at first"
        }
    }

    // MARK: Steps per song

    public struct SongSteps: Hashable, Sendable, Identifiable {
        public var id: String
        public var title: String
        public var done: Int
        public var total: Int
        /// Steps without a tick that a harder one made pointless (`StepNeeds`): never called done.
        public var notNeeded = 0
        public var fraction: Double { total == 0 ? 0 : Double(done + notNeeded) / Double(total) }
        public var isFinished: Bool { total > 0 && done + notNeeded >= total }

        /// "4 of 9 steps", "4 of 9 steps, 5 not needed", or "All 9 steps done".
        public var text: String {
            if notNeeded > 0 { return "\(done) of \(total) steps, \(notNeeded) not needed" }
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
            return SongSteps(id: song.id, title: song.title, done: done, total: song.steps.count, notNeeded: p.notNeeded(in: song).count)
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
