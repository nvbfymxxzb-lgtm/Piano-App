import SwiftUI
import PianoCore

enum CoachRoute: Hashable {
    case checks
    case practice(ProgressCoach.Passage)
}

/// The same frozen plan as Songs, alongside the weekly win.
struct ProgressCoachCard: View {
    let coach: ProgressCoach
    let daily: TodayLesson?
    @State private var selected: TodayLesson?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your week at the piano").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text(coach.week).font(.headline).foregroundStyle(Color.readableSecondary)
            }
            if let win = coach.win {
                tip(win, icon: "checkmark.circle.fill", color: Color.correct)
            }
            if let daily {
                Divider()
                Text("Today’s lesson").font(.headline)
                Text(daily.title).font(.title3.bold())
                Text(daily.passage)
                Text(daily.reason).foregroundStyle(Color.readableSecondary)
                if let review = daily.passageReviewSummary {
                    Label(review, systemImage: "arrow.clockwise")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button { selected = daily } label: {
                    Label("Open lesson · 10 min", systemImage: "play.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Choose 5, 10 or 20 minutes, or change the song.")
            }
        }
        .sheet(item: $selected) { SessionPlanView(today: $0) }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 8)
    }

    private func tip(_ tip: ProgressCoach.Tip, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label { Text(tip.heading).font(.headline) } icon: { Image(systemName: icon).foregroundStyle(color) }
            Text(tip.passage.title).font(.title3.bold())
            Text(tip.passage.description).font(.subheadline.weight(.medium))
            Text(tip.reason).foregroundStyle(Color.readableSecondary)
        }
        .accessibilityElement(children: .combine)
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
                Text("\(checks.count) of your \(total) \(total == 1 ? "check is" : "checks are") still in the saved history (the last \(SongProgress.historyLength) runs of each song). Tap one to play that passage with your current help settings.")
            }
            Section {
                let shown = onlyMisses ? checks.filter { !$0.passed } : checks
                if shown.isEmpty { Text("No matching checks in the saved history.") }
                ForEach(shown) { check in
                    NavigationLink(value: CoachRoute.practice(check.passage)) {
                        VStack(alignment: .leading, spacing: 5) {
                            Label(check.passed ? "Passed" : "Didn’t pass",
                                  systemImage: check.passed ? "checkmark.circle" : "arrow.counterclockwise")
                                .font(.headline)
                            Text(check.passage.title).font(.headline)
                            Text(check.passage.description)
                            Text(check.date, style: .date).font(.subheadline).foregroundStyle(Color.readableSecondary)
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
