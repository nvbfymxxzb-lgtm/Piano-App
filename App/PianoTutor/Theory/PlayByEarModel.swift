import SwiftUI
import PianoCore

/// Only this screen observes intermediate strikes. The app saves a checkpoint at round boundaries.
@MainActor
final class PlayByEarModel: ObservableObject {
    enum Phase { case menu, ready, demo, answer, timed, missed, won, summary }
    enum Replay { case normal, slow, pair }
    @Published var phase = Phase.menu
    @Published var progress = EarProgress()
    @Published var message = ""
    @Published var matched = 0
    @Published var screen = false
    @Published var revealed: String?
    @Published var daily = false
    private(set) var melody = EarMelody.levels[0][0]
    private let app: AppModel
    private let sequence = Sequencer()
    private var generation = 0
    private var ownsInput = false
    private var pitch: EarSession?
    private var beat: RhythmOnlySession?
    private var zero: Int64 = 0
    private var idle = 0
    private var pairStart = 0
    private var settling = false
    var active: Bool { phase == .demo || phase == .answer || phase == .timed }
    private var today: String { PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent) }
    init(app: AppModel) { self.app = app }

    /// Today's lesson asks for one melody, once, and is told how it went. Nothing is saved here.
    private(set) var once: ((Bool) -> Void)?
    func hear(level: Int, index: Int, then: @escaping (Bool) -> Void) {
        cancel()
        once = then
        daily = false; screen = false; revealed = nil
        progress = EarProgress(); progress.begin(day: today, freeLevel: level)
        melody = EarMelody.levels[level][index]
        play()
    }

    func start(free: Int? = nil) {
        cancel()
        daily = free == nil
        progress = daily ? app.progress.ear : EarProgress()
        progress.begin(day: today, freeLevel: free)
        screen = !app.isPianoConnected
        load()
    }

    private func load() {
        melody = EarMelody.levels[progress.level][progress.index]
        pairStart = 0
        matched = 0
        revealed = nil
        message = ""
        save()
        if daily && progress.finished { phase = .summary }
        else if progress.solved { phase = .won; matched = melody.notes.count; message = "Melody complete." }
        else { play() }
    }

    func next(advance: Bool = false) {
        cancel()
        progress.next(advance: advance)
        if daily { progress.begin(day: today) }
        load()
    }

    func menu() { cancel(); save(); phase = .menu }
    private func save() { if daily { app.progress.ear = progress } }
    func tick() {
        guard daily, active else { return }
        idle += 1
        if idle > 30 { pause("Paused. Hear the melody when you’re ready."); return }
        progress.tick()
        if progress.elapsed % 15 == 0 && progress.elapsed < 300 { save() }
    }

    func pause(_ note: String = "Paused. Start again when you’re ready.") {
        if active {
            cancel()
            phase = progress.solved ? .won : .ready
            matched = 0
            message = note
        }
        save()
    }

    private func cancel() {
        generation += 1
        sequence.stop()
        if ownsInput {
            app.practiceHandler = nil
            app.practiceConnectionHandler = nil
            ownsInput = false
        }
        if active { app.silence() }
        pitch = nil
        beat = nil
        settling = false
        idle = 0
    }

    private func prepare() -> Bool {
        cancel()
        matched = 0
        phase = progress.solved ? .won : .ready
        if !screen {
            guard app.isPianoConnected else { message = "Reconnect the piano or choose iPad."; return false }
            guard app.readyForCountIn else { message = "Release the keys and pedal, then try again."; return false }
            guard app.practiceHandler == nil && app.practiceConnectionHandler == nil else {
                message = "Finish the other exercise first."; return false
            }
        }
        return true
    }

    func play(_ replay: Replay = .normal) {
        guard prepare() else { return }
        if replay != .normal { progress.hint(); save() }
        phase = .demo
        message = replay == .pair ? "Listen to the pair, then play the whole melody." : "Listen first…"
        let mine = generation
        let notes = melody.timeline.attacks
        let range = replay == .pair ? pairStart..<(pairStart + 2) : notes.indices
        let origin = notes[range.lowerBound].timeUs
        let scale: Int64 = replay == .normal ? 1 : 2
        var items: [Sequencer.Item] = []
        var end: Int64 = 0
        app.sound.start()
        for i in range {
            let note = notes[i]
            let start = (note.timeUs - origin) * scale
            end = start + note.durationUs * scale * 9 / 10
            items.append(.init(timeUs: start) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.app.noteOn(note.midi)
            })
            items.append(.init(timeUs: end) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.app.noteOff(note.midi)
            })
        }
        items.append(.init(timeUs: end + 300_000) { [weak self] in
            guard let self, self.generation == mine else { return }
            self.answer()
        })
        sequence.start(items: items, startUs: Clock.nowUs + 150_000)
    }

    func reveal() {
        progress.hint()
        revealed = MusicXMLWriter.write(melody.score, singleStaff: true, showTempo: false)
        save()
    }

    func answer(timed: Bool = false) {
        guard prepare() else { return }
        let mine = generation
        let t = melody.timeline
        let beatUs: Int64 = t.beatTimesUs.count > 1 ? t.beatTimesUs[1] - t.beatTimesUs[0] : 750_000
        zero = Clock.nowUs + (timed ? 4 * beatUs + 200_000 : 0)
        let start = timed ? zero - app.tolerances.acceptUs + app.tolerances.calibrationOffsetUs : zero
        pitch = EarSession(notes: melody.notes, startUs: start)
        phase = timed ? .timed : .answer
        message = timed ? "Count four beats, then play." : "Your turn. Play from the first note."
        if !screen {
            ownsInput = true
            app.practiceHandler = { [weak self] event, time in
                guard let self, self.generation == mine, let key = event.pitch,
                      event.type == .noteOn || event.type == .noteOff else { return }
                self.strike(key, down: event.type == .noteOn, time: time)
            }
            app.practiceConnectionHandler = { [weak self] connected in
                guard let self, self.generation == mine, !connected else { return }
                self.pause("Piano disconnected. This attempt won’t count.")
            }
        }
        if timed {
            beat = RhythmOnlySession(timeline: t, hand: .right, tolerances: app.tolerances)
            app.sound.start()
            var items = ((-4 ..< 0).map { Int64($0) * beatUs } + t.beatTimesUs).map { time in
                Sequencer.Item(timeUs: time, skippableWhenLate: true) { [weak self] in
                    guard let self, self.generation == mine else { return }
                    self.app.sound.click(accent: time == 0)
                    if time == 0 { self.message = "Play in time." }
                }
            }
            items.append(.init(timeUs: t.totalUs + 600_000) { [weak self] in
                guard let self, self.generation == mine, let report = self.beat?.finish() else { return }
                let exact = self.pitch?.result == .correct && self.beat?.taps == self.melody.notes.count
                self.cancel()
                self.phase = .won
                self.message = (exact ? "All notes right. " : "Check the notes. ") +
                    "\(report.onTimeCount) of \(report.scoredCount) on the beat."
                self.save()
            })
            sequence.start(items: items, startUs: zero)
        }
    }

    func tap(_ key: Int) {
        guard screen, phase == .answer else { return }
        app.sound.noteOn(key, velocity: 70)
        app.scheduleDemo(after: 0.24) { [weak self] in self?.app.sound.noteOff(key) }
        strike(key, down: true, time: Clock.nowUs)
        strike(key, down: false, time: Clock.nowUs)
    }

    private func strike(_ key: Int, down: Bool, time: Int64) {
        guard phase == .answer || phase == .timed else { return }
        pitch?.key(key, down: down, at: time)
        guard down else { return }
        idle = 0
        if phase == .timed {
            beat?.keyDown(pitch: key, velocity: 64, timeUs: time - zero)
            return
        }
        matched = pitch?.matched ?? 0
        guard pitch?.result != .listening, !settling else { return }
        settling = true
        let mine = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, self.generation == mine, let result = self.pitch?.result else { return }
            self.cancel()
            self.progress.answer(correct: result == .correct)
            self.phase = result == .correct ? .won : .missed
            switch result {
            case .correct:
                self.message = self.progress.helped ? "Got it with help." :
                    (self.progress.attempts == 1 ? "Right on the first try!" : "Got it after practice.")
            case .wrong(let i, let high):
                self.pairStart = max(0, i - 1)
                self.message = "Note \(i + 1) was too \(high ? "high" : "low"). Try again from the start."
            case .chord: self.message = "Play one key at a time."
            case .listening: break
            }
            self.save()
            if let once = self.once {
                if result == .correct { self.message = "That\u{2019}s it." }
                once(result == .correct)
            }
        }
    }

    /// The scripted lesson: the melody as it is, once it is the learner's turn.
    func playItself() {
        for note in melody.timeline.attacks {
            for status: UInt8 in [0x90, 0x80] {
                if let event = MIDIDecoder.decode(status: status, data1: UInt8(note.midi), data2: 70) { app.receive(event, timeUs: zero + note.timeUs + (status == 0x90 ? 0 : 50_000)) }
            }
        }
    }
}

// Only reachable through the existing simulated piano launch argument.
extension PlayByEarModel {
    func simulate() async {
        guard LaunchScreen.autoPlay == "ear-test" else { return }
        func send(_ key: Int, at time: Int64) {
            for status: UInt8 in [0x90, 0x80] {
                if let event = MIDIDecoder.decode(status: status, data1: UInt8(key), data2: 70) {
                    app.receive(event, timeUs: time + (status == 0x90 ? 0 : 50_000))
                }
            }
        }
        func waitFor(_ target: Phase) async -> Bool {
            for _ in 0..<160 {
                if phase == target { return true }
                if Task.isCancelled { return false }
                try? await Task.sleep(for: .milliseconds(100))
            }
            return false
        }
        func perform() {
            for note in melody.timeline.attacks { send(note.midi, at: zero + note.timeUs) }
        }
        start()
        send(45, at: Clock.nowUs)
        guard await waitFor(.answer), matched == 0 else { return }
        perform()
        guard await waitFor(.won), progress.first == 1 else { return }
        answer(timed: true)
        perform()
        guard await waitFor(.won), message.hasPrefix("All notes right. 3 of 3") else { return }
        next()
        guard await waitFor(.answer) else { return }
        app.connectionChanged(false)
        let interrupted = phase == .ready && progress.attempts == 0
        app.connectionChanged(true)
        answer()
        send(45, at: Clock.nowUs)
        guard await waitFor(.missed) else { return }
        reveal()
        menu()
        start()
        guard await waitFor(.answer), progress.helped, progress.attempts == 1 else { return }
        perform()
        guard await waitFor(.won) else { return }
        let saved = app.progress.ear
        start(free: 3)
        guard await waitFor(.answer) else { return }
        send(melody.notes[0], at: zero)
        send(80, at: zero + 500_000)
        guard await waitFor(.missed) else { return }
        reveal()
        app.writeAutoPlayResult(["independent": saved.first, "helped": saved.assisted,
                                 "disconnect": interrupted, "unchanged": app.progress.ear == saved &&
                                 app.progress.songs.isEmpty && app.progress.lessons.isEmpty])
    }
}
