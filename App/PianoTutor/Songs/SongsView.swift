import SwiftUI
import UniformTypeIdentifiers
import PianoCore

/// The song library, ranked from easiest to hardest.
struct SongsView: View {
    @EnvironmentObject private var app: AppModel
    @State private var showImporter = false
    @State private var skillFilter: String?
    @State private var planLength: SessionPlan.Length?
    @State private var activeContinuation: SessionPlan.Item?
    @State private var pendingDelete: SongEntry?
    @State private var confirmDelete = false
    @State private var importPreview: PendingImport?

    private var importTypes: [UTType] {
        var types: [UTType] = [.xml]
        if let t = UTType(filenameExtension: "musicxml") { types.append(t) }
        if let t = UTType(filenameExtension: "mxl") { types.append(t) }
        return types
    }

    private var visibleSongs: [SongEntry] {
        guard let skillFilter else { return app.songs }
        return app.songs.filter { $0.skillIds.contains(skillFilter) }
    }

    var body: some View {
        NavigationStack {
            List {
                let resume = SessionPlan.continuation(songs: app.songs, progress: app.progress)
                if let resume {
                    Section {
                        Button { activeContinuation = resume } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Continue practice", systemImage: "play.circle").font(.headline)
                                Text(resume.title).font(.subheadline)
                                Text(resume.detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if let start = startingLesson {
                    Section {
                        NavigationLink { LessonView(lesson: start.lesson) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(start.lesson.title, systemImage: "book").font(.headline)
                                Text(start.reason).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    } header: { Text("Start here") } footer: {
                        Text("From your answers on Where to start. Every song and lesson stays open if you would rather choose.")
                    }
                }
                let due = app.songsDueForReview
                if !due.isEmpty {
                    Section {
                        ForEach(due) { song in
                            NavigationLink {
                                PracticeView(app: app, song: song, step: song.steps.first { $0.kind == .wholeFull })
                            } label: { SongRow(song: song, highlight: false) }
                        }
                    } header: { Text("Review today") } footer: {
                        Text("Play these through once at full speed. Coming back after a break is what makes a piece stick.")
                    }
                }
                let featured = featuredSongIds(due: due)
                if let next = suggested {
                    if !due.contains(where: { $0.id == next.id }) {
                        Section(startingLesson == nil && resume == nil ? "Continue" : "A piece at your level") {
                            NavigationLink(value: next.id) { SongRow(song: next, highlight: true) }
                        }
                    }
                }
                if let goalId = resume?.songId ?? suggested?.id {
                    // Review T12: an optional short plan, usable with no setup.
                    Section {
                        HStack(spacing: 10) {
                            ForEach(SessionPlan.Length.allCases, id: \.self) { length in
                                Button("\(length.rawValue) min") { planLength = length }
                                    .buttonStyle(.bordered).frame(minHeight: 44)
                                    .accessibilityLabel("Start a \(length.rawValue) minute practice plan")
                            }
                        }
                    } header: { Text("Practice plan") } footer: {
                        Text("Optional: a review if one is due, a focus loop on your goal, a short check without help, and one tap on how it went.")
                    }
                    .sheet(item: $planLength) { length in SessionPlanView(length: length, goalId: goalId) }
                }
                if visibleSongs.isEmpty, let name = skillFilter.flatMap({ app.pack.skill($0)?.title }) {
                    Section {
                        Text("No songs use \(name).")
                        Button("Show all songs") { skillFilter = nil }
                    }
                }
                ForEach(1...6, id: \.self) { level in
                    let songs = visibleSongs.filter { $0.level == level && !featured.contains($0.id) }
                    if !songs.isEmpty {
                        Section {
                            ForEach(songs) { song in
                                NavigationLink(value: song.id) { SongRow(song: song, highlight: false) }
                                    .swipeActions {
                                        if song.origin == .imported {
                                            Button("Delete", role: .destructive) { pendingDelete = song; confirmDelete = true }
                                        }
                                    }
                            }
                        } header: { Text("Level \(level) · \(SongsView.levelName(level))") }
                    }
                }
                Section {
                    Text("Songs are ordered by level, and within a level by a difficulty score the app works out from the notes. The levels and scores are this app's own estimates and have not been checked by a teacher.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Songs")
            .navigationDestination(for: String.self) { id in
                if let song = app.song(id) { SongDetailView(song: song) } else { Text("This song is no longer in the library.") }
            }
            .navigationDestination(item: $activeContinuation) { item in
                if let song = item.songId.flatMap(app.song) {
                    PracticeView(app: app, song: song, step: item.step, unassisted: item.unassisted, hideHandGuide: item.kind == .check,
                                 onAttemptCompleted: { report, spec in
                        recordContinuation(item, report: report, spec: spec)
                    })
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { ConnectionBadge() }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("All songs") { skillFilter = nil }
                        ForEach(app.pack.skills.filter { skill in app.songs.contains { $0.skillIds.contains(skill.id) } }) { skill in
                            Button(skill.title) { skillFilter = skill.id }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                            Text(skillFilter == nil ? "Filter" : "Filtered")
                        }
                    }
                    .accessibilityLabel(skillFilter.flatMap { app.pack.skill($0)?.title }.map { "Filtered by \($0)" } ?? "Filter songs")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showImporter = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.down")
                            Text("Import")
                        }
                    }
                    .accessibilityHint("Opens a MusicXML file from Files.")
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: importTypes, allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        do { importPreview = try app.makeImportPreview(from: url) }
                        catch let error as ScoreImportError { app.importError = error.description }
                        catch { app.importError = "The file could not be read." }
                    }
                    else { app.importError = "No file was selected." }
                case .failure(let error):
                    if !SongsView.isCancellation(error) { app.importError = "The file could not be opened." }
                }
            }
            .alert("Could not import", isPresented: Binding(get: { app.importError != nil }, set: { if !$0 { app.importError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(app.importError ?? "") }
            .sheet(item: $importPreview) { preview in
                ImportPreviewSheet(preview: preview) {
                    do {
                        try app.commitImport(preview)
                        importPreview = nil
                    } catch let error as ScoreImportError {
                        app.importError = error.description
                        importPreview = nil
                    } catch {
                        app.importError = "The file could not be read."
                        importPreview = nil
                    }
                } onCancel: { importPreview = nil }
            }
            .alert("Song added", isPresented: Binding(get: { app.notice != nil }, set: { if !$0 { app.notice = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(app.notice ?? "") }
            .confirmationDialog("Delete this imported song?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete \(pendingDelete?.title ?? "song")", role: .destructive) {
                    if let song = pendingDelete { app.deleteSong(song) }
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("\(pendingDelete?.title ?? "This song") and its practice record on this iPad will be removed. The original file you imported is left where it is.")
            }
        }
    }

    private func recordContinuation(_ item: SessionPlan.Item, report: AttemptReport, spec: AttemptSpec) {
        let outcome = item.outcome(of: report, playing: spec)
        guard outcome == .passed || outcome == .notYet else { return }
        let passed = outcome == .passed
        app.progress.recordSession(SessionRecord(date: Date(), minutes: 0, goalSongId: item.songId,
            done: [item.kind], reflection: nil, checkPassed: item.kind == .check ? passed : nil,
            lastPassage: SessionRecord.passage(played: spec), focusPassed: item.kind == .focus ? passed : nil))
    }

    /// The lesson the saved starting point recommends, when no piece is already underway.
    private var startingLesson: (lesson: Lesson, reason: String)? {
        guard let placement = app.progress.placement else { return nil }
        let due = Set(app.songsDueForReview.map(\.id))
        let underway = app.songs.contains { song in
            !due.contains(song.id)
                && !app.songProgress(song.id).completedSteps.isEmpty
                && app.songProgress(song.id).fraction(of: song.steps) < 1
        }
        guard !underway else { return nil }
        let recommendation = placement.recommendation(songs: app.songs.filter { $0.origin == .bundled },
                                                      started: { !app.songProgress($0).completedSteps.isEmpty })
        guard case .lesson(let id) = recommendation.action, let lesson = app.pack.lesson(id) else { return nil }
        return (lesson, recommendation.reason)
    }

    /// Songs already shown under Review today or Continue, so the level list does not repeat them.
    /// A skill filter keeps every match in the level list, because that list is the answer to the filter.
    private func featuredSongIds(due: [SongEntry]) -> Set<String> {
        guard skillFilter == nil else { return [] }
        var ids = Set(due.map(\.id))
        if let next = suggested, !ids.contains(next.id) { ids.insert(next.id) }
        return ids
    }

    static func isCancellation(_ error: Error) -> Bool {
        let ns = error as NSError
        return ns.domain == NSCocoaErrorDomain && ns.code == CocoaError.userCancelled.rawValue
    }

    /// The song being learned; else the easiest one not yet started at the saved starting level (review T10);
    /// else the easiest one not yet started.
    private var suggested: SongEntry? {
        let due = Set(app.songsDueForReview.map { $0.id })
        let inProgress = app.songs.filter { !due.contains($0.id) }.filter { let p = app.songProgress($0.id); return !p.completedSteps.isEmpty && p.fraction(of: $0.steps) < 1 }
        if let recent = inProgress.max(by: { (app.songProgress($0.id).lastPracticed ?? .distantPast) < (app.songProgress($1.id).lastPracticed ?? .distantPast) }) { return recent }
        let started: (String) -> Bool = { !app.songProgress($0).completedSteps.isEmpty }
        if let placement = app.progress.placement, let song = placement.suggestedSong(songs: app.songs, started: started) { return song }
        return app.songs.first { !started($0.id) }
    }

    static func checkTitle(_ name: String) -> String {
        ["pitches": "pitches", "rhythm": "rhythm", "bass": "bass line", "accidentals": "accidentals", "repeats": "repeats",
         "ties": "ties", "phrases": "phrasing", "physicalSpans": "hand stretches"][name] ?? name
    }

    static func levelName(_ level: Int) -> String {
        ["Consolidate", "Broken chords and dotted rhythms", "Independent hands begin", "Even figuration, melody on top", "Leaps and faster passages", "Early intermediate"][max(0, min(level - 1, 5))]
    }
}

struct SongRow: View {
    @EnvironmentObject private var app: AppModel
    @ScaledMetric(relativeTo: .body) private var ringSize: CGFloat = 44
    let song: SongEntry
    let highlight: Bool

    init(song: SongEntry, highlight: Bool) { self.song = song; self.highlight = highlight }

    var body: some View {
        let progress = app.songProgress(song.id)
        let fraction = progress.fraction(of: song.steps)
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.25), lineWidth: 5)
                Circle().trim(from: 0, to: fraction).stroke(Color.green, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                if fraction >= 1 { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(.green) }
                else { Text("L\(song.level)").font(.footnote.weight(.semibold)) }
            }
            .frame(width: ringSize, height: ringSize)
            .accessibilityLabel("Level \(song.level), \(Int(fraction * 100)) percent of the steps done")
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(song.title).font(.headline)
                    if song.origin == .imported { Text("Imported").font(.caption2).padding(.horizontal, 6).padding(.vertical, 2).background(Color.blue.opacity(0.15), in: Capsule()) }
                    if let rating = app.songProgress(song.id).userRating, rating > 0 {
                        Text("You: \(["", "too easy", "comfortable", "about right", "hard", "too hard"][min(rating, 5)])")
                            .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2).background(Color.purple.opacity(0.15), in: Capsule())
                    }
                    if song.levelIsEstimated { Text("Level estimated").font(.caption2).padding(.horizontal, 6).padding(.vertical, 2).background(Color.orange.opacity(0.18), in: Capsule()) }
                    if !song.score.warnings.isEmpty { Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange).accessibilityLabel("Has import notes") }
                }
                if !song.composer.isEmpty { Text(song.composer).font(.subheadline).foregroundStyle(.secondary) }
                if !song.difficulty.topReasons.isEmpty {
                    Text("What makes it hard: " + song.difficulty.topReasons.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer()
            if highlight, let next = progress.nextStep(in: song.steps) {
                    Text(next.title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.trailing)
                }
        }
        .padding(.vertical, 4)
    }
}

/// One song: what it teaches, its steps, and related lessons.
struct SongDetailView: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry

    init(song: SongEntry) { self.song = song }

    static func draftNote(_ song: SongEntry) -> String {
        song.provenance?.referenceEdition != nil
            ? "Converted from a published public-domain edition and not yet checked by a musician. Suggested finger numbers are an unchecked draft, not the edition's. If something sounds wrong, trust the printed edition."
            : "Written out for this app and not yet checked against a printed edition. Suggested finger numbers are an unchecked draft. If something sounds wrong, trust the edition."
    }

    var body: some View {
        let progress = app.songProgress(song.id)
        List {
            if let next = progress.nextStep(in: song.steps) {
                Section {
                    NavigationLink {
                        PracticeView(app: app, song: song, step: next)
                    } label: {
                        Label(progress.completedSteps.isEmpty ? "Start: \(next.title)" : "Continue: \(next.title)", systemImage: "play.fill")
                            .font(.headline)
                    }
                } footer: { Text(next.detail) }
            }
            Section {
                if !song.about.isEmpty { Text(song.about) }
                LabeledContent("Level", value: "\(song.level)\(song.levelIsEstimated ? " (estimated from the notes)" : "")")
                LabeledContent("Key", value: Theory.keyName(fifths: song.score.measures.first?.keyFifths ?? 0, minor: song.score.measures.first?.minor ?? false))
                LabeledContent("Tempo", value: "\(song.score.tempoMark(atMeasure: 0).unit) = \(song.score.tempoMark(atMeasure: 0).perMinute)")
                if !song.difficulty.topReasons.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("What makes it hard").font(.subheadline).foregroundStyle(.secondary)
                        Text(song.difficulty.topReasons.joined(separator: "; "))
                    }
                    .padding(.vertical, 2)
                }
            }
            // Review T13: where the arrangement comes from and what a musician has checked. A badge only with a sign-off.
            if let p = song.provenance {
                Section("About this arrangement") {
                    if p.isChecked, let who = p.signedOffBy {
                        Label("Checked against \(p.referenceEdition ?? "a printed edition") by \(who)\(p.signedOffOn.map { " on \($0)" } ?? "").", systemImage: "checkmark.seal.fill")
                    }
                    Text(p.melodySource)
                    ForEach(p.arrangementChanges, id: \.self) { Text($0).font(.subheadline) }
                    if !song.rights.isEmpty { Text(song.rights).font(.footnote).foregroundStyle(.secondary) }
                    if !p.isChecked {
                        Text("Not yet checked by a musician: \(p.pendingChecks.map(SongsView.checkTitle).joined(separator: ", ")).")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if song.reviewState == .draft && song.origin == .bundled {
                        Text(SongDetailView.draftNote(song)).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            } else if song.reviewState == .draft && song.origin == .bundled {
                Section("About this arrangement") {
                    Text(SongDetailView.draftNote(song)).font(.footnote).foregroundStyle(.secondary)
                }
            }
            if !song.score.warnings.isEmpty {
                Section("Import notes") {
                    ForEach(song.score.warnings, id: \.self) { warning in
                        Label(warning.message, systemImage: "exclamationmark.triangle").font(.subheadline)
                    }
                }
            }
            if let focus = progress.focusWindow(measureCount: song.score.measures.count) {
                let a = song.score.measures[focus.lowerBound].number, b = song.score.measures[focus.upperBound].number
                Section {
                    NavigationLink {
                        PracticeView(app: app, song: song, step: LearningStep(
                            id: "focus", kind: .trouble, title: "Today's focus: measures \(a)–\(b)",
                            detail: "Play measures \(a)–\(b) slowly in time until you get two clean runs in a row.",
                            firstMeasure: focus.lowerBound, lastMeasure: focus.upperBound, hand: .both, mode: .rhythm, tempoPercent: 70))
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Label("Measures \(a)–\(b)", systemImage: "scope").font(.headline)
                            Text("These measures have caught you most often in your recent runs. A few slow, clean repetitions here will do more than playing the whole piece again.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                } header: { Text("Today's focus") }
            }
            Section {
                ForEach(song.steps) { step in
                    NavigationLink {
                        PracticeView(app: app, song: song, step: step)
                    } label: {
                        let done = progress.completedSteps.contains(step.id)
                        HStack {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(done ? Color.green : Color.secondary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(step.title).font(.body.weight(progress.nextStep(in: song.steps)?.id == step.id ? .bold : .regular))
                                Text(step.detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(done ? "Done" : "Not done"). \(step.title). \(step.detail)")
                    }
                }
            } header: { Text("Learn it step by step") } footer: {
                Text("A step is ticked after a clean run. You can open any step in any order.")
            }
            Section {
                NavigationLink { PracticeView(app: app, song: song) } label: { Label("Free practice", systemImage: "pianokeys") }
            }
            if !song.chordNames.isEmpty {
                let symbols = song.chordNames.reduce(into: [String]()) { list, item in if !list.contains(item.chord.symbol) { list.append(item.chord.symbol) } }
                let hasInversions = song.chordNames.contains { $0.chord.inversion > 0 }
                let hasSevenths = song.chordNames.contains { $0.chord.quality.isSeventh }
                Section {
                    Text(symbols.joined(separator: "  ·  ")).font(.title3.weight(.semibold))
                    if hasInversions {
                        Text("A slash means a different note is at the bottom: G/B is a G chord with B as its lowest note.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if let lesson = app.pack.lesson("p3.2") { NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") } }
                    }
                    if hasSevenths, let lesson = app.pack.lesson("m4.4") {
                        NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") }
                    }
                    if let lesson = app.pack.lesson("p5.1") {
                        NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") }
                    }
                } header: { Text("Chords in this piece") } footer: {
                    Text("Worked out from the notes, and shown above the music while you practise. You can turn them off in Settings.")
                }
            }
            let lessons = app.pack.lessons(for: song)
            if !lessons.isEmpty {
                Section("Lessons that help with this piece") {
                    ForEach(lessons) { lesson in
                        NavigationLink { LessonView(lesson: lesson) } label: {
                            HStack {
                                Image(systemName: (app.progress.lessons[lesson.id]?.completed ?? false) ? "checkmark.circle.fill" : "book")
                                Text(lesson.title)
                            }
                        }
                    }
                }
            }
            if progress.fraction(of: song.steps) > 0.5 {
                Section("How did this piece feel?") {
                    Picker("Difficulty for you", selection: Binding(get: { progress.userRating ?? 0 }, set: { app.rate(song: song, rating: $0) })) {
                        Text("Not rated").tag(0); Text("Too easy").tag(1); Text("Comfortable").tag(2); Text("About right").tag(3); Text("Hard").tag(4); Text("Too hard").tag(5)
                    }
                }
            }
        }
        .navigationTitle(song.title)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
    }
}

/// What an imported file contains, before it is added to the library.
struct ImportPreviewSheet: View {
    let preview: PendingImport
    let onAdd: () -> Void
    let onCancel: () -> Void

    var body: some View {
        let song = preview.song
        NavigationStack {
            List {
                Section {
                    Text(song.title).font(.title2.weight(.semibold))
                    if !song.composer.isEmpty { Text(song.composer).foregroundStyle(.secondary) }
                    LabeledContent("File", value: preview.filename)
                    LabeledContent("Level", value: "\(song.level) (estimated from the notes)")
                    LabeledContent("Measures", value: "\(song.score.measures.count)")
                    if !song.difficulty.topReasons.isEmpty {
                        Text("What makes it hard: " + song.difficulty.topReasons.joined(separator: "; "))
                    }
                }
                Section {
                    if song.score.warnings.isEmpty {
                        Label("No import notes. The app can practise this score.", systemImage: "checkmark.circle")
                    } else {
                        ForEach(Array(song.score.warnings.enumerated()), id: \.offset) { _, warning in
                            Label(warning.message, systemImage: "exclamationmark.triangle")
                        }
                        Text("You can still add it. Measures the app cannot check are left out of the grade.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } header: { Text("Before you add it") }
            }
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add to my songs", action: onAdd).font(.headline)
                }
            }
        }
    }
}
