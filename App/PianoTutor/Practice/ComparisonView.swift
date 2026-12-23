import SwiftUI
import PianoCore

/// Plays "Hear the difference": the learner's run and the written music, one after the other. It has its own small
/// score, sequencer and state and only reads the finished run, so it cannot grade, save or change anything.
final class ComparisonPlayer: ObservableObject, Identifiable {
    let comparison: PerformanceComparison
    let notation = NotationController()
    let keyboardRange: ClosedRange<Int>
    /// The speed practised, when it was not the written speed (In time only).
    let practisedPercent: Int?
    let offersPractice: Bool
    private let app: AppModel
    private let sequencer = Sequencer()
    private var transport = ComparisonTransport()
    private var page: PerformanceComparison.Page
    private var drawnWidth: CGFloat = 0
    private var drawnHeight: CGFloat = 0
    private var drawnWhole: Bool?
    /// The marks on the drawn page, by moment (bar and beat), and the moments under the marker now.
    private var marksAt: [String: [String: [String]]] = [:]
    private var shownMoments: Set<String> = []

    @Published private(set) var state: ComparisonTransport.State = .stopped
    @Published private(set) var keyMarks: [Int: KeyMark] = [:]
    /// Why the sound stopped, when the learner did not stop it.
    @Published private(set) var stopLine: String?
    @Published var span: PerformanceComparison.Span { didSet { if span != oldValue { spanChanged() } } }
    @Published var speed = 100 { didSet { if speed != oldValue { stop() } } }
    @Published var clicks = true { didSet { if clicks != oldValue { stop() } } }

    init(comparison: PerformanceComparison, app: AppModel, offersPractice: Bool) {
        self.comparison = comparison
        self.app = app
        self.offersPractice = offersPractice
        let first = comparison.spans[0]
        span = first
        page = comparison.page(first)
        practisedPercent = comparison.mode == .rhythm && comparison.timeline.tempoPercent != 100 ? comparison.timeline.tempoPercent : nil
        let pitches = comparison.presses.map(\.pitch) + comparison.timeline.attacks(for: comparison.hand).map(\.midi)
        var low = max(21, (pitches.min() ?? 60) - 2), high = min(108, (pitches.max() ?? 72) + 2)
        while high - low < 24 { low = max(21, low - 1); high = min(108, high + 1) }
        keyboardRange = low...high
    }

    var isPlaying: Bool { state != .stopped }
    var hasBeat: Bool { comparison.mode == .rhythm }
    var practice: (firstMeasure: Int, lastMeasure: Int, tempoPercent: Int) { comparison.practice(span, listeningAt: speed) }

    // MARK: The music

    /// Draws the span's page for this size of box. Only when the page or the box changed: the two shorter spans share
    /// one page.
    func draw(width: CGFloat, height: CGFloat, again: Bool = false) {
        let whole = span == .whole
        guard width > 0, again || whole != drawnWhole || abs(width - drawnWidth) > 40 || abs(height - drawnHeight) > 40 else { return }
        stop()
        drawnWidth = width; drawnHeight = height; drawnWhole = whole
        notation.droppedKeys = comparison.droppedKeys(on: page)
        notation.load(xml: MusicXMLWriter.write(page.score, showFingering: false, singleStaff: page.singleStaff, showTempo: false),
                      zoom: (width < 500 ? 0.95 : 1.25) * min(1.3, NotationScale.textFactor), fitFloor: 0.6)
        marksAt = [:]; shownMoments = []
        let marks = comparison.marks(on: page)
        for state in PerformanceComparison.markOrder {
            guard let keys = marks[state] else { continue }
            notation.mark(keys, state: state)
            for key in keys { marksAt[Self.moment(key), default: [:]][state, default: []].append(key) }
        }
        highlight()
    }

    private func highlight() {
        notation.setRange(first: page.highlighted.lowerBound, last: page.highlighted.upperBound)
        notation.scrollToMeasure(page.highlighted.lowerBound)
    }

    /// Moves the marker. A chord is drawn as one shape, and the page paints the notes it leaves in their own colour, so a
    /// chord with one wrong note would lose its mark: the marks of the moments just left are put back.
    private func follow(_ keys: [String]) {
        notation.setCurrent(keys, scroll: !keys.isEmpty)
        let now = Set(keys.map(Self.moment))
        for moment in shownMoments.subtracting(now) {
            guard let marks = marksAt[moment] else { continue }
            for state in PerformanceComparison.markOrder {
                if let marked = marks[state] { notation.mark(marked, state: state) }
            }
        }
        shownMoments = now
    }

    /// "bar:midi:beat" without the midi.
    private static func moment(_ key: String) -> String {
        let parts = key.split(separator: ":")
        return parts.count == 3 ? "\(parts[0]):\(parts[2])" : key
    }

    private func spanChanged() {
        stop()
        page = comparison.page(span)
        if (span == .whole) == drawnWhole { highlight() } else { draw(width: drawnWidth, height: drawnHeight) }
    }

    // MARK: The sound

    func play(_ choice: ComparisonPlayback.Choice) {
        guard !notation.isDrawing else { return }
        stop()
        app.sound.start()
        let cues = ComparisonPlayback.cues(comparison, span: span, page: page, choice: choice, speed: speed, clicks: clicks)
        let token = transport.start(with: choice == .example ? .example : .mine)
        state = transport.state
        let items = cues.map { cue -> Sequencer.Item in
            var sounds = false
            switch cue.action {
            case .noteOn, .click: sounds = true
            default: break
            }
            return Sequencer.Item(timeUs: cue.timeUs, skippableWhenLate: sounds) { [weak self] in self?.perform(cue.action, token: token) }
        }
        sequencer.start(items: items, startUs: Clock.nowUs + 250_000)
    }

    private func perform(_ action: ComparisonPlayback.Cue.Action, token: Int) {
        guard transport.accept(action, token: token) else { return }
        switch action {
        case .begin, .pause: follow([])
        case .click(let accent): app.sound.click(accent: accent)
        case .noteOn(let pitch, let velocity, _): app.noteOn(pitch, velocity: velocity); showKeys()
        case .noteOff(let pitch): app.noteOff(pitch); showKeys()
        case .follow(let keys): follow(keys)
        case .finish: stop()
        }
        if state != transport.state { state = transport.state }
    }

    private func showKeys() {
        keyMarks = Dictionary(uniqueKeysWithValues: transport.sounding.map { ($0, transport.wrong.contains($0) ? KeyMark.wrong : .shown) })
    }

    /// Silence, at once: the Stop button, a new choice, closing, leaving the app or the piano disconnecting. Whatever
    /// was still to come is dropped.
    func stop(_ reason: String? = nil) {
        let wasPlaying = transport.isPlaying
        sequencer.stop()
        for pitch in transport.stop() { app.noteOff(pitch) }
        if wasPlaying || isPlaying {
            app.silence()
            follow([])
        }
        if state != .stopped { state = .stopped }
        if !keyMarks.isEmpty { keyMarks = [:] }
        let line = wasPlaying ? reason : nil
        if stopLine != line { stopLine = line }
    }

    /// The cloud build's screenshots only: the clock stops and the screen holds what it shows.
    func holdForScreenshot() { sequencer.stop() }

    deinit { sequencer.stop() }
}

/// The comparison screen: the music, the keys, which of the two is playing and the listening buttons are always in view;
/// what was different and the choices scroll between them when they need more room.
struct ComparisonView: View {
    @ObservedObject var player: ComparisonPlayer
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let practise: () -> Void

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let musicHeight = max(200, min(340, geometry.size.height * 0.32))
                VStack(spacing: 0) {
                    ComparisonMusic(controller: player.notation) {
                        player.draw(width: geometry.size.width, height: musicHeight, again: true)
                    }
                    .frame(height: musicHeight)
                    .onAppear { player.draw(width: geometry.size.width, height: musicHeight) }
                    .onChange(of: geometry.size) { _, size in player.draw(width: size.width, height: musicHeight) }
                    KeyboardView(lowest: player.keyboardRange.lowerBound, highest: player.keyboardRange.upperBound, marks: player.keyMarks)
                        .frame(height: 64)
                        .padding(.horizontal, 6).padding(.vertical, Space.s)
                    nowPlaying
                        .padding(.horizontal, Space.l + 4).padding(.bottom, Space.s)
                        .frame(maxWidth: 740)
                    ScrollViewReader { reader in
                        ScrollView {
                            VStack(alignment: .leading, spacing: Space.m) {
                                explanation
                                choices.id("choices")
                                if typeSize.isAccessibilitySize { ComparisonButtons(player: player, part: .single) }
                            }
                            .padding(.horizontal, Space.l + 4).padding(.vertical, Space.xs)
                            .frame(maxWidth: 740)
                            .frame(maxWidth: .infinity)
                        }
                        .onAppear {
                            // The cloud build's screenshots only.
                            if LaunchScreen.autoPlay?.hasSuffix("-choices") == true {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { reader.scrollTo("choices", anchor: .top) }
                            }
                        }
                    }
                    Divider()
                    // At the large text sizes all three would leave no room for the words: the other two scroll.
                    ComparisonButtons(player: player, part: typeSize.isAccessibilitySize ? .main : .all)
                        .padding(.horizontal, Space.l + 4).padding(.vertical, Space.s + 2)
                        .frame(maxWidth: 740)
                }
            }
            .background(Color.paper)
            .navigationTitle("Hear the difference")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back to result") { player.stop(); dismiss() }
                }
            }
        }
        .appLook()
        .modifier(PageSizedSheet())
        .onChange(of: scene) { _, now in if now != .active { player.stop("Stopped when you left the app.") } }
        .onDisappear { player.stop() }
    }

    /// Which of the two is playing: words and a picture on a filled strip, never colour alone. Before anything plays it
    /// is a plain line of text, so it does not look like a button.
    private var nowPlaying: some View {
        let words: String, picture: String?
        switch player.state {
        case .playing(.mine): words = "Your playing"; picture = "person.wave.2.fill"
        case .playing(.example): words = "Example"; picture = "music.note"
        case .pausing: words = "Next: the example"; picture = nil
        case .stopped:
            words = typeSize.isAccessibilitySize ? "Compare: yours, then the example." : "Press Compare to hear yours, then the example."
            picture = nil
        }
        let on = picture != nil
        return HStack(spacing: Space.s) {
            if let picture { Image(systemName: picture).accessibilityHidden(true) }
            Text(words).lineLimit(2).minimumScaleFactor(0.6)
        }
        .font(on ? .headline : .subheadline)
        .foregroundStyle(on ? Color.white : Color.readableSecondary)
        .padding(.horizontal, Space.m)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
        .background(on ? Color.ink : Color.clear, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Text(player.comparison.headline)
                .font(.title3.weight(.semibold)).foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            if let counts = player.comparison.counts(player.span) {
                Text("\(player.comparison.name(player.span)): \(counts).").foregroundStyle(Color.readableSecondary)
            }
            ForEach(player.comparison.notes(player.span), id: \.self) { line in
                Text(line).foregroundStyle(Color.readableSecondary)
            }
            if let line = player.stopLine {
                Label(line, systemImage: "speaker.slash").foregroundStyle(Color.ink)
            }
            if player.offersPractice {
                PractiseButton(player: player, practise: practise).padding(.top, Space.xs)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .pageCard()
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            // Side by side in a full-width sheet, so both are in view.
            ViewThatFits(in: .horizontal) {
                if player.comparison.spans.count > 1 {
                    HStack(alignment: .top, spacing: Space.l) {
                        listenTo.frame(minWidth: 320)
                        speeds.frame(minWidth: 200)
                    }
                }
                VStack(alignment: .leading, spacing: Space.m) { listenTo; speeds }
            }
            if let percent = player.practisedPercent {
                Text("100% is the speed you practised at, \(percent)% of the written speed.")
                    .font(.subheadline).foregroundStyle(Color.readableSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if player.hasBeat {
                Toggle("Click the beat", isOn: $player.clicks)
                    .font(.headline)
                    .accessibilityHint("Plays the same beat under both, so early and late notes are easier to hear.")
            }
        }
        .pageCard()
    }

    @ViewBuilder private var listenTo: some View {
        if player.comparison.spans.count > 1 {
            ComparisonChoice(title: "Listen to", options: player.comparison.spans, selection: $player.span) { span in
                span == .whole ? "Whole passage" : player.comparison.name(span)
            }
        }
    }

    private var speeds: some View {
        ComparisonChoice(title: "Speed", options: ComparisonPlayback.speeds, selection: $player.speed) { "\($0)%" }
    }
}

/// The sheet as large as a page: iPadOS 18 made sheets smaller by default. Before that they are this size already.
private struct PageSizedSheet: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) { content.presentationSizing(.page) } else { content }
    }
}

/// One choice of a few: a segmented picker, or, at the large text sizes, where its words would be cut, a menu.
private struct ComparisonChoice<Option: Hashable>: View {
    let title: String
    let options: [Option]
    @Binding var selection: Option
    let name: (Option) -> String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Text(title).font(.headline).accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                picker.pickerStyle(.menu).frame(minHeight: 44)
            } else {
                picker.pickerStyle(.segmented)
            }
        }
    }

    private var picker: some View {
        Picker(title, selection: $selection) {
            ForEach(options, id: \.self) { Text(name($0)).tag($0) }
        }
        .labelsHidden()
    }
}

private struct ComparisonButtons: View {
    enum Part { case all, main, single }
    @ObservedObject var player: ComparisonPlayer
    /// Observed on its own: the buttons wait for the music to be drawn.
    @ObservedObject private var notation: NotationController
    let part: Part

    init(player: ComparisonPlayer, part: Part) {
        self.player = player
        notation = player.notation
        self.part = part
    }

    var body: some View {
        Group {
            switch part {
            case .main: main
            case .single: VStack(spacing: Space.s) { mine(fill: true); example(fill: true) }
            case .all:
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Space.s) { main; mine(fill: false); example(fill: false) }
                    VStack(spacing: Space.s) {
                        main
                        HStack(spacing: Space.s) { mine(fill: false); example(fill: true) }
                    }
                    VStack(spacing: Space.s) { main; mine(fill: true); example(fill: true) }
                }
            }
        }
        .controlSize(.regular)
        .disabled(notation.isDrawing)
    }

    @ViewBuilder private var main: some View {
        if player.isPlaying {
            Button { player.stop() } label: { label("Stop", "stop.fill", fill: true) }
                .primaryButton()
                .accessibilityHint("Stops the sound at once.")
        } else {
            Button { player.play(.compare) } label: { label("Compare", "arrow.left.arrow.right", fill: true) }
                .primaryButton()
                .accessibilityHint("Plays yours, a short pause, then the example.")
        }
    }

    private func mine(fill: Bool) -> some View {
        Button { player.play(.mine) } label: { label("Hear mine", "person.fill", fill: fill) }.secondaryButton()
    }

    private func example(fill: Bool) -> some View {
        Button { player.play(.example) } label: { label("Hear the example", "music.note", fill: fill) }.secondaryButton()
    }

    private func label(_ title: String, _ picture: String, fill: Bool) -> some View {
        Label(title, systemImage: picture).font(.headline).lineLimit(1)
            .fixedSize(horizontal: !fill, vertical: false)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 36)
    }
}

private struct PractiseButton: View {
    @ObservedObject var player: ComparisonPlayer
    let practise: () -> Void

    var body: some View {
        Button(action: practise) {
            Label(title, systemImage: "scope").font(.headline).frame(minHeight: 32)
        }
        .secondaryButton()
        .accessibilityHint("Closes this and opens these bars for practice. Free practice: it does not finish the step.")
    }

    /// Wait for me has no speed: only Listen, on the practice screen, uses it.
    private var title: String {
        let p = player.practice
        let measures = player.comparison.score.measures
        let first = measures[p.firstMeasure].number, last = measures[p.lastMeasure].number
        let bars = p.firstMeasure == p.lastMeasure ? "bar \(first)" : "bars \(first)–\(last)"
        return player.hasBeat ? "Practise \(bars) at \(p.tempoPercent)%" : "Practise \(bars)"
    }
}

private struct ComparisonMusic: View {
    @ObservedObject var controller: NotationController
    let redraw: () -> Void

    var body: some View {
        NotationView(controller: controller)
            .overlay {
                if controller.isDrawing {
                    ProgressView("Drawing the music…").padding(Space.l)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: Corner.chip))
                } else if controller.errorMessage != nil {
                    Button("Draw the music again", action: redraw).primaryButton()
                }
            }
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("The music, with wrong, missed, early and late notes marked")
    }
}
