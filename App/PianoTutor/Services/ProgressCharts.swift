import SwiftUI
import Charts
import PianoCore

/// The Progress screen's pictures (UX plan step 1.5). The numbers come from `ProgressCharts` in PianoCore; these views
/// only draw them, with words beside each picture and a VoiceOver summary.

/// Works the chart data out once per change of progress (and once a day), not on every view update. The Progress
/// screen observes AppModel, which republishes on every key press; comparing an unchanged progress value is cheap
/// because its collections share storage.
final class ProgressChartsCache {
    struct Summary {
        var calendar: ProgressCharts.PracticeCalendar
        var laterChecks: ProgressCharts.LaterChecksOverTime
        var songSteps: [ProgressCharts.SongSteps]
    }

    private var progress: AppProgress?
    private var songKeys: [(id: String, steps: Int)] = []
    private var validUntil = Date.distantPast
    private var cached: Summary?

    func summary(progress: AppProgress, songs: [SongEntry], now: Date = Date()) -> Summary {
        if let cached, now < validUntil, self.progress == progress, songKeys.count == songs.count,
           zip(songKeys, songs).allSatisfy({ $0.id == $1.id && $0.steps == $1.steps.count }) {
            return cached
        }
        let calendar = Calendar.autoupdatingCurrent
        let summary = Summary(calendar: ProgressCharts.practiceCalendar(progress, calendar: calendar, now: now),
                              laterChecks: ProgressCharts.laterChecks(progress, calendar: calendar, now: now),
                              songSteps: ProgressCharts.songSteps(songs: songs, progress: progress))
        self.progress = progress
        songKeys = songs.map { (id: $0.id, steps: $0.steps.count) }
        let today = calendar.startOfDay(for: now)
        validUntil = calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(3600)
        cached = summary
        return summary
    }
}

// MARK: Practice calendar

/// Equatable, and used with `.equatable()`, so a parent update with the same data (every key press) skips its body.
struct PracticeCalendarView: View, Equatable {
    let calendar: ProgressCharts.PracticeCalendar
    let practiceSeconds: Double
    @ScaledMetric(relativeTo: .body) private var maxGridWidth: CGFloat = 340
    @ScaledMetric(relativeTo: .caption) private var swatchSize: CGFloat = 20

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

    static func == (a: PracticeCalendarView, b: PracticeCalendarView) -> Bool {
        a.calendar == b.calendar && a.practiceSeconds == b.practiceSeconds
    }

    private var summary: String { ProgressCharts.calendarSummary(calendar) }
    /// Said by VoiceOver only: the "Time practising" row below shows it on screen.
    private var timeText: String { "Time practising since you started: \(ProgressCharts.durationText(seconds: practiceSeconds))." }

    /// Every practised day in words, newest first, for VoiceOver.
    private var daysInWords: String {
        let practised = calendar.days.reversed().filter { $0.practised }
        guard !practised.isEmpty else { return "" }
        return practised.map {
            ProgressCharts.dayDescription($0, dayName: $0.start.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        }.joined(separator: "; ") + "."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(summary).font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(cells) { cell in
                    if let header = cell.header {
                        Text(header).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.5)
                    } else if let day = cell.day {
                        CalendarSwatch(level: day.level, mark: day.practised ? (day.gradedRuns > 0 ? "\(day.gradedRuns)" : "•") : nil,
                                       today: day.isToday, notKnown: day.mayBeMissing)
                    } else {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            .frame(maxWidth: maxGridWidth)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Practice calendar, one square per day")
            .accessibilityValue([summary, timeText, daysInWords].filter { !$0.isEmpty }.joined(separator: " "))
            legend
            if let from = calendar.fullRecordsFrom {
                Text("The app keeps the last \(SongProgress.historyLength) graded runs of each song, so days before \(from.formatted(.dateTime.day().month(.wide))) may be missing runs.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            legendRow(CalendarSwatch(level: 2, mark: "3", today: false, notKnown: false),
                      "The number is how many graded runs you played that day. Darker squares had more.")
            legendRow(CalendarSwatch(level: 1, mark: "•", today: false, notKnown: false),
                      "Practised, but no graded run is kept for that day.")
            legendRow(CalendarSwatch(level: 0, mark: nil, today: false, notKnown: false), "Nothing recorded.")
            legendRow(CalendarSwatch(level: 0, mark: nil, today: true, notKnown: false), "Today has a thick outline.")
            if calendar.days.contains(where: { $0.mayBeMissing }) {
                legendRow(CalendarSwatch(level: 0, mark: nil, today: false, notKnown: true), "Dashed: not known, because older runs are no longer kept.")
            }
        }
        .accessibilityHidden(true)   // the calendar's VoiceOver value already says all of this per day
    }

    private func legendRow(_ swatch: CalendarSwatch, _ text: String) -> some View {
        HStack(alignment: .center, spacing: 8) {
            swatch.frame(width: swatchSize, height: swatchSize)
            Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One day of the calendar. The shade is never the only signal: a practised day carries its run count (or a dot),
/// today has a thick outline and an unknown day a dashed one.
struct CalendarSwatch: View {
    let level: Int
    let mark: String?
    let today: Bool
    let notKnown: Bool

    private var fill: Color {
        switch level {
        case 0: return notKnown ? Color.clear : Color.secondary.opacity(0.12)
        case 1: return Color.accentColor.opacity(0.22)
        case 2: return Color.accentColor.opacity(0.45)
        case 3: return Color.accentColor.opacity(0.75)
        default: return Color.accentColor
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
                        .foregroundStyle(level >= 3 ? Color.white : Color.primary)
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

    static func == (a: LaterChecksChartView, b: LaterChecksChartView) -> Bool { a.data == b.data }

    private var top: Int {
        let most = data.weeks.map { $0.checks }.max() ?? 0
        return max(2, most + max(1, most / 4))   // room for the "2 of 3" above the tallest bar
    }

    private var yTicks: [Int] {
        let step = max(1, Int((Double(top) / 4).rounded(.up)))
        return Array(stride(from: 0, through: top, by: step))
    }

    private func weekName(_ w: ProgressCharts.WeekChecks) -> String { w.weekStart.formatted(.dateTime.day().month(.wide)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !data.weeks.isEmpty {
                Text("Later checks by week. The filled part of each bar held up; the label says how many of that week's checks did.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Chart(data.weeks) { week in
                    BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear),
                            yStart: .value("Checks", 0), yEnd: .value("Checks", week.checks))
                        .foregroundStyle(Color.secondary.opacity(0.25))
                        .annotation(position: .top) {
                            if week.checks > 0 {
                                Text("\(week.heldUp) of \(week.checks)").font(.caption2).monospacedDigit().foregroundStyle(.secondary)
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
                Text(note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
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
                .tint(row.isFinished ? Color.green : Color.accentColor)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.title): \(row.text)")
    }

    private var stepsLabel: some View {
        HStack(spacing: 4) {
            if row.isFinished { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
            Text(row.text).monospacedDigit().foregroundStyle(.secondary)
        }
    }
}
