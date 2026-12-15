import SwiftUI
import UIKit
import Combine
import Charts
import PianoCore

/// The Progress screen's pictures (UX plan step 1.5). The numbers come from `ProgressCharts` in PianoCore; these views
/// only draw them, with words beside each picture and a VoiceOver summary.

/// Everything the Progress screen lists, worked out only when something it depends on changes: the progress, the song
/// list, the day or time zone, a skill falling due, or a day change the screen was told about. The screen observes
/// AppModel, which republishes on every key press; on those updates this is one comparison of an unchanged progress
/// value (cheap while its collections share storage, which a cache hit keeps true) and of the song ids.
final class ProgressChartsCache {
    struct SongLine: Identifiable {
        let id: String
        let title: String
        let counts: String
        /// The practised passage in plain words, and which way its mistakes went (UX plan 5.6).
        let trend: String?
        let trendKind: ProgressCharts.Trend?
    }
    struct DueSkill: Identifiable {
        let skill: Skill
        let lesson: Lesson?
        var id: String { skill.id }
    }
    struct TrackSkills: Identifiable {
        let track: Track
        let started: [Skill]
        let waiting: [Skill]
        var id: Track { track }
    }
    struct TechniqueLine: Identifiable {
        let id: Int
        let title: String
        let timing: String?
        let legato: String?
    }

    struct Summary {
        var coach: ProgressCoach
        var calendar: ProgressCharts.PracticeCalendar
        var tiles: ProgressCharts.Tiles
        var laterChecks: ProgressCharts.LaterChecksOverTime
        var songSteps: [ProgressCharts.SongSteps]
        var songLines: [SongLine]
        var lessonsFinished: Int
        var lessonCount: Int
        var dueSkills: [DueSkill]
        var tracks: [TrackSkills]
        var technique: [TechniqueLine]
    }

    private var progress: AppProgress?
    private var songKeys: [(id: String, steps: Int)] = []
    private var validUntil = Date.distantPast
    private var zone: TimeZone?
    private var firstWeekday = 0
    private var calendarKind: Calendar.Identifier?
    private var token = 0
    private var cached: Summary?

    /// `token` changes when the screen hears of a new day or a clock or time zone change.
    func summary(progress: AppProgress, songs: [SongEntry], pack: ContentPack, token: Int, now: Date = Date()) -> Summary {
        let calendar = Calendar.autoupdatingCurrent
        if let cached, now < validUntil, token == self.token, zone == calendar.timeZone, firstWeekday == calendar.firstWeekday,
           calendarKind == calendar.identifier, self.progress == progress,
           songKeys.count == songs.count, zip(songKeys, songs).allSatisfy({ $0.id == $1.id && $0.steps == $1.steps.count }) {
            self.progress = progress   // equal: keep the newest copy, so the next comparison is again by storage
            return cached
        }
        let lessons = pack.lessons
        let songLines: [SongLine] = songs.compactMap { song in
            guard let sp = progress.songs[song.id], sp.gradedRuns > 0 else { return nil }
            let counts = "\(sp.passedRuns) of \(sp.gradedRuns) passed\(sp.errorFreeRatio != nil ? ", \(sp.errorFreeRuns) with no mistakes" : "")"
            var trend: String? = nil
            var kind: ProgressCharts.Trend? = nil
            if let ctx = sp.mainContext, let t = sp.errorTrend(for: ctx) {
                trend = ProgressCharts.trendLine(passage: ProgressScreen.contextText(ctx, song), earlier: t.earlier, recent: t.recent)
                kind = ProgressCharts.trend(earlier: t.earlier, recent: t.recent)
            }
            return SongLine(id: song.id, title: song.title, counts: counts, trend: trend, trendKind: kind)
        }
        let dueSkills: [DueSkill] = pack.skills.filter { progress.skills[$0.id]?.isDue(now: now) ?? false }.map { skill in
            let lesson = lessons.first { $0.skillIds.contains(skill.id) }
            return DueSkill(skill: skill, lesson: lesson)
        }
        let tracks: [TrackSkills] = Track.allCases.map { track in
            let skills = pack.skills.filter { $0.track == track }
            return TrackSkills(track: track, started: skills.filter { progress.skills[$0.id] != nil },
                               waiting: skills.filter { progress.skills[$0.id] == nil })
        }
        var technique: [TechniqueLine] = []
        let history = progress.techniqueHistory.suffix(30)
        if history.count >= 2 {
            for (i, sample) in history.reversed().prefix(10).enumerated() {
                let title = songs.first(where: { $0.id == sample.songId })?.title ?? sample.songId
                technique.append(TechniqueLine(id: i, title: title,
                                               timing: sample.timingSpreadMs.map { String(format: "%.0f ms", $0) },
                                               legato: sample.legatoShare.map { String(format: "%.0f%% joined", $0 * 100) }))
            }
        }
        let practice = ProgressCharts.practiceCalendar(progress, calendar: calendar, now: now)
        let tiles = ProgressCharts.tiles(practice, calendar: calendar, now: now)
        let coach = ProgressCoach(songs: songs, progress: progress, practice: practice, tiles: tiles, now: now)
        let summary = Summary(coach: coach, calendar: practice,
                              tiles: tiles,
                              laterChecks: ProgressCharts.laterChecks(progress, calendar: calendar, now: now),
                              songSteps: ProgressCharts.songSteps(songs: songs, progress: progress),
                              songLines: songLines,
                              lessonsFinished: progress.lessons.values.filter { $0.completed }.count,
                              lessonCount: lessons.count,
                              dueSkills: dueSkills, tracks: tracks, technique: technique)
        self.progress = progress
        self.token = token
        zone = calendar.timeZone
        firstWeekday = calendar.firstWeekday
        calendarKind = calendar.identifier
        songKeys = songs.map { (id: $0.id, steps: $0.steps.count) }
        // Valid until the next midnight, or until the next skill falls due if that is sooner.
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3600)
        let nextDue = progress.skills.values.compactMap { $0.nextReview }.filter { $0 > now }.min()
        validUntil = min(midnight, nextDue ?? midnight)
        cached = summary
        return summary
    }
}

/// Made once, not on every update of the screen that listens.
private enum DayOrClockChange {
    static let dayChanged = NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)
    static let clockChanged = NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
    static let regionChanged = NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification).receive(on: RunLoop.main)
}

extension View {
    /// Runs `action` when the day changes (midnight) or the clock, time zone or calendar settings change.
    func onDayOrClockChange(_ action: @escaping () -> Void) -> some View {
        self
            .onReceive(DayOrClockChange.dayChanged) { _ in action() }
            .onReceive(DayOrClockChange.clockChanged) { _ in action() }
            .onReceive(DayOrClockChange.regionChanged) { _ in action() }
    }
}

// MARK: Practice calendar

/// Equatable, and used with `.equatable()`, so a parent update with the same data (every key press) skips its body.
struct PracticeCalendarView: View, Equatable {
    let calendar: ProgressCharts.PracticeCalendar
    /// Wider than before (340), so the calendar uses the screen (UX plan 5.6); the legend sits beside it when it fits.
    @ScaledMetric(relativeTo: .body) private var maxGridWidth: CGFloat = 460
    @ScaledMetric(relativeTo: .caption) private var legendWidth: CGFloat = 260
    @ScaledMetric(relativeTo: .caption) private var swatchSize: CGFloat = 20

    init(calendar: ProgressCharts.PracticeCalendar) { self.calendar = calendar }

    static func == (a: PracticeCalendarView, b: PracticeCalendarView) -> Bool { a.calendar == b.calendar }

    private struct Cell: Identifiable {
        let id: Int
        let header: String?
        let day: ProgressCharts.Day?
    }

    private var cells: [Cell] {
        let symbols = Calendar.autoupdatingCurrent.veryShortStandaloneWeekdaySymbols
        var cells: [Cell] = []
        if symbols.count == 7 {
            for i in 0..<7 { cells.append(Cell(id: -100 - i, header: symbols[(calendar.firstWeekday - 1 + i) % 7], day: nil)) }
        }
        for i in 0..<calendar.leadingBlanks { cells.append(Cell(id: -1 - i, header: nil, day: nil)) }
        for (i, day) in calendar.days.enumerated() { cells.append(Cell(id: i, header: nil, day: day)) }
        return cells
    }

    private var summary: String { ProgressCharts.calendarSummary(calendar) }
    private var minutes: String? {
        guard let from = calendar.minutesFrom else { return nil }
        return ProgressCharts.minutesSummary(calendar, fromName: from.formatted(.dateTime.day().month(.wide)))
    }

    /// Every practised day in words, newest first, for VoiceOver.
    private var daysInWords: String {
        let practised = calendar.days.reversed().filter { $0.practised }
        guard !practised.isEmpty else { return "" }
        return practised.map {
            ProgressCharts.dayDescription($0, dayName: $0.start.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        }.joined(separator: "; ") + "."
    }

    private var missingRunsNote: String {
        "Earlier days may be missing runs: the app keeps only the last \(SongProgress.historyLength) graded runs of each song."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // The minutes are in the squares and the tiles; one practice total is below the calendar (UX plan 5.6).
            Text(summary).font(.headline)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 24) {
                    grid.frame(width: maxGridWidth)
                    legend.frame(width: legendWidth, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 10) {
                    grid.frame(maxWidth: maxGridWidth)
                    legend
                }
            }
            if calendar.hasDaysMissingRuns {
                Text(missingRunsNote).font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)   // part of the calendar's VoiceOver value
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Weeks as plain rows of seven, not a LazyVGrid: a lazy grid inside a List row can keep the list re-measuring its
    /// rows, and at the largest text sizes UIKit stopped the app for it (cloud screenshot 26c, crash report of
    /// 9 December: UICollectionView's layout loop). These rows measure once; there are at most 49 small cells.
    private var grid: some View {
        let all = cells
        let padded = all + (0..<((7 - all.count % 7) % 7)).map { Cell(id: -200 - $0, header: nil, day: nil) }
        let weeks = stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<($0 + 7)]) }
        return VStack(spacing: 4) {
            ForEach(weeks.indices, id: \.self) { w in
                HStack(spacing: 4) {
                    ForEach(weeks[w]) { cell in
                        Group {
                            if let header = cell.header {
                                Text(header).font(.caption2.weight(.semibold)).foregroundStyle(Color.readableSecondary).lineLimit(1).minimumScaleFactor(0.5)
                            } else if let day = cell.day {
                                CalendarSwatch(level: day.level, mark: day.mark, today: day.isToday, notKnown: day.mayBeMissing)
                            } else {
                                Color.clear.aspectRatio(1, contentMode: .fit)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Practice calendar, one square per day")
        .accessibilityValue([summary, minutes ?? "", daysInWords, calendar.hasDaysMissingRuns ? missingRunsNote : ""]
            .filter { !$0.isEmpty }.joined(separator: " "))
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            legendRow(CalendarSwatch(level: 2, mark: "12", today: false, notKnown: false),
                      "The number is the minutes you practised that day (<1 means under a minute). Stronger colour means more minutes.")
            if calendar.hasDaysWithoutMinutes {
                legendRow(CalendarSwatch(level: 1, mark: "•", today: false, notKnown: false), "Practised, minutes not known.")
            }
            legendRow(CalendarSwatch(level: 0, mark: nil, today: false, notKnown: false), "Nothing recorded.")
            legendRow(CalendarSwatch(level: 0, mark: nil, today: true, notKnown: false), "Today has a thick outline.")
            if calendar.hasUnknownDays {
                legendRow(CalendarSwatch(level: 0, mark: nil, today: false, notKnown: true), "Dashed: not known, because older runs are no longer kept.")
            }
        }
        .accessibilityHidden(true)   // the calendar's VoiceOver value says all of this per day
    }

    private func legendRow(_ swatch: CalendarSwatch, _ text: String) -> some View {
        HStack(alignment: .center, spacing: 8) {
            swatch.frame(width: swatchSize, height: swatchSize)
            Text(text).font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One day of the calendar. The shade is never the only signal: a practised day carries its minutes (or a dot), today
/// has a thick outline and an unknown day a dashed one. Text is primary on the lighter shades; only the darkest square
/// has white text, on a fill dark enough for at least 4.5:1 in light and dark mode (about 7:1).
struct CalendarSwatch: View {
    let level: Int
    let mark: String?
    let today: Bool
    let notKnown: Bool

    /// The darkest shade: the app's own blue (the accent colour, relative luminance about 0.07), so the calendar matches
    /// the rest of the app (UX plan 5.6) and white text on it is about 8:1.
    private static let darkest = Color.accentColor

    private var fill: Color {
        switch level {
        case 0: return notKnown ? Color.clear : Color.secondary.opacity(0.12)
        case 1: return Color.accentColor.opacity(0.18)
        case 2: return Color.accentColor.opacity(0.35)
        case 3: return Color.accentColor.opacity(0.55)
        default: return CalendarSwatch.darkest
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        shape.fill(fill)
            .overlay {
                if notKnown { shape.strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 3])) }
            }
            .overlay {
                if today { shape.strokeBorder(Color.primary, lineWidth: 2.5) }
            }
            .overlay {
                if let mark {
                    Text(mark)
                        .font(.caption.weight(.semibold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.4)
                        .padding(2)
                        .foregroundStyle(level >= 4 ? Color.white : Color.primary)
                }
            }
            .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: Later checks over time

/// Equatable for the same reason as the calendar.
struct LaterChecksChartView: View, Equatable {
    let data: ProgressCharts.LaterChecksOverTime
    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 150
    @Environment(\.dynamicTypeSize) private var typeSize

    init(data: ProgressCharts.LaterChecksOverTime) { self.data = data }

    static func == (a: LaterChecksChartView, b: LaterChecksChartView) -> Bool { a.data == b.data }

    /// "2 of 3" above each bar only when there is room; the sentences and VoiceOver carry the numbers anyway.
    private var showsLabels: Bool { data.weeks.count <= 6 && !typeSize.isAccessibilitySize }

    private var top: Int {
        let most = data.weeks.map { $0.checks }.max() ?? 0
        return max(2, most + (showsLabels ? max(1, most / 4) : 0))   // room for the label above the tallest bar
    }

    private var yTicks: [Int] {
        let step = max(1, Int((Double(top) / 4).rounded(.up)))
        return Array(stride(from: 0, through: top, by: step))
    }

    private func weekName(_ w: ProgressCharts.WeekChecks) -> String { w.weekStart.formatted(.dateTime.day().month(.wide)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !data.weeks.isEmpty {
                Text(showsLabels ? "Later checks by week. The filled part of each bar held up; the label says how many of that week's checks did."
                                 : "Later checks by week. The filled part of each bar held up.")
                    .font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
                Chart(data.weeks) { week in
                    BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear),
                            yStart: .value("Checks", 0), yEnd: .value("Checks", week.checks))
                        .foregroundStyle(Color.secondary.opacity(0.25))
                        .annotation(position: .top) {
                            if showsLabels && week.checks > 0 {
                                Text("\(week.heldUp) of \(week.checks)").font(.caption2).monospacedDigit().foregroundStyle(Color.readableSecondary)
                            }
                        }
                        .accessibilityLabel(Text(verbatim: ProgressCharts.weekDescription(week, weekName: weekName(week))))
                    BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear),
                            yStart: .value("Held up", 0), yEnd: .value("Held up", week.heldUp))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
                .chartYScale(domain: 0...top)
                .chartYAxis {
                    AxisMarks(position: .leading, values: yTicks)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .weekOfYear, count: data.weeks.count > 6 ? 2 : 1)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: chartHeight)
            }
            if let note = ProgressCharts.laterChecksNote(data) {
                Text(note).font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 4)
    }
}

// MARK: Steps per song

struct SongStepsRow: View {
    let row: ProgressCharts.SongSteps

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.title)
                    Spacer()
                    stepsLabel
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title)
                    stepsLabel
                }
            }
            ProgressView(value: row.fraction)
                .tint(row.isFinished ? Color.correct : Color.accentColor)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.title): \(row.text)")
    }

    private var stepsLabel: some View {
        HStack(spacing: 4) {
            if row.isFinished { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.correct) }
            Text(row.text).monospacedDigit().foregroundStyle(Color.readableSecondary)
        }
    }
}
