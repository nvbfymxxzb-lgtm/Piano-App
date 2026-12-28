import SwiftUI
import PianoCore

/// The touch lessons, read once.
enum TouchLessons {
    static let pack = try? TouchPack.load()
}

/// A touch lesson on screen (docs/TOUCH-LESSONS.md). The core says what comes now and when a try is over (`TouchRun`); this
/// passes on the piano, plays the two versions and saves a finished lesson. No song, step or grade is touched.
@MainActor
final class TouchLessonModel: ObservableObject {
    enum Sound: Equatable { case first, second, bars }
    @Published private(set) var run: TouchRun
    @Published private(set) var sound: Sound?
    /// Both versions of this turn were heard to the end, so the question can be answered.
    @Published private(set) var heardBoth = false
    let song: SongEntry?
    /// The two bars alone, as written music and as notes to hear.
    let bars: Score?
    let barsXML: String?
    private let app: AppModel
    private let sequencer = Sequencer()
    private var sounding: Set<Int> = []
    private var seq: Int64 = 0
    private var saved = false
    private var listens = false
    /// The practice screen under this one, when the lesson was opened from its result.
    private var before: (keys: ((MIDIDecoder.Message, Int64) -> Void)?, connection: ((Bool) -> Void)?) = (nil, nil)
    /// A picture is being taken: nothing ends by itself.
    var isHeld = false

    /// `song`: the song the learner came from. Without one, the last one practised that has bars for this touch.
    init(app: AppModel, pack: TouchPack, lesson: TouchLesson, song: SongEntry? = nil) {
        self.app = app
        let song = song ?? lesson.song(from: app.songs, progress: app.progress)
        self.song = song
        let session = TouchSession(lesson: lesson, shared: pack.shared, song: song)
        run = TouchRun(session, pedalDown: app.pedalIsDown)
        let two = song.flatMap { s in session.bars.map { $0.excerpt(of: s.numberedScore(handSize: app.progress.settings.handSize)) } }
        bars = two
        barsXML = two.map { MusicXMLWriter.write($0, singleStaff: session.bars?.hand != .both, showTempo: false) }
    }

    var session: TouchSession { run.session }

    // MARK: The piano

    func open() {
        guard !listens else { return }
        listens = true
        before = (app.practiceHandler, app.practiceConnectionHandler)
        app.practiceHandler = { [weak self] message, timeUs in self?.receive(message, timeUs) }
        app.practiceConnectionHandler = { [weak self] connected in
            guard let self else { return }
            self.before.connection?(connected)
            if !connected { self.stopSound(); self.take(.init(seq: self.nextSeq(), type: .disconnect, timeUs: Clock.nowUs)) }
        }
    }

    func close() {
        stopSound()
        guard listens else { return }
        listens = false
        app.practiceHandler = before.keys
        app.practiceConnectionHandler = before.connection
        before = (nil, nil)
    }

    private func nextSeq() -> Int64 { seq += 1; return seq }

    private func receive(_ m: MIDIDecoder.Message, _ timeUs: Int64) {
        take(PerformanceEvent(seq: nextSeq(), type: m.type, pitch: m.pitch, velocity: m.velocity, channel: m.channel,
                              pedalValue: m.pedalValue, timeUs: timeUs, source: app.inputSource))
    }

    private func take(_ e: PerformanceEvent) { change { $0.receive(e) } }

    func tick() {
        guard !isHeld else { return }
        var next = run
        next.tick(at: Clock.nowUs)
        if next.session.now != run.session.now { change { $0 = next } }
    }

    // MARK: Taps

    func answer(first: Bool) { guard heardBoth else { return }; stopSound(); change { $0.answer(first: first) } }
    func judged(yes: Bool) { change { $0.judged(yes: yes) } }
    /// The big button. After three tries it leads back to the two versions, and plays them.
    func goOn() {
        stopSound()
        let turn = session.turnIndex
        change { $0.goOn() }
        if session.now == .listen, session.turnIndex == turn { hearTheTwo() }
    }
    func skip() { stopSound(); change { $0.skip() } }
    func hearAgain() { stopSound(); change { $0.listenAgain() }; hearTheTwo() }
    func startAgain() { stopSound(); saved = false; change { $0.startAgain() } }

    private func change(_ step: (inout TouchRun) -> Void) {
        var next = run
        step(&next)
        let old = run.session
        run = next
        guard next.session.now != old.now || next.session.turnIndex != old.turnIndex else { return }
        if next.session.now == .listen, next.session.turnIndex != old.turnIndex || old.now == .done { heardBoth = false }
        if next.session.isFinished, !saved {
            saved = true
            app.progress.finishTouchLesson(next.session.lesson, day: PracticeLog.dayKey(Date(), calendar: .autoupdatingCurrent))
        }
        // The picture comes by itself after the last note, so VoiceOver says what it shows.
        switch next.session.now {
        case .ask, .result: say(next.session)
        default: break
        }
    }

    private func say(_ s: TouchSession) {
        let words = [s.result?.heard.flatMap { s.now == .result ? $0 : nil }, s.line].compactMap { $0 }.joined(separator: " ")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { UIAccessibility.post(notification: .announcement, argument: words) }
    }

    // MARK: Sound

    func hearTheTwo() {
        play(session.versions)
    }

    private func play(_ cues: [ComparisonPlayback.Cue]) {
        stopSound()
        app.sound.start()
        let items = cues.map { cue -> Sequencer.Item in
            var sounds = false
            if case .noteOn = cue.action { sounds = true }
            return Sequencer.Item(timeUs: cue.timeUs, skippableWhenLate: sounds) { [weak self] in self?.perform(cue.action) }
        }
        sequencer.start(items: items, startUs: Clock.nowUs + 350_000)
        sound = .first
    }

    private func perform(_ action: ComparisonPlayback.Cue.Action) {
        switch action {
        case .begin(let part): sound = part == .mine ? .first : .second
        case .noteOn(let pitch, let velocity, _): app.noteOn(pitch, velocity: velocity); sounding.insert(pitch)
        case .noteOff(let pitch): app.noteOff(pitch); sounding.remove(pitch)
        case .finish: heardBoth = true; stopSound()
        case .pause, .click, .follow: break
        }
    }

    func hearBars() {
        guard let bars else { return }
        stopSound()
        sound = .bars
        app.sound.start()
        app.play(bars) { [weak self] in self?.sound = nil }
    }

    func stopSound() {
        guard sound != nil else { return }
        sequencer.stop()
        for pitch in sounding { app.noteOff(pitch) }
        sounding = []
        app.silence()
        sound = nil
    }
}
