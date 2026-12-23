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
        for (state, keys) in comparison.marks(on: page) { notation.mark(keys, state: state) }
        highlight()
    }

    private func highlight() {
        notation.setRange(first: page.highlighted.lowerBound, last: page.highlighted.upperBound)
        notation.scrollToMeasure(page.highlighted.lowerBound)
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
        case .begin, .pause: notation.setCurrent([], scroll: false)
        case .click(let accent): app.sound.click(accent: accent)
        case .noteOn(let pitch, let velocity, _): app.noteOn(pitch, velocity: velocity); showKeys()
        case .noteOff(let pitch): app.noteOff(pitch); showKeys()
        case .follow(let keys): notation.setCurrent(keys, scroll: !keys.isEmpty)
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
            notation.setCurrent([], scroll: false)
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

/// The comparison screen: the music always in view at the top, the keys under it, then what was different and the
/// buttons, which scroll when they need more room.
struct ComparisonView: View {
    @ObservedObject var player: ComparisonPlayer
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let practise: () -> Void

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let musicHeight = max(190, min(400, geometry.size.height * (typeSize.isAccessibilitySize ? 0.32 : 0.38)))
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
                    ScrollView {
                        VStack(alignment: .leading, spacing: Space.l) {
                            nowPlaying
                            explanation
                            choices
                            ComparisonButtons(player: player, practise: practise)
                        }
                        .padding(.horizontal, Space.l + 4).padding(.bottom, Space.xl)
                        .frame(maxWidth: 740)
                        .frame(maxWidth: .infinity)
                    }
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
        .onChange(of: scene) { _, now in if now != .active { player.stop("Stopped when you left the app.") } }
        .onDisappear { player.stop() }
    }

    /// Which of the two is playing: words, a picture and a filled shape, never colour alone.
    private var nowPlaying: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s) { partTag(.mine); partTag(.example) }
            VStack(spacing: Space.s) { partTag(.mine); partTag(.example) }
        }
    }

    private func partTag(_ part: ComparisonPlayback.Part) -> some View {
        let on = player.state == .playing(part)
        let title = part == .mine ? "Your playing" : "Example"
        return Label(title, systemImage: on ? "speaker.wave.2.fill" : part == .mine ? "person.fill" : "music.note")
            .font(.headline)
            .fixedSize()
            .foregroundStyle(on ? Color.white : Color.readableSecondary)
            .padding(.horizontal, Space.m)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(on ? Color.ink : Color.paperDeep, in: RoundedRectangle(cornerRadius: Corner.chip, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(on ? "Playing now" : "Not playing")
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
        }
        .fixedSize(horizontal: false, vertical: true)
        .pageCard()
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if player.comparison.spans.count > 1 {
                ComparisonChoice(title: "Listen to", options: player.comparison.spans, selection: $player.span) { span in
                    span == .whole ? "Whole passage" : player.comparison.name(span)
                }
            }
            ComparisonChoice(title: "Speed", options: ComparisonPlayback.speeds, selection: $player.speed) { "\($0)%" }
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
    @ObservedObject var player: ComparisonPlayer
    /// Observed on its own: the buttons wait for the music to be drawn.
    @ObservedObject private var notation: NotationController
    let practise: () -> Void

    init(player: ComparisonPlayer, practise: @escaping () -> Void) {
        self.player = player
        notation = player.notation
        self.practise = practise
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Group {
                if player.isPlaying {
                    Button { player.stop() } label: { wide("Stop", "stop.fill") }
                        .accessibilityHint("Stops the sound at once.")
                } else {
                    Button { player.play(.compare) } label: { wide("Compare", "arrow.left.arrow.right") }
                        .accessibilityHint("Plays yours, a short pause, then the example.")
                }
            }
            .primaryButton()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.m) { single }
                VStack(spacing: Space.m) { single }
            }
            if player.offersPractice {
                Button(action: practise) { wide(practiceTitle, "scope") }
                    .secondaryButton()
                    .accessibilityHint("Closes this and opens these bars for practice. Free practice: it does not finish the step.")
            }
        }
        .controlSize(.large)
        .disabled(notation.isDrawing)
    }

    @ViewBuilder private var single: some View {
        Button { player.play(.mine) } label: { wide("Hear mine", "person.fill") }
            .secondaryButton()
        Button { player.play(.example) } label: { wide("Hear the example", "music.note") }
            .secondaryButton()
    }

    private func wide(_ title: String, _ picture: String) -> some View {
        Label(title, systemImage: picture).font(.headline).frame(maxWidth: .infinity, minHeight: 32)
    }

    /// Wait for me has no speed: only Listen, on the practice screen, uses it.
    private var practiceTitle: String {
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
