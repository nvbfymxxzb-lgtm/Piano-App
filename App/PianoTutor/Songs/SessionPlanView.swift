import SwiftUI
import PianoCore

/// An optional 5, 10 or 20 minute plan (review T12). Runs inside it are ordinary practice and count as usual;
/// the check is played with the least help. The goal can be changed and the plan left at any point.
struct SessionPlanView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let length: SessionPlan.Length
    @State private var goalId: String
    @State private var plan: SessionPlan?
    @State private var done: Set<String> = []
    @State private var playing: SessionPlan.Item?
    /// What each item's own runs produced (review R7): never read from the song's last run.
    @State private var outcomes: [String: SessionPlan.Item.Outcome] = [:]
    @State private var checkPassed: Bool?
    @State private var focusPassed: Bool?
    @State private var lastPassage: LearningStep?
    @State private var finished: SessionRecord?

    init(length: SessionPlan.Length, goalId: String) {
        self.length = length
        _goalId = State(initialValue: goalId)
    }

    var body: some View {
        NavigationStack {
            // Cards like the Theory page (docs/UX-PLAN.md 7.5): the goal, the plan with its progress, then next time.
            ScrollView {
                VStack(alignment: .leading, spacing: CardStyle.spacing) {
                    goalCard
                    if let plan { planCard(plan) }
                    if let finished {
                        VStack(alignment: .leading, spacing: 10) {
                            CardHeading("Next time") { CardSymbol(systemName: "calendar", color: Color.accentColor) }
                            Text(finished.nextAction).font(.headline).fixedSize(horizontal: false, vertical: true)
                        }
                        .pageCard()
                    }
                }
                .padding(16)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(CardStyle.page)
            .navigationTitle("Practice plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(finished == nil ? "Leave" : "Done") { leave() } }
            }
            .onAppear { if plan == nil { rebuild() } }
            .onChange(of: goalId) { _, _ in
                done = []; outcomes = [:]; checkPassed = nil; focusPassed = nil; lastPassage = nil
                rebuild()
            }
            .sheet(item: $playing) { item in
                if item.kind == .warmUp, let id = item.songId, let song = app.song(id) {
                    // The song page's "Warm up in this key", as a plan step: nothing is saved to the song; the item is
                    // ticked once the warm-up has been played through.
                    NavigationStack {
                        PracticeView(app: app, song: WarmUp.entry(for: song), onExerciseFinished: { report, _, _ in
                            if report.result.isGraded { done.insert(item.id) }
                        })
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back to the plan") { playing = nil } } }
                    }
                } else if let id = item.songId, let song = app.song(id) {
                    NavigationStack {
                        PracticeView(app: app, song: song, step: item.step, unassisted: item.unassisted,
                                     hideHandGuide: item.kind == .check, onAttemptCompleted: { report, spec in
                            record(item, report: report, spec: spec)
                        })
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back to the plan") { playing = nil } } }
                    }
                }
            }
        }
    }

    /// The goal song with its cover, and the menu to change it.
    private var goalCard: some View {
        let goal = app.song(goalId)
        return VStack(alignment: .leading, spacing: 12) {
            CardHeading(goal?.title ?? "Goal for today", line: goal.map { "Goal for today · level \($0.level)" }) {
                if let goal { SongCover(style: goal.style, level: goal.level, size: 52) }
            }
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack {
                    goalNote
                    Spacer(minLength: 8)
                    goalPicker
                }
                VStack(alignment: .leading, spacing: 6) {
                    goalPicker
                    goalNote
                }
            }
        }
        .pageCard()
    }

    private var goalNote: some View {
        Text("Your choice. Change it whenever you like; the plan follows.")
            .font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
    }

    private var goalPicker: some View {
        Picker("Goal for today", selection: $goalId) {
            ForEach(app.songs) { song in Text("\(song.title) (level \(song.level))").tag(song.id) }
        }
        .pickerStyle(.menu)
        .disabled(finished != nil)
    }

    /// The plan's items as rows, with how many are done and a thin bar, as on the Theory page's unit cards.
    private func planCard(_ plan: SessionPlan) -> some View {
        let playable = plan.items.filter { $0.kind != .reflect }
        let doneCount = playable.filter { done.contains($0.id) }.count
        return VStack(alignment: .leading, spacing: 10) {
            CardHeading("Plan · about \(length.rawValue) minutes", line: "\(doneCount) of \(playable.count) done") {
                CardSymbol(systemName: "list.bullet.clipboard", color: Color.accentColor, size: 52)
            }
            .accessibilityElement(children: .combine)
            ThinProgressBar(fraction: playable.isEmpty ? 0 : Double(doneCount) / Double(playable.count), color: Color.accentColor)
            CardRows(plan.items) { item in row(item) }
            // Moved here from the Songs page's Today card (UX plan 5.3), which now keeps to one line.
            Text("The plan is optional: a review if one is due, a warm-up in your goal's key, a focus loop on it, a short check without help, and one tap on how it went.")
                .font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .pageCard()
    }

    @ViewBuilder private func row(_ item: SessionPlan.Item) -> some View {
        if item.kind == .reflect {
            VStack(alignment: .leading, spacing: 10) {
                Text(item.title).font(.headline)
                if let finished, let r = finished.reflection {
                    Label("You said: \(r.title).", systemImage: "checkmark.circle.fill")
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            ForEach(SessionReflection.allCases, id: \.self) { r in
                                Button(r.title) { reflect(r) }.buttonStyle(.bordered).frame(minHeight: 44)
                            }
                        }
                        VStack(alignment: .leading) {
                            ForEach(SessionReflection.allCases, id: \.self) { r in
                                Button(r.title) { reflect(r) }.buttonStyle(.bordered).frame(minHeight: 44)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 10)
        } else {
            Button { start(item) } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: done.contains(item.id) ? "checkmark.circle.fill" : icon(item.kind)).font(.title3)
                        .foregroundStyle(done.contains(item.id) ? Color.green : Color.accentColor)
                        .accessibilityLabel(done.contains(item.id) ? "Done" : "Not done yet")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.headline)
                        if let step = item.step { Text(step.title).font(.subheadline) }
                        Text(item.detail).font(.subheadline).foregroundStyle(Color.readableSecondary)
                        if let outcome = outcomes[item.id] {
                            Text(SessionPlanView.outcomeText(outcome, check: item.kind == .check)).font(.subheadline.weight(.medium))
                        }
                    }
                    Spacer()
                    Text("\(item.minutes) min").font(.subheadline).foregroundStyle(Color.readableSecondary).monospacedDigit()
                }
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(finished != nil)
        }
    }

    private func icon(_ kind: SessionPlan.Kind) -> String {
        switch kind {
        case .review: return "moon.stars"
        case .warmUp: return "flame"
        case .focus: return "scope"
        case .check: return "checkmark.seal"
        case .reflect: return "face.smiling"
        }
    }

    private func rebuild() {
        plan = SessionPlan.make(length: length, goal: app.song(goalId), songs: app.songs, progress: app.progress)
    }

    private func start(_ item: SessionPlan.Item) {
        guard item.songId != nil else { return }
        playing = item
    }

    /// Records one run of an item. Interrupted, ungraded and changed-task runs do not mark it done or set the check.
    private func record(_ item: SessionPlan.Item, report: AttemptReport, spec: AttemptSpec) {
        let outcome = item.outcome(of: report, playing: spec)
        // A graded result is kept over a later ungraded or changed one, so the item shows what was achieved.
        if outcome == .passed || outcome == .notYet || outcomes[item.id] == nil { outcomes[item.id] = outcome }
        guard outcome == .passed || outcome == .notYet else { return }
        done.insert(item.id)
        if item.kind == .focus {
            focusPassed = outcome == .passed
            if checkPassed == nil { lastPassage = SessionRecord.passage(played: spec) }
        } else if item.kind == .check {
            checkPassed = outcome == .passed
            lastPassage = SessionRecord.passage(played: spec)
        }
    }

    static func outcomeText(_ outcome: SessionPlan.Item.Outcome, check: Bool) -> String {
        switch outcome {
        case .passed: return check ? "Check passed." : "Passed."
        case .notYet: return check ? "Not this time: that is useful to know." : "Not yet."
        case .notGraded: return "That run was not graded (the piano disconnected, or the passage cannot be checked). Try again."
        case .differentTask: return "That run was a different passage, hand or speed, so it does not count for this item."
        }
    }

    private func reflect(_ r: SessionReflection) {
        let record = SessionRecord(date: Date(), minutes: length.rawValue, goalSongId: goalId,
                                   done: plan?.items.filter { done.contains($0.id) }.map { $0.kind } ?? [],
                                   reflection: r, checkPassed: checkPassed, lastPassage: lastPassage, focusPassed: focusPassed)
        app.progress.recordSession(record)
        finished = record
    }

    private func leave() {
        if finished == nil, !done.isEmpty {
            let record = SessionRecord(date: Date(), minutes: length.rawValue, goalSongId: goalId,
                                       done: plan?.items.filter { done.contains($0.id) }.map { $0.kind } ?? [],
                                       reflection: nil, checkPassed: checkPassed, lastPassage: lastPassage, focusPassed: focusPassed)
            app.progress.recordSession(record)
        }
        dismiss()
    }
}
