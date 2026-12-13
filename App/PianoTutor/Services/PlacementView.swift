import SwiftUI
import PianoCore

/// A short self-assessment that saves a starting point (review T10). Four areas, two statements each.
/// The result is a suggestion with its reason; it never marks anything as learned, and it can be changed any time.
struct PlacementView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var profile = PlacementProfile()
    @State private var loaded = false
    @State private var checking: SongEntry?
    @State private var checkResult: String?

    init() {}

    private var recommendation: PlacementProfile.Recommendation {
        profile.recommendation(songs: app.songs.filter { $0.origin == .bundled }, started: { !app.songProgress($0).completedSteps.isEmpty })
    }

    /// Two columns of question cards where they fit; one at one-third width and with the largest text.
    private var columns: [GridItem] {
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: CardStyle.spacing, alignment: .top)]
            : [GridItem(.adaptive(minimum: 340), spacing: CardStyle.spacing, alignment: .top)]
    }

    var body: some View {
        NavigationStack {
            // Cards like the Theory page (docs/UX-PLAN.md 7.5): one per area, then the suggestion and the short check.
            ScrollView {
                VStack(alignment: .leading, spacing: CardStyle.spacing) {
                    Text("Switch on what you can already do. The app suggests a place to start from your answers.")
                        .font(.body).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: CardStyle.spacing) {
                        ForEach(PlacementArea.allCases, id: \.self) { area in
                            areaCard(title: area.title, look: Self.look(area),
                                     statements: PlacementProfile.statements.filter { $0.area == area }, note: nil)
                        }
                        areaCard(title: "Pedal", look: ("shoeprints.fill", LessonTrackLook(nil).color),
                                 statements: PlacementProfile.statements.filter { $0.area == nil },
                                 note: "The pedal does not change where you start: it is taught alongside the pieces that need it.")
                    }
                    suggestionCard
                    if let song = app.songs.first(where: { $0.origin == .bundled && $0.level == 1 }) {
                        checkCard(song)
                    }
                }
                .padding(16)
                .frame(maxWidth: 1000)
                .frame(maxWidth: .infinity)
            }
            .background(CardStyle.page)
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

    /// Each area's picture, in the lesson tracks' colours: reading and rhythm are taught in Music theory, hands
    /// together and chords At the piano.
    private static func look(_ area: PlacementArea) -> (symbol: String, color: Color) {
        switch area {
        case .reading: return ("music.note", LessonTrackLook(.musicTheory).color)
        case .rhythm: return ("metronome", LessonTrackLook(.musicTheory).color)
        case .coordination: return ("hands.clap", LessonTrackLook(.pianoTechnique).color)
        case .chords: return ("pianokeys", LessonTrackLook(.pianoTechnique).color)
        }
    }

    private func areaCard(title: String, look: (symbol: String, color: Color), statements: [PlacementStatement], note: String?) -> some View {
        let yes = statements.filter { profile.canDo.contains($0.id) }.count
        return VStack(alignment: .leading, spacing: 8) {
            CardHeading(title, line: "You can do \(yes) of \(statements.count)") {
                CardSymbol(systemName: look.symbol, color: look.color)
            }
            .accessibilityElement(children: .combine)
            CardRows(statements, id: \.id) { statement($0) }
            if let note {
                Text(note).font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .pageCard()
    }

    private var suggestionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading("Suggested start", line: "From your answers") {
                CardSymbol(systemName: "flag.fill", color: Color.accentColor)
            }
            .accessibilityElement(children: .combine)
            recommendationRow
                .padding(12)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Stepper("Start songs at level \(profile.startLevel)", value: $profile.adjustment, in: (1 - profile.baseLevel)...(5 - profile.baseLevel))
                .font(.headline)
                .accessibilityHint("Make the start easier or harder than the answers suggest.")
            if profile.adjustment != 0 {
                Text("Your answers suggest level \(profile.baseLevel); you moved it \(profile.adjustment > 0 ? "harder" : "easier").")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
            }
            Text("This is only a suggestion from what you told the app. It does not mark anything as learned, and every song and lesson stays open to you.")
                .font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .pageCard()
    }

    private func checkCard(_ song: SongEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading("A short check", line: "Optional, about a minute") {
                SongCover(style: song.style, level: song.level, size: 44)
            }
            .accessibilityElement(children: .combine)
            Button("Play a short check (about a minute)") { checking = song }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!app.isPianoConnected)
            if let checkResult { Text(checkResult).font(.subheadline) }
            Text(app.isPianoConnected
                 ? "Optional: the first two measures of \(song.title), at your own pace. It helps you choose, but it does not change your answers or your progress."
                 : "Optional, once the piano is connected.")
                .font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .pageCard()
    }

    private func statement(_ s: PlacementStatement) -> some View {
        Toggle(isOn: Binding(get: { profile.canDo.contains(s.id) },
                             set: { if $0 { profile.canDo.insert(s.id) } else { profile.canDo.remove(s.id) } })) {
            Text(s.text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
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
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Label(title, systemImage: systemImage).font(.headline).foregroundStyle(Color.accentColor)
                Text(reason).font(.subheadline).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func checkStep(_ song: SongEntry) -> LearningStep {
        let last = min(1, max(0, song.score.measures.count - 1))
        return LearningStep(id: "placement-check", kind: .phrase, title: "Short check", detail: "Play these two measures at your own pace.",
                            firstMeasure: song.score.measures.first?.isPickup == true ? 1 : 0, lastMeasure: song.score.measures.first?.isPickup == true ? min(2, song.score.measures.count - 1) : last,
                            hand: .both, mode: .wait, tempoPercent: 100)
    }
}
