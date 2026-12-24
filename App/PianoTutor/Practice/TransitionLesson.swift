import SwiftUI
import PianoCore

final class TransitionLessonPlayer: ObservableObject, Identifiable {
    enum Phase: Equatable { case ready, listening, release, countIn(Int), playing, paused, finished }
    @Published private(set) var phase: Phase = .ready
    @Published private(set) var drill: TransitionDrill
    @Published private(set) var feedback = ""
    let notation = NotationController()
    let leftBar: String
    let rightBar: String
    let originalBars: String
    let spec: AttemptSpec
    private let app: AppModel
    private let tolerances: Tolerances
    private let sequencer = Sequencer()
    private let xml: String
    private let keysOutsideShort: [String]
    private var releaseCheck: DispatchWorkItem?
    private var input: [PerformanceEvent] = []
    private(set) var startUs: Int64 = 0

    init(owner: PracticeViewModel, arrival: Int, excerpt: TransitionExcerpt, tolerances: Tolerances) {
        app = owner.app
        let spec = owner.currentSpec
        self.spec = spec
        self.tolerances = tolerances
        let left = arrival - 1
        leftBar = owner.score.measures[left].number
        rightBar = owner.score.measures[arrival].number
        let first = owner.score.measures[spec.firstMeasure].number
        let last = owner.score.measures[spec.lastMeasure].number
        originalBars = "bars \(first)–\(last)"
        let exactlyTwoBars = spec.firstMeasure == left && spec.lastMeasure == arrival && excerpt.twoBars.tempoPercent == spec.tempoPercent
        drill = TransitionDrill(excerpt: excerpt, skipDuplicate: exactlyTwoBars)
        let active = Set(excerpt.short?.attacks(for: spec.hand).map(\.noteId) ?? [])
        var measures = Array(owner.score.measures[left...arrival])
        for i in measures.indices {
            measures[i].index = i
            measures[i].repeatStart = false
            measures[i].repeatEnd = false
            measures[i].endings = []
        }
        let selectedHand = spec.hand
        // With the finger numbers of the page it came from.
        let notes = owner.song.numberedScore(handSize: owner.app.progress.settings.handSize).notes.compactMap { original -> ScoreNote? in
            guard (left...arrival).contains(original.measureIndex),
                  selectedHand == .both || original.hand.rawValue == selectedHand.rawValue else { return nil }
            var note = original
            note.measureIndex -= left
            return note
        }
        keysOutsideShort = notes.filter { $0.isAttack && !active.contains($0.id) }.map(\.matchKey)
        let displayScore = Score(title: "", measures: measures, notes: notes)
        xml = MusicXMLWriter.write(displayScore, singleStaff: spec.hand != .both, showTempo: false)
    }

    var speed: Int { drill.timeline.tempoPercent }
    var connected: Bool { app.isPianoConnected }
    var canReturn: Bool { phase == .finished && connected && app.readyForCountIn }
    var readyForRetry: Bool { connected && app.readyForCountIn }

    func draw(width: CGFloat) {
        let zoom = width < 500 ? max(0.68, min(0.88, width / 415)) : 1.15
        // Leave room for both bars on one line in Split View, keeping the largest zoom that fits.
        let floor = max(0.48, min(0.65, width / 610))
        notation.exampleFloor = floor
        notation.droppedKeys = drill.stage == .short ? keysOutsideShort : []
        notation.load(xml: xml, zoom: zoom, fitFloor: floor)
    }

    func pause(_ reason: String = "Practice paused.") {
        releaseCheck?.cancel()
        releaseCheck = nil
        sequencer.stop()
        app.silence()
        notation.setCurrent([], scroll: false)
        input.removeAll()
        if phase != .finished { phase = .paused }
        feedback = reason
    }

    func listen() {
        guard connected, drill.stage != .finished else { return }
        pause("")
        if drill.needsBreak { drill.beginAnotherSet() }
        phase = .listening
        app.sound.start()
        let timeline = drill.timeline
        var items = markers(in: timeline)
        for note in timeline.attacks(for: spec.hand) {
            items.append(.init(timeUs: note.timeUs, skippableWhenLate: true) { [weak self] in
                self?.app.noteOn(note.midi, velocity: note.hand == .right ? 78 : 62)
            })
            let release = note.timeUs + max(1, note.durationUs - min(30_000, note.durationUs / 4))
            items.append(.init(timeUs: release) { [weak self] in self?.app.noteOff(note.midi) })
        }
        items.append(.init(timeUs: timeline.totalUs + 200_000) { [weak self] in self?.awaitRelease() })
        sequencer.start(items: items, startUs: Clock.nowUs + 250_000)
    }

    func resume() {
        guard connected else { return }
        if drill.needsBreak { drill.beginAnotherSet() }
        feedback = ""
        awaitRelease()
    }

    private func awaitRelease() {
        phase = .release
        notation.setCurrent([], scroll: false)
        app.silence()
        checkRelease(since: Clock.nowUs)
    }

    private func checkRelease(since: Int64, readySince: Int64? = nil) {
        guard phase == .release, connected else { return }
        let now = Clock.nowUs
        let liftedAt = app.readyForCountIn ? readySince ?? now : nil
        if let liftedAt, now - liftedAt >= 250_000, now - since >= 1_200_000 {
            startTake()
        } else if now - since >= 20_000_000 {
            pause("Lift the keys and pedal, then resume.")
        } else {
            let work = DispatchWorkItem { [weak self] in self?.checkRelease(since: since, readySince: liftedAt) }
            releaseCheck = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10, execute: work)
        }
    }

    private func startTake() {
        guard phase == .release, connected, app.readyForCountIn else { return }
        input.removeAll()
        phase = .countIn(2)
        let timeline = drill.timeline
        let beat = drill.excerpt.countBeatUs
        startUs = Clock.nowUs + 2 * beat + 150_000
        let groups = ExpectedAttack.groupedByTime(timeline.attacks(for: spec.hand))
        if let first = groups.first { highlight(first.value, firstBar: timeline.measureIndexes[0]) }
        var items = markers(in: timeline)
        for count in [2, 1] {
            items.append(.init(timeUs: -Int64(count) * beat, skippableWhenLate: true) { [weak self] in
                self?.phase = .countIn(count)
                self?.app.sound.click(accent: count == 2)
            })
        }
        items.append(.init(timeUs: 0) { [weak self] in self?.phase = .playing })
        for time in timeline.beatTimesUs {
            items.append(.init(timeUs: time, skippableWhenLate: true) { [weak self] in
                self?.app.sound.click(accent: timeline.downbeatTimesUs.contains(time))
            })
        }
        items.append(.init(timeUs: timeline.totalUs + tolerances.acceptUs + max(0, tolerances.calibrationOffsetUs)) {
            [weak self] in self?.finishTake()
        })
        sequencer.start(items: items, startUs: startUs)
    }

    private func markers(in timeline: PassageTimeline) -> [Sequencer.Item] {
        let left = timeline.measureIndexes[0]
        return ExpectedAttack.groupedByTime(timeline.attacks(for: spec.hand)).map { group in
            .init(timeUs: group.key, skippableWhenLate: true) { [weak self] in
                self?.highlight(group.value, firstBar: left)
            }
        }
    }

    private func highlight(_ notes: [ExpectedAttack], firstBar: Int) {
        notation.setCurrent(notes.map { note in
            "\(note.measureIndex - firstBar):\(note.midi):\(note.onsetInMeasure.n)/\(note.onsetInMeasure.d)"
        })
    }

    func receive(_ message: MIDIDecoder.Message, at time: Int64) {
        if phase == .finished {
            // Held keys and pedal can change while the return button is visible.
            objectWillChange.send()
            return
        }
        guard phase == .playing || isCounting, message.type == .noteOn, let pitch = message.pitch else { return }
        input.append(.noteOn(pitch, at: time - startUs, velocity: message.velocity ?? 80, seq: Int64(input.count + 1)))
    }

    private var isCounting: Bool {
        if case .countIn = phase { return true }
        return false
    }

    private func finishTake() {
        let heardNotes = input.contains { $0.timeUs - tolerances.calibrationOffsetUs >= -tolerances.acceptUs }
        let performance = RhythmEvaluator.evaluate(timeline: drill.timeline, hand: spec.hand, events: input, tolerances: tolerances)
        input.removeAll()
        guard heardNotes else {
            pause("No notes were heard. Listen again or resume when you're ready.")
            return
        }
        let oldStage = drill.stage
        let clean = performance.isErrorFree && performance.allOnTime && performance.matchedCount == performance.scoredCount
        drill.record(clean: clean)
        if drill.stage == .finished {
            notation.setCurrent([], scroll: false)
            phase = .finished
            feedback = "Ready for the original passage."
        } else if drill.needsBreak {
            pause("Take a moment, then listen again or try another set.")
        } else {
            if oldStage != drill.stage {
                notation.droppedKeys = []
                notation.clearDroppedNotes()
                feedback = "Now play both bars from the beginning."
            } else if clean {
                feedback = "\(drill.clean) of \(drill.required) clean repetitions."
            } else if performance.mistakeCount > 0 {
                feedback = "Try the notes again and stay with the clicks."
            } else if performance.evaluations.contains(where: { $0.classification == .late }) {
                feedback = "Some notes came in late. Follow the count-in."
            } else {
                feedback = "Some notes came in early. Wait for the beat."
            }
            awaitRelease()
        }
    }
}

struct TransitionLessonView: View {
    @ObservedObject var player: TransitionLessonPlayer
    @EnvironmentObject private var app: AppModel
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss
    let returnToPassage: () -> Void

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Bars \(player.leftBar)–\(player.rightBar) at \(player.speed)% speed")
                            .font(.title2.bold())
                        TransitionNotation(controller: player.notation, draw: { player.draw(width: geometry.size.width - 40) }) {
                            if player.phase == .ready && scene == .active { player.listen() }
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            if player.drill.stage == .short {
                                ProgressView(value: Double(player.drill.clean), total: 3)
                                    .accessibilityLabel("Clean repetitions")
                                    .accessibilityValue("\(player.drill.clean) of 3")
                            }
                            Text(cue).font(.headline)
                            if !player.feedback.isEmpty && player.connected {
                                Text(player.feedback).foregroundStyle(Color.readableSecondary)
                            }
                            actions
                        }.pageCard()
                    }
                    .padding(20)
                    .frame(maxWidth: 740)
                    .frame(maxWidth: .infinity)
                }
                .background(CardStyle.page)
            }
            .navigationTitle("Practise the transition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back to result") { player.pause(); dismiss() }
                }
            }
        }
        .onChange(of: scene) { _, value in if value != .active { player.pause() } }
        .onDisappear { player.pause() }
    }

    private var cue: String {
        if !app.isPianoConnected { return "Piano disconnected. Reconnect to continue." }
        switch player.phase {
        case .ready: return "Getting the music ready…"
        case .listening: return "Listen to the change."
        case .release: return player.readyForRetry ? "Get ready for the count-in." : "Lift the keys and pedal."
        case .countIn(let count): return "Count in · \(count)"
        case .playing: return player.drill.stage == .short ? "Play the highlighted notes with the beat." : "Play both bars with the beat."
        case .paused: return "Ready when you are."
        case .finished: return player.canReturn ? "Play the whole passage again." : "Lift the keys and pedal to continue."
        }
    }

    @ViewBuilder private var actions: some View {
        if player.phase == .finished {
            Button("Try \(player.originalBars) at \(player.spec.tempoPercent)%", action: returnToPassage)
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(!player.canReturn || scene != .active)
        } else {
            ViewThatFits {
                HStack { practiceButtons }
                VStack(alignment: .leading) { practiceButtons }
            }
            .disabled(!app.isPianoConnected || scene != .active)
        }
    }

    @ViewBuilder private var practiceButtons: some View {
        if player.phase == .paused {
            Button("Resume") { player.resume() }.buttonStyle(.borderedProminent).controlSize(.large)
        } else if player.phase != .ready {
            Button("Stop") { player.pause() }.buttonStyle(.bordered).controlSize(.large)
        }
        if player.phase != .ready {
            Button("Listen again") { player.listen() }.buttonStyle(.bordered).controlSize(.large)
        }
    }
}

private struct TransitionNotation: View {
    @ObservedObject var controller: NotationController
    let draw: () -> Void
    let ready: () -> Void

    var body: some View {
        NotationView(controller: controller)
            .frame(height: 235)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.secondary.opacity(0.25)))
            .overlay {
                if controller.errorMessage != nil {
                    Button("Reload music", action: draw).buttonStyle(.borderedProminent)
                }
            }
            .accessibilityLabel("Music for the two bars")
            .onAppear(perform: draw)
            .onChange(of: controller.isDrawing) { _, drawing in
                if !drawing && controller.errorMessage == nil { ready() }
            }
    }
}
