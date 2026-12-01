import SwiftUI
import PianoCore

@main
struct PianoTutorApp: App {
    @StateObject private var app = AppModel()
    @AppStorage("didOnboard") private var didOnboard = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .alert("Not saved", isPresented: Binding(get: { app.saveProblem != nil }, set: { if !$0 { app.saveProblem = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: { Text(app.saveProblem ?? "") }
                .sheet(isPresented: Binding(get: { !didOnboard && LaunchScreen.requested == nil }, set: { if !$0 { didOnboard = true } })) {
                    WelcomeView { didOnboard = true }
                        .environmentObject(app)
                        .presentationDetents([.large])
                        .presentationDragIndicator(.hidden)
                }
                // Save as soon as the app is switched away from, not half a second later.
                .onChange(of: scenePhase) { _, phase in if phase != .active { app.saveNow() } }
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
    static var landscape: Bool { ProcessInfo.processInfo.arguments.contains("-uiLandscape") }
    /// Draws the screen in a one-third iPad width, the layout Split View uses. The simulator cannot open Split View itself.
    static var narrow: Bool { ProcessInfo.processInfo.arguments.contains("-uiNarrow") }
    /// Starts a run and leaves it waiting, so a screenshot can show the screen while playing.
    static var holdPlaying: Bool { ProcessInfo.processInfo.arguments.contains("-uiHoldPlaying") }
    static var sampleProgress: Bool { ProcessInfo.processInfo.arguments.contains("-uiSampleProgress") }

    /// `-uiAutoPlay <script>` plays a scripted performance into the practice screen through the same path real MIDI uses.
    /// Scripts: `wait-one-slip`, `wait-no-mistakes`, `wait-disconnect`, `wait-reconnect`, `rhythm-mistake`, `rhythm-pedal-held`,
    /// `rhythm-late-disconnect`. Used only by the cloud build, which checks what each run saved.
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

    /// Made-up progress so screenshots of the Progress and Songs screens have something to show.
    static func makeSampleProgress() -> AppProgress {
        var p = AppProgress()
        let past = Date().addingTimeInterval(-86_400 * 2)
        func report(_ result: AttemptResult, errors: Int) -> AttemptReport {
            AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 40, matchedCount: 40 - errors, missedCount: errors, extraCount: 0, wrongCount: 0,
                          onTimeCount: 36, excludedCount: 0, assisted: false, result: result, troubleMeasures: errors > 0 ? [9, 10] : [], meanOnsetErrorUs: nil)
        }
        var ode = SongProgress(songId: "ode-to-joy")
        for e in [7, 5, 4, 4, 2, 1] { ode.record(report(.fail, errors: e), now: past) }
        for _ in 0..<5 { ode.record(report(.pass, errors: 0), now: past) }
        ode.completedSteps = ["listen", "p0.rh", "p0.lh", "p0.both.wait"]
        ode.recordFullRun(passed: true, now: past)
        ode.userRating = 2
        p.songs[ode.songId] = ode
        var saints = SongProgress(songId: "when-the-saints")
        for e in [3, 2, 0, 1, 0, 0] { saints.record(report(e == 0 ? .pass : .fail, errors: e), now: past) }
        saints.userRating = 3
        p.songs[saints.songId] = saints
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
                if let song = app.song(id) { NavigationStack { SongDetailView(song: song) } }
            case "practice":
                let bits = id.split(separator: "@").map(String.init)
                if let song = app.song(bits[0]) {
                    let step = bits.count > 1 ? song.steps.first { $0.id == bits[1] } : song.steps.dropFirst(3).first
                    NavigationStack { PracticeView(app: app, song: song, step: step) }
                }
            case "lesson":
                if let lesson = app.pack.lesson(id) { NavigationStack { LessonView(lesson: lesson) } }
            case "theory": TheoryView()
            case "progress": ProgressScreen()
            case "connection": NavigationStack { ConnectionView() }
            case "settings": NavigationStack { SettingsView() }
            case "welcome": WelcomeView {}
            case "placement": PlacementView()
            case "plan": SessionPlanView(length: .ten, goalId: id.isEmpty ? (app.songs.first?.id ?? "") : id)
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
            if LaunchScreen.sampleProgress { app.progress = LaunchScreen.makeSampleProgress() }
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
        if LaunchScreen.narrow {
            view()
                .frame(width: 400)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(white: 0.92))
        } else {
            view()
        }
    }

    private var tabs: some View {
        TabView {
            SongsView().tabItem { Label("Songs", systemImage: "music.note.list") }
            TheoryView().tabItem { Label("Theory", systemImage: "book") }
            ProgressScreen().tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
            NavigationStack { SettingsView() }.tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var app: AppModel
    let done: () -> Void
    @State private var showPlacement = false

    init(done: @escaping () -> Void) { self.done = done }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Learn pieces step by step on your own piano.")
                        .font(.title2)
                    Label("Songs go from easiest to hardest. Each one is broken into small steps: one hand, then both, slowly, then up to speed.", systemImage: "music.note.list")
                    Label("Theory is technique at the piano, and how music is put together. Most answers are played, not typed.", systemImage: "book")
                    Label("The app hears the keys and the pedal. It cannot see your hands. Finger numbers and the hand guide are suggestions from the music.", systemImage: "ear")
                    Text("Along the bottom: Songs, Theory, Progress and Settings.")
                        .font(.subheadline)
                    Divider()
                    Text("Connect your piano").font(.headline)
                    ConnectionHelp()
                    Button { showPlacement = true } label: {
                        Label("Find my starting point (about a minute)", systemImage: "scope")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.bordered)
                    Text("A few questions suggest where to begin. You can skip this and change it later in Settings.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button { done() } label: {
                        Text(app.isPianoConnected ? "Start" : "Continue without the piano for now").font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(28)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Welcome")
            .sheet(isPresented: $showPlacement) { PlacementView() }
        }
        .interactiveDismissDisabled()
    }
}
