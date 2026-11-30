import SwiftUI
import PianoCore

/// A short self-assessment that saves a starting point (review T10). Four areas, two statements each.
/// The result is a suggestion with its reason; it never marks anything as learned, and it can be changed any time.
struct PlacementView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var profile = PlacementProfile()
    @State private var loaded = false
    @State private var checking: SongEntry?
    @State private var checkResult: String?

    init() {}

    private var recommendation: PlacementProfile.Recommendation {
        profile.recommendation(songs: app.songs.filter { $0.origin == .bundled }, started: { !app.songProgress($0).completedSteps.isEmpty })
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(PlacementArea.allCases, id: \.self) { area in
                    Section(area.title) {
                        ForEach(PlacementProfile.statements.filter { $0.area == area }, id: \.id) { statement($0) }
                    }
                }
                Section {
                    ForEach(PlacementProfile.statements.filter { $0.area == nil }, id: \.id) { statement($0) }
                } header: { Text("Pedal") } footer: {
                    Text("The pedal does not change where you start: it is taught alongside the pieces that need it.")
                }
                Section {
                    recommendationRow
                    Stepper("Start songs at level \(profile.startLevel)", value: $profile.adjustment, in: (1 - profile.baseLevel)...(5 - profile.baseLevel))
                        .accessibilityHint("Make the start easier or harder than the answers suggest.")
                    if profile.adjustment != 0 {
                        Text("Your answers suggest level \(profile.baseLevel); you moved it \(profile.adjustment > 0 ? "harder" : "easier").")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } header: { Text("Suggested start") } footer: {
                    Text("This is only a suggestion from what you told the app. It does not mark anything as learned, and every song and lesson stays open to you.")
                }
                if let song = app.songs.first(where: { $0.origin == .bundled && $0.level == 1 }) {
                    Section {
                        Button("Play a short check (about a minute)") { checking = song }
                            .disabled(!app.isPianoConnected)
                        if let checkResult { Text(checkResult).font(.subheadline) }
                    } footer: {
                        Text(app.isPianoConnected
                             ? "Optional: the first two measures of \(song.title), at your own pace. It helps you choose, but it does not change your answers or your progress."
                             : "Optional, once the piano is connected.")
                    }
                }
            }
            .navigationTitle("Where to start")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        profile.savedAt = Date()
                        app.progress.placement = profile
                        dismiss()
                    }
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let saved = app.progress.placement { profile = saved }
            }
            .sheet(item: $checking) { song in
                NavigationStack {
                    PracticeView(app: app, song: song, step: checkStep(song)) { report, _, _ in
                        checkResult = report.result == .pass
                            ? "You played it\(report.isErrorFree ? " without a mistake" : ""). If that felt easy, try a harder start."
                            : "That was hard going: starting at level 1 is a good choice."
                        checking = nil
                    }
                }
            }
        }
    }

    private func statement(_ s: PlacementStatement) -> some View {
        Toggle(s.text, isOn: Binding(get: { profile.canDo.contains(s.id) },
                                     set: { if $0 { profile.canDo.insert(s.id) } else { profile.canDo.remove(s.id) } }))
    }

    @ViewBuilder private var recommendationRow: some View {
        let r = recommendation
        switch r.action {
        case .lesson(let id):
            if let lesson = app.pack.lesson(id) {
                NavigationLink { LessonView(lesson: lesson) } label: {
                    recommendationBody(title: "Next: \(lesson.title)", systemImage: "book", reason: r.reason)
                }
            } else {
                recommendationBody(title: "Next: \(id)", systemImage: "book", reason: r.reason)
            }
        case .song(let id):
            if let song = app.song(id) {
                NavigationLink { SongDetailView(song: song) } label: {
                    recommendationBody(title: "Next: \(song.title)", systemImage: "music.note", reason: r.reason)
                }
            } else {
                recommendationBody(title: "Next: \(id)", systemImage: "music.note", reason: r.reason)
            }
        }
    }

    private func recommendationBody(title: String, systemImage: String, reason: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: systemImage).font(.headline)
            Text(reason).font(.subheadline).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func checkStep(_ song: SongEntry) -> LearningStep {
        let last = min(1, max(0, song.score.measures.count - 1))
        return LearningStep(id: "placement-check", kind: .phrase, title: "Short check", detail: "Play these two measures at your own pace.",
                            firstMeasure: song.score.measures.first?.isPickup == true ? 1 : 0, lastMeasure: song.score.measures.first?.isPickup == true ? min(2, song.score.measures.count - 1) : last,
                            hand: .both, mode: .wait, tempoPercent: 100)
    }
}
