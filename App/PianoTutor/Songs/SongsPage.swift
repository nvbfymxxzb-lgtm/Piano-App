import SwiftUI
import UniformTypeIdentifiers
import PianoCore

/// The Songs page (UX plan 8.3, design A, "Shelves", in `docs/design/songs-page/`): today's lesson, the songs under
/// way, a few good next pieces, and one shelf for each kind of music. What goes where is decided in `SongShelves`.
///
/// This view observes `AppModel` and stays in the navigation stack under the practice screen, so `body` stays light:
/// a few passes over the library and one Today choice per update. The tiles take plain values and compare them
/// (`SongTile`), so an update redraws only the songs that changed, and covers are pictures kept once drawn
/// (`CoverPictures`), so scrolling draws none again.
struct SongsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The page's width, for its layouts. Measured behind the page: this page is never on screen during a run, and the
    /// width changes only when the iPad turns or the window is resized. Until it is measured it is an iPad's upright:
    /// nothing waits for it, because a page that draws nothing until it is measured has no width to measure.
    @State private var pageWidth: CGFloat = 820
    @State private var showImporter = false
    @State private var skillFilter: String?
    /// A kind of music, or the learner's own songs.
    @State private var kindFilter: SongListPage?
    /// Today's sight-reading piece, made once per day, level and "Another" count (not in `body`).
    @State private var sight: SightReading.Piece?
    @State private var sightVariant = 0
    @State private var searchText = ""
    /// Every review that is due, not only the first two.
    @State private var showAllReviews = false
    @State private var selectedLesson: TodayLesson?
    @State private var activeContinuation: SessionPlan.Item?
    @State private var todayTarget: TodayTarget?
    /// The lessons of the songs with a way straight on: today's, and the two on the music stand. Until they are worked out
    /// (off the main thread, once) the words name the song's next step, as they do for a song without lessons.
    @State private var leads: [String: LeadPlan] = [:]
    @State private var pendingDelete: SongEntry?
    @State private var importPreview: PendingImport?
    /// "A song from its chords", open over this page, and the song to open once it closes.
    @State private var making: MakingChords?
    @State private var madeSong: String?

    struct MakingChords: Identifiable { let id: String }
    /// Opened by a launch option for a screenshot only (`openForScreenshot`).
    @State private var screenshotList: SongListPage?
    /// The song the welcome's "I'm new to the piano" asked for (UX plan 8.5): opened once, then cleared.
    @AppStorage(WelcomeStart.songKey) private var welcomeSong = ""

    /// Where today's buttons and lines lead.
    enum TodayTarget: Hashable {
        case practice(songId: String, step: LearningStep?)
        /// The song's lesson, where its next step would come (docs/THE-APP-LEADS.md). A song without lessons opens the step.
        case lead(songId: String, step: LearningStep?)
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

    private var isFiltering: Bool { !query.isEmpty || skillFilter != nil || kindFilter != nil }

    /// The library after the filters and the search, in library order.
    private func shownSongs(query: String) -> [SongEntry] {
        var list = kindFilter.map { $0.songs(in: app) } ?? app.songs
        if let skillFilter { list = list.filter { $0.skillIds.contains(skillFilter) } }
        if !query.isEmpty {
            list = list.filter { $0.title.localizedStandardContains(query) || $0.composer.localizedStandardContains(query) }
        }
        return list
    }

    // The three widths the design was drawn for: a window a third of the screen, an iPad upright, one held sideways.
    private var narrow: Bool { pageWidth < 600 }
    private var sideways: Bool { pageWidth >= 1100 && !typeSize.isAccessibilitySize }
    /// The today card with the cover beside the words and the week in its corner; otherwise the cover sits beside the
    /// title and the week goes under the buttons.
    private var wideToday: Bool { pageWidth >= 700 && !typeSize.isAccessibilitySize }
    private var margin: CGFloat { narrow ? Space.l : Space.xl }

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    // A search or a filter replaces the page with a plain list of what matches.
                    VStack(alignment: .leading, spacing: Space.xl) {
                        if isFiltering { matches } else { home }
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, Space.s)
                    .padding(.bottom, Space.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onAppear { openForScreenshot(reader) }
                }
                // Exactly the width offered, whatever is in it: a scroll view is otherwise as wide as its content, and
                // the width is measured behind it.
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            }
            .background(Color.paper)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { pageWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in pageWidth = width }
                }
            }
            // In a narrow window the bar has no room for the field, so it takes a line of its own and stays in sight.
            .searchable(text: $searchText, placement: narrow ? .navigationBarDrawer(displayMode: .always) : .automatic,
                        prompt: "Title or composer")
            .onAppear { openWelcomeSong(welcomeSong) }
            .onChange(of: welcomeSong) { _, id in openWelcomeSong(id) }
            .task(id: sightKey) {
                let parts = sightKey.split(separator: "|").map(String.init)
                guard parts.count == 3, let level = Int(parts[1]), let variant = Int(parts[2]) else { return }
                sight = await Task.detached(priority: .utility) { SightReading.piece(day: parts[0], level: level, variant: variant) }.value
            }
            .navigationTitle("Songs")
            .navigationDestination(for: String.self) { id in
                if let song = app.song(id) { SongDetailView(song: song) } else { Text("This song is no longer in the library.") }
            }
            .navigationDestination(for: SongListPage.self) { page in SongListView(page: page) }
            .navigationDestination(item: $screenshotList) { page in SongListView(page: page) }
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
                case .lead(let songId, let step):
                    if let song = app.song(songId) { LeadDoor(song: song, step: step) }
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
            .fullScreenCover(item: $selectedLesson) { SessionPlanView(today: $0) }
            .fullScreenCover(item: $making, onDismiss: {
                if let id = madeSong { madeSong = nil; todayTarget = .song(id) }
            }) { song in
                ChordMakerView(app: app, id: song.id, back: "Songs") { madeSong = $0 }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { ConnectionBadge() }
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    addMenu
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
            .deletesOwnSong($pendingDelete)
        }
    }

    /// Opens the song the welcome asked for, once.
    private func openWelcomeSong(_ id: String) {
        guard !id.isEmpty else { return }
        welcomeSong = ""
        if app.song(id) != nil { todayTarget = .song(id) }
    }

    /// The cloud build's screenshots of what is under the first screen: `-uiSongsShelf <classical|rock|jazz|folk>` scrolls
    /// to a shelf, `-uiSongsList <the same>` opens its "See all", `-uiSongsSearch <words>` searches.
    private func openForScreenshot(_ reader: ScrollViewProxy) {
        let args = ProcessInfo.processInfo.arguments
        func value(_ name: String) -> String? { args.firstIndex(of: name).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } }
        if let words = value("-uiSongsSearch"), searchText.isEmpty { searchText = words }
        if let kind = value("-uiSongsList").flatMap(SongStyle.init(rawValue:)), screenshotList == nil { screenshotList = .kind(kind) }
        if let shelf = value("-uiSongsShelf") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { reader.scrollTo(shelf, anchor: .top) }
        }
    }

    // MARK: Add

    /// A song from its chords, a music file, or a song begun and not finished.
    private var addMenu: some View {
        Menu {
            Button { making = MakingChords(id: ChordSong.newId()) } label: {
                Text("From its chords")
                Text("Type or paste them. The app makes the part.")
                Image(systemName: "square.and.pencil")
            }
            Button { showImporter = true } label: {
                Text("From a music file")
                Text("MusicXML, from Files.")
                Image(systemName: "doc")
            }
            let unfinished = app.progress.unfinishedChordSongs.prefix(5)
            if !unfinished.isEmpty {
                Section("Not finished") {
                    ForEach(unfinished) { song in
                        Button("Carry on: \(song.title)", systemImage: "arrow.uturn.forward") { making = MakingChords(id: song.id) }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                // In a narrow window the picture alone, so the bar keeps room for the page's name.
                if !narrow { Text("Add") }
            }
        }
        .accessibilityLabel("Add a song")
        .accessibilityHint("From its chords, or from a music file.")
    }

    // MARK: Filter

    /// Kind of music and skill, each with a tick at the one chosen; together they narrow the list further.
    private var filterMenu: some View {
        Menu {
            if skillFilter != nil || kindFilter != nil {
                Button("Show all songs", systemImage: "xmark.circle") { clearFilters() }
            }
            Picker("Kind of music", selection: $kindFilter) {
                Text("Every kind").tag(SongListPage?.none)
                ForEach(SongListPage.kinds(in: app), id: \.self) { page in Text(page.title).tag(Optional(page)) }
            }
            .pickerStyle(.inline)
            Picker("Skill", selection: $skillFilter) {
                Text("Every skill").tag(String?.none)
                ForEach(app.pack.skills.filter { skill in app.songs.contains { $0.skillIds.contains(skill.id) } }) { skill in
                    Text(skill.title).tag(Optional(skill.id))
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: skillFilter == nil && kindFilter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                Text(skillFilter == nil && kindFilter == nil ? "Filter" : "Filtered")
            }
        }
        .accessibilityLabel(filterNames.isEmpty ? "Filter songs" : "Filtered by \(filterNames.joined(separator: " and "))")
    }

    private var filterNames: [String] {
        [kindFilter?.title, skillFilter.flatMap { app.pack.skill($0)?.title }].compactMap { $0 }
    }

    private func clearFilters() { skillFilter = nil; kindFilter = nil }

    /// The songs that match the search and the filters, or a line saying none does with a way back.
    @ViewBuilder private var matches: some View {
        let query = self.query
        let shown = shownSongs(query: query)
        let within = filterNames.isEmpty ? "" : " in \(filterNames.joined(separator: " and "))"
        if shown.isEmpty {
            VStack(alignment: .leading, spacing: Space.m) {
                Text(query.isEmpty ? "No songs\(within)." : "No songs match \u{201C}\(query)\u{201D}\(within).")
                if !filterNames.isEmpty {
                    Button("Show all songs") { clearFilters() }.buttonStyle(.bordered)
                }
            }
            .pageCard()
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                SectionHeading(shown.count == 1 ? "1 song" : "\(shown.count) songs",
                               line: filterNames.isEmpty ? nil : filterNames.joined(separator: ", "))
                SongRows(songs: shown, columns: narrow || typeSize.isAccessibilitySize ? 1 : 2, delete: { pendingDelete = $0 })
            }
        }
    }

    // MARK: The page

    @ViewBuilder private var home: some View {
        let choice = TodayChoice.make(songs: app.songs, progress: app.progress, lesson: { app.pack.lesson($0) })
        let daily = app.todayLesson(choice)
        let todaysSong = daily?.id ?? choice?.songId
        let underway = SongShelves.underway(songs: app.songs, progress: app.progress, excluding: todaysSong)
        let finished = SongShelves.finished(songs: app.songs, progress: app.progress).count
        let hasStand = !underway.isEmpty || finished > 0
        let layout = sideways && hasStand ? AnyLayout(HStackLayout(alignment: .top, spacing: 26))
                                          : AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xl))
        layout {
            VStack(alignment: .leading, spacing: Space.s) {
                todayCard(choice, daily: daily).songsProbe { $0.todayCard = $1 }
                    .task(id: "\(([todaysSong].compactMap { $0 } + underway.prefix(2).map(\.id)).joined(separator: " ")) \(app.progress.settings.handSize.rawValue)") {
                        for song in [todaysSong.flatMap(app.song)].compactMap({ $0 }) + underway.prefix(2) {
                            guard let plan = await LeadPlans.plan(for: song, handSize: app.progress.settings.handSize), !Task.isCancelled else { continue }
                            leads[song.id] = plan
                        }
                    }
                todayLines(choice, daily: daily)
            }
            if hasStand {
                musicStand(underway, finished: finished)
                    .frame(width: sideways ? 350 : nil)
            }
        }
        if let next = SongShelves.suggestions(songs: app.songs, progress: app.progress, excluding: todaysSong) {
            nextPieces(next)
        }
        ForEach(SongShelves.shelves(songs: app.songs, level: SongShelves.level(songs: app.songs, progress: app.progress))) { shelf in
            shelfSection(shelf).id(shelf.id)
        }
        VStack(alignment: .leading, spacing: Space.xs) {
            NavigationLink(value: SongListPage.all) { MoreLabel("All \(app.songs.count) songs, level by level") }
                .buttonStyle(.plain)
            Text("Levels are the app\u{2019}s own estimate, not a teacher\u{2019}s.")
                .font(.footnote).foregroundStyle(Color.readableSecondary)
        }
    }

    // MARK: Sight-reading

    private var today: String { PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent) }
    /// What today's piece depends on: the day, the reading level and how many times "Another" was pressed.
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

    // MARK: Today

    /// Today on the brand's blue: the song's cover, its title in the serif, what to play and why, the lesson's button and
    /// one to go straight on with the song, and the last seven days in gold.
    private func todayCard(_ choice: TodayChoice?, daily: TodayLesson?) -> some View {
        let song = daily.flatMap { app.song($0.id) } ?? choice?.songId.flatMap(app.song)
        let wide = wideToday
        return HStack(alignment: .top, spacing: Space.l + 4) {
            if wide { todayPicture(choice, song: song, size: 112) }
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                    Text(daily == nil ? todayEyebrow(choice) : "Today\u{2019}s lesson")
                        .font(.caption.weight(.bold)).tracking(1.2).textCase(.uppercase)
                        .foregroundStyle(Color.white.opacity(0.85))
                    if wide {
                        Spacer(minLength: 0)
                        weekDots
                    }
                }
                HStack(alignment: .center, spacing: Space.m) {
                    if !wide { todayPicture(choice, song: song, size: 56) }
                    Text(todayTitle(choice, song: song))
                        .font(.serifTitle(.title))
                        .foregroundStyle(Color.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                if let daily { lessonWords(daily) } else { todayWords(choice) }
                todayButtons(choice, daily: daily)
                if !wide { weekDots.padding(.top, Space.xs) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Space.l + 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color.brand, Color.brandDeep], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
    }

    private func lessonWords(_ daily: TodayLesson) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(daily.passage).font(.headline)
            Text(daily.reason).font(.subheadline).foregroundStyle(Color.white.opacity(0.9))
            if let review = daily.passageReviewSummary {
                Label(review, systemImage: "arrow.clockwise").font(.subheadline).padding(.top, 2)
            }
        }
        .foregroundStyle(Color.white)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The lesson and, for a song already started, straight on with it; with no lesson, the choice's own button.
    @ViewBuilder private func todayButtons(_ choice: TodayChoice?, daily: TodayLesson?) -> some View {
        SideBySideOrUnder(spacing: Space.s + 2, lineSpacing: Space.s + 2) {
            if let daily {
                Button { selectedLesson = daily } label: { Label("Open lesson \u{00B7} 10 min", systemImage: "play.fill") }
                    .buttonStyle(OnBrandButtonStyle())
                    .accessibilityHint("Choose 5, 10 or 20 minutes, or change the song.")
                if let carry = SongShelves.carryOn(choice: choice, lesson: daily) {
                    Button {
                        if let item = carry.continuation { activeContinuation = item }
                        else { todayTarget = .lead(songId: carry.songId, step: carry.step) }
                    } label: {
                        Text(carryLabel(carry))
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(OutlineOnBrandButtonStyle())
                    .accessibilityHint("Goes straight on with the song, without the 10 minutes.")
                }
            } else if let choice {
                Button { open(choice) } label: {
                    Label(choice.title, systemImage: SongsView.icon(choice.kind)).multilineTextAlignment(.leading)
                }
                .buttonStyle(OnBrandButtonStyle())
                .accessibilityHint(SongsView.hint(choice))
            }
        }
        .padding(.top, Space.xs)
    }

    /// The song's cover with a light edge on the blue; a book for a lesson to start with.
    @ViewBuilder private func todayPicture(_ choice: TodayChoice?, song: SongEntry?, size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        if let song {
            SongCover(song: song, size: size)
                .overlay(shape.stroke(Color.white.opacity(0.35), lineWidth: 2))
                .accessibilityHidden(true)
        } else {
            Image(systemName: choice == nil ? "checkmark.seal.fill" : "book.fill")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: size, height: size)
                .background(Color.white.opacity(0.16), in: shape)
                .accessibilityHidden(true)
        }
    }

    /// The small line over the title: what kind of practice today's is.
    private func todayEyebrow(_ choice: TodayChoice?) -> String {
        guard let choice else { return "Today" }
        switch choice.kind {
        case .review: return "Today · A review"
        case .continuePractice: return "Today · Carry on"
        case .startHere: return "Today · Start here"
        case .nextStep:
            let started = choice.songId.map { !app.songProgress($0).completedSteps.isEmpty } ?? false
            return !started ? "Today · A new piece" : choice.songId.flatMap(offer) != nil ? "Today · Your next lesson" : "Today · Your next step"
        }
    }

    /// The song's or the lesson's name, large.
    private func todayTitle(_ choice: TodayChoice?, song: SongEntry?) -> String {
        if let song { return song.title }
        if let id = choice?.lessonId, let lesson = app.pack.lesson(id) { return lesson.title }
        return choice?.title ?? "All caught up"
    }

    /// What the song's lesson would be; nil until it is worked out, and where there is none.
    private func offer(_ songId: String) -> LeadOffer? { leads[songId].flatMap { app.leadOffer($0) } }

    /// "Just carry on: lesson 2: bars 5–8" would have two colons.
    private func carryLabel(_ carry: SongShelves.CarryOn) -> String {
        guard carry.continuation == nil, let short = offer(carry.songId)?.short else { return carry.label }
        let small = short.prefix(1).lowercased() + String(short.dropFirst())
        return "Just carry on: \(small.replacingOccurrences(of: ": ", with: ", "))".barsTogether
    }

    private func whatComes(_ choice: TodayChoice) -> String {
        switch choice.kind {
        case .continuePractice: return choice.step?.title ?? choice.detail
        case .nextStep: return choice.songId.flatMap { offer($0) }?.short.barsTogether ?? choice.detail
        default: return choice.detail
        }
    }

    /// What to play, then why it is today's choice.
    @ViewBuilder private func todayWords(_ choice: TodayChoice?) -> some View {
        if let choice {
            // The song's name is the title above, so a continued plan says only its step.
            // The next step is a lesson now, and says which: "Lesson 2: bars 5–8".
            Text(whatComes(choice))
                .font(.body.weight(.medium))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
            Text(choice.reason)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text("Nothing is due today. Play any piece you like from the songs below.")
                .font(.body)
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The last seven days in gold, oldest first: filled for a day with practice, an outline for a day without. Shape as
    /// well as colour, and VoiceOver reads the count. Same rule as the Progress calendar.
    private var weekDots: some View {
        let week = ProgressCharts.thisWeek(app.progress, calendar: .autoupdatingCurrent, now: Date())
        let count = week.filter { $0.practised }.count
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs + 2))
                                                  : AnyLayout(HStackLayout(spacing: Space.s + 2))
        return layout {
            Text("Practised \(count) of the last 7 days")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.88))
            HStack(spacing: 5) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, entry in
                    Circle()
                        .fill(entry.practised ? Color.gold : Color.clear)
                        .overlay(Circle().stroke(entry.practised ? Color.gold : Color.white.opacity(0.6), lineWidth: 1.5))
                        .frame(width: 12, height: 12)
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "This week: practised on 1 of the last 7 days" : "This week: practised on \(count) of the last 7 days")
    }

    // MARK: The lines under today's card

    private enum TodayLine: Hashable {
        case review(String)
        case moreReviews(Int)
        case startHere(TodayChoice.StartHere)
        case sight
    }

    /// Slim lines: a review today's lesson does not already include, the lesson "Where to start" suggests, and
    /// today's sight-reading. Two to a row where there is room.
    private func todayLines(_ choice: TodayChoice?, daily: TodayLesson?) -> some View {
        let due = SongShelves.reviews(choice: choice, lesson: daily).filter { app.song($0) != nil }
        let shownDue = showAllReviews || due.count <= 3 ? due : Array(due.prefix(2))
        var lines = shownDue.map(TodayLine.review)
        if shownDue.count < due.count { lines.append(.moreReviews(due.count - shownDue.count)) }
        if let start = SongShelves.startHere(choice: choice, lesson: daily) { lines.append(.startHere(start)) }
        lines.append(.sight)
        let perRow = wideToday ? 2 : 1
        let rows = stride(from: 0, to: lines.count, by: perRow).map { Array(lines[$0..<min($0 + perRow, lines.count)]) }
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Hairline() }
                HStack(spacing: Space.m) {
                    ForEach(Array(row.enumerated()), id: \.element) { place, line in
                        if place > 0 { Hairline(vertical: true) }
                        todayLine(line).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func todayLine(_ line: TodayLine) -> some View {
        switch line {
        case .review(let id):
            if let song = app.song(id) {
                Button { todayTarget = .practice(songId: id, step: song.steps.first { $0.kind == .wholeFull }) } label: {
                    LineLabel(icon: "arrow.clockwise", title: "Review \(song.title)", line: "Due today. Once through, full speed.", chevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the practice screen.")
            }
        case .moreReviews(let count):
            Button { showAllReviews = true } label: {
                LineLabel(icon: "arrow.clockwise", title: "\(count) more reviews due", line: "Show them all.", chevron: true)
            }
            .buttonStyle(.plain)
        case .startHere(let start):
            Button { todayTarget = .lesson(start.lessonId) } label: {
                LineLabel(icon: "book", title: "Start here: \(start.title)", line: start.reason, chevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the lesson your answers on Where to start suggest. Every song and lesson stays open if you would rather choose.")
        case .sight:
            sightLine
        }
    }

    /// Today's sight-reading: the line plays it, "Another" makes a different one. The line keeps its place while the
    /// piece is being made, so nothing under it moves.
    private var sightLine: some View {
        let done = app.progress.sightReadingDays.contains(today)
        let words = sight.map { "\($0.keyName), \($0.time) time, made for your level." } ?? "Made for your level."
        return HStack(spacing: Space.s) {
            Button { todayTarget = .sightReading } label: {
                LineLabel(icon: done ? "checkmark.circle.fill" : "eye", iconColor: done ? Color.correct : Color.brand,
                          title: done ? "Sight-reading done today" : "Sight-read 8 new bars", line: words, chevron: false)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens a short new piece to play once at sight. Nothing is saved but a tick for the day.")
            Button { sightVariant += 1 } label: {
                Label("Another", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Another sight-reading piece")
            .accessibilityHint("Makes a different eight-bar piece for today.")
        }
        .disabled(sight == nil)
    }

    // MARK: On your music stand

    /// The two songs under way most recently practised, today's left out, with the way to the rest and to the finished.
    private func musicStand(_ songs: [SongEntry], finished: Int) -> some View {
        let columns = sideways || narrow || typeSize.isAccessibilitySize ? 1 : 2
        return VStack(alignment: .leading, spacing: Space.m) {
            SectionHeading("On your music stand", link: finished > 0 ? ("\(finished) finished", .finished) : nil)
            if songs.isEmpty {
                Text("Nothing else is under way. The pieces below are ready when you are.")
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
            } else {
                Grid(horizontalSpacing: Space.m + 2, verticalSpacing: Space.m + 2) {
                    let shown = Array(songs.prefix(2))
                    if columns == 2 {
                        GridRow {
                            ForEach(shown) { standCard($0, columns: columns) }
                            // One song keeps half the row, as two would.
                            if shown.count == 1 { Color.clear.frame(height: 1) }
                        }
                    } else {
                        ForEach(shown) { song in GridRow { standCard(song, columns: columns) } }
                    }
                }
                if songs.count > 2 {
                    NavigationLink(value: SongListPage.underway) { MoreLabel("\(songs.count - 2) more under way") }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    /// A song under way: the card opens its page, the round button its lesson.
    private func standCard(_ song: SongEntry, columns: Int) -> some View {
        let progress = app.songProgress(song.id)
        let far = progress.far(in: song)
        let next = progress.nextStep(in: song)
        // "Lesson 2: bars 5–8", or the next step while that is worked out.
        let comes = offer(song.id)?.short.barsTogether ?? next.map { "Next: \(SongShelves.spoken($0))" }
        let shape = RoundedRectangle(cornerRadius: Corner.card, style: .continuous)
        return HStack(spacing: Space.m) {
            NavigationLink(value: song.id) {
                HStack(spacing: Space.m) {
                    SongCover(song: song, size: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(song.title).font(.songTitle(.headline)).foregroundStyle(Color.ink)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        if let comes {
                            Text(comes).font(.footnote).foregroundStyle(Color.readableSecondary)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        }
                        ThinProgressBar(fraction: far.fraction, color: Color.brand)
                            .padding(.top, 3)
                    }
                    .multilineTextAlignment(.leading)
                }
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(SongState(far: far).spoken(song)) \(comes.map { "\($0)." } ?? "")")
            }
            .buttonStyle(.plain)
            .ownSongMenu(song) { pendingDelete = $0 }
            Button { todayTarget = .lead(songId: song.id, step: next) } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.brand)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.brand.opacity(0.15)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Continue \(song.title)")
            .accessibilityHint("Opens the practice screen.")
        }
        .padding(Space.m)
        // As tall as the card beside it, never taller: sideways, one song must not fill the height of today's card.
        .frame(maxWidth: .infinity, maxHeight: columns == 2 ? .infinity : nil, alignment: .leading)
        .background(Color(.systemBackground), in: shape)
        .overlay(shape.stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }

    // MARK: Good next pieces and the shelves

    private func nextPieces(_ next: SongShelves.Suggestions) -> some View {
        let columns = typeSize.isAccessibilitySize ? (narrow ? 1 : 2) : (narrow ? 2 : 4)
        return VStack(alignment: .leading, spacing: Space.m) {
            SectionHeading(next.title, line: next.line)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.m + 2, alignment: .top), count: columns),
                      alignment: .leading, spacing: Space.l) {
                ForEach(next.songIds.compactMap(app.song)) { song in
                    let bars = song.score.measures.count
                    NavigationLink(value: song.id) {
                        VStack(alignment: .leading, spacing: 3) {
                            WideSongCover(song: song, height: narrow ? 92 : (sideways ? 116 : 108))
                                .padding(.bottom, Space.xs + 2)
                            Text(song.title).font(.songTitle(.headline)).foregroundStyle(Color.ink)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            Text("\(SongStyleLook(song).name) \u{00B7} \(bars) bars").font(.footnote).foregroundStyle(Color.readableSecondary)
                        }
                        .multilineTextAlignment(.leading)
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(SongState(song, app).spoken(song)) \(bars) bars.")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// One kind of music: its songs easiest first on a shelf to swipe, opened at the learner's level. At the
    /// accessibility text sizes, a few plain rows from that level instead.
    private func shelfSection(_ shelf: SongShelves.Shelf) -> some View {
        let page = shelf.kind.map(SongListPage.kind) ?? .own
        return VStack(alignment: .leading, spacing: Space.s) {
            SectionHeading(shelf.title, link: ("See all \(shelf.songs.count)", page))
            if typeSize.isAccessibilitySize {
                let start = shelf.songs.firstIndex { $0.id == shelf.openAt } ?? 0
                SongRows(songs: Array(shelf.songs[min(start, max(0, shelf.songs.count - 4))...].prefix(4)), columns: 1,
                         delete: { pendingDelete = $0 })
            } else {
                ShelfRow(shelf: shelf, states: shelf.songs.map { SongState($0, app) }, narrow: narrow, margin: margin,
                         delete: { pendingDelete = $0 })
            }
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
            if let step = today.step { todayTarget = .lead(songId: id, step: step) } else { todayTarget = .song(id) }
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

// MARK: - The songs behind "See all"

/// A list of songs of one sort, opened from a heading's link.
enum SongListPage: Hashable {
    case kind(SongStyle), own, all, underway, finished

    var title: String {
        switch self {
        case .kind(let style): return style.title
        case .own: return SongShelves.ownTitle
        case .all: return "All songs"
        case .underway: return "Under way"
        case .finished: return "Finished"
        }
    }

    /// The kinds that have songs, in the shelves' order, then the learner's own songs.
    static func kinds(in app: AppModel) -> [SongListPage] {
        SongShelves.shelves(songs: app.songs, level: 1).map { $0.kind.map(SongListPage.kind) ?? .own }
    }

    /// Library order (easiest first), or the most recently practised first for songs under way and finished.
    func songs(in app: AppModel) -> [SongEntry] {
        switch self {
        case .kind(let style): return app.songs.filter { $0.style == style }
        case .own: return app.songs.filter { $0.origin.isOwn }
        case .all: return app.songs
        case .underway: return SongShelves.underway(songs: app.songs, progress: app.progress)
        case .finished: return SongShelves.finished(songs: app.songs, progress: app.progress)
        }
    }
}

/// Every song of a kind (or all of them) as rows under level headings, with chips to change the kind and a choice of
/// order; or the songs under way or finished, the latest first.
struct SongListView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page: SongListPage
    @State private var order = Order.level
    @State private var pageWidth: CGFloat = 820
    @State private var pendingDelete: SongEntry?

    enum Order: String, CaseIterable {
        case level = "Easiest first", title = "Title", composer = "Composer"
    }

    init(page: SongListPage) { _page = State(initialValue: page) }

    private var browsing: Bool { page != .underway && page != .finished }
    private var columns: Int { pageWidth < 600 || typeSize.isAccessibilitySize ? 1 : 2 }

    var body: some View {
        let songs = page.songs(in: app)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                if browsing { chips }
                if songs.isEmpty {
                    Text(page == .own ? "No songs of your own yet. Add, on the Songs page, makes one from its chords or opens a music file." : "No songs here yet.")
                        .foregroundStyle(Color.readableSecondary)
                } else if browsing && order == .level {
                    let byLevel = Dictionary(grouping: songs, by: \.level)
                    ForEach(byLevel.keys.sorted(), id: \.self) { level in
                        VStack(alignment: .leading, spacing: Space.m) {
                            SectionHeading("Level \(level)", line: SongsView.levelName(level))
                            rows(byLevel[level] ?? [])
                        }
                    }
                    Text("Within a level, by how hard the app finds the notes: its own estimate, not a teacher\u{2019}s.")
                        .font(.footnote).foregroundStyle(Color.readableSecondary)
                } else {
                    rows(sorted(songs))
                }
            }
            .padding(.horizontal, pageWidth < 600 ? Space.l : Space.xl)
            .padding(.vertical, Space.s)
            .padding(.bottom, Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .background(Color.paper)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { pageWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, width in pageWidth = width }
            }
        }
        .navigationTitle(page.title)
        .toolbar {
            if browsing {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Order", selection: $order) {
                            ForEach(Order.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.arrow.down")
                            Text("Sort: \(order.rawValue.lowercased())")
                        }
                    }
                    .accessibilityLabel("Sort songs. Now \(order.rawValue.lowercased())")
                }
            }
        }
        .deletesOwnSong($pendingDelete)
    }

    private func rows(_ songs: [SongEntry]) -> some View {
        SongRows(songs: songs, columns: columns, delete: { pendingDelete = $0 })
    }

    private func sorted(_ songs: [SongEntry]) -> [SongEntry] {
        guard browsing else { return songs }
        // A title is looked up without its "The"; songs by one composer stay easiest first.
        func key(_ song: SongEntry) -> String { song.title.hasPrefix("The ") ? String(song.title.dropFirst(4)) : song.title }
        switch order {
        case .level: return songs
        case .title: return songs.sorted { key($0).localizedStandardCompare(key($1)) == .orderedAscending }
        case .composer:
            return songs.enumerated().sorted { a, b in
                let c = a.element.composer.localizedStandardCompare(b.element.composer)
                return c == .orderedSame ? a.offset < b.offset : c == .orderedAscending
            }.map(\.element)
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(SongListPage.kinds(in: app) + [.all], id: \.self) { kind in
                    chip(kind == .all ? "All \(app.songs.count)" : kind.title, selected: kind == page) { page = kind }
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityLabel("Kind of music")
    }

    /// White with a faint edge, or the brand's blue when chosen.
    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .medium))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Capsule().fill(selected ? Color.brand : Color(.systemBackground)))
                .overlay(Capsule().stroke(Color.primary.opacity(selected ? 0 : 0.12), lineWidth: 1))
                .foregroundStyle(selected ? Color.white : Color.ink)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - A song on a shelf, in a row

/// How far a song has got. Nothing is shown for a song not yet started; VoiceOver says it in words.
struct SongState: Equatable {
    let far: StepsFar

    init(far: StepsFar) { self.far = far }

    init(_ song: SongEntry, _ app: AppModel) { self.init(far: app.songProgress(song.id).far(in: song)) }

    var finished: Bool { far.isFinished }

    /// One sentence for VoiceOver: the title, composer, level, kind and steps.
    func spoken(_ song: SongEntry) -> String {
        let steps = finished ? "Finished" : (far.done == 0 ? "Not started" : far.line)
        let by = song.composer.isEmpty ? "" : ", \(song.composer)"
        return "\(song.title)\(by). Level \(song.level), \(SongStyleLook(song).name). \(steps)."
    }
}

/// "Finished" with a tick, a short bar with "5 of 23", or nothing.
private struct SongStateMark: View {
    let state: SongState

    var body: some View {
        if state.finished {
            Label("Finished", systemImage: "checkmark")
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.semibold)).foregroundStyle(Color.correct)
                .lineLimit(1).fixedSize()
        } else if state.far.done > 0 {
            HStack(spacing: 7) {
                ThinProgressBar(fraction: state.far.fraction, color: Color.brand).frame(width: 40)
                Text("\(state.far.settled) of \(state.far.total)").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Color.brand)
            }
            .lineLimit(1).fixedSize()
        }
    }
}

/// One kind's songs side by side, easiest first, to swipe. It opens at the learner's level, once: coming back from a
/// song leaves the shelf where it was. Lazy, so only the tiles in sight are made, and all of one height, which a lazy
/// row needs.
private struct ShelfRow: View {
    let shelf: SongShelves.Shelf
    let states: [SongState]
    let narrow: Bool
    /// The page's margin: the shelf runs to the screen's edge, its first song in line with the page.
    let margin: CGFloat
    let delete: (SongEntry) -> Void
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 132
    @State private var opened = false

    var body: some View {
        let width = min(tileWidth, 190) * (narrow ? 0.85 : 1)
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(Array(shelf.songs.enumerated()), id: \.element.id) { index, song in
                        NavigationLink(value: song.id) {
                            SongTile(song: song, state: states[index], showsLevel: shelf.startsLevel(at: index), width: width.rounded())
                                .equatable()
                                .songsProbe { $0.tiles[song.id] = $1 }
                                .songsProbe(in: "shelf") { if song.id == shelf.openAt, index > 0 { $0.opened[shelf.id] = $1.minX } }
                        }
                        .buttonStyle(.plain)
                        .ownSongMenu(song, delete: delete)
                    }
                }
            }
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .coordinateSpace(name: "shelf")
            .onAppear {
                guard !opened else { return }
                opened = true
                guard shelf.openAt != shelf.songs.first?.id else { return }
                proxy.scrollTo(shelf.openAt, anchor: .leading)
                // Once more after the first layout, when the page's width and the tiles' are known.
                DispatchQueue.main.async { proxy.scrollTo(shelf.openAt, anchor: .leading) }
            }
        }
        .padding(.horizontal, -margin)
        .songsProbe { $0.shelves[shelf.id] = $1 }
    }
}

/// A song on a shelf: "Level N" over the first of each level, the cover, the title, and how far it has got. Compared by
/// what it shows, so a change elsewhere in the app does not draw it again.
private struct SongTile: View, Equatable {
    let song: SongEntry
    let state: SongState
    let showsLevel: Bool
    /// With the gap to the next song.
    let width: CGFloat

    static func == (a: SongTile, b: SongTile) -> Bool {
        a.song.id == b.song.id && a.song.title == b.song.title && a.song.level == b.song.level && a.song.score.notes.count == b.song.score.notes.count
            && a.state == b.state && a.showsLevel == b.showsLevel && a.width == b.width
    }

    var body: some View {
        let cover = width - 14
        VStack(alignment: .leading, spacing: Space.s) {
            // A line of text high on every tile, with or without its level, so the covers stand in one row.
            ZStack {
                Text("Level").font(.footnote.weight(.medium)).hidden()
                HStack(spacing: Space.s) {
                    if showsLevel {
                        Text("Level \(song.level)").font(.footnote.weight(.medium)).foregroundStyle(Color.readableSecondary).fixedSize()
                    }
                    Hairline()
                }
            }
            .frame(width: width)
            SongCover(song: song, size: cover)
            ZStack(alignment: .topLeading) {
                // The room every tile keeps: three lines of title and the mark under it.
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("A\nA\nA").font(.songTitle(.subheadline))
                    Text("A").font(.footnote.weight(.semibold))
                }
                .hidden()
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(song.title).font(.songTitle(.subheadline)).foregroundStyle(Color.ink)
                        // A song not started has no mark, so a long title may use the mark's line.
                        .lineLimit(state.far.done == 0 ? 4 : 3).multilineTextAlignment(.leading)
                    SongStateMark(state: state)
                }
            }
            .frame(width: cover, alignment: .leading)
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.spoken(song))
    }
}

/// Songs as plain rows between thin lines, in one or two columns.
private struct SongRows: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    let songs: [SongEntry]
    let columns: Int
    let delete: (SongEntry) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.xxl, alignment: .top), count: columns),
                  alignment: .leading, spacing: 0) {
            ForEach(songs) { song in
                NavigationLink(value: song.id) { row(song).songsProbe { $0.rows[song.id] = $1 } }
                    .buttonStyle(.plain)
                    .ownSongMenu(song, delete: delete)
            }
        }
    }

    private func row(_ song: SongEntry) -> some View {
        let state = SongState(song, app)
        let large = typeSize.isAccessibilitySize
        return HStack(spacing: Space.m) {
            SongCover(song: song, size: large ? 64 : 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.songTitle(.headline)).foregroundStyle(Color.ink).lineLimit(large ? nil : 2)
                if !song.composer.isEmpty {
                    Text(song.composer).font(.footnote).foregroundStyle(Color.readableSecondary).lineLimit(large ? 2 : 1)
                }
                if large { SongStateMark(state: state) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if !large { SongStateMark(state: state) }
        }
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .overlay(alignment: .top) { Hairline() }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.spoken(song))
    }
}

// MARK: - Small parts

/// A section's name in the serif, a line beside it, and a link at the end of the row ("See all 30"). The line goes
/// under the name when there is no room for both, and so does the link at the accessibility text sizes.
private struct SectionHeading: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    let line: String?
    let link: (text: String, page: SongListPage)?

    init(_ title: String, line: String? = nil, link: (String, SongListPage)? = nil) {
        self.title = title
        self.line = line
        self.link = link.map { (text: $0.0, page: $0.1) }
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: Space.s))
        layout {
            SideBySideOrUnder(spacing: Space.s + 2, lineSpacing: 2) {
                Text(title).font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let line {
                    Text(line).font(.subheadline).foregroundStyle(Color.readableSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if let link {
                Spacer(minLength: 0)
                NavigationLink(value: link.page) { MoreLabel(link.text) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title): \(link.text)")
                    // Measured first and never squeezed, so the name gets all the room that is left.
                    .fixedSize()
                    .layoutPriority(1)
            }
        }
    }
}

/// A quiet link in the app's blue with a small arrow.
private struct MoreLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(spacing: Space.xs) {
            Text(text)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).accessibilityHidden(true)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color.brand)
        .frame(minHeight: 44)
        // The 44-point target without 44 points of height in the heading's row.
        .contentShape(Rectangle())
        .padding(.vertical, -Space.s)
    }
}

/// A slim line under today's card: a picture, a name and a line of explanation.
private struct LineLabel: View {
    let icon: String
    var iconColor = Color.brand
    let title: String
    let line: String
    let chevron: Bool

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(iconColor)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                Text(line).font(.footnote).foregroundStyle(Color.readableSecondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if chevron {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.brand)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, Space.s)
        .padding(.horizontal, Space.xs)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// A thin line between rows, or between two things side by side.
private struct Hairline: View {
    var vertical = false

    var body: some View {
        Rectangle().fill(Color.primary.opacity(0.14))
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Touch and hold one of the learner's own songs to delete it, or use the VoiceOver action. The app's songs have no menu.
    @ViewBuilder func ownSongMenu(_ song: SongEntry, delete: @escaping (SongEntry) -> Void) -> some View {
        if song.origin.isOwn {
            contextMenu { Button("Delete", systemImage: "trash", role: .destructive) { delete(song) } }
                .accessibilityAction(named: "Delete") { delete(song) }
        } else {
            self
        }
    }

    /// Asks before deleting the learner's own song in `song`; `deleted` runs once it is gone.
    func deletesOwnSong(_ song: Binding<SongEntry?>, deleted: @escaping () -> Void = {}) -> some View {
        modifier(DeleteOwnSong(song: song, deleted: deleted))
    }
}

private struct DeleteOwnSong: ViewModifier {
    @EnvironmentObject private var app: AppModel
    @Binding var song: SongEntry?
    let deleted: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Delete this song?", isPresented: Binding(get: { song != nil }, set: { if !$0 { song = nil } }),
                                   titleVisibility: .visible, presenting: song) { song in
            Button("Delete \(song.title)", role: .destructive) { app.deleteSong(song); deleted() }
            Button("Cancel", role: .cancel) {}
        } message: { song in
            Text(song.origin == .chords
                ? "\(song.title), the chords you put in and its practice record will be removed from this iPad."
                : "\(song.title) and its practice record on this iPad will be removed. The original file you imported is left where it is.")
        }
    }
}

// MARK: - Did the page draw?

/// For the cloud build only (`-uiScreen songs`; nil, and nothing is measured, in normal use): what the Songs page put on
/// the screen and at what size, saved for the build to check. A page that drew nothing once passed every other check.
final class SongsPageProbe {
    static let shared: SongsPageProbe? = LaunchScreen.requested == "songs" ? SongsPageProbe() : nil

    var todayCard = CGSize.zero { didSet { save() } }
    var shelves: [String: CGSize] = [:] { didSet { save() } }
    var tiles: [String: CGSize] = [:] { didSet { save() } }
    var rows: [String: CGSize] = [:] { didSet { save() } }
    /// Where the song a shelf opens at is on it, from the shelf's left edge; only for a song that is not its first.
    var opened: [String: CGFloat] = [:] { didSet { save() } }
    private var saving = false

    static var url: URL {
        (FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("songs-page.json")
    }

    /// Counts only what has a real size, a moment after the last change.
    private func save() {
        guard !saving else { return }
        saving = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            saving = false
            func drawn(_ sizes: [String: CGSize]) -> Int { sizes.values.filter { $0.width > 80 && $0.height > 40 }.count }
            let found: [String: Any] = ["todayCard": todayCard.width > 250 && todayCard.height > 100,
                                        "shelves": shelves.values.filter { $0.width > 250 && $0.height > 120 }.count,
                                        "songsOnShelves": drawn(tiles), "hasSongsOnShelves": drawn(tiles) > 0,
                                        "shelvesOpenedFurtherAlong": opened.values.filter { $0 > -2 && $0 < 40 }.count,
                                        "rows": drawn(rows), "hasRows": drawn(rows) > 0]
            try? JSONSerialization.data(withJSONObject: found, options: .sortedKeys).write(to: SongsPageProbe.url)
        }
    }
}

private extension View {
    /// Reports this view's size to the build's check, when there is one.
    func songsProbe(_ report: @escaping (SongsPageProbe, CGSize) -> Void) -> some View {
        songsProbe(in: nil) { report($0, $1.size) }
    }

    /// The same with its place in a named space (nil for the size alone).
    @ViewBuilder func songsProbe(in space: String?, _ report: @escaping (SongsPageProbe, CGRect) -> Void) -> some View {
        if let probe = SongsPageProbe.shared {
            background(GeometryReader { proxy in
                let frame = space.map { proxy.frame(in: .named($0)) } ?? CGRect(origin: .zero, size: proxy.size)
                Color.clear
                    .onAppear { report(probe, frame) }
                    .onChange(of: frame) { _, now in report(probe, now) }
            })
        } else {
            self
        }
    }
}
