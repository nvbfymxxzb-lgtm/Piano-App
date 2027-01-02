import SwiftUI
import PianoCore

@main
struct PianoTutorApp: App {
    @StateObject private var app = AppModel()
    @AppStorage("didOnboard") private var didOnboard = false
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Large screen titles in the iPad's serif (UX plan 8.2), set before the first navigation bar is made.
        NavigationTitleLook.apply()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environmentObject(app.held)
                .alert(app.loadProblem != nil ? "Some progress was damaged" : "Not saved",
                       isPresented: Binding(get: { app.loadProblem != nil || app.saveProblem != nil },
                                            set: { if !$0 { if app.loadProblem != nil { app.loadProblem = nil } else { app.saveProblem = nil } } })) {
                    Button("OK", role: .cancel) {}
                } message: { Text(app.loadProblem ?? app.saveProblem ?? "") }
                .sheet(isPresented: Binding(get: { !didOnboard && LaunchScreen.requested == nil }, set: { if !$0 { didOnboard = true } })) {
                    WelcomeView { didOnboard = true }
                        .environmentObject(app)
                        .environmentObject(app.held)
                        .presentationDetents([.large])
                        .presentationDragIndicator(.hidden)
                }
                // Save as soon as the app is switched away from, not half a second later.
                .onChange(of: scenePhase) { _, phase in if phase != .active { app.saveNow() } }
                // Outermost, so the welcome sheet above is inside it too (UX plan 8.2).
                .appLook()
        }
    }
}

/// Opens one screen directly when the app is launched with `-uiScreen <name>`.
/// Used by the cloud build to take screenshots; it has no effect in normal use.
enum LaunchScreen {
    static var requested: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiScreen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    /// `-uiScreen lesson:<id>@end` opens a lesson at its end.
    static var lessonEnd: Bool { requested.map { $0.hasPrefix("lesson:") && $0.hasSuffix("@end") } ?? false }
    static var landscape: Bool { ProcessInfo.processInfo.arguments.contains("-uiLandscape") }
    /// Draws the screen in a one-third iPad width, the layout Split View uses. The simulator cannot open Split View itself.
    static var narrow: Bool { ProcessInfo.processInfo.arguments.contains("-uiNarrow") }
    /// Lays the screen out at the iPad's landscape size, scaled down to fit the portrait screen. The cloud simulator does
    /// not turn sideways for screenshots, and the practice screen is mostly used sideways on a music stand.
    static var landscapePreview: Bool { ProcessInfo.processInfo.arguments.contains("-uiLandscapePreview") }
    /// `-uiPreviewSize 1194x834` lays the screen out at another iPad's size (an 11-inch or mini held sideways), scaled
    /// to fit the simulator's screen, for screenshots of screens the cloud build has no simulator for.
    static var previewSize: CGSize? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiPreviewSize"), i + 1 < args.count else { return nil }
        let parts = args[i + 1].split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? CGSize(width: parts[0], height: parts[1]) : nil
    }
    /// A sheet keeps the simulator's own upright size whatever `-uiPreviewSize` says. For a sideways size, about the room
    /// a page sheet has there: the iPad's height less the edges, and no wider than a page.
    static var sidewaysSheet: CGSize? {
        guard let size = previewSize, size.width > size.height else { return nil }
        return CGSize(width: min(704, size.width), height: size.height - 60)
    }
    /// Starts a run and leaves it waiting, so a screenshot can show the screen while playing.
    static var holdPlaying: Bool { ProcessInfo.processInfo.arguments.contains("-uiHoldPlaying") }
    /// Opens the practice screen's hand, mode and speed panel (narrow and large-text layouts), or the list of warm-ups on
    /// the lesson's opening page, for a screenshot.
    static var openChoices: Bool { ProcessInfo.processInfo.arguments.contains("-uiOpenChoices") }
    /// `-uiLessonSearch <words>`: the Learn page opens with this search, for its picture.
    static var lessonSearch: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiLessonSearch"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    /// `-uiWarmUpRow <id>`: the list of warm-ups scrolls to this one, for its picture.
    static var warmUpRow: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiWarmUpRow"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    /// `-uiLongAtPiano`: the learner has played for more than twenty minutes when the app opens, for the last page's picture.
    static var longAtPiano: Bool { ProcessInfo.processInfo.arguments.contains("-uiLongAtPiano") }
    static var sampleProgress: Bool { ProcessInfo.processInfo.arguments.contains("-uiSampleProgress") }

    /// `-uiAutoPlay <script>` plays a scripted performance into the practice screen through the same path real MIDI uses.
    /// Scripts: `wait-one-slip`, `wait-no-mistakes`, `wait-disconnect`, `wait-reconnect`, `rhythm-mistake`, `rhythm-one-slip`, `rhythm-pedal-held`,
    /// `rhythm-late-disconnect`, `wait-help-me-fix` (a slip, the drill, the passage again), `wait-help-me-fix-open` (stays in
    /// the drill), `just-play-…` (`autoPlayJustPlay`), `by-heart-…` (`autoPlayByHeart`), `lead-…` (`autoPlayLead`), `touch-…` (`TouchRobot`, and `touch-hint` here), `whole-…` (`WholeRobot`). Used only by the cloud build, which checks what each run saved.
    static var autoPlay: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiAutoPlay"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var simulatedPiano: Bool { autoPlay != nil || perfRun }
    /// `-perfRun` (with `-uiScreen practice:<song> -uiHandGuide full`) runs the speed check in `PerfProbe`:
    /// a scripted In time run that records draw time, key-to-screen time and stutters. Used only by the cloud build.
    static var perfRun: Bool { ProcessInfo.processInfo.arguments.contains("-perfRun") }

    /// `-uiHandGuide full` (or `light` or `off`) sets the hand guide before the first screen, so a screenshot can show it.
    static var handGuide: HandGuideLevel? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiHandGuide"), i + 1 < args.count else { return nil }
        return HandGuideLevel(rawValue: args[i + 1])
    }

    /// `-uiHandHints short` (or `sentences`) sets Settings' "The line above the keys" before the first screen, for the screenshots.
    static var handHints: HandHintStyle? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiHandHints"), i + 1 < args.count else { return nil }
        return HandHintStyle(rawValue: args[i + 1])
    }

    /// `-uiSongsFull` shows the Songs page in full use: a level 3 learner with songs finished, under way and due for
    /// review, and an imported song. Set before the first screen, as saved progress is, and never saved
    /// (`AppModel.saveNow`). It needs `-uiScreen songs` too, which only the cloud build passes.
    static var songsFull: Bool { requested == "songs" && ProcessInfo.processInfo.arguments.contains("-uiSongsFull") }

    /// `-uiLearnSample` shows the Learn page to a learner well under way: some groups finished, some begun. Like
    /// `-uiSongsFull`, made up, set before the first screen and never saved, and only with `-uiScreen theory`.
    static var learnSample: Bool { requested?.hasPrefix("theory") == true && ProcessInfo.processInfo.arguments.contains("-uiLearnSample") }

    static func learnProgress(_ pack: ContentPack) -> AppProgress {
        var p = AppProgress()
        for (unit, count) in [("P0", 9), ("P1", 9), ("P6", 9), ("P2", 5), ("M1", 9), ("M2", 1)] {
            for lesson in pack.units.first(where: { $0.id == unit })?.lessons.prefix(count) ?? [] {
                p.lessons[lesson.id, default: LessonProgress()].completed = true
            }
        }
        for lesson in TouchLessons.pack?.lessons.prefix(2) ?? [] { p.touch[lesson.id] = TouchProgress(times: 1) }
        for rung in WarmUpRung.all.prefix(3) {
            p.wholeLesson.rungs[rung.id, default: .init()].days = (0..<rung.days).map { "2026-12-0\($0 + 1)" }
        }
        return p
    }

    static func fullSongs(_ bundled: [SongEntry]) -> (songs: [SongEntry], progress: AppProgress) {
        var p = AppProgress()
        p.placement = PlacementProfile(adjustment: 2)
        func add(_ id: String, steps: Int?, daysAgo: Double, due: Bool = false) {
            guard let song = bundled.first(where: { $0.id == id }) else { return }
            var s = SongProgress(songId: id)
            s.completedSteps = Set(song.steps.prefix(steps ?? song.steps.count).map(\.id))
            s.lastPracticed = Date().addingTimeInterval(-86_400 * daysAgo)
            if due {
                s.reviewBox = 1
                s.nextReview = Date().addingTimeInterval(-3_600 * daysAgo)
            }
            p.songs[id] = s
        }
        add("ode-to-joy", steps: nil, daysAgo: 9, due: true)
        add("first-spark", steps: nil, daysAgo: 8, due: true)
        add("amazing-grace", steps: nil, daysAgo: 7)
        add("canon-in-d", steps: 6, daysAgo: 1)
        add("night-drive", steps: 4, daysAgo: 2)
        add("penny-rag", steps: 3, daysAgo: 3)
        var songs = bundled
        if var score = bundled.first(where: { $0.id == "auld-lang-syne" })?.score {
            score.title = "A waltz from a file"
            score.composer = ""
            songs.append(SongEntry(id: "sample-import", origin: .imported, about: "Imported from waltz.musicxml.", score: score))
        }
        if let id = p.finishChordSong("sample", sheet: .example, way: .broken), let song = p.chordSongs["sample"]?.entry() {
            songs.append(song)
            p.songs[id] = SongProgress(songId: id)
        }
        return (songs, p)
    }

    /// Made-up progress so screenshots of the Progress and Songs screens have something to show.
    static func makeSampleProgress(mastery: Bool = false) -> AppProgress {
        var p = AppProgress()
        let past = Date().addingTimeInterval(-86_400 * 2)
        func report(_ result: AttemptResult, errors: Int) -> AttemptReport {
            AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 40, matchedCount: 40 - errors, missedCount: errors, extraCount: 0, wrongCount: 0,
                          onTimeCount: 36, excludedCount: 0, assisted: false, result: result, troubleMeasures: errors > 0 ? [9, 10] : [], meanOnsetErrorUs: nil)
        }
        func daysAgo(_ d: Int) -> Date { Date().addingTimeInterval(-86_400 * Double(d)) }
        // The same passage on several days, so the first run of each later day counts as a later check (Progress chart).
        let odePassage = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .both, mode: .rhythm, tempoPercent: 80, helpLevel: "little")
        let saintsPassage = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .right, mode: .rhythm, tempoPercent: 80, helpLevel: "little")
        var ode = SongProgress(songId: "ode-to-joy")
        for (e, d) in zip([7, 5, 4, 4, 2, 1], [20, 20, 13, 13, 9, 9]) { ode.record(report(.fail, errors: e), context: odePassage, now: daysAgo(d)) }
        for d in [6, 6, 3, 3, 2] { ode.record(report(.pass, errors: 0), context: odePassage, now: daysAgo(d)) }
        ode.completedSteps = ["listen", "p0.rh", "p0.lh", "p0.both.wait"]
        if !ProcessInfo.processInfo.arguments.contains("-uiPassageReviews") {
            ode.recordFullRun(passed: true, now: past)
        }
        if mastery {
            var phrase = odePassage
            phrase.tempoPercent = 100
            ode.record(report(.pass, errors: 0), context: phrase, now: daysAgo(1))
            phrase.firstMeasure = 4
            phrase.lastMeasure = 7
            phrase.noteNamesShown = true
            ode.record(report(.pass, errors: 0), context: phrase)
            phrase.firstMeasure = 8
            phrase.lastMeasure = 11
            phrase.noteNamesShown = false
            phrase.tempoPercent = 60
            ode.record(report(.pass, errors: 0), context: phrase, now: daysAgo(1))
            phrase.tempoPercent = 80
            ode.record(report(.fail, errors: 4), context: phrase)
        }
        ode.userRating = 2
        p.songs[ode.songId] = ode
        var saints = SongProgress(songId: "when-the-saints")
        for (e, d) in zip([3, 2, 0, 1, 0, 0], [15, 15, 8, 8, 4, 4]) {
            saints.record(report(e == 0 ? .pass : .fail, errors: e), context: saintsPassage, now: daysAgo(d))
        }
        saints.completedSteps = ["listen", "p0.rh"]
        saints.userRating = 3
        p.songs[saints.songId] = saints
        // Minutes per day for the Progress calendar: every shade appears.
        for (d, minutes) in [(20, 25), (15, 12), (13, 31), (9, 8), (8, 18), (6, 42), (4, 3), (3, 22), (2, 15)] {
            p.recordPracticeTime(seconds: Double(minutes * 60), gradedRun: true, now: daysAgo(d))
        }
        p.practiceSeconds = 3 * 3600 + 25 * 60
        return p
    }
}

struct DirectScreen: View {
    @EnvironmentObject private var app: AppModel
    let name: String

    var body: some View {
        let parts = name.split(separator: ":", maxSplits: 1).map(String.init)
        let id = parts.count > 1 ? parts[1] : ""
        Group {
            switch parts[0] {
            case "song":
                // song:<id>, or song:<id>@easier to open scrolled to the "Easier ways in" section; @outline to "How this
                // piece is built", @parts the same with "Part by part" open; @new to "Learn the hard parts first";
                // @offer with the hard parts' offer open, as Start shows it before a step-up song.
                let bits = id.split(separator: "@").map(String.init)
                let target = bits.count > 1 ? ["easier": "easy.melody", "outline": "outline", "parts": "outline.parts", "new": "new",
                                               "offer": "offer"][bits[1]] : nil
                if let song = app.song(bits.first ?? "") {
                    NavigationStack { SongDetailView(song: song, scrollTarget: target) }
                }
            // own:<page>, the pages of a song made from its chords (`OwnSongLaunchScreen`).
            case "own": OwnSongLaunchScreen(page: id)
            // lead:<song>, a lesson in which the app leads, and the pages around it (`LeadLaunchScreen`).
            case "lead": LeadLaunchScreen(page: id)
            // touch:<kind>[@song], a touch lesson (`TouchLaunchScreen`).
            case "touch": TouchLaunchScreen(page: id)
            case "mastery":
                if let song = app.song(id) { NavigationStack { SongMasteryMapView(song: song) } }
            case "practice":
                let bits = id.split(separator: "@").map(String.init)
                if let song = app.song(bits[0]) {
                    // practice:<id>@easy1 (melody only) or @easy2 (melody and bass) opens an easier step.
                    let easierIndex = bits.count > 1 ? ["easy1": 0, "easy2": 1][bits[1]] : nil
                    if bits.count > 1, bits[1] == "play" {
                        // practice:<id>@play opens the song as its page's Just play does.
                        NavigationStack { PracticeView(app: app, song: song, justPlay: true) }
                    } else if bits.count > 1, bits[1] == "heart" {
                        // practice:<id>@heart opens it to be learned by heart, as the button on its page does.
                        NavigationStack { PracticeView(app: app, song: song, byHeart: true) }
                    } else if let easierIndex, let versions = app.easierVersions(for: song), versions.steps.indices.contains(easierIndex) {
                        NavigationStack { PracticeView(app: app, song: song, easier: versions.steps[easierIndex]) }
                    } else {
                        let step = bits.count > 1 ? song.steps.first { $0.id == bits[1] } : song.steps.dropFirst(3).first
                        NavigationStack { PracticeView(app: app, song: song, step: step) }
                    }
                }
            case "hardpart":
                // hardpart:<song>@<n> opens the song's nth hard part; hardpart:<song>@<n>#<step> opens that step to play.
                let bits = id.split(separator: "@").map(String.init)
                let rest = (bits.count > 1 ? bits[1] : "1").split(separator: "#").map(String.init)
                if let song = app.song(bits[0]) {
                    NavigationStack { HardPartLaunchScreen(song: song, partNumber: Int(rest[0]) ?? 1, stageName: rest.count > 1 ? rest[1] : nil) }
                }
            case "lesson":
                if let lesson = app.pack.lesson(id.replacingOccurrences(of: "@end", with: "")) { NavigationStack { LessonView(lesson: lesson) } }
            // theory, the Learn page; theory:touch, the touch lessons; theory:<group>, a group of lessons (theory:P1).
            case "theory":
                if id == "touch" { NavigationStack { TouchLessonsPage() } }
                else if let unit = app.pack.units.first(where: { $0.id == id }) { NavigationStack { UnitPage(unit: unit) } }
                else { LearnView() }
            case "warm-ups": NavigationStack { WarmUpsPage() }
            // progress:checks opens "Saved checks", progress:misses the same filtered to checks that did not pass,
            // progress:practise the coach's "Practise this now" passage.
            case "progress": ProgressScreen(launchOption: id.isEmpty ? nil : id)
            case "connection": NavigationStack { ConnectionView() }
            // noted:<n> opens the spot of the nth made-up note (with -uiNoted three), as the list's button does.
            case "noted":
                if let i = Int(id), app.progress.notedSpots.indices.contains(i) {
                    NavigationStack { NotedSpotScreen(spot: app.progress.notedSpots[i].spot) }
                }
            // settings:piano, hands, noted, backup and about open the page behind that row; settings:info opens the ⓘ of Hands, settings:end shows the last line.
            case "settings":
                NavigationStack {
                    if let page = SettingsMore(rawValue: id) { page.destination } else { SettingsView(launchOption: id.isEmpty ? nil : id) }
                }
            case "welcome": WelcomeView {}
            case "placement": PlacementView()
            // whole[:<minutes>][@<day>], today's whole lesson, on the nth day after made-up lessons (`WholeLaunchScreen`).
            case "whole": WholeLaunchScreen(page: id)
            case "rhythm-practice":
                NavigationStack {
                    if let exercise = RhythmExercise.all.first(where: { $0.id == id }) {
                        RhythmExerciseView(exercise: exercise)
                    } else {
                        RhythmPracticeView()
                    }
                }
            case "rhythm":
                // rhythm:<song>@<first>-<last>
                let bits = id.split(separator: "@").map(String.init)
                let range = (bits.count > 1 ? bits[1] : "0-1").split(separator: "-").compactMap { Int($0) }
                if let song = app.song(bits[0]), range.count == 2 {
                    NavigationStack { RhythmTapView(song: song, first: range[0], last: range[1], hand: .right, tempoPercent: 80) { _ in } }
                }
            default: SongsView()
            }
        }
        .onAppear {
            if LaunchScreen.sampleProgress { app.progress = LaunchScreen.makeSampleProgress(mastery: parts[0] == "mastery") }
            guard LaunchScreen.landscape else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
            }
        }
    }
}

struct RootView: View {
    var body: some View {
        if let screen = LaunchScreen.requested {
            narrowChrome { DirectScreen(name: screen) }
        } else {
            narrowChrome { tabs }
        }
    }

    @ViewBuilder private func narrowChrome<V: View>(@ViewBuilder _ view: () -> V) -> some View {
        // Built once here: the geometry reader's closure escapes, and the builder closure may not.
        let content = view()
        if let size = LaunchScreen.previewSize {
            GeometryReader { proxy in
                content
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(min(proxy.size.width / size.width, proxy.size.height / size.height))
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .background(Color(white: 0.92))
        } else if LaunchScreen.landscapePreview {
            GeometryReader { proxy in
                let long = max(proxy.size.width, proxy.size.height), short = min(proxy.size.width, proxy.size.height)
                content
                    .frame(width: long, height: short)
                    .scaleEffect(short / long)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .background(Color(white: 0.92))
        } else if LaunchScreen.narrow {
            content
                .frame(width: 400)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(white: 0.92))
        } else {
            content
        }
    }

    private var tabs: some View {
        TabView {
            SongsView().tabItem { Label("Songs", systemImage: "music.note.list") }
            LearnView().tabItem { Label("Learn", systemImage: "book") }
            ProgressScreen().tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
            NavigationStack { SettingsView() }.tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
