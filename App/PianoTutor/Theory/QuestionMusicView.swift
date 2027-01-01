import SwiftUI
import UIKit
import PianoCore

/// The bars a question asks about (`QuestionMusic`): without finger numbers until it is answered, then with the song's own.
/// The music is drawn by a web page, which is slow to open, so a lesson page keeps at most one of them: a question's bars
/// are drawn when they come onto the screen, a picture is taken, and the web page goes away again.
struct QuestionMusicView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var turns = DrawingTurns.shared
    let music: QuestionMusic
    let answered: Bool

    /// What a picture shows: taken again when any of it changes.
    private struct Wanted: Hashable { var numbered: Bool; var width: Int; var type: DynamicTypeSize; var size: HandSize }
    @State private var id = UUID()
    @State private var picture: UIImage?
    @State private var pictured: Wanted?
    @State private var width: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var onScreen = false
    /// No picture could be taken: the web page stays, and keeps its turn until another question is looked at.
    @State private var stays = false
    /// For VoiceOver. Worked out with each picture, not at every key pressed on the piano.
    @State private var words = ""

    init(music: QuestionMusic, answered: Bool) { self.music = music; self.answered = answered }

    private var handSize: HandSize { app.progress.settings.handSize }
    private var wanted: Wanted { Wanted(numbered: answered, width: Int(width), type: typeSize, size: handSize) }
    private var least: CGFloat { 150 * NotationScale.factor(for: typeSize) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Color.white
                if picture == nil { Text("Drawing the notes…").font(.footnote).foregroundStyle(Color.readableSecondary) }
                if turns.now == id, width > 0 {
                    let now = wanted
                    LiveBars(xml: music.xml(numbered: answered, handSize: handSize), width: width, onHeight: { height = max(least, $0) }, onPicture: { keep($0, of: now) })
                        .id(now)
                        .accessibilityHidden(true)
                }
                // The last picture stays in front while the next one is drawn behind it, so nothing blinks.
                if let picture, !stays { Image(uiImage: picture).background(Color.white).accessibilityHidden(true) }
            }
            .frame(maxWidth: .infinity)
            .frame(height: max(least, height))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25)))
            .background { GeometryReader { box in Color.clear.onAppear { moved(box) }.onChange(of: box.frame(in: .global)) { moved(box) } } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(words)
            .accessibilityAddTraits(.isImage)
            Button { app.play(music.excerpt(handSize: handSize)) {} } label: { Label("Listen", systemImage: "speaker.wave.2").frame(minHeight: 32) }
                .buttonStyle(.bordered)
                .accessibilityHint("Plays these bars.")
            if answered {
                Text(music.caption).font(.footnote).foregroundStyle(Color.readableSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { read() }
        .onChange(of: wanted) { read(); stays = false; ask() }
        .onChange(of: onScreen) { ask() }
        .onChange(of: turns.now) { if turns.now == nil { ask() } }
        .onDisappear { turns.leave(id); onScreen = false }
    }

    private func read() { words = music.spoken(numbered: answered, handSize: handSize) }

    private func moved(_ box: GeometryProxy) {
        let frame = box.frame(in: .global), screen = UIScreen.main.bounds
        if abs(box.size.width - width) > 1 { width = box.size.width }
        let visible = frame.maxY > 0 && frame.minY < screen.height
        if visible != onScreen { onScreen = visible }
    }

    /// A turn for the web page, when the picture there is is not the one wanted.
    private func ask() {
        guard onScreen, width > 0, pictured != wanted else { if turns.now == id, !onScreen || pictured == wanted { turns.leave(id) }; return }
        turns.ask(id)
    }

    private func keep(_ image: UIImage?, of drawn: Wanted) {
        // The question was answered, or the page turned, while the picture was taken: the next one is on its way.
        guard drawn == wanted else { return }
        guard let image else { stays = true; return }
        picture = image
        pictured = drawn
        turns.leave(id)
    }
}

/// Whose turn it is to have a web page: one question at a time.
@MainActor
final class DrawingTurns: ObservableObject {
    static let shared = DrawingTurns()
    @Published private(set) var now: UUID?

    func ask(_ id: UUID) { if now == nil { now = id } }
    func leave(_ id: UUID) { if now == id { now = nil } }
}

/// The web page itself, there only until its picture is taken.
private struct LiveBars: View {
    let xml: String
    let width: CGFloat
    let onHeight: (CGFloat) -> Void
    let onPicture: (UIImage?) -> Void
    @StateObject private var controller = NotationController()
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NotationView(controller: controller)
            .allowsHitTesting(false)
            .onAppear {
                // Never so large that a full bar does not fit the box: its notes would be pushed onto one another.
                let factor = NotationScale.factor(for: typeSize), widest = Double(width) / 330
                let floor = min(0.9 * factor, 1.7, widest)
                controller.exampleFloor = floor
                controller.onExampleHeight = { [weak controller] height in
                    onHeight(height)
                    // After the box has taken the music's height, in which the page sets it in the middle.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        controller?.webView.takeSnapshot(with: nil) { image, _ in onPicture(image) }
                    }
                }
                controller.load(xml: xml, zoom: max(floor, min(1.4 * factor, 2.4, widest)))
            }
            // It could not be drawn: the page says so itself, and stays.
            .onReceive(controller.$errorMessage) { if $0 != nil { onPicture(nil) } }
    }
}

// MARK: For the cloud build's pictures only

extension LaunchScreen {
    /// `-uiLessonBlock <n>`: the lesson's page scrolls to its block n, counted from 0.
    static var lessonBlock: Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiLessonBlock"), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }
    /// `-uiQuestionsAnswered`: the questions about bars are answered, so that the picture shows the finger numbers.
    static var questionsAnswered: Bool { ProcessInfo.processInfo.arguments.contains("-uiQuestionsAnswered") }
}

extension View {
    @ViewBuilder func atBlockForPicture() -> some View {
        if let block = LaunchScreen.lessonBlock {
            ScrollViewReader { page in
                self.task {
                    // Again after the music has been drawn, which can change the heights above.
                    for wait in [1.0, 3.0] {
                        try? await Task.sleep(for: .seconds(wait))
                        page.scrollTo("0-\(block)", anchor: .top)
                    }
                }
            }
        } else {
            self
        }
    }
}
