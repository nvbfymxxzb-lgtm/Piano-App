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
    @State private var attemptsBefore = 0
    @State private var started: SessionPlan.Item?
    @State private var checkPassed: Bool?
    @State private var finished: SessionRecord?

    init(length: SessionPlan.Length, goalId: String) {
        self.length = length
        _goalId = State(initialValue: goalId)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Goal for today", selection: $goalId) {
                        ForEach(app.songs) { song in Text("\(song.title) (level \(song.level))").tag(song.id) }
                    }
                    .disabled(finished != nil)
                } footer: { Text("Your choice. Change it whenever you like; the plan follows.") }
                if let plan {
                    Section("Plan · about \(length.rawValue) minutes") {
                        ForEach(plan.items) { item in row(item) }
                    }
                }
                if let finished {
                    Section("Next time") {
                        Text(finished.nextAction).font(.headline)
                    }
                }
            }
            .navigationTitle("Practice plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(finished == nil ? "Leave" : "Done") { leave() } }
            }
            .onAppear { if plan == nil { rebuild() } }
            .onChange(of: goalId) { _, _ in done = []; checkPassed = nil; rebuild() }
            .sheet(item: $playing, onDismiss: afterRun) { item in
                if let id = item.songId, let song = app.song(id) {
                    NavigationStack {
                        PracticeView(app: app, song: song, step: item.step, unassisted: item.unassisted)
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back to the plan") { playing = nil } } }
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ item: SessionPlan.Item) -> some View {
        if item.kind == .reflect {
            VStack(alignment: .leading, spacing: 10) {
                Text(item.title).font(.headline)
                if let finished, let r = finished.reflection {
                    Label("You said: \(r.title).", systemImage: "checkmark.circle.fill")
                } else {
                    HStack {
                        ForEach(SessionReflection.allCases, id: \.self) { r in
                            Button(r.title) { reflect(r) }.buttonStyle(.bordered).frame(minHeight: 44)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        } else {
            Button { start(item) } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: done.contains(item.id) ? "checkmark.circle.fill" : icon(item.kind)).font(.title3)
                        .foregroundStyle(done.contains(item.id) ? Color.green : Color.accentColor)
                        .accessibilityLabel(done.contains(item.id) ? "Done" : "Not done yet")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.headline)
                        if let step = item.step { Text(step.title).font(.subheadline) }
                        Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                        if item.kind == .check, let checkPassed {
                            Text(checkPassed ? "Check passed." : "Not this time: that is useful to know.").font(.subheadline.weight(.medium))
                        }
                    }
                    Spacer()
                    Text("\(item.minutes) min").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(finished != nil)
        }
    }

    private func icon(_ kind: SessionPlan.Kind) -> String {
        switch kind {
        case .review: return "moon.stars"
        case .focus: return "scope"
        case .check: return "checkmark.seal"
        case .reflect: return "face.smiling"
        }
    }

    private func rebuild() {
        plan = SessionPlan.make(length: length, goal: app.song(goalId), songs: app.songs, progress: app.progress)
    }

    private func start(_ item: SessionPlan.Item) {
        guard let id = item.songId else { return }
        attemptsBefore = app.songProgress(id).attempts
        started = item
        playing = item
    }

    /// An item counts as done once it was actually played (an attempt was recorded while it was open).
    private func afterRun() {
        guard let item = started, let id = item.songId else { return }
        started = nil
        let p = app.songProgress(id)
        guard p.attempts > attemptsBefore else { return }
        done.insert(item.id)
        if item.kind == .check { checkPassed = p.recentRuns.last?.passed }
    }

    private func reflect(_ r: SessionReflection) {
        let record = SessionRecord(date: Date(), minutes: length.rawValue, goalSongId: goalId,
                                   done: plan?.items.filter { done.contains($0.id) }.map { $0.kind } ?? [],
                                   reflection: r, checkPassed: checkPassed)
        app.progress.recordSession(record)
        finished = record
    }

    private func leave() {
        if finished == nil, !done.isEmpty {
            let record = SessionRecord(date: Date(), minutes: length.rawValue, goalSongId: goalId,
                                       done: plan?.items.filter { done.contains($0.id) }.map { $0.kind } ?? [],
                                       reflection: nil, checkPassed: checkPassed)
            app.progress.recordSession(record)
        }
        dismiss()
    }
}
