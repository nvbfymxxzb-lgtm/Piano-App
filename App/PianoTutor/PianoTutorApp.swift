import SwiftUI
import PianoCore

@main
struct PianoTutorApp: App {
    @StateObject private var app = AppModel()
    @AppStorage("didOnboard") private var didOnboard = false

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .sheet(isPresented: Binding(get: { !didOnboard && LaunchScreen.requested == nil }, set: { if !$0 { didOnboard = true } })) {
                    WelcomeView { didOnboard = true }.environmentObject(app)
                }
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
                if let song = app.song(id) { NavigationStack { PracticeView(app: app, song: song, step: song.steps.dropFirst(3).first) } }
            case "lesson":
                if let lesson = app.pack.lesson(id) { NavigationStack { LessonView(lesson: lesson) } }
            case "theory": TheoryView()
            case "progress": ProgressScreen()
            case "connection": NavigationStack { ConnectionView() }
            case "welcome": WelcomeView {}
            default: SongsView()
            }
        }
        .onAppear {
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
            DirectScreen(name: screen)
        } else {
            tabs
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
                    Text("Learn real pieces step by step on your own piano, with the theory and technique behind them.")
                        .font(.title2)
                    Label("Songs are ordered from easiest to hardest. Each one is broken into small steps: one hand, then both, slowly, then up to speed.", systemImage: "music.note.list")
                    Label("Theory has two parts: piano technique and theory, and general music theory. Most questions are answered on your piano.", systemImage: "book")
                    Label("The app hears which keys you press and when. It cannot see your hands, so it never comments on your posture or fingering.", systemImage: "ear")
                    Button { showPlacement = true } label: { Label("Find my starting point (1 minute)", systemImage: "scope") }
                        .buttonStyle(.bordered)
                    Divider()
                    Text("Connect your piano").font(.headline)
                    ConnectionHelp()
                    Button { done() } label: {
                        Text(app.isPianoConnected ? "Start" : "Continue without the piano for now").font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(28)
            }
            .navigationTitle("Welcome")
            .sheet(isPresented: $showPlacement) { PlacementView() }
        }
        .interactiveDismissDisabled()
    }
}
