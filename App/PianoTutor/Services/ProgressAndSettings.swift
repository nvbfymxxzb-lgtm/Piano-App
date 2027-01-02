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
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var tileWidth: CGFloat = 165
    /// Screenshots only (`-uiScreen progress:checks`, `progress:misses`, `progress:practise`): the page to open once;
    /// `progress:lower` scrolls to the calendar, `progress:empty` shows the page before any practice, `progress:quiet`
    /// after a week without any.
    private let launchOption: String?
    @State private var launched = false

    init(launchOption: String? = nil) { self.launchOption = launchOption }

    /// Made-up progress for the two screenshots of an empty week; nil everywhere else.
    private var screenshotProgress: AppProgress? {
        switch launchOption {
        case "empty": return AppProgress()
        case "quiet": return Self.quietWeek
        default: return nil
        }
    }

    /// Practice 9 to 15 days ago and none since.
    private static let quietWeek: AppProgress = {
        var p = AppProgress()
        var ode = SongProgress(songId: "ode-to-joy")
        ode.completedSteps = ["listen", "p0.rh"]
        p.songs[ode.songId] = ode
        for (days, minutes) in [(15, 12.0), (12, 20.0), (9, 8.0)] {
            p.recordPracticeTime(seconds: minutes * 60, gradedRun: false, now: Date().addingTimeInterval(-86_400 * Double(days)))
        }
        return p
    }()

    private var progress: AppProgress { screenshotProgress ?? app.progress }

    private var today: WholeOffer? {
        app.songs.isEmpty ? nil : WholeOffer.make(songs: app.songs, progress: progress, now: Date())
    }

    var body: some View {
        let summary = charts.summary(progress: progress, songs: app.songs, pack: app.pack, token: dayToken)
        NavigationStack(path: $routes) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: CardStyle.spacing) {
                        ProgressTopCards(coach: summary.coach, calendar: summary.calendar, daily: today)
                        if progress.totalGradedRuns > 0 || summary.calendar.practisedDays > 0 {
                            BalancedCards(minWidth: tileWidth, spacing: Space.m) {
                                ForEach(numberTiles(summary)) { NumberTileView(tile: $0) }
                            }
                        }
                        if !summary.songRows.isEmpty { songsCard(summary) }
                        calendarCard(summary)
                        checksCard(summary)
                        if !summary.dueSkills.isEmpty { dueCard(summary) }
                        LazyVGrid(columns: columns(minimum: 340), alignment: .leading, spacing: CardStyle.spacing) {
                            ForEach(summary.tracks) { trackCard($0) }
                        }
                        if !summary.technique.isEmpty { evennessCard(summary) }
                    }
                    .padding(CardStyle.padding)
                    // As wide as the Theory page's cards.
                    .frame(maxWidth: 1000)
                    .frame(maxWidth: .infinity)
                }
                .onAppear { scrollForScreenshot(proxy) }
            }
            .background(CardStyle.page)
            .navigationTitle("Progress")
            .navigationDestination(for: CoachRoute.self) { route in
                switch route {
                case .checks:
                    SavedChecksView(checks: summary.coach.checks, total: progress.totalRetentionChecks,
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

    /// Screenshots only (`-uiScreen progress:lower`): the calendar at the top.
    private func scrollForScreenshot(_ proxy: ScrollViewProxy) {
        guard launchOption == "lower" else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { proxy.scrollTo("calendar", anchor: .top) }
    }

    /// Two columns where they fit, as on the Theory page; one with the largest text. `minimum` must stay under the width
    /// a one-third window leaves (368 for a card, 336 inside one) and over a third of the page's 1,000 points.
    private func columns(minimum: CGFloat) -> [GridItem] {
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: CardStyle.spacing, alignment: .top)]
            : [GridItem(.adaptive(minimum: minimum), spacing: CardStyle.spacing, alignment: .top)]
    }

    // MARK: The cards under the week and today's lesson

    private func songsCard(_ summary: ProgressChartsCache.Summary) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            SongCardHeading(title: "Your songs", systemImage: "music.note.list", color: Color.ink,
                            line: "How far you are, and a passage to practise in each",
                            info: SettingInfo(title: "Your songs", lines: [
                                "A step is ticked when you pass it (a slip or two is allowed), or, for Listen, when you hear it through.",
                                "Fewer or more mistakes compares runs of the same passage, hand and mode.",
                                "The passage under a song opens at the speed you last played it, with your current help settings.",
                            ]))
            LazyVGrid(columns: columns(minimum: 320), alignment: .leading, spacing: Space.xl) {
                ForEach(summary.songRows) { row in
                    if let song = app.song(row.id) {
                        ProgressSongRow(song: song, row: row, passage: summary.coach.rows[row.id])
                    }
                }
            }
        }
        .pageCard()
    }

    private func calendarCard(_ summary: ProgressChartsCache.Summary) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SongCardHeading(title: "Practice calendar", systemImage: "calendar", color: Color.ink)
            PracticeCalendarView(calendar: summary.calendar).equatable()
        }
        .pageCard()
        .id("calendar")
    }

    private func checksCard(_ summary: ProgressChartsCache.Summary) -> some View {
        let p = progress
        return VStack(alignment: .leading, spacing: Space.m) {
            // Review T12: no single percentage across unlike tasks. Later unassisted checks (what stayed) are shown
            // apart from practice runs (building it up); a song's own trend compares like with like.
            SongCardHeading(title: "How cleanly you play", systemImage: "checkmark.seal", color: Color.ink,
                            info: SettingInfo(title: "How cleanly you play", lines: [
                                "A check is your first run of a passage without help on a new day, at least as fast as on an earlier day. A slower warm-up first does not stop it counting.",
                                "Practice runs mix easy and hard passages, so compare the runs of one song under Your songs instead.",
                                "Runs stopped by a disconnect, or that could not be graded, are not counted.",
                                "Playing a passage correctly several times tends to stick better than playing it many times with mistakes.",
                            ]))
            if p.totalGradedRuns > 0 {
                VStack(alignment: .leading, spacing: Space.xs) {
                    if p.totalRetentionChecks > 0 {
                        Text(ProgressScreen.laterCheckLead(passes: p.totalRetentionPasses, checks: p.totalRetentionChecks))
                            .font(.headline)
                        Text("A check is a passage played without help on a later day.")
                            .foregroundStyle(Color.readableSecondary)
                        LaterChecksChartView(data: summary.laterChecks).equatable()
                    } else {
                        Text("Come back to a passage on another day and play it without help: that shows what has stayed.")
                            .foregroundStyle(Color.readableSecondary)
                    }
                    Text("Practice runs so far: \(p.totalPassedRuns) passed of \(p.totalGradedRuns), \(p.totalErrorFreeRuns) with no mistakes.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    if p.totalErrorFreeTrackedRuns < p.totalGradedRuns {
                        Text("Runs from before this was counted separately (\(p.totalGradedRuns - p.totalErrorFreeTrackedRuns)) show as passes only.")
                            .font(.footnote).foregroundStyle(Color.readableSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                if !summary.coach.checks.isEmpty {
                    Divider()
                    NavigationLink(value: CoachRoute.checks) {
                        CardLinkLabel(title: "See saved checks by passage", systemImage: "list.bullet")
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("After a few graded runs, this shows how many had no mistakes.")
                    .foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .pageCard()
    }

    private func dueCard(_ summary: ProgressChartsCache.Summary) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SongCardHeading(title: "Due for review", systemImage: "arrow.clockwise", color: Color.ink)
            CardRows(summary.dueSkills.filter { $0.lesson != nil }) { due in
                if let lesson = due.lesson {
                    NavigationLink { LessonView(lesson: lesson) } label: {
                        CardLinkLabel(title: due.skill.title, systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .pageCard()
    }

    private func trackCard(_ group: ProgressChartsCache.TrackSkills) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            // The Theory page's names for its two halves.
            SongCardHeading(title: group.track.tabTitle, systemImage: LessonTrackLook(group.track).symbol,
                            color: LessonTrackLook(group.track).color, line: "The skills its lessons teach")
            CardRows(group.started) { skillRow($0, progress.skills[$0.id]) }
            if !group.waiting.isEmpty {
                DisclosureGroup {
                    CardRows(group.waiting) { skillRow($0, nil) }
                } label: {
                    Text("\(group.waiting.count) skill\(group.waiting.count == 1 ? "" : "s") not started").frame(minHeight: 44)
                }
            }
        }
        .pageCard()
    }

    private func skillRow(_ skill: Skill, _ saved: SkillProgress?) -> some View {
        HStack {
            Text(skill.title).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s)
            skillState(saved)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func evennessCard(_ summary: ProgressChartsCache.Summary) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SongCardHeading(title: "How evenly you play", systemImage: "metronome", color: Color.ink,
                            line: "Your last clean runs. A smaller number is more even; compare runs of one song at one speed.")
            CardRows(summary.technique) { line in
                HStack {
                    Text(line.title).lineLimit(1)
                    Spacer()
                    if let t = line.timing { Text(t).monospacedDigit() }
                    if let l = line.legato { Text(l).monospacedDigit().foregroundStyle(Color.readableSecondary) }
                }
                .font(.subheadline)
                .frame(minHeight: 36)
            }
        }
        .pageCard()
    }

    /// Four totals, each said only here: the week's minutes are in the week card, the checks in their own.
    private func numberTiles(_ summary: ProgressChartsCache.Summary) -> [NumberTile] {
        let days = summary.tiles.daysThisMonth
        return [
            NumberTile(id: "days", value: "\(days)", atLeast: summary.tiles.daysThisMonthAtLeast,
                       label: days == 1 ? "day practised this month" : "days practised this month"),
            NumberTile(id: "time", value: duration(progress.practiceSeconds), atLeast: false, label: "practised in all"),
            NumberTile(id: "songs", value: "\(summary.songsStarted)", atLeast: false, label: "of \(app.songs.count) songs started"),
            NumberTile(id: "lessons", value: "\(summary.lessonsFinished)", atLeast: false,
                       label: "of \(summary.lessonCount) lessons finished"),
        ]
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

struct NumberTileView: View {
    let tile: NumberTile

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if tile.atLeast { Text("at least").font(.caption.weight(.semibold)).foregroundStyle(Color.readableSecondary) }
            Text(tile.value)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)   // blue is only for what can be tapped (UX plan 8.2)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(tile.label)
                .font(.subheadline)
                .foregroundStyle(Color.readableSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .rowCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.atLeast ? "At least " : "")\(tile.value) \(tile.label)")
    }
}

/// Settings: one page with what is changed from day to day, and a row for each set of things chosen once
/// (`SettingsMore`). Before 23 December 2026 all of it, some 24 rows, was one long list.
struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    /// For the cloud build's screenshots only: `info` opens the ⓘ of Hands, `end` scrolls to the last line.
    var launchOption: String? = nil

    var body: some View {
        ScrollViewReader { proxy in
            page.onAppear {
                guard launchOption == "end" else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { proxy.scrollTo(SettingsMore.about, anchor: .top) }
            }
        }
    }

    private var page: some View {
        let settings = $app.progress.settings
        let current = app.progress.settings
        return SettingsPage(title: "Settings") {
            Section {
                NavigationLink { ConnectionView() } label: {
                    LabeledContent("Piano", value: app.isPianoConnected ? "Connected" : "Not connected")
                }
            }
            Section {
                // The practice screen's names and words for the same two settings: one thing, one name.
                SettingRow(title: "Hints", detail: current.helpLevel.shortExplanation,
                           info: SettingInfo(title: "Hints",
                                             choices: HelpLevel.allCases.map { .init(name: $0.shortTitle, text: $0.explanation, chosen: $0 == current.helpLevel) },
                                             note: "Used in Wait for me. In time does not show note names while you play."),
                           stacksWhenNarrow: true) {
                    Picker("Hints", selection: settings.helpLevel) {
                        ForEach(HelpLevel.allCases, id: \.self) { Text($0.shortTitle).tag($0) }
                    }
                    .settingPicker()
                }
                SettingRow(title: "Hands", detail: current.handGuide.shortExplanation,
                           info: SettingInfo(title: "Hands",
                                             choices: HandGuideLevel.allCases.map { .init(name: $0.practiceTitle, text: $0.explanation, chosen: $0 == current.handGuide) }),
                           openInfoAtLaunch: launchOption == "info", stacksWhenNarrow: true) {
                    Picker("Hands", selection: settings.handGuide) {
                        ForEach(HandGuideLevel.allCases, id: \.self) { Text($0.practiceTitle).tag($0) }
                    }
                    .settingPicker()
                }
                SettingRow(title: "The line above the keys", detail: current.handHints.shortExplanation,
                           info: SettingInfo(title: "The line above the keys",
                                             choices: HandHintStyle.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.handHints) },
                                             note: "It says where each hand goes, and when to move it. It does not show when Hands is off."),
                           stacksWhenNarrow: true) {
                    Picker("The line above the keys", selection: settings.handHints) {
                        ForEach(HandHintStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .settingPicker()
                }
                SettingRow(title: "Chords must sound together",
                           detail: "Off lets a chord's notes come in any order, which is easier while it is new.",
                           info: SettingInfo(title: "Chords must sound together", lines: [
                               "On: the notes of a chord have to land at nearly the same moment. Off: any order is fine, which is easier while a chord is new.",
                           ])) {
                    Toggle("Chords must sound together", isOn: settings.strictChords).labelsHidden()
                }
                SettingRow(title: "Metronome", detail: "Clicks the beat while you play In time.") {
                    Toggle("Metronome", isOn: settings.metronomeOn).labelsHidden()
                }
                SettingRow(title: "Hear the other hand", detail: "While you practise one hand, the app plays the other.") {
                    Toggle("Hear the other hand", isOn: settings.accompanyOtherHand).labelsHidden()
                }
                SettingRow(title: "Say each step aloud", detail: "In a lesson, before each turn. Never while music plays.") {
                    Toggle("Say each step aloud", isOn: settings.saysSteps).labelsHidden()
                }
            } header: { SettingsHeading("While you practise") } footer: {
                SettingsFooter("Hints and Hands are buttons on the practice screen too. There, \u{201C}My settings\u{201D} means the ones chosen here. Until January 2027 they were called \u{201C}Help while finding notes\u{201D} and \u{201C}Hand guide\u{201D} here.")
            }
            Section {
                SettingRow(title: "Music size", detail: current.musicSize.shortExplanation,
                           info: SettingInfo(title: "Music size",
                                             choices: MusicSize.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.musicSize) },
                                             note: "The iPad's text size also scales the music."),
                           stacksWhenNarrow: true) {
                    Picker("Music size", selection: settings.musicSize) {
                        ForEach(MusicSize.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .settingPicker()
                }
                SettingRow(title: "Chord names above the music") {
                    Toggle("Chord names above the music", isOn: settings.showChordNames).labelsHidden()
                }
                SettingRow(title: "Hint box under the music",
                           detail: "The chord, its place in the key, and a fingering tip. Worked out by the app, not checked by a teacher.") {
                    Toggle("Hint box under the music", isOn: settings.showChordHints).labelsHidden()
                }
                SettingRow(title: "Note names on the keys", detail: "Always, not only as a hint.") {
                    Toggle("Note names on the keys", isOn: settings.showNoteNames).labelsHidden()
                }
            } header: { SettingsHeading("On the screen") }
            Section {
                ForEach(SettingsMore.allCases, id: \.self) { page in
                    NavigationLink { page.destination } label: { SettingsMoreRow(page: page) }
                }
            } header: { SettingsHeading("More settings") } footer: {
                if let line = Self.versionLine {
                    SettingsFooter(line)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 20)
                }
            }
        }
    }

    /// Says whether the newest version is on the iPad: the day is that of the code, which the installer downloads.
    /// Without that day, or with an impossible one, nothing rather than a wrong date.
    private static let versionLine: String? = AppModel.versionDate.map {
        "This version: \($0.formatted(date: .long, time: .omitted)), the day of its newest change."
    }
}

/// The pages behind Settings' "More settings" rows: things chosen once, or needed now and then.
enum SettingsMore: String, CaseIterable {
    case piano, hands, noted, backup, about

    var title: String {
        switch self {
        case .piano: return "Piano sound and timing"
        case .hands: return "Your hands and your level"
        case .noted: return "Things you noted"
        case .backup: return "Backup and reset"
        case .about: return "About and diagnostics"
        }
    }

    /// What is inside, so nobody has to open every page to find a setting.
    var detail: String {
        switch self {
        case .piano: return "Key Touch, demonstrations on the piano, timing correction"
        case .hands: return "Hand size, find your starting point again, easier versions"
        case .noted: return "Spots you marked with the flag, to open again or send"
        case .backup: return "Save, restore or clear your progress"
        case .about: return "Where the music comes from, and a file for tuning the grading"
        }
    }

    var symbol: String {
        switch self {
        case .piano: return "pianokeys"
        case .hands: return "hand.raised"
        case .noted: return "list.bullet.clipboard"
        case .backup: return "externaldrive"
        case .about: return "info.circle"
        }
    }

    @ViewBuilder var destination: some View {
        switch self {
        case .piano: PianoSettings()
        case .hands: HandSettings()
        case .noted: NotedSpotsPage()
        case .backup: BackupSettings()
        case .about: AboutSettings()
        }
    }
}

private struct SettingsMoreRow: View {
    let page: SettingsMore
    @ScaledMetric(relativeTo: .body) private var symbolWidth = 28.0

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: page.symbol).foregroundStyle(Color.brand).frame(width: symbolWidth).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(page.title)
                Text(page.detail).font(.subheadline).foregroundStyle(Color.readableSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The frame of every Settings page.
///
/// The page's width decides once whether wide controls go under their words (`SettingRow`). It is measured outside
/// the list, so no row's height depends on its own layout: the one-third-width screenshot `12d` came out blank, a
/// layout loop being the likely cause (UX plan 7.8; one of those crashed the Progress page, 5.6).
struct SettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geometry in
            Form { content }
                .paperPage()
                .environment(\.settingsAreNarrow, geometry.size.width < SettingsNarrowKey.width)
        }
        .navigationTitle(title)
    }
}

/// The words under a group of settings, in a size and a colour to read at arm's length: the system's own are the
/// smallest and palest on the page.
struct SettingsFooter: View {
    let words: String
    init(_ words: String) { self.words = words }

    var body: some View {
        Text(words).font(.subheadline).foregroundStyle(Color.readableSecondary)
    }
}

/// The name over a group of settings, as dark as the small print under it: the system's own grey is too pale to read.
struct SettingsHeading: View {
    let words: String
    init(_ words: String) { self.words = words }

    var body: some View { Text(words).foregroundStyle(Color.readableSecondary) }
}

/// The chosen value in the app's blue, like everything that can be tapped: in grey it looked switched off.
private struct SettingPicker: ViewModifier {
    @Environment(\.settingsAreNarrow) private var narrow
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        content.labelsHidden().tint(Color.brand)
            // All of the word: with large text in a narrow window the system cut "Numbers" down to "Nu…ers".
            .fixedSize()
            // There the longest value and its ⓘ just fit in the row at this size; the sentence above grows further.
            .dynamicTypeSize(narrow ? min(typeSize, .accessibility1) : typeSize)
    }
}

private extension View {
    func settingPicker() -> some View { modifier(SettingPicker()) }
}

private struct PianoSettings: View {
    @EnvironmentObject private var app: AppModel
    @State private var calibrating = false

    var body: some View {
        let settings = $app.progress.settings
        SettingsPage(title: SettingsMore.piano.title) {
            Section {
                SettingRow(title: "Play demonstrations on the piano") {
                    Toggle("Play demonstrations on the piano", isOn: settings.demoThroughPiano).labelsHidden()
                }
                SettingRow(title: "Key Touch setting on the piano",
                           detail: "Loudness figures depend on it, so keep it the same while you track your progress.",
                           stacksWhenNarrow: true) {
                    TextField("For your notes", text: settings.keyTouchNote)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 240)
                        .accessibilityLabel("Key Touch setting on the piano, for your notes")
                }
            } header: { SettingsHeading("Sound") }
            Section {
                Stepper("Timing correction: \(app.progress.settings.calibrationOffsetMs) ms", value: settings.calibrationOffsetMs, in: -150...150, step: 5)
                Button("Measure it") { calibrating = true }
            } header: { SettingsHeading("Timing") } footer: {
                SettingsFooter("If the app keeps saying you are late when you feel on time, measure the delay: tap along with the clicks and the app sets the correction.")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $calibrating) { CalibrationView() }
    }
}

/// What the app knows about the learner: the size of the hands, and where to start. Two pages until 1 January 2027.
private struct HandSettings: View {
    @EnvironmentObject private var app: AppModel
    @State private var showPlacement = false

    var body: some View {
        let settings = $app.progress.settings
        let current = app.progress.settings
        SettingsPage(title: SettingsMore.hands.title) {
            Section {
                SettingRow(title: "Hand size", detail: current.handSize.shortExplanation,
                           info: SettingInfo(title: "Hand size",
                                             choices: HandSize.allCases.map { .init(name: $0.title, text: $0.explanation, chosen: $0 == current.handSize) }),
                           stacksWhenNarrow: true) {
                    Picker("Hand size", selection: settings.handSize) {
                        ForEach(HandSize.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .settingPicker()
                }
            } header: { SettingsHeading("Your hands") }
            Section {
                Button("Find my starting point again") { showPlacement = true }
            } header: { SettingsHeading("Your level") }
            Section {
                SettingRow(title: "Melody first (easier versions)",
                           detail: "Song pages offer the melody alone, then with one bass note per bar, before the full piece.",
                           info: SettingInfo(title: "Melody first (easier versions)", lines: [
                               "Some song pages offer the melody alone, then the melody with one bass note per bar, before the full piece. Off hides them.",
                           ])) {
                    Toggle("Melody first (easier versions)", isOn: settings.easierWaysIn).labelsHidden()
                }
            } header: { SettingsHeading("Easier versions") }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPlacement) { PlacementView() }
    }
}

private struct BackupSettings: View {
    @EnvironmentObject private var app: AppModel
    @State private var confirmReset = false
    @State private var file = FileToShare()
    @State private var showRestorePicker = false
    @State private var pendingRestore: AppProgress?
    /// What in that backup was damaged and is left out.
    @State private var restoreLost: [String] = []

    var body: some View {
        SettingsPage(title: SettingsMore.backup.title) {
            Section {
                // Two buttons in one row: both borderless, or a tap anywhere in the row would press both.
                HStack(spacing: 12) {
                    Button { file.make { try app.makeProgressBackup() } } label: {
                        Text("Save a backup of my progress").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    InfoButton(info: SettingInfo(title: "What a backup holds", lines: [
                        "The backup holds song steps, lesson answers, skill reviews, settings, the songs you made from their chords and the things you noted. Imported songs and recordings are not in it: keep your MusicXML files, and export diagnostics separately if you need the recordings.",
                    ]))
                }
                Button("Restore progress from a backup") { showRestorePicker = true }
                Button("Reset all progress", role: .destructive) { confirmReset = true }
            } header: { SettingsHeading("Your progress") } footer: {
                SettingsFooter("Progress is stored only on this iPad, and deleting the app deletes it, so save a backup to Files or iCloud Drive now and then.")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Reset all progress?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { app.resetProgress() }
        } message: { Text(ProgressResetText.message) }
        .fileImporter(isPresented: $showRestorePicker, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                do {
                    let backup = try app.readProgressBackup(from: url)
                    restoreLost = backup.lost
                    pendingRestore = backup.progress
                }
                catch { file.error = (error as? ProgressStore.ImportError)?.description ?? "The backup could not be read." }
            case .failure(let error):
                if !SongsView.isCancellation(error) { file.error = "The backup could not be opened." }
            }
        }
        .confirmationDialog("Replace your current progress with this backup?",
                            isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }), titleVisibility: .visible) {
            Button("Replace", role: .destructive) { if let backup = pendingRestore { app.replaceProgress(with: backup) }; pendingRestore = nil }
        } message: {
            Text(restoreText)
        }
        .sharing($file)
    }

    private var restoreText: String {
        var text = "The backup has \(pendingRestore?.songs.count ?? 0) songs and \(pendingRestore?.lessons.count ?? 0) lessons."
        if !restoreLost.isEmpty { text += " \(ProgressStore.lostText(restoreLost)) in it could not be read and will be missing." }
        text += " Your current progress will be replaced."
        if !app.progress.chordSongs.isEmpty { text += " Songs you made from their chords on this iPad stay." }
        if !app.progress.notedSpots.isEmpty { text += " Things you noted on this iPad stay." }
        return text
    }
}

private struct AboutSettings: View {
    @EnvironmentObject private var app: AppModel
    @State private var file = FileToShare()
    @State private var confirmDiagnostics = false

    var body: some View {
        SettingsPage(title: SettingsMore.about.title) {
            Section {
                Text("Sheet music is drawn with OpenSheetMusicDisplay (BSD 3-Clause licence). Songs are public-domain compositions arranged for this app. Lessons are drafts that have not been reviewed by a teacher.")
                    .font(.footnote).foregroundStyle(Color.readableSecondary)
            } header: { SettingsHeading("About") }
            Section {
                Button("Export diagnostics (\(app.recordingCount) recordings)") { confirmDiagnostics = true }
                    .disabled(app.recordingCount == 0)
            } header: { SettingsHeading("Diagnostics") } footer: {
                SettingsFooter("A file with your recent runs so the grading can be tuned to your piano. You choose where it goes; the app never sends it anywhere by itself.")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("What the diagnostics file contains", isPresented: $confirmDiagnostics, titleVisibility: .visible) {
            Button("Create the file") { file.make { try app.makeDiagnostics() } }
        } message: {
            Text("\(app.recordingCount) recordings of your playing: every key you pressed, when, and how hard, plus the pedal; the notes of each song; any grades you marked as seeming wrong, with your note; your settings, including anything you typed in the Key Touch note; the MIDI device names (\((app.midi.sourceNames + app.midi.destinationNames).joined(separator: ", ").isEmpty ? "none connected" : (app.midi.sourceNames + app.midi.destinationNames).joined(separator: ", "))); the iPad model and iPadOS version. No audio, no name or account details.")
        }
        .sharing($file)
    }
}

/// A file a Settings page has made to be saved or sent, or why it could not be made.
struct FileToShare {
    var url: URL?
    var error: String?

    mutating func make(_ write: () throws -> URL) {
        do { url = try write() } catch { self.error = "The file could not be created: \(error.localizedDescription)" }
    }
}

extension View {
    func sharing(_ file: Binding<FileToShare>) -> some View {
        self
        .sheet(item: Binding(get: { file.wrappedValue.url.map(SharedFile.init) }, set: { file.wrappedValue.url = $0?.url })) { shared in
            NavigationStack {
                VStack(spacing: 18) {
                    Image(systemName: "doc.text").font(.largeTitle).foregroundStyle(Color.readableSecondary).accessibilityHidden(true)
                    Text(shared.url.lastPathComponent).font(.headline).multilineTextAlignment(.center)
                    ShareLink(item: shared.url) {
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
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { file.wrappedValue.url = nil } } }
            }
            .presentationDetents([.medium])
        }
        .alert("Something went wrong", isPresented: Binding(get: { file.wrappedValue.error != nil }, set: { if !$0 { file.wrappedValue.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(file.wrappedValue.error ?? "") }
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

extension EnvironmentValues {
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
                .background(choice.chosen ? Color.brand.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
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
