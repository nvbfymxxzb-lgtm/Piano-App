import SwiftUI
import PianoCore

@MainActor
final class ChordChangeModel: ObservableObject {
    enum Phase { case ready, demo, learning, timed, results }
    @Published var options: ChordChangeProgress.Options
    @Published var phase = Phase.ready
    @Published var index = 0
    @Published var beat = 0
    @Published var message = ""
    @Published var held = Set<Int>()
    @Published var results: [ChordChangeSession.Landing] = []
    @Published var faster = false
    @Published var repair: Int?
    @Published var screen = false
    private let app: AppModel
    private let sequence = Sequencer()
    private let hands = [ChordChangeDrill.library(right: false), ChordChangeDrill.library(right: true)]
    private var ownsInput = false
    private var generation = 0
    private var session: ChordChangeSession?
    private var zero: Int64 = 0
    private var strict = true

    init(app: AppModel) {
        self.app = app
        options = app.progress.chordChanges.options
    }

    var library: [ChordChangeDrill] { hands[options.right ? 1 : 0] }
    var drill: ChordChangeDrill { library[options.drill] }
    var running: Bool { phase == .learning || phase == .timed || phase == .demo }
    var step: Int { repair.map { $0 + index % 2 } ?? index }
    var current: ChordChangeDrill.Shape { drill.shapes[step % drill.shapes.count] }
    var previous: ChordChangeDrill.Shape {
        let i = repair.map { $0 + (index + 1) % 2 } ?? (index + drill.shapes.count - 1)
        return drill.shapes[i % drill.shapes.count]
    }
    var next: ChordChangeDrill.Shape {
        let i = repair.map { $0 + (index + 1) % 2 } ?? (index + 1)
        return drill.shapes[i % drill.shapes.count]
    }
    var focus: Int? { drill.repair(results, strict: strict) }
    var best: Int? { app.progress.chordChanges.bestTempo(strict: app.tolerances.strictChords) }

    func saveOptions() {
        if app.progress.chordChanges.options != options { app.progress.chordChanges.options = options }
    }

    func reset(_ reason: String = "") {
        generation += 1
        sequence.stop()
        if ownsInput {
            app.practiceHandler = nil
            app.practiceConnectionHandler = nil
            ownsInput = false
        }
        if running { app.silence() }
        held = []
        session = nil
        index = 0
        repair = nil
        beat = 0
        phase = .ready
        message = reason
    }

    private func acquire() -> Bool {
        guard app.isPianoConnected else { message = "Connect a piano first."; return false }
        guard app.readyForCountIn else { message = "Release all keys and the pedal, then try again."; return false }
        guard app.practiceHandler == nil && app.practiceConnectionHandler == nil else {
            message = "Finish the other exercise first."; return false
        }
        ownsInput = true
        let mine = generation
        let start = Clock.nowUs
        app.practiceConnectionHandler = { [weak self] connected in
            guard let self, self.generation == mine, !connected else { return }
            self.reset("Piano disconnected. No round saved.")
        }
        app.practiceHandler = { [weak self] event, time in
            guard let self, self.generation == mine, time >= start else { return }
            if self.phase == .timed {
                self.session?.receive(.init(seq: 0, type: event.type, pitch: event.pitch,
                                            pedalValue: event.pedalValue, timeUs: time - self.zero))
                if self.session?.interrupted == true { self.reset("Release the pedal and restart. No round saved.") }
            } else if self.phase == .learning {
                if event.type == .allNotesOff { self.held = [] }
                if let key = event.pitch {
                    if event.type == .noteOn { self.held.insert(key) }
                    if event.type == .noteOff { self.held.remove(key) }
                }
                self.checkShape()
            }
        }
        return true
    }

    func learn(pair: Int? = nil, onScreen: Bool = false) {
        reset()
        saveOptions()
        screen = onScreen
        guard screen || acquire() else { return }
        phase = .learning
        repair = pair
        message = "Play \(current.symbol) to begin."
    }

    func tap(_ key: Int) {
        guard phase == .learning && screen else { return }
        if held.remove(key) != nil { app.sound.noteOff(key) }
        else { held.insert(key); app.sound.noteOn(key, velocity: 70) }
        checkShape()
    }

    private func checkShape() {
        guard held == current.keys else {
            message = held.isEmpty ? "Play \(current.symbol)." : current.advice(held)
            return
        }
        let limit = repair != nil ? 5 : (drill.shapes.count == 2 ? 4 : drill.shapes.count)
        if index == limit {
            let isolated = repair != nil
            reset(isolated ? "Three changes done. Try the full round." : "Shapes complete. Try adding the beat.")
        } else {
            index += 1
            message = "Good. Now play \(current.symbol)."
        }
    }

    func demo() {
        reset()
        phase = .demo
        message = "Listen to the movement."
        let mine = generation
        let interval = 60_000_000 / Int64(options.bpm) * 2
        var items: [Sequencer.Item] = []
        let shapes = drill.shapes + [drill.shapes[0]]
        app.sound.start()
        for (i, shape) in shapes.enumerated() {
            let time = Int64(i) * interval
            let previous = i == 0 ? Set<Int>() : shapes[i-1].keys
            items.append(.init(timeUs: time) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.index = i
                for key in previous.subtracting(shape.keys) { self.app.noteOff(key) }
                for key in shape.keys.subtracting(previous) { self.app.noteOn(key) }
            })
        }
        items.append(.init(timeUs: Int64(shapes.count) * interval) { [weak self] in
            guard let self, self.generation == mine else { return }
            self.reset("Your turn. Start with the first shape.")
        })
        sequence.start(items: items, startUs: Clock.nowUs + 150_000)
    }

    func timed() {
        reset()
        saveOptions()
        guard acquire() else { return }
        phase = .timed
        let mine = generation
        let pulse = Int64(60_000_000 / options.bpm)
        let interval = pulse * Int64(options.beats)
        let tolerance = app.tolerances
        strict = tolerance.strictChords
        session = ChordChangeSession(targets: drill.targets, intervalUs: interval, tolerance: tolerance)
        message = "Four clicks, then \(current.symbol)."
        app.sound.start()
        zero = Clock.nowUs + pulse * 4 + 300_000
        var items: [Sequencer.Item] = []
        let length = drill.changes * options.beats
        for b in -4...length {
            items.append(.init(timeUs: Int64(b) * pulse) { [weak self] in
                guard let self, self.generation == mine else { return }
                let count = b < 0 ? b + 5 : b % self.options.beats + 1
                self.beat = count
                if b >= 0 {
                    self.index = b / self.options.beats
                    self.message = b == 0 ? "Opening chord" : "Change \(self.index) of \(self.drill.changes)"
                }
                if Clock.nowUs - self.zero - Int64(b) * pulse < Sequencer.lateLimitUs {
                    self.app.sound.click(accent: count == 1)
                }
            })
        }
        let tail = interval / 2 + max(0, tolerance.calibrationOffsetUs) + 100_000
        items.append(.init(timeUs: tail) { [weak self] in
            guard let self, self.generation == mine else { return }
            if self.session?.openingReady() != true {
                self.reset("Find the opening chord, then restart. No round saved.")
            }
        })
        items.append(.init(timeUs: Int64(length) * pulse + tail) { [weak self] in
            guard let self, self.generation == mine else { return }
            self.finish()
        })
        sequence.start(items: items, startUs: zero)
    }

    private func finish() {
        guard let landings = session?.results() else { reset("Try the opening again."); return }
        reset()
        results = landings
        faster = app.progress.chordChanges.record(landings, strict: strict)
        phase = .results
        if let focus {
            message = "Practise \(drill.pair(focus)) three times, then return to this round."
        } else if faster {
            message = options.bpm < 100 ? "Two steady rounds. Try five BPM faster." :
                (options.beats == 4 ? "Try changing every two beats at 60 BPM." : "Try another key.")
        } else if results.filter(\.onBeat).count < results.count - 1 {
            message = "Repeat slowly and aim for the first click."
        } else { message = "Repeat at this speed to build consistency." }
    }
}

// The simulator sends host-timestamped messages through the same decoder and
// AppModel handlers as the piano. No changes to real progress or recordings.
extension ChordChangeModel {
    func simulate(_ script: String) async {
        guard LaunchScreen.simulatedPiano else { return }
        if script == "changes-preview" { return }
        var keys = Set<Int>()
        func strike(_ target: Set<Int>, at time: Int64) {
            func send(_ key: Int, _ status: UInt8) {
                if let event = MIDIDecoder.decode(status: status, data1: UInt8(key), data2: 70) {
                    app.receive(event, timeUs: time)
                }
            }
            for k in keys.subtracting(target) { send(k, 0x80) }
            for k in target.subtracting(keys) { send(k, 0x90) }
            keys = target
        }
        options.bpm = 100
        options.beats = 2
        timed()
        app.connectionChanged(false)
        let interrupted = phase == .ready && app.progress.chordChanges.count == 0
        app.connectionChanged(true)
        timed()
        guard phase == .timed else { return }
        let late = script == "changes-repair"
        for (i, target) in drill.targets.enumerated() {
            let time = zero + Int64(i) * 1_200_000
            let delay: Int64 = late && (i == 2 || i == 4) ? 110_000 : 0
            strike(target, at: time + delay)
        }
        strike([], at: zero + 10_000_000)
        for _ in 0..<200 {
            if phase != .timed || Task.isCancelled { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard phase == .results else { return }
        let correct = results.filter(\.correct).count
        let onBeat = results.filter(\.onBeat).count
        let pair = focus
        if let pair {
            learn(pair: pair)
            for i in 0..<6 { strike(current.keys, at: Clock.nowUs + Int64(i) * 250_000) }
            strike([], at: Clock.nowUs + 2_000_000)
        }
        let released = app.practiceHandler == nil && app.practiceConnectionHandler == nil
        app.writeAutoPlayResult(["interrupted": interrupted, "correct": correct, "onBeat": onBeat,
            "pair": pair ?? -1, "repaired": phase == .ready && pair != nil, "released": released,
            "saved": app.progress.chordChanges.count, "songs": app.progress.songs.count])
    }
}
