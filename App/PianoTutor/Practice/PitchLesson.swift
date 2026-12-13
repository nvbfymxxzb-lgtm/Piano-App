import SwiftUI
import PianoCore

/// Uses the existing practice screen's input route. The drill has no access to its grading lifecycle.
final class PitchLessonPlayer: ObservableObject, Identifiable {
    enum Phase { case paused, listening, playing }
    @Published private(set) var phase: Phase = .paused
    @Published private(set) var sounding: Set<Int> = []
    @Published private(set) var drill: PitchDrill
    @Published private(set) var releaseFirst = false
    private let sequencer = Sequencer()
    private let app: AppModel
    private let names: [Int: String]
    let bar: String
    let range: ClosedRange<Int>

    init(drill: PitchDrill, owner: PracticeViewModel) {
        self.drill = drill
        app = owner.app
        bar = owner.score.measures[drill.target.bar].number
        let notes = drill.attacks.map(\.midi) + [drill.target.played ?? drill.target.expected]
        let low = notes.min() ?? 48
        let high = notes.max() ?? 72
        range = max(0, low - 6)...min(127, high + 6)
        names = Dictionary(uniqueKeysWithValues: Set(notes).map { ($0, owner.noteName($0)) })
    }

    func name(_ pitch: Int) -> String { names[pitch] ?? SpelledPitch.from(midi: pitch).description }

    func pause() {
        sequencer.stop()
        app.silence()
        sounding = []
        drill.restart()
        phase = .paused
    }

    func listen() {
        guard !drill.finished else { return }
        pause()
        phase = .listening
        var events: [Sequencer.Item] = []
        var end = drill.timeline.totalUs
        for note in drill.attacks {
            let off = note.timeUs + max(40_000, note.durationUs - 30_000)
            end = max(end, off)
            events.append(.init(timeUs: note.timeUs, skippableWhenLate: true) { [weak self] in
                self?.app.noteOn(note.midi, velocity: note.hand == .right ? 78 : 62)
                self?.sounding.insert(note.midi)
            })
            events.append(.init(timeUs: off) { [weak self] in
                self?.app.noteOff(note.midi)
                self?.sounding.remove(note.midi)
            })
        }
        events.append(.init(timeUs: end + 350_000) { [weak self] in self?.beginTake() })
        sequencer.start(items: events, startUs: Clock.nowUs + 500_000)
    }

    func beginTake() {
        sequencer.stop()
        app.silence()
        sounding = []
        releaseFirst = !app.heldNotes.isEmpty
        phase = .playing
    }

    func receive(_ message: MIDIDecoder.Message, at time: Int64) {
        guard phase == .playing else { return }
        if drill.finished {
            releaseFirst = !app.heldNotes.isEmpty
            return
        }
        if app.heldNotes.isEmpty {
            releaseFirst = false
            drill.release()
        } else if !releaseFirst, message.type == .noteOn, let pitch = message.pitch {
            drill.play(pitch, timeUs: time)
        }
    }

    var cue: String {
        if phase == .paused { return "Paused. Your completed repetitions are safe." }
        if phase == .listening { return "Listen to bar \(bar) at \(drill.timeline.tempoPercent)% speed." }
        if releaseFirst || drill.waitingForRelease { return "Lift all the keys to continue." }
        if drill.finished { return "Twice in a row! Back to your original passage." }
        let keys = drill.due.sorted().map(name).joined(separator: " + ")
        if let wrong = drill.wrong {
            return drill.due.contains(wrong) ? "Play the chord together. \(keys)" : "You played \(name(wrong)). Try \(keys)."
        }
        if drill.dirty { return "Finish this bar, then try again. Play \(keys)." }
        return drill.clean == 1 ? "One clean run. Play \(keys)." : "Your turn. Play \(keys)."
    }
}

struct PitchLessonView: View {
    @ObservedObject var player: PitchLessonPlayer
    @EnvironmentObject private var app: AppModel
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss
    let resumePassage: () -> Void

    private var target: PitchCorrection { player.drill.target }
    private var ready: Bool {
        player.drill.finished && player.phase == .playing && app.isPianoConnected
            && !player.releaseFirst && app.heldNotes.isEmpty && scene == .active
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        if let played = target.played {
                            Text("You played \(player.name(played)). The score calls for \(player.name(target.expected)).")
                                .font(.title2.bold())
                        } else {
                            Text("Listen for the missing \(player.name(target.expected)).").font(.title2.bold())
                        }
                        keyboard(lessonMarks, height: 94)
                    }.pageCard()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Play bar \(player.bar) twice in a row without mistakes.").font(.headline)
                        ProgressView(value: Double(player.drill.clean), total: 2)
                            .accessibilityLabel("Clean repetitions")
                            .accessibilityValue("\(player.drill.clean) of 2")
                        Text(app.isPianoConnected ? player.cue : "Piano disconnected. Reconnect and press Resume.")
                            .font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                        keyboard(liveMarks, height: 135)
                        if !player.drill.finished {
                            Button(player.phase == .listening ? "Play now" :
                                   player.phase == .paused ? "Resume" : "Listen again") {
                                if player.phase == .playing { player.listen() } else { player.beginTake() }
                            }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                            .disabled(!app.isPianoConnected || scene != .active)
                        } else if player.phase == .paused {
                            Button("Resume") { player.beginTake() }
                                .buttonStyle(.borderedProminent).disabled(!app.isPianoConnected)
                        }
                    }.pageCard()
                    Text("Take your time. These repetitions do not change your grade. After two clean runs, play the original passage again at its original speed.")
                        .font(.subheadline).foregroundStyle(Color.readableSecondary)
                }.padding()
            }
            .background(CardStyle.page)
            .navigationTitle("Bar \(player.bar) · \(player.drill.clean) of 2")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back to result") { player.pause(); dismiss() }
                }
            }
        }
        .onAppear { if app.isPianoConnected && scene == .active { player.listen() } }
        .onDisappear { player.pause() }
        .onChange(of: scene) { _, value in if value != .active { player.pause() } }
        .task(id: ready) {
            guard ready else { return }
            do { try await Task.sleep(nanoseconds: 1_600_000_000) } catch { return }
            guard !Task.isCancelled, ready else { return }
            resumePassage()
        }
    }

    private var lessonMarks: [Int: KeyMark] {
        var marks: [Int: KeyMark] = [target.expected: .expected]
        if let played = target.played { marks[played] = .wrong }
        return marks
    }

    private var liveMarks: [Int: KeyMark] {
        if player.phase == .listening {
            return Dictionary(uniqueKeysWithValues: player.sounding.map { ($0, KeyMark.shown) })
        }
        guard player.phase == .playing else { return [:] }
        var marks = Dictionary(uniqueKeysWithValues: player.drill.due.map { ($0, KeyMark.expected) })
        if let wrong = player.drill.wrong, marks[wrong] == nil { marks[wrong] = .wrong }
        return marks
    }

    private func keyboard(_ marks: [Int: KeyMark], height: CGFloat) -> some View {
        KeyboardView(lowest: player.range.lowerBound, highest: player.range.upperBound,
                     marks: marks, labels: Dictionary(uniqueKeysWithValues: marks.keys.map { ($0, player.name($0)) }))
            .frame(height: height)
            .accessibilityHidden(true)
    }
}
