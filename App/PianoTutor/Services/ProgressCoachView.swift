import SwiftUI
import PianoCore

enum CoachRoute: Hashable {
    case checks
    case practice(ProgressCoach.Passage)
}

/// The top of the Progress page (UX plan, Phase 9): how the week went beside what to play today, one under the other
/// where the page is narrow or the text large.
struct ProgressTopCards: View {
    let coach: ProgressCoach
    let calendar: ProgressCharts.PracticeCalendar
    let daily: WholeOffer?
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 340

    var body: some View {
        BalancedCards(minWidth: cardWidth, spacing: CardStyle.spacing) {
            WeekCard(line: ProgressCharts.weekInvitation(calendar, hasLesson: daily != nil) ?? coach.week, win: coach.win,
                     bars: ProgressCharts.weekBars(calendar)).rowCard()
            if let daily { TodayLessonCard(offer: daily).rowCard() }
        }
    }
}

/// The last seven days as bars, and one thing that went well.
private struct WeekCard: View {
    /// The days and time practised, or an invitation when there are none.
    let line: String
    let win: ProgressCoach.Tip?
    let bars: [ProgressCharts.WeekBar]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Your week at the piano").font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(line).foregroundStyle(Color.readableSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            WeekBars(bars: bars)
            if let win { winLine(win) }
        }
    }

    private func winLine(_ win: ProgressCoach.Tip) -> some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Color.correct)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(win.heading) in \(win.passage.title)").font(.headline)
                Text(win.passage.description).font(.subheadline)
                Text(win.reason).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Minutes over each bar and the day under it, so the height is never the only sign. Plain shapes; VoiceOver reads the
/// days in words.
private struct WeekBars: View {
    let bars: [ProgressCharts.WeekBar]
    @ScaledMetric(relativeTo: .caption) private var fullHeight: CGFloat = 72

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Minutes each day").font(.footnote).foregroundStyle(Color.readableSecondary)
            HStack(alignment: .bottom, spacing: Space.s) {
                ForEach(bars) { bar in
                    VStack(spacing: Space.xs) {
                        Text(bar.mark ?? " ").font(.footnote.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(Color.ink)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(bar.day.practised ? Color.brand : Color.paperDeep)
                            .frame(height: bar.day.practised ? fullHeight * bar.fraction : 4)
                        Text(bar.day.isToday ? "Today" : bar.day.start.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.footnote.weight(bar.day.isToday ? .bold : .regular))
                            .foregroundStyle(bar.day.isToday ? Color.ink : Color.readableSecondary)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The last 7 days")
        .accessibilityValue(bars.map {
            ProgressCharts.dayDescription($0.day, dayName: $0.day.start.formatted(.dateTime.weekday(.wide)))
        }.joined(separator: "; "))
    }
}

/// Today's lesson as on the Songs page: the song's cover, what kind of lesson it is, and the page's one filled button.
private struct TodayLessonCard: View {
    @EnvironmentObject private var app: AppModel
    let offer: WholeOffer
    @State private var isOpen = false

    var body: some View {
        let song = offer.songId.flatMap(app.song)
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .center, spacing: Space.m) {
                if let song { SongCover(song: song, size: 64).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today’s lesson").font(.subheadline.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                    Text(song?.title ?? "Songs you know").font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            Text(offer.line).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button { isOpen = true } label: {
                Label(offer.button, systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .primaryButton()
            .accessibilityHint("Opens today’s lesson. There you can choose 5, 10 or 20 minutes, or another song.")
        }
        .fullScreenCover(isPresented: $isOpen) { WholeLessonView(app: app) }
    }
}

/// A started song: its cover, its steps, how its graded runs went, and the passage to practise next.
struct ProgressSongRow: View {
    let song: SongEntry
    let row: ProgressChartsCache.SongRow
    let passage: ProgressCoach.Passage?

    private var trend: (words: String, symbol: String, color: Color)? {
        switch row.trend {
        case .fewer: return ("Fewer mistakes lately", "arrow.down.right.circle.fill", Color.correct)
        case .more: return ("More mistakes lately", "arrow.up.right.circle.fill", Color.timing)
        case .same: return ("About as many mistakes as at first", "equal.circle.fill", Color.readableSecondary)
        case nil: return nil
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            SongCover(song: song, size: 52).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(row.title).font(.headline).accessibilityAddTraits(.isHeader)
                    if let steps = row.steps {
                        ThinProgressBar(fraction: steps.fraction, color: steps.isFinished ? Color.correct : Color.brand)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        if let steps = row.steps { Text(steps.text) }
                        if let counts = row.counts { Text(counts) }
                    }
                    .font(.subheadline).monospacedDigit().foregroundStyle(Color.readableSecondary)
                    if let trend {
                        Label {
                            Text(trend.words)
                        } icon: {
                            Image(systemName: trend.symbol).foregroundStyle(trend.color)
                        }
                        .font(.subheadline)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                if let passage {
                    NavigationLink(value: CoachRoute.practice(passage)) {
                        Label(passage.description, systemImage: "play.circle")
                            .font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.brand)
                    .accessibilityLabel("Practise \(passage.title), \(passage.description)")
                }
            }
        }
    }
}

/// A tappable line in a card: words, and the arrow a list row would have.
struct CardLinkLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: Space.m) {
            Label(title, systemImage: systemImage).foregroundStyle(Color.brand)
            Spacer(minLength: Space.xs)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.leading)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// Keep each check separate, including several visits to the same bars.
struct SavedChecksView: View {
    let checks: [ProgressCoach.Check]
    let total: Int
    @State private var onlyMisses: Bool

    init(checks: [ProgressCoach.Check], total: Int, onlyMisses: Bool = false) {
        self.checks = checks
        self.total = total
        _onlyMisses = State(initialValue: onlyMisses)
    }

    var body: some View {
        List {
            Section {
                Toggle("Only show checks that didn’t pass", isOn: $onlyMisses)
            } footer: {
                SettingsFooter("\(checks.count) of your \(total) \(total == 1 ? "check is" : "checks are") still in the saved history (the last \(SongProgress.historyLength) runs of each song). Tap one to play that passage with your current help settings.")
            }
            Section {
                let shown = onlyMisses ? checks.filter { !$0.passed } : checks
                if shown.isEmpty { Text("No matching checks in the saved history.") }
                ForEach(shown) { check in
                    NavigationLink(value: CoachRoute.practice(check.passage)) {
                        HStack(alignment: .top, spacing: Space.m) {
                            Image(systemName: check.passed ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
                                .font(.title3).foregroundStyle(check.passed ? Color.correct : Color.timing)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(check.passage.title).font(.headline)
                                Text(check.passage.description)
                                HStack(spacing: Space.xs) {
                                    Text(check.passed ? "Passed ·" : "Didn’t pass ·")
                                    Text(check.date, style: .date)
                                }
                                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .paperPage()
        .navigationTitle("Saved checks")
    }
}
