import SwiftUI
import UniformTypeIdentifiers
import PianoCore

struct ProgressScreen: View {
    @EnvironmentObject private var app: AppModel
    /// What the screen lists, worked out only when progress, the songs or the day change: this view is updated on
    /// every key press (AppModel republishes for each note).
    @State private var charts = ProgressChartsCache()
    /// Changed at midnight and on clock or time zone changes, so "today" moves on while the screen is open.
    @State private var dayToken = 0
    @State private var routes: [CoachRoute] = []
    /// Screenshots only (`-uiScreen progress:checks`, `progress:misses`, `progress:practise`): the page to open once.
    private let launchOption: String?
    @State private var launched = false

    init(launchOption: String? = nil) { self.launchOption = launchOption }

    var body: some View {
        let summary = charts.summary(progress: app.progress, songs: app.songs, pack: app.pack, token: dayToken)
        NavigationStack(path: $routes) {
            List {
                Section {
                    ProgressCoachCard(coach: summary.coach) { passage in
                        routes.append(.practice(passage))
                    }
                }
                // Keep the existing tiles and charts beneath the recommended practice.
                if app.progress.totalGradedRuns > 0 || summary.calendar.practisedDays > 0 {
                    Section {
                        NumberTileRows(tiles: numberTiles(summary))
                        .padding(.vertical, 6)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                }
                Section {
                    // Card headings instead of the list's small capitals (UX plan 8.8), as on the song page.
                    SongCardHeading(title: "How cleanly you play", systemImage: "checkmark.seal", color: Color.ink)
                    let p = app.progress
                    if p.totalGradedRuns > 0 {
                        // Review T12: no single percentage across unlike tasks. Later unassisted checks (what stayed) are
                        // shown apart from practice runs (building it up); per-song trends compare like with like below.
                        VStack(alignment: .leading, spacing: 4) {
                            if p.totalRetentionChecks > 0 {
                                Text(ProgressScreen.laterCheckLead(passes: p.totalRetentionPasses, checks: p.totalRetentionChecks))
                                    .font(.title2.weight(.bold))
                                Text("A check is a run without help, on a later day than the last time you played that passage the same way.")
                                    .foregroundStyle(Color.readableSecondary)
                                LaterChecksChartView(data: summary.laterChecks).equatable()
                            } else {
                                Text("\(p.totalGradedRuns) practice run\(p.totalGradedRuns == 1 ? "" : "s")").font(.title.weight(.bold))
                                Text("Come back to a passage on another day and play it without help: that shows what has stayed.")
                                    .foregroundStyle(Color.readableSecondary)
                            }
                            Text("Practice runs so far: \(p.totalPassedRuns) passed of \(p.totalGradedRuns), \(p.totalErrorFreeRuns) with no mistakes. These mix easy and hard passages, so compare songs below instead.")
                                .font(.subheadline).foregroundStyle(Color.readableSecondary)
                            if p.totalErrorFreeTrackedRuns < p.totalGradedRuns {
                                Text("Runs from before this was counted separately (\(p.totalGradedRuns - p.totalErrorFreeTrackedRuns)) show as passes only.")
                                    .font(.footnote).foregroundStyle(Color.readableSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                        if !summary.coach.checks.isEmpty {
                            NavigationLink(value: CoachRoute.checks) {
                                Label("See saved checks by passage", systemImage: "list.bullet")
                            }
                        }
                        passageRows(summary)
                    } else {
                        Text("Once you have played a few graded runs, this shows how many had no mistakes. Playing a passage correctly several times tends to stick better than playing it many times with mistakes.")
                            .foregroundStyle(Color.readableSecondary)
                    }
                } footer: {
                    Text("Runs stopped by a disconnect, or that could not be graded, are not counted. Trends compare runs of the same passage, hand and mode.")
                }
                Section {
                    SongCardHeading(title: "Practice", systemImage: "calendar", color: Color.ink)
                    PracticeCalendarView(calendar: summary.calendar).equatable()
                    // One total (UX plan 5.6): the calendar's own "minutes since" sentence used to give a second,
                    // different-looking total. The app keeps no first day for this one, so it says "in all".
                    LabeledContent("Time practising, in all", value: duration(app.progress.practiceSeconds))
                    LabeledContent("Lessons finished", value: "\(summary.lessonsFinished) of \(summary.lessonCount)")
                }
                if !summary.songSteps.isEmpty {
                    Section {
                        SongCardHeading(title: "Steps done in each song", systemImage: "music.note.list", color: Color.ink)
                        ForEach(summary.songSteps) { row in SongStepsRow(row: row) }
                    } footer: {
                        Text("A step is ticked when you pass it (a slip or two is allowed), or, for Listen, when you hear it through.")
                    }
                }
                if !summary.dueSkills.isEmpty {
                    Section {
                        SongCardHeading(title: "Due for review", systemImage: "arrow.clockwise", color: Color.ink)
                        ForEach(summary.dueSkills) { due in
                            if let lesson = due.lesson {
                                NavigationLink { LessonView(lesson: lesson) } label: { Label(due.skill.title, systemImage: "arrow.clockwise") }
                            }
                        }
                    }
                }
                ForEach(summary.tracks) { group in
                    let waiting = group.waiting
                    Section {
                        SongCardHeading(title: group.track.title, systemImage: LessonTrackLook(group.track).symbol,
                                        color: LessonTrackLook(group.track).color)
                        ForEach(group.started) { skill in
                            HStack {
                                Text(skill.title)
                                Spacer()
                                skillState(app.progress.skills[skill.id])
                            }
                        }
                        if !waiting.isEmpty {
                            DisclosureGroup("Not started (\(waiting.count))") {
                                ForEach(waiting) { skill in
                                    HStack {
                                        Text(skill.title)
                                        Spacer()
                                        skillState(nil)
                                    }
                                }
                            }
                        }
                    }
                }
                if !summary.technique.isEmpty {
                    Section {
                        SongCardHeading(title: "Recent clean runs: evenness", systemImage: "metronome", color: Color.ink)
                        ForEach(summary.technique) { line in
                            HStack {
                                Text(line.title).lineLimit(1)
                                Spacer()
                                if let t = line.timing { Text(t).monospacedDigit() }
                                if let l = line.legato { Text(l).monospacedDigit().foregroundStyle(Color.readableSecondary) }
                            }
                            .font(.subheadline)
                        }
                    } footer: {
                        Text("Lower timing spread means more even playing. Compare like with like: the same piece at the same speed.")
                    }
                }
            }
            .paperPage()
            .navigationTitle("Progress")
            .navigationDestination(for: CoachRoute.self) { route in
                switch route {
                case .checks:
                    SavedChecksView(checks: summary.coach.checks, total: app.progress.totalRetentionChecks,
                                    onlyMisses: launchOption == "misses")
                case .practice(let passage):
                    if let song = app.song(passage.songId),
                       ProgressCoach.Passage(song: song, context: passage.context) == passage {
                        PracticeView(app: app, song: song, step: passage.step)
                    } else {
                        Text("This passage is no longer available. Choose another from Progress.")
                    }
                }
            }
        }
        .onDayOrClockChange { dayToken &+= 1 }
        // The sample progress of a screenshot can arrive after this appears, so look again when the focus changes.
        .onAppear { openLaunchOption(summary) }
        .onChange(of: summary.coach.focus?.passage) { openLaunchOption(summary) }
    }

    private func openLaunchOption(_ summary: ProgressChartsCache.Summary) {
        guard !launched, let launchOption else { return }
        switch launchOption {
        case "checks", "misses":
            launched = true
            routes = [.checks]
        case "practise":
            guard let focus = summary.coach.focus else { return }
            launched = true
            routes = [.practice(focus.passage)]
        default:
            launched = true
        }
    }


    @ViewBuilder private func passageRows(_ summary: ProgressChartsCache.Summary) -> some View {
        ForEach(summary.songLines) { line in
            if let passage = summary.coach.rows[line.id] {
                NavigationLink(value: CoachRoute.practice(passage)) {
                    VStack(alignment: .leading, spacing: 5) {
                        SongLineRow(line: line)
                        Label(line.trend == nil ? passage.description : "Practise this passage",
                              systemImage: "play.circle")
                            .font(.subheadline.weight(.medium)).foregroundStyle(Color.accentColor)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
                .accessibilityHint("Practise \(passage.description)")
            } else {
                SongLineRow(line: line)
            }
        }
    }

    /// Summary tiles for this month, the last seven days, checks passed (or practice runs
    /// before there are any checks), songs started. A tile with nothing honest to say is left out.
    private func numberTiles(_ summary: ProgressChartsCache.Summary) -> [NumberTile] {
        let p = app.progress
        var tiles: [NumberTile] = []
        let days = summary.tiles.daysThisMonth
        tiles.append(NumberTile(id: "days", value: "\(days)", atLeast: summary.tiles.daysThisMonthAtLeast,
                                label: days == 1 ? "day practised this month" : "days practised this month"))
        if let seconds = summary.tiles.weekSeconds {
            tiles.append(NumberTile(id: "week", value: ProgressCharts.durationText(seconds: seconds), atLeast: summary.tiles.weekSecondsAtLeast,
                                    label: "practised in the last 7 days"))
        }
        if p.totalRetentionChecks > 0 {
            tiles.append(NumberTile(id: "held", value: "\(p.totalRetentionPasses) of \(p.totalRetentionChecks)", atLeast: false,
                                    label: "later checks passed"))
        } else if p.totalGradedRuns > 0 {
            tiles.append(NumberTile(id: "runs", value: "\(p.totalGradedRuns)", atLeast: false,
                                    label: p.totalGradedRuns == 1 ? "graded run" : "graded runs"))
        }
        tiles.append(NumberTile(id: "songs", value: "\(summary.songSteps.count)", atLeast: false,
                                label: "of \(app.songs.count) songs started"))
        return tiles
    }

    @ViewBuilder private func skillState(_ p: SkillProgress?) -> some View {
        let title = p == nil ? "Not started" : (p!.isSecure ? "Secure" : "Learning")
        let symbol = p == nil ? "circle" : (p!.isSecure ? "checkmark.circle.fill" : "circle.lefthalf.filled")
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).foregroundStyle(p == nil ? Color.secondary : (p!.isSecure ? Color.correct : Color.timing))
        }
        .foregroundStyle(p == nil ? Color.secondary : Color.primary)
        .accessibilityLabel(title)
    }

    static func laterCheckLead(passes: Int, checks: Int) -> String {
        // A check is one run (docs/GRADING.md, "Later check"): several checks can be of the same passage, so count checks.
        if checks == 1 { return passes == 1 ? "You passed your check on a later day." : "Your check on a later day did not pass yet." }
        return "You passed \(passes) of \(checks) checks on a later day."
    }

    /// The practised passage in words, starting with a capital: "Measures 1–4, right hand, In time".
    static func contextText(_ c: RunContext, _ song: SongEntry) -> String {
        let m = song.score.measures
        let a = m.indices.contains(c.firstMeasure) ? m[c.firstMeasure].number : "\(c.firstMeasure + 1)"
        let b = m.indices.contains(c.lastMeasure) ? m[c.lastMeasure].number : "\(c.lastMeasure + 1)"
        let hands = c.hand == .both ? "both hands" : (c.hand == .right ? "right hand" : "left hand")
        let bars = a == b ? "Measure \(a)" : "Measures \(a)–\(b)"
        return "\(bars), \(hands), \(c.mode == .wait ? "Wait for me" : "In time")"
    }

    private func duration(_ seconds: Double) -> String { ProgressCharts.durationText(seconds: seconds) }
}

/// One number at the top of the Progress screen.
struct NumberTile: Identifiable, Hashable {
    let id: String
    let value: String
    /// Some older record may be missing: the number is a lower bound.
    let atLeast: Bool
    let label: String
}

/// The number tiles in rows: all in one row when they fit, else two to a row, else one. Plain stacks, not a lazy grid:
/// a lazy grid inside a list row can keep the list re-measuring its rows, which closed the app at the largest text
/// size (screenshot 26c; crash report of 9 December).
struct NumberTileRows: View {
    let tiles: [NumberTile]
    @ScaledMetric(relativeTo: .title) private var tileWidth: CGFloat = 170

    var body: some View {
        ViewThatFits(in: .horizontal) {
            rows(max(tiles.count, 1))
            rows(2)
            rows(1)
        }
    }

    private func rows(_ perRow: Int) -> some View {
        let chunks = stride(from: 0, to: tiles.count, by: perRow).map { Array(tiles[$0..<min($0 + perRow, tiles.count)]) }
        // Side by side, each tile at least its scaled width; one to a row, the full width.
        let least: CGFloat? = perRow > 1 ? tileWidth : nil
        return VStack(alignment: .leading, spacing: 12) {
            ForEach(chunks.indices, id: \.self) { r in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(chunks[r]) { tile in
                        NumberTileView(tile: tile).frame(minWidth: least, idealWidth: least, maxWidth: .infinity)
                    }
                    // A short last row keeps its tiles the same width as the rows above.
                    ForEach(0..<(perRow - chunks[r].count), id: \.self) { _ in
                        Color.clear.frame(minWidth: least, idealWidth: least, maxWidth: .infinity, maxHeight: 0)
                    }
                }
                // Tiles in a row share the tallest one's height.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct NumberTileView: View {
    let tile: NumberTile

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if tile.atLeast { Text("at least").font(.caption.weight(.semibold)).foregroundStyle(Color.readableSecondary) }
            Text(tile.value)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color.accentColor)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(tile.label)
                .font(.subheadline)
                .foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // White on the page's grey, like the list's own boxes.
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.atLeast ? "At least " : "")\(tile.value) \(tile.label)")
    }
}

/// A song's line under "How cleanly you play": its counts, then its practised passage in plain words with an arrow.
struct SongLineRow: View {
    let line: ProgressChartsCache.SongLine

    private var symbol: (name: String, color: Color) {
        switch line.trendKind {
        case .fewer: return ("arrow.down.right.circle.fill", Color.correct)
        case .more: return ("arrow.up.right.circle.fill", Color.timing)
        default: return ("equal.circle.fill", .secondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(line.title).font(.headline)
                    Spacer()
                    Text(line.counts).monospacedDigit().foregroundStyle(Color.readableSecondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.title).font(.headline)
                    Text(line.counts).monospacedDigit().foregroundStyle(Color.readableSecondary)
                }
            }
            if let trend = line.trend {
                Label {
                    Text(trend)
                } icon: {
                    Image(systemName: symbol.name).foregroundStyle(symbol.color)
                }
                .font(.subheadline)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @State private var confirmReset = false
    @State private var calibrating = false
    @State private var shareURL: URL?
    @State private var shareError: String?
    @State private var showRestorePicker = false
    @State private var pendingRestore: AppProgress?
    @State private var showPlacement = false
    @State private var confirmDiagnostics = false
    /// For the cloud build's screenshots only: `end` scrolls to the last row, `hands` to the Hands section, `info`
    /// opens the Hand guide ⓘ.
    var launchOption: String? = nil

    var body: some View {
        // The page's width decides once whether wide controls go under their words (`SettingRow`). Measured outside
        // the list, so no row's height depends on its own layout: the one-third-width screenshot `12d` came out
        // blank, a layout loop being the likely cause (UX plan 7.8; one of those crashed the Progress page, 5.6).
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                form.onAppear {
                    // `hands`: the Hands section at the top, for the Hand hints row's screenshot.
                    guard launchOption == "end" || launchOption == "hands" else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        if launchOption == "hands" { proxy.scrollTo("hands", anchor: .top) } else { proxy.scrollTo("about", anchor: .bottom) }
                    }
                }
            }
            .environment(\.settingsAreNarrow, geometry.size.width < SettingsNarrowKey.width)
        }
        .navigationTitle("Settings")
        .confirmationDialog("Reset all progress?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { app.resetProgress() }
        } message: { Text("Song steps, lesson results and technique history will be cleared. Imported songs stay.") }
        .sheet(isPresented: $calibrating) { CalibrationView() }
        .confirmationDialog("What the diagnostics file contains", isPresented: $confirmDiagnostics, titleVisibility: .visible) {
            Button("Create the file") { share { try app.makeDiagnostics() } }
        } message: {
            Text("\(app.recordingCount) recordings of your playing: every key you pressed, when, and how hard, plus the pedal; the notes of each song; any grades you marked as seeming wrong, with your note; your settings, including anything you typed in the Key Touch note; the MIDI device names (\((app.midi.sourceNames + app.midi.destinationNames).joined(separator: ", ").isEmpty ? "none connected" : (app.midi.sourceNames + app.midi.destinationNames).joined(separator: ", "))); the iPad model and iPadOS version. No audio, no name or account details.")
        }
        .sheet(item: Binding(get: { shareURL.map(SharedFile.init) }, set: { shareURL = $0?.url })) { file in
            NavigationStack {
                VStack(spacing: 18) {
                    Image(systemName: "doc.text").font(.largeTitle).foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                    Text(file.url.lastPathComponent).font(.headline).multilineTextAlignment(.center)
                    ShareLink(item: file.url) {
                        Label("Save or send", systemImage: "square.and.arrow.up")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.borderedProminent)
                    Text("Choose Files, iCloud Drive, or another app. Nothing leaves this iPad unless you send it.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.center)
                }
                .padding(28)
                .navigationTitle("Your file is ready")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { shareURL = nil } } }
            }
            .presentationDetents([.medium])
        }
        .fileImporter(isPresented: $showRestorePicker, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                do { pendingRestore = try app.readProgressBackup(from: url) }
                catch { shareError = (error as? ProgressStore.ImportError)?.description ?? "The backup could not be read." }
            case .failure(let error):
                if !SongsView.isCancellation(error) { shareError = "The backup could not be opened." }
            }
        }
        .confirmationDialog("Replace your current progress with this backup?",
                            isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }), titleVisibility: .visible) {
            Button("Replace", role: .destructive) { if let backup = pendingRestore { app.replaceProgress(with: backup) }; pendingRestore = nil }
        } message: {
            Text("The backup has \(pendingRestore?.songs.count ?? 0) songs and \(pendingRestore?.lessons.count ?? 0) lessons. Your current progress will be replaced.")
        }
        .alert("Something went wrong", isPresented: Binding(get: { shareError != nil }, set: { if !$0 { shareError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(shareError ?? "") }
        .sheet(isPresented: $showPlacement) { PlacementView() }
    }

    /// Each setting is one row: its name, at most one sentence under it, and an ⓘ for the rest (UX plan 6.2).
    /// Every setting and every sentence of the page before 6.2 is still here, in a row or behind an ⓘ.
    private var form: some View {
        let settings = $app.progress.settings
        let current = app.progress.settings
        return Form {
            Section("Piano") {
                NavigationLink { ConnectionView() } label: {
                    LabeledContent("Connection", value: app.isPianoConnected ? "Piano connected" : "Not connected")
                }
                SettingRow(title: "Key Touch setting on the piano",
                           detail: "Loudness figures depend on it, so keep it the same while you track your progress.",
                           stacksWhenNarrow: true) {
                    TextField("For your notes", text: settings.keyTouchNote)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 240)
                        .accessibilityLabel("Key Touch setting on the piano, for your notes")
                }
            }
            Section("Playing") {
                SettingRow(title: "Chords must sound together",
                           detail: "Off lets a chord's notes come in any order, which is easier while it is new.",
                           info: SettingInfo(title: "Chords must sound together", lines: [
                               "On: the notes of a chord have to land at nearly the same moment. Off: any order is fine, which is easier while a chord is new.",
                           ])) {
                    Toggle("Chords must sound together", isOn: settings.strictChords).labelsHidden()
                }
                SettingRow(title: "Help while finding notes", detail: current.helpLevel.shortExplanation,
                           info: SettingInfo(title: "Help while finding notes",
                                             choices: HelpLevel.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.helpLevel) },
                                             note: "Used in Wait for me. In time does not show note names while you play."),
                           stacksWhenNarrow: true) {
                    Picker("Help while finding notes", selection: settings.helpLevel) {
                        ForEach(HelpLevel.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(Color.secondary)
                }
                SettingRow(title: "Metronome in time mode") {
                    Toggle("Metronome in time mode", isOn: settings.metronomeOn).labelsHidden()
                }
                SettingRow(title: "Play the other hand when practising one hand") {
                    Toggle("Play the other hand when practising one hand", isOn: settings.accompanyOtherHand).labelsHidden()
                }
                SettingRow(title: "Play demonstrations on the piano") {
                    Toggle("Play demonstrations on the piano", isOn: settings.demoThroughPiano).labelsHidden()
                }
                SettingRow(title: "Melody first (easier versions)",
                           detail: "Song pages offer the melody alone, then with one bass note per bar, before the full piece.",
                           info: SettingInfo(title: "Melody first (easier versions)", lines: [
                               "Some song pages offer the melody alone, then the melody with one bass note per bar, before the full piece. Off hides them.",
                           ])) {
                    Toggle("Melody first (easier versions)", isOn: settings.easierWaysIn).labelsHidden()
                }
            }
            Section("Music and hints") {
                SettingRow(title: "Music size", detail: current.musicSize.shortExplanation,
                           info: SettingInfo(title: "Music size",
                                             choices: MusicSize.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.musicSize) },
                                             note: "The iPad's text size also scales the music."),
                           stacksWhenNarrow: true) {
                    Picker("Music size", selection: settings.musicSize) {
                        ForEach(MusicSize.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(Color.secondary)
                }
                SettingRow(title: "Show chord names above the music") {
                    Toggle("Show chord names above the music", isOn: settings.showChordNames).labelsHidden()
                }
                SettingRow(title: "Show the hint box (chords and fingering) while practising",
                           detail: "Worked out by the app from the notes, not checked by a teacher.") {
                    Toggle("Show the hint box (chords and fingering) while practising", isOn: settings.showChordHints).labelsHidden()
                }
                SettingRow(title: "Always show note names on the keyboard") {
                    Toggle("Always show note names on the keyboard", isOn: settings.showNoteNames).labelsHidden()
                }
            }
            Section("Hands") {
                SettingRow(title: "Hand guide", detail: current.handGuide.shortExplanation,
                           info: SettingInfo(title: "Hand guide",
                                             choices: HandGuideLevel.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.handGuide) }),
                           openInfoAtLaunch: launchOption == "info", stacksWhenNarrow: true) {
                    Picker("Hand guide", selection: settings.handGuide) {
                        ForEach(HandGuideLevel.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(Color.secondary)
                }
                .id("hands")
                SettingRow(title: "Hand hints", detail: current.handHints.shortExplanation,
                           info: SettingInfo(title: "Hand hints",
                                             choices: HandHintStyle.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.handHints) },
                                             note: "The line under the message on the practice screen: where each hand goes, and when to move it. Shown when the hand guide is on."),
                           stacksWhenNarrow: true) {
                    Picker("Hand hints", selection: settings.handHints) {
                        ForEach(HandHintStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(Color.secondary)
                }
                SettingRow(title: "Hand size", detail: current.handSize.shortExplanation,
                           info: SettingInfo(title: "Hand size",
                                             choices: HandSize.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.handSize) }),
                           stacksWhenNarrow: true) {
                    Picker("Hand size", selection: settings.handSize) {
                        ForEach(HandSize.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(Color.secondary)
                }
            }
            Section {
                Stepper("Timing correction: \(app.progress.settings.calibrationOffsetMs) ms", value: settings.calibrationOffsetMs, in: -150...150, step: 5)
                Button("Measure it") { calibrating = true }
            } header: { Text("Timing") } footer: {
                Text("If the app keeps saying you are late when you feel on time, measure the delay: tap along with the clicks and the app sets the correction.")
            }
            Section("Starting point") {
                Button("Find my starting point again") { showPlacement = true }
            }
            Section {
                // Two buttons in one row: both borderless, or a tap anywhere in the row would press both.
                HStack(spacing: 12) {
                    Button { share { try app.makeProgressBackup() } } label: {
                        Text("Save a backup of my progress").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    InfoButton(info: SettingInfo(title: "What a backup holds", lines: [
                        "The backup holds song steps, lesson answers, skill reviews and settings. Imported songs and recordings are not in it: keep your MusicXML files, and export diagnostics separately if you need the recordings.",
                    ]))
                }
                Button("Restore progress from a backup") { showRestorePicker = true }
                Button("Reset all progress", role: .destructive) { confirmReset = true }
            } header: { Text("Your progress") } footer: {
                Text("Progress is stored only on this iPad, and deleting the app deletes it, so save a backup to Files or iCloud Drive now and then.")
            }
            Section {
                Button("Export diagnostics (\(app.recordingCount) recordings)") { confirmDiagnostics = true }
                    .disabled(app.recordingCount == 0)
            } header: { Text("Diagnostics") } footer: {
                Text("A file with your recent runs so the grading can be tuned to your piano. You choose where it goes; the app never sends it anywhere by itself.")
            }
            Section("About") {
                Text("Sheet music is drawn with OpenSheetMusicDisplay (BSD 3-Clause licence). Songs are public-domain compositions arranged for this app. Lessons are drafts that have not been reviewed by a teacher.")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
                    .id("about")
            }
        }
        .paperPage()
    }
}

extension SettingsView {
    fileprivate func share(_ make: () throws -> URL) {
        do { shareURL = try make() } catch { shareError = "The file could not be created: \(error.localizedDescription)" }
    }
}

/// The full text behind a setting's ⓘ: what the Settings page said before it was made shorter (UX plan 6.2).
/// For a picker, every choice is explained in full, the one in use ticked.
struct SettingInfo {
    struct Choice: Hashable {
        let name: String
        let text: String
        let chosen: Bool
    }
    let title: String
    var lines: [String] = []
    var choices: [Choice] = []
    var note: String? = nil
}

/// Whether the Settings page is too narrow for a picker or a text field beside its words (Split View, a third of
/// the screen). Set once from the page's width, never from a row's own layout.
private struct SettingsNarrowKey: EnvironmentKey {
    static let defaultValue = false
    /// Below this page width, wide controls go under their words.
    static let width: CGFloat = 600
}

private extension EnvironmentValues {
    var settingsAreNarrow: Bool {
        get { self[SettingsNarrowKey.self] }
        set { self[SettingsNarrowKey.self] = newValue }
    }
}

/// One setting in one row: its name, at most one sentence under it, an ⓘ with the full text, and its control.
/// At the largest text sizes the control goes under the words, so the words keep the row's width. A wide control
/// (a picker or a text field) also goes under them when the page is narrow, as in Split View.
private struct SettingRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    var info: SettingInfo? = nil
    var openInfoAtLaunch = false
    /// For a picker or a text field: under the words when the page is narrow.
    var stacksWhenNarrow = false
    @ViewBuilder var control: Control
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.settingsAreNarrow) private var narrow

    var body: some View {
        // Decided from the text size and the page's width only: a row that chose its layout by measuring itself
        // (`ViewThatFits`) could change its own height while the list sized it.
        if typeSize.isAccessibilitySize || (stacksWhenNarrow && narrow) {
            stacked
        } else {
            sideBySide
        }
    }

    private var sideBySide: some View {
        HStack(spacing: 12) {
            words.frame(maxWidth: .infinity, alignment: .leading)
            infoButton
            labelledControl
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 8) {
            words
            HStack(spacing: 12) {
                labelledControl
                infoButton
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
            if let detail {
                Text(detail).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
        }
        // VoiceOver reads the control instead: its own name, and the sentence as its hint.
        .accessibilityHidden(true)
    }

    private var labelledControl: some View {
        control.accessibilityHint(Text(detail ?? ""))
    }

    @ViewBuilder private var infoButton: some View {
        if let info { InfoButton(info: info, openAtLaunch: openInfoAtLaunch) }
    }
}

/// An ⓘ that opens a small bubble with the full explanation; a tap outside closes it. Settings (6.2) and the song
/// page (7.6) use it.
struct InfoButton: View {
    let info: SettingInfo
    var openAtLaunch = false
    @State private var shown = false

    var body: some View {
        Button { shown = true } label: {
            Image(systemName: "info.circle")
                .imageScale(.large)
                .frame(width: 32, height: 32)
                // A 44-point target without making the row taller.
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("More about \(info.title)")
        .popover(isPresented: $shown) {
            InfoCard(info: info).presentationCompactAdaptation(.popover)
        }
        .onAppear {
            // Cloud screenshots only: open the bubble once the page has settled.
            if openAtLaunch { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { shown = true } }
        }
    }
}

struct InfoCard: View {
    let info: SettingInfo

    var body: some View {
        // Scrolls only when the text is taller than the space the bubble has (the largest text sizes).
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .frame(idealWidth: 400, maxWidth: 400)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(info.title).font(.headline)
            ForEach(info.lines, id: \.self) { Text($0) }
            ForEach(info.choices, id: \.self) { choice in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(choice.name).fontWeight(.semibold)
                        if choice.chosen {
                            Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityLabel("in use")
                        }
                    }
                    Text(choice.text)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(choice.chosen ? Color.accentColor.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .padding(.horizontal, -8)
                .accessibilityElement(children: .combine)
            }
            if let note = info.note {
                Text(note).foregroundStyle(Color.readableSecondary)
            }
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
    }
}

struct SharedFile: Identifiable {
    let url: URL
    var id: String { url.path }
}

/// Plays 16 clicks; the learner taps any key on each. The median lateness becomes the timing correction.
struct CalibrationView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var running = false
    @State private var count = 0
    @State private var clickTimes: [Int64] = []
    @State private var tapTimes: [Int64] = []
    @State private var sequencer = Sequencer()
    /// Finished trials in this sitting. Nothing is saved until the learner confirms a suggestion (review T9).
    @State private var trials: [TapCalibration.Trial] = []
    @State private var confirming = false

    private var suggestion: TapCalibration.Suggestion {
        TapCalibration.suggestion(trials: trials, currentMs: app.progress.settings.calibrationOffsetMs)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Press any key on the piano exactly with each click. Listen, don't watch the screen.").font(.title3).multilineTextAlignment(.center)
                    Text("This sets a timing correction for grading. It covers the whole loop (the iPad's sound, the piano's connection and your own habit of playing slightly ahead of or behind a click), so it is not a measurement of the piano's delay. Two steady trials that agree are needed before anything changes.")
                        .font(.footnote).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.center)
                    Text(running ? "\(count) / 16" : " ").font(.system(size: 64, weight: .bold, design: .rounded)).monospacedDigit()
                    if !trials.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(trials.enumerated()), id: \.offset) { i, trial in
                                HStack {
                                    Text("Trial \(i + 1)")
                                    Spacer()
                                    Text("\(trial.count) of \(trial.clicks) taps · middle \(trial.medianMs) ms · spread \(trial.spreadMs) ms").monospacedDigit().foregroundStyle(Color.readableSecondary)
                                    Image(systemName: trial.isStable ? "checkmark.circle" : "exclamationmark.triangle").accessibilityLabel(trial.isStable ? "steady" : "too uneven")
                                }
                            }
                        }
                        .font(.subheadline)
                        .padding(12).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
                        suggestionView
                    }
                    Button(running ? "Stop" : (trials.isEmpty ? "Start" : "Another trial")) { running ? stop() : start() }
                        .buttonStyle(.bordered).frame(minHeight: 44).disabled(!app.isPianoConnected)
                    if !app.isPianoConnected {
                        Label { Text("Connect the piano first.") } icon: { Image(systemName: "cable.connector").foregroundStyle(Color.readableSecondary) }
                            .foregroundStyle(.primary)
                    }
                }
                .padding(30)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { stop(); dismiss() } } }
            .confirmationDialog("Change the timing correction?", isPresented: $confirming, titleVisibility: .visible) {
                if case .change(let to, _) = suggestion {
                    Button("Use \(to) ms") { app.progress.settings.calibrationOffsetMs = to; dismiss() }
                }
                Button("Keep \(app.progress.settings.calibrationOffsetMs) ms", role: .cancel) {}
            } message: {
                if case .change(let to, let from) = suggestion {
                    Text("Grading will treat key presses as \(abs(to)) ms \(to >= 0 ? "earlier" : "later") than they arrive, instead of the current \(from) ms. Recordings keep the value they were graded with.")
                }
            }
        }
        .onDisappear { stop() }
    }

    @ViewBuilder private var suggestionView: some View {
        let current = app.progress.settings.calibrationOffsetMs
        switch suggestion {
        case .needMoreTrials:
            Text("One more trial, to check the result repeats.").foregroundStyle(Color.readableSecondary)
        case .change(let to, let from):
            VStack(spacing: 8) {
                Text("Suggested correction: \(to) ms (now \(from) ms)").font(.title3.weight(.semibold))
                Button("Use \(to) ms…") { confirming = true }.buttonStyle(.borderedProminent)
            }
        case .keep(_, let reason):
            Text(keepText(reason, current: current)).foregroundStyle(Color.readableSecondary).multilineTextAlignment(.center)
        }
    }

    private func keepText(_ reason: TapCalibration.KeepReason, current: Int) -> String {
        switch reason {
        case .unstable: return "The taps were too uneven to trust, so the correction stays at \(current) ms. Try again when you can listen without hurrying."
        case .notRepeatable: return "The last two trials disagree, so the correction stays at \(current) ms. Another trial may settle it."
        case .alreadyClose: return "The result matches the current correction (\(current) ms). Nothing to change."
        case .outOfRange: return "The result is outside what the setting allows (−150 to 150 ms). Check the piano's connection; the correction stays at \(current) ms."
        }
    }

    private func start() {
        count = 0; clickTimes = []; tapTimes = []
        running = true
        let beat: Int64 = 600_000
        let start = Clock.nowUs + 800_000
        var items: [Sequencer.Item] = []
        for i in 0..<20 {
            let t = Int64(i) * beat
            items.append(.init(timeUs: t) {
                app.sound.click(accent: i % 4 == 0)
                if i >= 4 { clickTimes.append(start + t); count = i - 3 }
            })
        }
        items.append(.init(timeUs: 20 * beat) { finish() })
        app.practiceHandler = { message, timeUs in if message.type == .noteOn { tapTimes.append(timeUs) } }
        sequencer.start(items: items, startUs: start)
    }

    private func finish() {
        stop()
        trials.append(TapCalibration.trial(clicks: clickTimes, taps: tapTimes))
        count = 0
    }

    private func stop() {
        sequencer.stop()
        running = false
        app.practiceHandler = nil
    }
}
