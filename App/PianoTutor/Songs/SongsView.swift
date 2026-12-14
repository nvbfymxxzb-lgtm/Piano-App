import SwiftUI
import UniformTypeIdentifiers
import PianoCore

/// The song library, ranked from easiest to hardest, under a Today card with one next action.
///
/// This view observes `AppModel` and stays in the navigation stack under the practice screen. Held keys are published
/// separately (`HeldKeys`), so a key press no longer redraws it; `body` still stays light: one pass over the library and
/// one Today choice per update.
struct SongsView: View {
    @EnvironmentObject private var app: AppModel
    @State private var showImporter = false
    @State private var skillFilter: String?
    @State private var styleFilter: SongStyle?
    /// Today's sight-reading piece, made once per day, level and "Another one" count (not in `body`).
    @State private var sight: SightReading.Piece?
    @State private var sightVariant = 0
    @State private var searchText = ""
    @State private var planLength: SessionPlan.Length?
    @State private var planGoalId = ""
    @State private var activeContinuation: SessionPlan.Item?
    @State private var todayTarget: TodayTarget?
    @State private var pendingDelete: SongEntry?
    @State private var confirmDelete = false
    @State private var importPreview: PendingImport?

    /// Where the Today card's button and its smaller links lead.
    enum TodayTarget: Hashable {
        case practice(songId: String, step: LearningStep?)
        case song(String)
        case lesson(String)
        /// Today's sight-reading piece.
        case sightReading
    }

    private var importTypes: [UTType] {
        var types: [UTType] = [.xml]
        if let t = UTType(filenameExtension: "musicxml") { types.append(t) }
        if let t = UTType(filenameExtension: "mxl") { types.append(t) }
        return types
    }

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The library after the style and skill filters and the search, in library order.
    private func shownSongs(query: String) -> [SongEntry] {
        var list = app.songs
        if let styleFilter { list = list.filter { $0.style == styleFilter } }
        if let skillFilter { list = list.filter { $0.skillIds.contains(skillFilter) } }
        if !query.isEmpty {
            list = list.filter { $0.title.localizedStandardContains(query) || $0.composer.localizedStandardContains(query) }
        }
        return list
    }

    var body: some View {
        NavigationStack {
            let query = self.query
            let shown = shownSongs(query: query)
            let byLevel = Dictionary(grouping: shown, by: \.level)
            List {
                // While searching, the results come first. Otherwise one Today card (UX plan 5.3): the week, one big
                // button, and two small tiles for the plan and sight-reading; the songs follow on the first screen.
                if query.isEmpty {
                    todayCard(TodayChoice.make(songs: app.songs, progress: app.progress, lesson: { app.pack.lesson($0) }))
                }
                styleSection
                if shown.isEmpty && (!query.isEmpty || skillFilter != nil || styleFilter != nil) {
                    Section {
                        let filterNames = [styleFilter?.title, skillFilter.flatMap { app.pack.skill($0)?.title }].compactMap { $0 }
                        let within = filterNames.isEmpty ? "" : " in \(filterNames.joined(separator: " and "))"
                        if !query.isEmpty {
                            Text("No songs match \u{201C}\(query)\u{201D}\(within).")
                        } else if let styleFilter, let skill = skillFilter.flatMap({ app.pack.skill($0)?.title }) {
                            Text("No \(styleFilter.title) songs use \(skill).")
                        } else if let skill = skillFilter.flatMap({ app.pack.skill($0)?.title }) {
                            Text("No songs use \(skill).")
                        } else if let styleFilter {
                            Text("No \(styleFilter.title) songs yet.")
                        }
                        if skillFilter != nil || styleFilter != nil {
                            Button("Show all songs") { skillFilter = nil; styleFilter = nil }.frame(minHeight: 44)
                        }
                    }
                }
                ForEach(1...6, id: \.self) { level in
                    if let songs = byLevel[level], !songs.isEmpty {
                        Section {
                            ForEach(songs) { song in
                                NavigationLink(value: song.id) { SongRow(song: song) }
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
                        .font(.footnote).foregroundStyle(Color.readableSecondary)
                }
            }
            .paperPage()
            .searchable(text: $searchText, prompt: "Title or composer")
            .task(id: sightKey) {
                let parts = sightKey.split(separator: "|").map(String.init)
                guard parts.count == 3, let level = Int(parts[1]), let variant = Int(parts[2]) else { return }
                sight = await Task.detached(priority: .utility) { SightReading.piece(day: parts[0], level: level, variant: variant) }.value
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
            .navigationDestination(item: $todayTarget) { target in
                switch target {
                case .practice(let songId, let step):
                    if let song = app.song(songId) { PracticeView(app: app, song: song, step: step) }
                    else { Text("This song is no longer in the library.") }
                case .song(let songId):
                    if let song = app.song(songId) { SongDetailView(song: song) }
                    else { Text("This song is no longer in the library.") }
                case .lesson(let lessonId):
                    if let lesson = app.pack.lesson(lessonId) { LessonView(lesson: lesson) }
                    else { Text("This lesson is not in the app.") }
                case .sightReading:
                    if let piece = sight { sightReadingPractice(piece) } else { Text("Today's piece is still being made.") }
                }
            }
            .sheet(item: $planLength) { length in SessionPlanView(length: length, goalId: planGoalId) }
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

    // MARK: Sight-reading

    private var today: String { PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent) }
    /// What today's piece depends on: the day, the reading level and how many times "Another one" was pressed.
    private var sightKey: String { "\(today)|\(SightReading.level(progress: app.progress, songs: app.songs))|\(sightVariant)" }

    /// The practice screen for today's piece. It opens as an exercise (no song progress); a graded run ticks the day.
    private func sightReadingPractice(_ piece: SightReading.Piece) -> some View {
        let day = today
        return PracticeView(app: app, song: piece.entry,
                            step: LearningStep(id: "sight", kind: .perform, title: "Sight-reading",
                                               detail: "Look it over for a minute first: the key, the rhythm, and the bars that repeat. Then play it once, slowly and in time, and keep going after a slip.",
                                               firstMeasure: 0, lastMeasure: max(0, piece.entry.score.measures.count - 1),
                                               hand: .both, mode: .rhythm, tempoPercent: 100),
                            onExerciseFinished: { report, _, _ in
                                if report.result.isGraded { app.progress.markSightReadingDone(day: day) }
                            })
    }

    /// The sight-reading tile: the key and time, a tick when today's is done, Play and Another one.
    private func sightTile(_ piece: SightReading.Piece) -> some View {
        let done = app.progress.sightReadingDays.contains(today)
        return VStack(alignment: .leading, spacing: 10) {
            Label(done ? "Sight-reading: done" : "Sight-reading", systemImage: done ? "checkmark.circle.fill" : "eye")
                .font(.headline)
            Text("Eight new bars in \(piece.keyName), \(piece.time) time, made for your level. Look it over, then play it once in time.")
                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button { todayTarget = .sightReading } label: {
                    Label(done ? "Play again" : "Play it", systemImage: "play.fill").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Opens a short new piece to play once at sight. Nothing is saved but a tick for the day.")
                Button { sightVariant += 1 } label: {
                    Label("Another one", systemImage: "arrow.triangle.2.circlepath").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Makes a different eight-bar piece for today.")
            }
        }
        .modifier(AppTile())
    }

    /// The practice plan tile: 5, 10 or 20 minutes. What the plan holds is explained on the plan itself.
    private func planTile(goalId: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Practice plan", systemImage: "list.bullet.clipboard").font(.headline)
            Text("A short session on your current song: review, focus, check.")
                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { planButtons(goalId: goalId) }
        }
        .modifier(AppTile())
    }

    // MARK: Style

    /// One chip per kind of music, above the levels: tap one to see only those songs, tap it again (or All) for all.
    @ViewBuilder private var styleSection: some View {
        let counts = Dictionary(grouping: app.songs.compactMap(\.style), by: { $0 }).mapValues(\.count)
        if counts.count > 1 {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        styleChip("All", count: nil, selected: styleFilter == nil) { styleFilter = nil }
                        ForEach(SongStyle.allCases.filter { counts[$0] != nil }, id: \.self) { style in
                            styleChip(style.title, count: counts[style], selected: styleFilter == style) {
                                styleFilter = styleFilter == style ? nil : style
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .accessibilityLabel("Style")
            }
        }
    }

    private func styleChip(_ title: String, count: Int?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                if let count { Text("\(count)").monospacedDigit().foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary) }
            }
            .font(.subheadline.weight(selected ? .semibold : .regular))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(selected ? Color.accentColor : Color(.tertiarySystemFill)))
            .foregroundStyle(selected ? Color.white : Color.primary)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count.map { "\(title), \($0) songs" } ?? "All styles")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Today card

    /// Seven small dots in the card's corner, oldest first: filled for a day with practice, an outline for a day without.
    /// Shape as well as colour, and VoiceOver reads the count. Same rule as the Progress calendar.
    private var weekDots: some View {
        let calendar = Calendar.autoupdatingCurrent
        let week = ProgressCharts.thisWeek(app.progress, calendar: calendar, now: Date())
        let count = week.filter { $0.practised }.count
        return HStack(spacing: 6) {
            ForEach(Array(week.enumerated()), id: \.offset) { _, entry in
                let index = max(0, min(6, calendar.component(.weekday, from: entry.day) - 1))
                VStack(spacing: 3) {
                    Text(calendar.veryShortWeekdaySymbols[index]).font(.caption2).foregroundStyle(Color.readableSecondary)
                    Circle()
                        .fill(entry.practised ? Color.accentColor : Color.clear)
                        .overlay(Circle().stroke(entry.practised ? Color.accentColor : Color.secondary.opacity(0.5), lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "This week: practised on 1 of the last 7 days" : "This week: practised on \(count) of the last 7 days")
    }

    /// One card for today (UX plan 5.3): "Today" with the week's dots, one big button and a line on why, anything else
    /// due as slim lines, then two small tiles, the practice plan and sight-reading. The longer explanations are on the
    /// plan and practice screens. Nothing the earlier Review, Continue and Start here sections offered is out of reach.
    @ViewBuilder private func todayCard(_ today: TodayChoice?) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Today").font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    weekDots
                }
                if let today {
                    Button { open(today) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            // The icon is drawn white like the text: as a Label it took the tint colour and vanished
                            // into the blue button, leaving a gap before the title.
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: SongsView.icon(today.kind)).accessibilityHidden(true)
                                Text(today.title)
                            }
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                            Text(today.detail).font(.body)
                            Text(today.reason).font(.subheadline)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityHint(SongsView.hint(today))
                }
            }
            .padding(.vertical, 6)

            if let today {
                ForEach(today.alsoDue, id: \.self) { id in
                    if let song = app.song(id) {
                        Button { todayTarget = .practice(songId: song.id, step: song.steps.first { $0.kind == .wholeFull }) } label: {
                            Label("Also due: \(song.title), once through at full speed", systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Also due for review: \(song.title). Once through at full speed.")
                    }
                }
                if let piece = today.piece {
                    Button {
                        if piece.started, let step = piece.step { todayTarget = .practice(songId: piece.songId, step: step) }
                        else { todayTarget = .song(piece.songId) }
                    } label: {
                        Label(piece.label, systemImage: piece.started ? "play" : "music.note")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(piece.started && piece.step != nil ? "Opens the practice screen." : "Opens the song.")
                }
                if let start = today.startHere {
                    Button { todayTarget = .lesson(start.lessonId) } label: {
                        Label("Start here: \(start.title). \(start.reason)", systemImage: "book")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the lesson your answers on Where to start suggest. Every song and lesson stays open if you would rather choose.")
                }
            }

            let goalId = today?.planGoalSongId
            if goalId != nil || sight != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { tiles(goalId: goalId) }
                    VStack(alignment: .leading, spacing: 12) { tiles(goalId: goalId) }
                }
                .padding(.vertical, 6)
            }
        }
    }

    @ViewBuilder private func tiles(goalId: String?) -> some View {
        if let goalId { planTile(goalId: goalId) }
        if let piece = sight { sightTile(piece) }
    }

    @ViewBuilder private func planButtons(goalId: String) -> some View {
        ForEach(SessionPlan.Length.allCases, id: \.self) { length in
            Button("\(length.rawValue) min") { planGoalId = goalId; planLength = length }
                .buttonStyle(.bordered).frame(minHeight: 44)
                .accessibilityLabel("Start a \(length.rawValue) minute practice plan")
        }
    }

    private func open(_ today: TodayChoice) {
        switch today.kind {
        case .continuePractice:
            activeContinuation = today.continuation
        case .review:
            if let id = today.songId { todayTarget = .practice(songId: id, step: today.step) }
        case .startHere:
            if let id = today.lessonId { todayTarget = .lesson(id) }
        case .nextStep:
            guard let id = today.songId else { return }
            if let step = today.step { todayTarget = .practice(songId: id, step: step) } else { todayTarget = .song(id) }
        }
    }

    static func icon(_ kind: TodayChoice.Kind) -> String {
        switch kind {
        case .continuePractice: return "play.circle.fill"
        case .review: return "arrow.clockwise"
        case .startHere: return "book.fill"
        case .nextStep: return "play.fill"
        }
    }

    static func hint(_ today: TodayChoice) -> String {
        switch today.kind {
        case .startHere: return "Opens the lesson."
        case .nextStep where today.step == nil: return "Opens the song."
        default: return "Opens the practice screen."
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

    static func isCancellation(_ error: Error) -> Bool {
        let ns = error as NSError
        return ns.domain == NSCocoaErrorDomain && ns.code == CocoaError.userCancelled.rawValue
    }

    static func checkTitle(_ name: String) -> String {
        ["pitches": "pitches", "rhythm": "rhythm", "bass": "bass line", "accidentals": "accidentals", "repeats": "repeats",
         "ties": "ties", "phrases": "phrasing", "physicalSpans": "hand stretches"][name] ?? name
    }

    static func levelName(_ level: Int) -> String {
        ["First pieces", "Broken chords and dotted rhythms", "Independent hands begin", "Even running notes, melody on top", "Leaps and faster passages", "Early intermediate"][max(0, min(level - 1, 5))]
    }

    static let ratingNames = ["", "too easy", "comfortable", "about right", "hard", "too hard"]
}

/// One song in the list: its cover, title, composer, how many steps are done, and up to two short difficulty tags.
/// The full "What makes it hard" line is on the song page.
struct SongRow: View {
    @EnvironmentObject private var app: AppModel
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = 56
    let song: SongEntry

    init(song: SongEntry) { self.song = song }

    var body: some View {
        let progress = app.songProgress(song.id)
        let total = song.steps.count
        let done = progress.stepsDone(in: song.steps)
        let finished = total > 0 && done == total
        let tags = DifficultyTags.tags(for: song.difficulty)
        HStack(alignment: .top, spacing: 14) {
            // The cover (style colour, music shape, level) in place of the plain "L1" box (UX plan 5.2).
            SongCover(style: song.style, level: song.level, size: min(markSize, 84))
            VStack(alignment: .leading, spacing: 4) {
                Text(song.title).font(.songTitle(.title3))
                if !song.composer.isEmpty { Text(song.composer).font(.subheadline).foregroundStyle(Color.readableSecondary) }
                HStack(spacing: 8) {
                    ProgressView(value: Double(done), total: Double(max(total, 1)))
                        .tint(finished ? Color.correct : Color.accentColor)
                        .frame(minWidth: 40, maxWidth: 160)
                    if finished {
                        Label("All \(total) steps done", systemImage: "checkmark.circle.fill")
                            .font(.caption).layoutPriority(1)
                    } else {
                        Text("\(done) of \(total) steps").font(.footnote).foregroundStyle(Color.readableSecondary).monospacedDigit().layoutPriority(1)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(finished ? "All \(total) steps done" : "\(done) of \(total) steps done")
                let badges = badgeTexts(progress)
                if !tags.isEmpty || !badges.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { chips(tags: tags, badges: badges) }
                        VStack(alignment: .leading, spacing: 4) { chips(tags: tags, badges: badges) }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    /// The song's own notes (imported, your rating, an estimated level), after the difficulty tags.
    private func badgeTexts(_ progress: SongProgress) -> [Badge] {
        var out: [Badge] = []
        if song.origin == .imported { out.append(Badge(text: "Imported", color: .gray)) }
        if let rating = progress.userRating, rating > 0 {
            out.append(Badge(text: "Your rating: \(SongsView.ratingNames[min(rating, 5)])", color: Color.brand))
        }
        if song.levelIsEstimated { out.append(Badge(text: "Level estimated", color: Color.timing)) }
        if !song.score.warnings.isEmpty { out.append(Badge(text: "Has import notes", color: Color.timing)) }
        return out
    }

    private struct Badge: Hashable {
        let text: String
        let color: Color
    }

    @ViewBuilder private func chips(tags: [String], badges: [Badge]) -> some View {
        if !tags.isEmpty {
            HStack(spacing: 6) {
                ForEach(tags, id: \.self) { tag in chip(tag, .gray) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hard parts: \(tags.joined(separator: ", "))")
        }
        ForEach(badges, id: \.text) { badge in chip(badge.text, badge.color) }
    }

    private func chip(_ text: String, _ color: Color) -> some View {
        Text(text).font(.caption)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
    }
}

/// One song: a header with its cover, facts, steps ring and one big Continue button (UX plan 5.2), then today's focus,
/// what is new, how it is built, the steps as a path folded by phrase, and the details folded away.
struct SongDetailView: View {
    @EnvironmentObject private var app: AppModel
    let song: SongEntry
    /// A row to scroll to when the page opens (`-uiScreen song:<id>@easier` for a screenshot). Nil normally.
    private let scrollTarget: String?
    /// The easier ways in, worked out once when the page opens (cached per song in AppModel), never in `body`.
    @State private var easier: EasierVersions?
    /// "How this piece is built", worked out once off the main thread when the page opens.
    @State private var outline: PieceOutline?
    /// Where the header's buttons lead, and "New in this piece"'s practice spots and lessons.
    enum HeaderTarget: Hashable { case step(LearningStep), warmUp, drill(PieceDrill), lesson(Lesson) }
    /// "New in this piece": a practice spot in this piece for each skill, worked out once off the main thread.
    @State private var drills: [String: PieceDrill] = [:]
    /// The section waits for its spots: a row laid out before its button arrives keeps a layout that no longer fits.
    @State private var drillsReady = false
    @State private var headerTarget: HeaderTarget?
    /// Phrases opened on the steps list. The phrase with the next step is always open.
    @State private var openGroups: Set<Int> = []
    /// "Part by part" under "How this piece is built" opened (closed normally; open for the `@parts` screenshot).
    @State private var partsOpen: Bool

    init(song: SongEntry, scrollTarget: String? = nil) {
        self.song = song
        self.scrollTarget = scrollTarget
        _partsOpen = State(initialValue: scrollTarget == "outline.parts")
    }

    static func draftNote(_ song: SongEntry) -> String {
        song.provenance?.referenceEdition != nil
            ? "Converted from a published public-domain edition and not yet checked by a musician. Suggested finger numbers are an unchecked draft, not the edition's. If something sounds wrong, trust the printed edition."
            : "Written out for this app and not yet checked against a printed edition. Suggested finger numbers are an unchecked draft. If something sounds wrong, trust the edition."
    }

    var body: some View {
        ScrollViewReader { proxy in
            page(proxy: proxy)
                .onAppear {
                    loadEasier()
                    if let scrollTarget, !scrollTarget.hasPrefix("outline"), scrollTarget != "new" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo(scrollTarget, anchor: .top) }
                    }
                }
                .onChange(of: app.progress.settings.easierWaysIn) { _, _ in loadEasier() }
                .task(id: song.id) {
                    let song = self.song
                    drills = await Task.detached(priority: .userInitiated) { PieceDrills.all(for: song) }.value
                    drillsReady = true
                    if scrollTarget == "new" {
                        try? await Task.sleep(for: .milliseconds(500))
                        proxy.scrollTo("new", anchor: .top)
                    }
                    outline = await Task.detached(priority: .userInitiated) { PieceOutline.make(song) }.value
                    // The outline's screenshots scroll once it is there (it is worked out after the page opens).
                    if scrollTarget?.hasPrefix("outline") == true {
                        try? await Task.sleep(for: .milliseconds(500))
                        proxy.scrollTo("outline", anchor: .top)
                    }
                }
        }
        .navigationTitle(song.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ConnectionBadge() } }
        .navigationDestination(item: $headerTarget) { target in
            switch target {
            case .step(let step): PracticeView(app: app, song: song, step: step)
            // Practised like a lesson's scale: the closure makes it an exercise, so nothing is saved to the song.
            case .warmUp: PracticeView(app: app, song: WarmUp.entry(for: song), onExerciseFinished: { _, _, _ in })
            case .drill(let drill): drillDestination(drill)
            case .lesson(let lesson): LessonView(lesson: lesson)
            }
        }
    }

    /// A "New in this piece" spot, opened as an exercise: like a lesson's phrase, nothing is saved to the song.
    @ViewBuilder private func drillDestination(_ drill: PieceDrill) -> some View {
        switch drill.kind {
        case .warmUp:
            PracticeView(app: app, song: WarmUp.entry(for: song), onExerciseFinished: { _, _, _ in })
        case .tapRhythm(let hand):
            RhythmTapView(song: song, first: drill.first, last: drill.last, hand: hand, tempoPercent: 80) { _ in }
        case .play(let hand):
            let skill = app.pack.skill(drill.skillId)?.title ?? "New in this piece"
            PracticeView(app: app, song: song,
                         step: LearningStep(id: "drill.\(drill.skillId)", kind: .phrase,
                                            title: "\(skill): \(PieceDrills.barsText(drill, in: song.score))",
                                            detail: drill.reason, firstMeasure: drill.first, lastMeasure: drill.last,
                                            hand: hand, mode: .wait, tempoPercent: 100),
                         onExerciseFinished: { _, _, _ in })
        }
    }

    /// Asks for the easier versions, worked out off the main thread the first time and cached after that.
    /// With the setting off the section goes away and nothing is worked out.
    private func loadEasier() {
        guard app.progress.settings.easierWaysIn else { easier = nil; return }
        app.loadEasierVersions(for: song) { easier = $0 }
    }

    /// The page in sections, each its own small view builder (keeps type-checking quick).
    private func page(proxy: ScrollViewProxy) -> some View {
        let progress = app.songProgress(song.id)
        let next = progress.nextStep(in: song.steps)
        return List {
            headerSection(progress: progress, next: next)
            focusSection(progress: progress)
            newInThisPiece
            if let outline { outlineSection(outline) }
            if let easier { easierSection(easier, proxy: proxy) }
            stepsSection(progress: progress, next: next)
            Section {
                NavigationLink { PracticeView(app: app, song: song) } label: { Label("Free practice", systemImage: "pianokeys") }
            }
            ratingSection(progress: progress)
            chordsSection
            warningsSection
            aboutSection
            arrangementSection
            lessonsSection
        }
        .paperPage()
    }

    /// The page's header: cover, title, composer, level, key and time; the steps ring and one big button that names the
    /// next step; Listen and Warm up beside each other. Buttons, not rows, so each is its own tap target.
    private func headerSection(progress: SongProgress, next: LearningStep?) -> some View {
        let total = song.steps.count
        let done = progress.stepsDone(in: song.steps)
        let first = song.score.measures.first
        let key = Theory.keyName(fifths: first?.keyFifths ?? 0, minor: first?.minor ?? false)
        let time = first.map { "\($0.time.beats)/\($0.time.beatType)" }
        let facts = ["Level \(song.level)\(song.levelIsEstimated ? " (estimate)" : "")", key, time].compactMap { $0 }.joined(separator: " · ")
        let listen = song.steps.first { $0.kind == .listen }
        return Section {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    SongCover(style: song.style, level: song.level, size: 104)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(song.title).font(.songTitle(.largeTitle))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if !song.composer.isEmpty { Text(song.composer).font(.title3).foregroundStyle(Color.readableSecondary) }
                        Text(facts).font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 14) {
                    if total > 0 { StepsRing(done: done, total: total, size: 60) }
                    if let next {
                        Button { headerTarget = .step(next) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(progress.completedSteps.isEmpty ? "Start" : "Continue").font(.title3.weight(.bold))
                                Text(next.title).font(.body).multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityHint(next.detail)
                    } else if total > 0 {
                        Label("Every step done. Play it through whenever you like.", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                    }
                }
                // When Listen is already the next step, the big button says so: no second Listen button.
                let extraListen = listen?.id == next?.id ? nil : listen
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { headerButtons(listen: extraListen, key: key) }
                    VStack(alignment: .leading, spacing: 10) { headerButtons(listen: extraListen, key: key) }
                }
            }
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder private func headerButtons(listen: LearningStep?, key: String) -> some View {
        if let listen {
            Button { headerTarget = .step(listen) } label: {
                Label("Listen", systemImage: "ear").font(.headline).frame(minWidth: 120, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Opens the piece to hear it played.")
        }
        Button { headerTarget = .warmUp } label: {
            Label("Warm up in \(key)", systemImage: "flame").font(.headline).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint(warmUpText)
    }

    /// "Warm up in this key": the scale, then the chords the piece uses most. About a minute; nothing is saved.
    private var warmUpText: String {
        let chords = WarmUp.chords(for: song).map(\.symbol)
        let scale = WarmUp.scaleType(for: song)
        let kind = scale == .harmonicMinor ? "harmonic minor" : (scale == .naturalMinor ? "natural minor" : "major")
        return "The \(kind) scale up and down, then \(chords.joined(separator: ", ")): \(song.chordNames.isEmpty ? "the main chords of the key" : "the chords this piece uses most"). About a minute; nothing is saved."
    }

    @ViewBuilder private func focusSection(progress: SongProgress) -> some View {
        if let focus = progress.focusWindow(measureCount: song.score.measures.count) {
            let a = song.score.measures[focus.lowerBound].number, b = song.score.measures[focus.upperBound].number
            Section {
                SongCardHeading(title: "Today's focus", systemImage: "scope", color: cardColor)
                NavigationLink {
                    PracticeView(app: app, song: song, step: LearningStep(
                        id: "focus", kind: .trouble, title: "Today's focus: measures \(a)–\(b)",
                        detail: "Play measures \(a)–\(b) slowly in time until you get two clean runs in a row.",
                        firstMeasure: focus.lowerBound, lastMeasure: focus.upperBound, hand: .both, mode: .rhythm, tempoPercent: 70))
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("Measures \(a)–\(b)", systemImage: "scope").font(.headline)
                        Text("These measures have caught you most often in your recent runs. A few slow, clean repetitions here will do more than playing the whole piece again.")
                            .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                }
            }
        }
    }

    /// The steps as a path, folded by phrase (as the step strip does): the phrase with the next step open, every other
    /// phrase one row ("Phrase 2 · 0 of 5 done") that opens on a tap. The Entertainer's 216 steps were one long list.
    private func stepsSection(progress: SongProgress, next: LearningStep?) -> some View {
        let groups = StepGroup.make(song.steps)
        let done = progress.completedSteps
        let current = groups.firstIndex { group in group.steps.contains { $0.id == next?.id } } ?? 0
        let firstId = song.steps.first?.id, lastId = song.steps.last?.id
        return Section {
            SongCardHeading(title: "Learn it step by step", systemImage: "list.number", color: cardColor,
                            line: "\(progress.stepsDone(in: song.steps)) of \(song.steps.count) steps done",
                            info: SettingInfo(title: "Learn it step by step", lines: [
                                "A step is ticked when you pass it (a slip or two is allowed), or, for Listen, when you hear it through.",
                                "Tap a phrase to see its steps; you can open any step in any order."]))
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                if group.steps.count == 1 || index == current || openGroups.contains(index) {
                    ForEach(group.steps) { step in
                        NavigationLink {
                            PracticeView(app: app, song: song, step: step)
                        } label: {
                            StepPathRow(step: step, done: done.contains(step.id), isNext: next?.id == step.id,
                                        isFirst: step.id == firstId, isLast: step.id == lastId)
                        }
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        .listRowSeparator(.hidden)
                    }
                } else {
                    Button { openGroups.insert(index) } label: {
                        FoldedPhraseRow(summary: group.summary(done: done),
                                        allDone: group.steps.allSatisfy { done.contains($0.id) },
                                        isLast: group.steps.last?.id == lastId)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                    .listRowSeparator(.hidden)
                }
            }
        }
    }

    @ViewBuilder private func ratingSection(progress: SongProgress) -> some View {
        if progress.fraction(of: song.steps) > 0.5 {
            Section {
                SongCardHeading(title: "How did this piece feel?", systemImage: "hand.thumbsup", color: cardColor)
                Picker("Difficulty for you", selection: Binding(get: { progress.userRating ?? 0 }, set: { app.rate(song: song, rating: $0) })) {
                    Text("Not rated").tag(0); Text("Too easy").tag(1); Text("Comfortable").tag(2); Text("About right").tag(3); Text("Hard").tag(4); Text("Too hard").tag(5)
                }
            }
        }
    }

    // MARK: How this piece is built

    private func bars(_ r: ClosedRange<Int>) -> String {
        let a = song.score.measures[r.lowerBound].number, b = song.score.measures[r.upperBound].number
        return a == b ? "Bar \(a)" : "Bars \(a)–\(b)"
    }

    private func handLine(_ name: String, _ moves: [Int]) -> String {
        guard let first = moves.first else { return "\(name): stays in one place." }
        let bar = song.score.measures.indices.contains(first) ? song.score.measures[first].number : "\(first + 1)"
        return moves.count == 1 ? "\(name): moves to a new place once, in bar \(bar)."
            : "\(name): moves to a new place \(moves.count) times, the first in bar \(bar)."
    }

    private func partLine(_ part: PieceOutline.Part, in outline: PieceOutline) -> String {
        switch part.kind {
        case .new:
            if let i = part.sameLeftHandAs { return "New tune over the same left hand as \(bars(outline.parts[i].measures).lowercased())" }
            return "New music"
        case .same(let i): return "The same as \(bars(outline.parts[i].measures).lowercased())"
        case .sameTune(let i): return "The same tune as \(bars(outline.parts[i].measures).lowercased()), with a different left hand"
        case .nearly(let i, let changed):
            return "Nearly the same as \(bars(outline.parts[i].measures).lowercased()): \(changed) note\(changed == 1 ? "" : "s") change"
        }
    }

    /// The colour of the song's cover, for the cards' squares (UX plan 7.6).
    private var cardColor: Color { SongStyleLook(song.style).color }

    private func outlineSection(_ outline: PieceOutline) -> some View {
        let twoHands = song.score.notes.contains { $0.hand == .left } && song.score.notes.contains { $0.hand == .right }
        let color = SongStyleLook(song.style).color
        var about = ["Worked out from the notes by the app, not by a teacher.",
                     "A part you already know still needs a run or two, but much less work than new music.",
                     "Hand moves follow the suggested finger numbers, which are an unchecked draft."]
        // The key is in the page's header; what its signature means is kept here (UX plan 7.6).
        if let line = outline.keySignature { about.insert("Key: \(outline.keyName). \(line)", at: 0) }
        return Section {
            SongCardHeading(title: "How this piece is built", systemImage: "square.grid.2x2", color: color,
                            line: "Worked out by the app, not a teacher",
                            info: SettingInfo(title: "How this piece is built", lines: about))
            VStack(alignment: .leading, spacing: 10) {
                Text(outline.summary).font(.body)
                if outline.parts.count > 1 { PartsOverview(outline: outline, color: color) }
            }
            .padding(.vertical, 4)
            .id("outline")
            VStack(alignment: .leading, spacing: 4) {
                Text("Hand moves").font(.headline)
                Text(handLine(twoHands ? "Right hand" : "The hand", outline.handMoves[.right] ?? [])).font(.subheadline)
                if twoHands { Text(handLine("Left hand", outline.handMoves[.left] ?? [])).font(.subheadline) }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
            if outline.parts.count > 1 {
                DisclosureGroup(isExpanded: $partsOpen) {
                    ForEach(Array(outline.parts.enumerated()), id: \.offset) { _, part in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 10) {
                                PartBlock(letter: part.letter, isNew: part.kind == .new, color: color)
                                    .frame(minWidth: 34, alignment: .leading)
                                Text(bars(part.measures)).font(.headline)
                            }
                            Text(partLine(part, in: outline)).font(.subheadline)
                                .foregroundStyle(part.kind == .new ? Color.primary : Color.secondary)
                            if !part.chords.isEmpty {
                                Text(part.chords.joined(separator: "  ·  ")).font(.subheadline).foregroundStyle(Color.readableSecondary)
                            }
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                } label: {
                    Text("Part by part").frame(minHeight: 44, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private var chordsSection: some View {
        if !song.chordNames.isEmpty {
            let symbols = song.chordNames.reduce(into: [String]()) { list, item in if !list.contains(item.chord.symbol) { list.append(item.chord.symbol) } }
            let hasInversions = song.chordNames.contains { $0.chord.inversion > 0 }
            let hasSevenths = song.chordNames.contains { $0.chord.quality.isSeventh }
            Section {
                SongCardHeading(title: "Chords in this piece", systemImage: "pianokeys", color: cardColor,
                                info: SettingInfo(title: "Chords in this piece", lines: [
                                    "Worked out from the notes, and shown above the music while you practise. You can turn them off in Settings."]))
                Text(symbols.joined(separator: "  ·  ")).font(.title3.weight(.semibold))
                if hasInversions {
                    Text("A slash means a different note is at the bottom: G/B is a G chord with B as its lowest note.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    if let lesson = app.pack.lesson("p3.2") { NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") } }
                }
                if hasSevenths, let lesson = app.pack.lesson("m4.4") {
                    NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") }
                }
                if let lesson = app.pack.lesson("p5.1") {
                    NavigationLink { LessonView(lesson: lesson) } label: { Label("Lesson: \(lesson.title)", systemImage: "book") }
                }
            }
        }
    }

    @ViewBuilder private var warningsSection: some View {
        if !song.score.warnings.isEmpty {
            Section("Import notes") {
                ForEach(song.score.warnings, id: \.self) { warning in
                    Label(warning.message, systemImage: "exclamationmark.triangle").font(.subheadline)
                }
            }
        }
    }

    private var aboutSection: some View {
        Section {
            // The full "What makes it hard" line stays visible; the song list shows only two short tags.
            if !song.difficulty.topReasons.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("What makes it hard").font(.subheadline).foregroundStyle(Color.readableSecondary)
                    Text(song.difficulty.topReasons.joined(separator: "; "))
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
            DisclosureGroup {
                if !song.about.isEmpty { Text(song.about) }
                LabeledContent("Level", value: "\(song.level)\(song.levelIsEstimated ? " (estimated from the notes)" : "")")
                LabeledContent("Key", value: Theory.keyName(fifths: song.score.measures.first?.keyFifths ?? 0, minor: song.score.measures.first?.minor ?? false))
                LabeledContent("Tempo", value: "\(song.score.tempoMark(atMeasure: 0).unit) = \(song.score.tempoMark(atMeasure: 0).perMinute)")
            } label: {
                Text("About this piece").frame(minHeight: 44, alignment: .leading)
            }
        }
    }

    @ViewBuilder private var lessonsSection: some View {
        let lessons = app.pack.lessons(for: song)
        if !lessons.isEmpty {
            Section {
                SongCardHeading(title: "Lessons that help with this piece", systemImage: "book", color: cardColor)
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
    }

    /// Melody only, then melody and bass, then the full version (the steps below). Only for eligible songs, and only
    /// with the setting on. Their ticks are their own: they never count towards the song's steps, level or reviews.
    @ViewBuilder private func easierSection(_ versions: EasierVersions, proxy: ScrollViewProxy) -> some View {
        let done = app.progress.easierStepsDone[song.id] ?? []
        Section {
            SongCardHeading(title: "Melody first", systemImage: "music.note", color: cardColor, line: "Easier versions",
                            info: SettingInfo(title: "Melody first (easier versions)", lines: [
                                "The same music, key, speed and finger numbers as the full piece, with some notes left out.",
                                "Left-out notes are not graded, and playing one is neither a mistake nor credit. They are grey on the music, except some that are drawn in one chord with a kept note, which may stay black.",
                                "Finger numbers are the same unchecked draft.",
                                "These ticks are separate from the steps below and do not change the song's level, steps or reviews."]))
            ForEach(versions.steps) { step in
                NavigationLink {
                    PracticeView(app: app, song: song, easier: step)
                } label: {
                    EasierStepRow(number: step.number, title: step.title, done: done.contains(step.id),
                                  lines: [step.leftOutText, step.blackText, step.estimateText, step.note].compactMap { $0 })
                }
            }
            Button {
                if let first = song.steps.first?.id { withAnimation { proxy.scrollTo(first, anchor: .top) } }
            } label: {
                EasierStepRow(number: 3, title: "Full version", done: false,
                              lines: ["Every note, with the steps below.", "Level \(song.level)\(song.levelIsEstimated ? ", the app's estimate" : "")"])
            }
            .accessibilityHint("Scrolls to the steps of the full piece.")
        }
    }

    /// The song's skills that are not yet Secure on the Progress page. Each has a button that practises it in this piece
    /// (a spot of a few bars, the rhythm to tap, or the warm-up in the key) and its lesson below. Hidden when there are none.
    @ViewBuilder private var newInThisPiece: some View {
        let toLearn = app.pack.skillsToLearn(in: song, progress: app.progress)
        if drillsReady && !toLearn.isEmpty {
            Section {
                SongCardHeading(title: "New in this piece", systemImage: "sparkles", color: cardColor,
                                line: "Spots picked by the app, not a teacher",
                                info: SettingInfo(title: "New in this piece", lines: [
                                    "Skills you are still learning.",
                                    "Each button practises a spot of this piece, picked by the app, not by a teacher. Nothing is saved to the song."]))
                ForEach(toLearn) { item in skillRow(item) }
            }
            .id("new")
        }
    }

    /// One skill: its name and why this spot, then its practice button with its lesson beside it, or under it when they
    /// do not fit side by side. Buttons, not a row link, so each is its own tap target.
    private func skillRow(_ item: SkillToLearn) -> some View {
        let drill = drills[item.id]
        return VStack(alignment: .leading, spacing: 8) {
            skillWords(item, drill)
            SideBySideOrUnder(spacing: 14, lineSpacing: 4) { skillButtons(item, drill) }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private func skillButtons(_ item: SkillToLearn, _ drill: PieceDrill?) -> some View {
        if let drill { drillButton(drill, skill: item.skill.title) }
        HStack(spacing: 6) {
            Button { headerTarget = .lesson(item.lesson) } label: {
                Text("Lesson: \(item.lesson.title)").multilineTextAlignment(.leading)
                    .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityHint("Opens the lesson.")
            Text("· \(item.started ? "Learning" : "Not started")").foregroundStyle(Color.readableSecondary)
        }
        .font(.subheadline)
    }

    private func skillWords(_ item: SkillToLearn, _ drill: PieceDrill?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.skill.title).font(.headline)
            Text(drill?.reason ?? PieceDrills.noSpotText(item.id))
                .font(.subheadline).foregroundStyle(Color.readableSecondary)
        }
    }

    private func drillButton(_ drill: PieceDrill, skill: String) -> some View {
        let bars = PieceDrills.barsText(drill, in: song.score)
        let first = song.score.measures.first
        let (title, icon, spoken): (String, String, String) = {
            switch drill.kind {
            case .play(let hand):
                let who = hand == .both ? "both hands" : (hand == .right ? "right hand" : "left hand")
                return ("Play \(bars)", "play.fill", "Play \(bars), \(who)")
            case .tapRhythm: return ("Tap \(bars)", "hand.tap", "Tap the rhythm of \(bars)")
            case .warmUp:
                let key = Theory.keyName(fifths: first?.keyFifths ?? 0, minor: first?.minor ?? false)
                return ("Warm up in \(key)", "flame", "Warm up in \(key)")
            }
        }()
        return Button { headerTarget = .drill(drill) } label: {
            Label(title, systemImage: icon).font(.headline).frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel("\(skill): \(spoken)")
        .accessibilityHint(drill.reason)
    }

    /// Review T13: where the arrangement comes from and what a musician has checked, folded closed.
    /// A badge only with a sign-off. The label says when it is an unchecked draft, so that stays visible when folded.
    @ViewBuilder private var arrangementSection: some View {
        let draft = song.reviewState == .draft && song.origin == .bundled
        if song.provenance != nil || draft {
            let unchecked = draft || !(song.provenance?.isChecked ?? true)
            Section {
                DisclosureGroup {
                    if let p = song.provenance {
                        if p.isChecked, let who = p.signedOffBy {
                            Label("Checked against \(p.referenceEdition ?? "a printed edition") by \(who)\(p.signedOffOn.map { " on \($0)" } ?? "").", systemImage: "checkmark.seal.fill")
                        }
                        Text(p.melodySource)
                        ForEach(p.arrangementChanges, id: \.self) { Text($0).font(.subheadline) }
                        if !song.rights.isEmpty { Text(song.rights).font(.footnote).foregroundStyle(Color.readableSecondary) }
                        if !p.isChecked {
                            Text("Not yet checked by a musician: \(p.pendingChecks.map(SongsView.checkTitle).joined(separator: ", ")).")
                                .font(.footnote).foregroundStyle(Color.readableSecondary)
                        }
                    }
                    if draft {
                        Text(SongDetailView.draftNote(song)).font(.footnote).foregroundStyle(Color.readableSecondary)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("About this arrangement")
                        if unchecked {
                            Text("A draft, not yet checked by a musician.").font(.subheadline).foregroundStyle(Color.readableSecondary)
                        }
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
            }
        }
    }
}

/// One easier way into a song: its number, what is left out and the app's estimate, in words for VoiceOver too.
/// The first row of a section of the song page, so the section reads as a card like the header (UX plan 7.6): the
/// song's coloured square with a picture, the title, one short line, and an ⓘ with the explanation that used to sit
/// under the section in small grey type. Nothing of that text is dropped: it is all behind the ⓘ.
struct SongCardHeading: View {
    let title: String
    let systemImage: String
    let color: Color
    var line: String? = nil
    var info: SettingInfo? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            CardSymbol(systemName: systemImage, color: color, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let line {
                    Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let info { InfoButton(info: info) }
        }
        .padding(.vertical, 4)
        .listRowSeparator(.hidden, edges: .bottom)
    }
}

struct EasierStepRow: View {
    let number: Int
    let title: String
    let done: Bool
    let lines: [String]
    @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 30

    init(number: Int, title: String, done: Bool, lines: [String]) {
        self.number = number; self.title = title; self.done = done; self.lines = lines
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle")
                .font(.title3)
                .foregroundStyle(done ? Color.correct : Color.secondary)
                .frame(width: markWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(number)  \(title)").font(.body.weight(.semibold)).foregroundStyle(.primary)
                ForEach(lines, id: \.self) { Text($0).font(.subheadline).foregroundStyle(Color.readableSecondary) }
            }
            .padding(.vertical, 8)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(number). \(title)\(done ? ", done" : ""). \(lines.joined(separator: ". "))")
    }
}

/// One step on the song page, drawn as a point on a vertical path: a tick when done, an arrow on the next step.
/// Done and not done are said in words for VoiceOver, and the next step is also in bold, so colour is never the only sign.
struct StepPathRow: View {
    let step: LearningStep
    let done: Bool
    let isNext: Bool
    let isFirst: Bool
    let isLast: Bool
    @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 30

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : (isNext ? "arrow.right.circle.fill" : "circle"))
                .font(.title3)
                .foregroundStyle(done ? Color.correct : (isNext ? Color.accentColor : Color.secondary))
                .frame(width: markWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if isNext { Text("Next").font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor) }
                Text(step.title).font(.body.weight(isNext ? .bold : .regular))
                Text(step.detail).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .padding(.vertical, 12)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .background(alignment: .leading) {
            // The path: a line above and below the mark, joining the rows.
            VStack(spacing: 0) {
                Rectangle().fill(isFirst ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 2)
                Color.clear.frame(height: markWidth + 4)
                Rectangle().fill(isLast ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 2)
            }
            .frame(width: markWidth)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(done ? "Done" : "Not done")\(isNext ? ", next step" : ""). \(step.title). \(step.detail)")
    }
}

/// A folded phrase on the song page's path: one row for its steps, with how many are done. A tap shows them.
struct FoldedPhraseRow: View {
    let summary: String
    let allDone: Bool
    let isLast: Bool
    @ScaledMetric(relativeTo: .title3) private var markWidth: CGFloat = 30

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: allDone ? "checkmark.circle.fill" : "circle.dashed")
                .font(.title3)
                .foregroundStyle(allDone ? Color.correct : Color.secondary)
                .frame(width: markWidth)
                .accessibilityHidden(true)
            Text(summary).font(.body.weight(.medium)).foregroundStyle(.primary)
                .padding(.vertical, 12)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Color.readableSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .background(alignment: .leading) {
            VStack(spacing: 0) {
                Rectangle().fill(Color.secondary.opacity(0.35)).frame(width: 2)
                Color.clear.frame(height: markWidth + 4)
                Rectangle().fill(isLast ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 2)
            }
            .frame(width: markWidth)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityHint("Shows the steps of this phrase.")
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
                    if !song.composer.isEmpty { Text(song.composer).foregroundStyle(Color.readableSecondary) }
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
                            .font(.footnote).foregroundStyle(Color.readableSecondary)
                    }
                } header: { Text("Before you add it") }
            }
            .paperPage()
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

/// Its children side by side, centred on one line; a child that would not fit beside the one before goes under it, no
/// wider than the row (a long lesson name wraps). ViewThatFits kept "New in this piece" side by side at one-third
/// width with every label squeezed onto two lines (screenshot 34e of f55487a); this decides from each child's width
/// when offered the whole row.
struct SideBySideOrUnder: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat?) -> (frames: [CGRect], size: CGSize) {
        // Measured at the row's width, never with no width: a bordered button in a list row asked for its size with
        // no width answers tall, thin and without its words (screenshots 34d, 34e and 03 of 9e193e7 and 5634755).
        let limit = width ?? 1000
        var lines: [[(index: Int, size: CGSize)]] = []
        var used: CGFloat = 0
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(ProposedViewSize(width: limit, height: nil))
            size.width = min(size.width, limit)
            if let last = lines.indices.last, !lines[last].isEmpty, used + spacing + size.width <= limit {
                lines[last].append((index, size))
                used += spacing + size.width
            } else {
                lines.append([(index, size)])
                used = size.width
            }
        }
        var frames = Array(repeating: CGRect.zero, count: subviews.count)
        var y: CGFloat = 0, widest: CGFloat = 0
        for (n, line) in lines.enumerated() {
            let height = line.map(\.size.height).max() ?? 0
            var x: CGFloat = 0
            for item in line {
                frames[item.index] = CGRect(x: x, y: y + (height - item.size.height) / 2,
                                            width: item.size.width, height: item.size.height)
                x += item.size.width + spacing
            }
            widest = max(widest, x - spacing)
            y += height + (n < lines.count - 1 ? lineSpacing : 0)
        }
        return (frames, CGSize(width: widest, height: y))
    }
}
