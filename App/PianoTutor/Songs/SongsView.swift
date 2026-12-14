import SwiftUI
import UniformTypeIdentifiers
import PianoCore

/// The song library, ranked from easiest to hardest, under one "today" card with one next action (UX plan 8.3).
///
/// This view observes `AppModel` and stays in the navigation stack under the practice screen. Held keys are published
/// separately (`HeldKeys`), so a key press no longer redraws it; `body` still stays light: one pass over the library and
/// one Today choice per update. The songs are fixed-size cards in a lazy grid in a scroll view, never in a list row
/// (UX plan, "Lessons kept").
struct SongsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The narrowest a song card gets before its row holds one card fewer: four to a row on an 11-inch iPad upright.
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 170
    /// The same for the small cards under today's: three side by side on an 11-inch iPad upright.
    @ScaledMetric(relativeTo: .body) private var smallCardWidth: CGFloat = 230
    /// The page's width, for the today card's two layouts. Measured behind the page: this page is never on screen during
    /// a run, and the width changes only when the iPad turns or the window is resized.
    @State private var pageWidth: CGFloat = 0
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
    /// The song the welcome's "I'm new to the piano" asked for (UX plan 8.5): opened once, then cleared.
    @AppStorage(WelcomeStart.songKey) private var welcomeSong = ""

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

    /// The today card's layout with the cover beside the words and the week in its corner; narrower, or with the
    /// accessibility text sizes, the cover sits beside the title and the week goes under the button.
    private var wideToday: Bool { (pageWidth == 0 || pageWidth >= 700) && !typeSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            let query = self.query
            let shown = shownSongs(query: query)
            let byLevel = Dictionary(grouping: shown, by: \.level)
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    // While searching, the results come first. Otherwise today (UX plan 8.3): one choice on the brand's
                    // blue with one button, then Continue, the practice plan and sight-reading as small cards.
                    if query.isEmpty {
                        todaySection(TodayChoice.make(songs: app.songs, progress: app.progress, lesson: { app.pack.lesson($0) }))
                    }
                    styleChips
                    if shown.isEmpty && (!query.isEmpty || skillFilter != nil || styleFilter != nil) {
                        noMatches(query: query)
                    }
                    ForEach(1...6, id: \.self) { level in
                        if let songs = byLevel[level], !songs.isEmpty { levelShelf(level, songs: songs) }
                    }
                    CardFootnote("Songs are ordered by level, then by how hard the app finds the notes: the app's own estimate, not a teacher's.")
                }
                .padding(.horizontal, pageWidth > 0 && pageWidth < 600 ? Space.l : Space.xl)
                .padding(.top, Space.s)
                .padding(.bottom, Space.xl)
            }
            .background(Color.paper)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { pageWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in pageWidth = width }
                }
            }
            .searchable(text: $searchText, prompt: "Title or composer")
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

    /// Opens the song the welcome asked for, once.
    private func openWelcomeSong(_ id: String) {
        guard !id.isEmpty else { return }
        welcomeSong = ""
        if app.song(id) != nil { todayTarget = .song(id) }
    }

    // MARK: The library

    /// One level: its name as a heading in the serif, then its songs as cards, as many to a row as fit.
    private func levelShelf(_ level: Int, songs: [SongEntry]) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s + 2) {
                Text("Level \(level)").font(.serifTitle(.title2)).foregroundStyle(Color.ink)
                Text(SongsView.levelName(level)).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: songColumns, alignment: .leading, spacing: Space.l) {
                ForEach(songs) { song in songLink(song) }
            }
        }
    }

    /// As many cards to a row as fit at `cardWidth`; one to a row at the accessibility text sizes.
    private var songColumns: [GridItem] {
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: Space.l, alignment: .top)]
            : [GridItem(.adaptive(minimum: cardWidth), spacing: Space.l, alignment: .top)]
    }

    /// A song's card opens its page. An imported song is deleted from the card's menu (touch and hold), as the list's
    /// swipe did before, or with the VoiceOver action.
    @ViewBuilder private func songLink(_ song: SongEntry) -> some View {
        let link = NavigationLink(value: song.id) { SongCard(song: song, wide: typeSize.isAccessibilitySize) }
            .buttonStyle(.plain)
        if song.origin == .imported {
            link
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = song; confirmDelete = true }
                }
                .accessibilityAction(named: "Delete") { pendingDelete = song; confirmDelete = true }
        } else {
            link
        }
    }

    /// Nothing matches the search or the filters: says so, with a way back to every song.
    private func noMatches(query: String) -> some View {
        let skillName = skillFilter.flatMap { app.pack.skill($0)?.title }
        let filterNames = [styleFilter?.title, skillName].compactMap { $0 }
        let within = filterNames.isEmpty ? "" : " in \(filterNames.joined(separator: " and "))"
        return VStack(alignment: .leading, spacing: Space.m) {
            if !query.isEmpty {
                Text("No songs match \u{201C}\(query)\u{201D}\(within).")
            } else if let styleFilter, let skillName {
                Text("No \(styleFilter.title) songs use \(skillName).")
            } else if let skillName {
                Text("No songs use \(skillName).")
            } else if let styleFilter {
                Text("No \(styleFilter.title) songs yet.")
            }
            if skillFilter != nil || styleFilter != nil {
                Button("Show all songs") { skillFilter = nil; styleFilter = nil }
                    .buttonStyle(.bordered)
            }
        }
        .pageCard()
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

    // MARK: Style

    /// One chip per kind of music, above the levels: tap one to see only those songs, tap it again (or All) for all.
    @ViewBuilder private var styleChips: some View {
        let counts = Dictionary(grouping: app.songs.compactMap(\.style), by: { $0 }).mapValues(\.count)
        if counts.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s) {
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

    /// A plain chip on the page (UX plan 8.3): white with a faint edge, or the brand's blue when chosen.
    private func styleChip(_ title: String, count: Int?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                if let count { Text("\(count)").monospacedDigit().foregroundStyle(selected ? Color.white.opacity(0.85) : Color.readableSecondary) }
            }
            .font(.subheadline.weight(selected ? .semibold : .medium))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(selected ? Color.brand : Color(.systemBackground)))
            .overlay(Capsule().stroke(Color.primary.opacity(selected ? 0 : 0.12), lineWidth: 1))
            .foregroundStyle(selected ? Color.white : Color.ink)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count.map { "\(title), \($0) songs" } ?? "All styles")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Today

    /// Today's card, then the smaller ways in (UX plan 8.3). Nothing the earlier Review, Continue and Start here sections
    /// offered is out of reach: another review due is a link on the card; the piece and the lesson are small cards.
    private func todaySection(_ choice: TodayChoice?) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            todayCard(choice)
            todayCards(choice)
        }
    }

    /// One choice on the brand's blue: the song's cover, what kind of practice it is, its title in the serif, what to
    /// play and why, one button, and the last seven days in gold. Any other review due follows as a slim link.
    private func todayCard(_ choice: TodayChoice?) -> some View {
        let song = choice?.songId.flatMap(app.song)
        let wide = wideToday
        return VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .top, spacing: Space.xl) {
                if wide { todayPicture(choice, song: song, size: 112) }
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(todayEyebrow(choice))
                        .font(.caption.weight(.bold)).tracking(1.2).textCase(.uppercase)
                        .foregroundStyle(Color.white.opacity(0.85))
                    HStack(alignment: .center, spacing: Space.m) {
                        if !wide { todayPicture(choice, song: song, size: 56) }
                        Text(todayTitle(choice, song: song))
                            .font(.serifTitle(wide ? .largeTitle : .title))
                            .foregroundStyle(Color.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    todayWords(choice)
                    if let choice {
                        Button { open(choice) } label: {
                            Label(choice.title, systemImage: SongsView.icon(choice.kind))
                                .multilineTextAlignment(.leading)
                        }
                        .buttonStyle(OnBrandButtonStyle())
                        .accessibilityHint(SongsView.hint(choice))
                        .padding(.top, Space.xs)
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                if wide {
                    Spacer(minLength: 0)
                    weekDots
                }
            }
            if !wide { weekDots }
            if let choice { alsoDueLinks(choice) }
        }
        .padding(wide ? Space.xl : Space.l + 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color.brand, Color.brandDeep], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: Corner.card, style: .continuous))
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
            return started ? "Today · Your next step" : "Today · A new piece"
        }
    }

    /// The song's or the lesson's name, large.
    private func todayTitle(_ choice: TodayChoice?, song: SongEntry?) -> String {
        if let song { return song.title }
        if let id = choice?.lessonId, let lesson = app.pack.lesson(id) { return lesson.title }
        return choice?.title ?? "All caught up"
    }

    /// What to play, then why it is today's choice.
    @ViewBuilder private func todayWords(_ choice: TodayChoice?) -> some View {
        if let choice {
            // The song's name is the title above, so a continued plan says only its step.
            Text(choice.kind == .continuePractice ? (choice.step?.title ?? choice.detail) : choice.detail)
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
        return VStack(alignment: .leading, spacing: Space.xs + 2) {
            Text("Practised \(count) of the last 7 days")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.88))
            HStack(spacing: 6) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, entry in
                    Circle()
                        .fill(entry.practised ? Color.gold : Color.clear)
                        .overlay(Circle().stroke(entry.practised ? Color.gold : Color.white.opacity(0.6), lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "This week: practised on 1 of the last 7 days" : "This week: practised on \(count) of the last 7 days")
    }

    /// Other songs due for review, as slim links on the card.
    @ViewBuilder private func alsoDueLinks(_ choice: TodayChoice) -> some View {
        ForEach(choice.alsoDue, id: \.self) { id in
            if let song = app.song(id) {
                Button { todayTarget = .practice(songId: song.id, step: song.steps.first { $0.kind == .wholeFull }) } label: {
                    Label("Also due: \(song.title), once through at full speed", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1) }
                .accessibilityLabel("Also due for review: \(song.title). Once through at full speed.")
            }
        }
    }

    /// The smaller ways in, side by side where they fit: the piece to continue, the lesson to start with, the practice
    /// plan and today's sight-reading. The longer explanations are on the plan and practice screens.
    @ViewBuilder private func todayCards(_ choice: TodayChoice?) -> some View {
        let goalId = choice?.planGoalSongId
        if choice?.piece != nil || choice?.startHere != nil || goalId != nil || sight != nil {
            BalancedCards(minWidth: smallCardWidth, spacing: Space.l) {
                if let piece = choice?.piece { pieceCard(piece) }
                if let start = choice?.startHere { startHereCard(start) }
                if let goalId { planCard(goalId: goalId) }
                if let sight { sightCard(sight) }
            }
        }
    }

    /// The piece being learned (or one at your level) when today's choice is something else.
    private func pieceCard(_ piece: TodayChoice.Piece) -> some View {
        let song = app.song(piece.songId)
        let opensStep = piece.started && piece.step != nil
        return VStack(alignment: .leading, spacing: Space.s) {
            Label(piece.started ? "Continue" : "A piece at your level", systemImage: piece.started ? "play.circle" : "music.note")
                .font(.headline)
            HStack(alignment: .top, spacing: Space.m) {
                if let song { SongCover(song: song, size: 44).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(piece.title).font(.songTitle(.subheadline)).foregroundStyle(Color.ink)
                    if piece.started, let step = piece.step {
                        Text(step.title).font(.subheadline).foregroundStyle(Color.readableSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button {
                if opensStep, let step = piece.step { todayTarget = .practice(songId: piece.songId, step: step) }
                else { todayTarget = .song(piece.songId) }
            } label: {
                Label(opensStep ? "Continue" : "Open the song", systemImage: opensStep ? "play.fill" : "music.note")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint(opensStep ? "Opens the practice screen." : "Opens the song.")
        }
        .rowCard()
    }

    /// The lesson "Where to start" suggests, when today's choice is something else.
    private func startHereCard(_ start: TodayChoice.StartHere) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Label("Start here", systemImage: "book").font(.headline)
            Text(start.title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(start.reason).font(.subheadline).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button { todayTarget = .lesson(start.lessonId) } label: {
                Label("Open the lesson", systemImage: "book.fill").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Opens the lesson your answers on Where to start suggest. Every song and lesson stays open if you would rather choose.")
        }
        .rowCard()
    }

    /// The practice plan: 5, 10 or 20 minutes. What the plan holds is explained on the plan itself.
    private func planCard(goalId: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Label("Practice plan", systemImage: "list.bullet.clipboard").font(.headline)
            Text("A short session on your current song: review, focus, check.")
                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            SideBySideOrUnder(spacing: Space.s, lineSpacing: Space.s) { planButtons(goalId: goalId) }
        }
        .rowCard()
    }

    /// Today's sight-reading piece: the key and time, a tick when today's is done, Play and Another one.
    private func sightCard(_ piece: SightReading.Piece) -> some View {
        let done = app.progress.sightReadingDays.contains(today)
        return VStack(alignment: .leading, spacing: Space.s) {
            Label {
                Text(done ? "Sight-reading: done" : "Sight-reading")
            } icon: {
                Image(systemName: done ? "checkmark.circle.fill" : "eye").foregroundStyle(done ? Color.correct : Color.ink)
            }
            .font(.headline)
            Text("Eight new bars in \(piece.keyName), \(piece.time) time, made for your level. Look it over, then play it once in time.")
                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            SideBySideOrUnder(spacing: Space.s, lineSpacing: Space.s) {
                Button { todayTarget = .sightReading } label: {
                    Label(done ? "Play again" : "Play it", systemImage: "play.fill").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Opens a short new piece to play once at sight. Nothing is saved but a tick for the day.")
                Button { sightVariant += 1 } label: {
                    Label("Another one", systemImage: "arrow.triangle.2.circlepath").frame(minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityHint("Makes a different eight-bar piece for today.")
            }
        }
        .rowCard()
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

/// One song in the library (UX plan 8.3): its cover, title, composer and how many steps are done. The difficulty tags,
/// your rating and any import notes are on the song's page. Two lines are kept for the title and one for the composer,
/// so the cards of a row are one height. At the accessibility text sizes the cover sits beside the words.
struct SongCard: View {
    @EnvironmentObject private var app: AppModel
    @ScaledMetric(relativeTo: .body) private var coverSize: CGFloat = 60
    let song: SongEntry
    /// The cover beside the words (one card to a row, at the accessibility text sizes).
    let wide: Bool

    init(song: SongEntry, wide: Bool = false) {
        self.song = song
        self.wide = wide
    }

    var body: some View {
        let progress = app.songProgress(song.id)
        let total = song.steps.count
        let done = progress.stepsDone(in: song.steps)
        let shape = RoundedRectangle(cornerRadius: Corner.card, style: .continuous)
        Group {
            if wide {
                HStack(alignment: .top, spacing: Space.m) { cover; words(done: done, total: total) }
            } else {
                VStack(alignment: .leading, spacing: Space.m) { cover; words(done: done, total: total) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: shape)
        .overlay(shape.stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText(done: done, total: total))
    }

    private var cover: some View {
        SongCover(song: song, size: min(coverSize, 96))
    }

    private func words(done: Int, total: Int) -> some View {
        let finished = total > 0 && done == total
        return VStack(alignment: .leading, spacing: Space.xs) {
            Text(song.title)
                .font(.songTitle(.headline))
                .foregroundStyle(Color.ink)
                .lineLimit(2, reservesSpace: true)
                .minimumScaleFactor(0.85)
            Text(song.composer.isEmpty ? " " : song.composer)
                .font(.footnote)
                .foregroundStyle(Color.readableSecondary)
                .lineLimit(1)
            ThinProgressBar(fraction: total > 0 ? Double(done) / Double(total) : 0, color: finished ? Color.correct : Color.brand)
                .padding(.top, Space.xs)
            Group {
                if finished {
                    Label("All \(total) steps done", systemImage: "checkmark.circle.fill").foregroundStyle(Color.correct)
                } else if done == 0 {
                    Text("Not started").foregroundStyle(Color.readableSecondary)
                } else {
                    Text("\(done) of \(total) steps").foregroundStyle(Color.readableSecondary).monospacedDigit()
                }
            }
            .font(.footnote)
            .lineLimit(1)
        }
    }

    /// One sentence for VoiceOver: the title, composer, level, style and steps.
    private func spokenText(done: Int, total: Int) -> String {
        let steps = total > 0 && done == total ? "All \(total) steps done" : (done == 0 ? "Not started" : "\(done) of \(total) steps done")
        let by = song.composer.isEmpty ? "" : ", \(song.composer)"
        return "\(song.title)\(by). Level \(song.level), \(SongStyleLook(song.style).name). \(steps)."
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
                    SongCover(song: song, size: 104)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(song.title).font(.songTitle(.largeTitle))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if !song.composer.isEmpty { Text(song.composer).font(.title3).foregroundStyle(Color.readableSecondary) }
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(facts).font(.subheadline).foregroundStyle(Color.readableSecondary)
                            if let draftInfo { DraftTag(info: draftInfo) }
                        }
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

    /// The page's one "Draft" tag (UX plan 8.7): an arrangement not yet checked, and the app's own notes on this page,
    /// said once at the top instead of on each card. Nil for a checked arrangement; each card's ⓘ still says who made it.
    private var draftInfo: SettingInfo? {
        let draft = song.reviewState == .draft && song.origin == .bundled
        let pending = song.provenance.map { !$0.isChecked } ?? false
        guard draft || pending else { return nil }
        var lines: [String] = []
        if draft { lines.append(SongDetailView.draftNote(song)) }
        if let p = song.provenance, !p.isChecked, !p.pendingChecks.isEmpty {
            lines.append("Not yet checked by a musician: \(p.pendingChecks.map(SongsView.checkTitle).joined(separator: ", ")).")
        }
        lines.append("How the piece is built, the spots to practise and the hand moves on this page are worked out by the app from the notes, not by a teacher.")
        return SettingInfo(title: "A draft", lines: lines)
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
                            line: "Its parts, from the notes",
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
                                line: "A spot of this piece for each new skill",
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
                    // Whether it is a draft is the header's "Draft" tag (UX plan 8.7); here, where it comes from.
                    VStack(alignment: .leading, spacing: 2) {
                        Text("About this arrangement")
                        Text(unchecked ? "Where it comes from, and what is still to check" : "Where it comes from, and who checked it")
                            .font(.subheadline).foregroundStyle(Color.readableSecondary)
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
