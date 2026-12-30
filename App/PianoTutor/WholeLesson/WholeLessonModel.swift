import SwiftUI
import PianoCore

/// Today's lesson on screen (docs/WHOLE-LESSON.md). The core decides what comes (`WholeLessonSession`); this shows the
/// right screen for it, saves after every step, and lets the last screen go before the next one listens to the piano.
final class WholeLessonModel: ObservableObject {
    /// Between two parts: what happened, and what comes now, each on a line of its own.
    struct Between: Equatable { let over: String, intro: String, title: String }
    enum Stage {
        case opening
        /// For a moment between two screens.
        case gap
        case between(Between)
        case practice(WholeTurn)
        case rhythm(RhythmExercise, bpm: Int)
        case ear(level: Int, index: Int)
        case touch(TouchLesson)
        case end(WholeEnd)
    }

    @Published private(set) var stage = Stage.opening
    /// Nil until it is worked out, off the main thread.
    @Published private(set) var session: WholeLessonSession?
    @Published var asksForPiano = false
    /// How it felt, once it is chosen.
    @Published private(set) var reflection: SessionReflection?
    /// How the last thing went, for the screen of the next.
    private(set) var happened = ""
    /// The next screen is on its way: what this one still does has no say.
    private(set) var isMoving = false
    /// A new one for every screen, so that none is mistaken for the one before.
    private(set) var screen = 0
    /// Milliseconds the lesson took to work out, for the cloud build.
    private(set) var madeInMs = 0
    weak var practice: PracticeViewModel?
    let app: AppModel
    private var began = Date()
    private var making: Task<Void, Never>?
    private var isKept = false, robot: WholeRobot?

    init(app: AppModel) { self.app = app }

    private var canPlay: Bool { app.isPianoConnected || LaunchScreen.simulatedPiano }
    /// Something of today's lesson was played before: its length stays.
    var isBegun: Bool { (session?.saved.seconds ?? 0) > 0 && session?.isEnd == false }
    /// The day's lesson was over before this one was opened.
    var isDoneAlready: Bool { session.map { $0.isEnd && $0.log.isEmpty } ?? false }
    var length: SessionPlan.Length { session?.length ?? app.progress.wholeLesson.minutes.flatMap(SessionPlan.Length.init) ?? .ten }

    // MARK: Making it

    /// The song's lessons may have to be made, which takes a moment on a long song: never on the main thread.
    func make(length: SessionPlan.Length? = nil, song: String? = nil, another: Bool = false, thenStarts: Bool = false, warmUp: WarmUpRung? = nil) {
        making?.cancel()
        // Five minutes have no warm-up: asked for one, the lesson is the next longer.
        let asked = length ?? self.length, length = warmUp != nil && asked == .five ? .ten : asked
        let songs = app.songs, progress = app.progress, connected = canPlay
        let size = progress.settings.handSize, touch = TouchLessons.pack != nil, from = Clock.nowUs
        making = Task { @MainActor [weak self] in
            let made = LeadPlans.all(handSize: size)
            let (s, new) = await Task.detached(priority: .userInitiated) { () -> (WholeLessonSession, [(SongEntry, LeadPlan?)]) in
                var plans = made, new: [(SongEntry, LeadPlan?)] = []
                var s = WholeLessonSession(length: length, song: song, songs: songs, progress: progress, saved: progress.wholeLesson, now: Date(), isConnected: connected,
                                           touchLessons: touch, another: another) { entry in
                    let key = LeadPlans.key(entry, size)
                    if let kept = plans[key] { return kept }
                    let plan = TeachPlan.make(entry, handSize: size).map { LeadPlan.make(entry, teach: $0) } ?? nil
                    plans[key] = .some(plan)
                    new.append((entry, plan))
                    return plan
                }
                // Another song is chosen after today's had its turn: it gets one too.
                if song != nil, s.saved.ended.contains(.song) { s.go(to: .song) }
                return (s, new)
            }.value
            guard let self, !Task.isCancelled else { return }
            for (song, plan) in new { LeadPlans.keep(plan, song, size) }
            self.madeInMs = Int((Clock.nowUs - from) / 1000)
            self.session = s
            self.connected()
            if thenStarts { self.start() }
            if let warmUp { self.open(warmUp) }
        }
    }

    // MARK: Along the lesson

    func start() {
        guard let s = session, !s.isEnd else { return }
        save()
        happened = s.asked.over.isEmpty ? s.asked.intro : s.asked.over
        go { self.show() }
    }

    /// From the practice screen: something was done there. The turn it goes on with, or nil when this screen is over.
    func does(_ change: (inout WholeLessonSession) -> Void, on turn: WholeTurn, played: Bool) -> WholeTurn? {
        guard !isMoving, var s = session else { return nil }
        let part = s.here, count = s.log.count
        change(&s)
        // Without a piano the lesson waits where it is.
        if !canPlay, s.here == part, s.log.count == count { asksForPiano = true; return turn }
        session = s
        save()
        if s.here == part, let next = s.turn, next.song.id == turn.song.id, next.isSaved == turn.isSaved, next.isUnassisted == turn.isUnassisted, next.isFromMemory == turn.isFromMemory {
            happened = s.asked.over
            return next
        }
        // The marks of the last notes are seen, then it goes on.
        move(from: part, isPlayed: played, after: played ? 1.6 : 0)
        return nil
    }

    /// From a screen that is not the practice screen, and from the list of the parts.
    private func act(isPlayed: Bool = false, after pause: Double = 0, _ change: (inout WholeLessonSession) -> Void) {
        guard !isMoving, var s = session else { return }
        let part = s.here
        change(&s)
        session = s
        save()
        move(from: part, isPlayed: isPlayed, after: pause)
    }

    private func move(from part: WholePart?, isPlayed: Bool, after pause: Double) {
        guard let s = session else { return }
        let m = s.asked
        isMoving = true
        happened = m.over.isEmpty ? m.intro : m.over
        DispatchQueue.main.asyncAfter(deadline: .now() + pause) { [weak self] in
            self?.go {
                guard let self else { return }
                // After something played, a part ends with a word and a moment's rest. One passed over does not.
                if isPlayed, !s.isEnd, s.here != part, !(m.over + m.intro).isEmpty {
                    self.happened = ""
                    self.stage = .between(Between(over: m.over, intro: m.intro, title: s.here?.title ?? ""))
                    self.listens()
                } else { self.show() }
            }
        }
    }

    /// The screen that goes takes its hands off the piano before the next one asks for it.
    private func go(_ next: @escaping () -> Void) {
        isMoving = true
        screen += 1
        stage = .gap
        let mine = screen
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, self.screen == mine else { return }
            self.isMoving = false
            next()
        }
    }

    private func show() {
        guard let s = session else { return }
        screen += 1
        began = Date()
        switch s.asked.now {
        case .rhythm(let e, let bpm): stage = .rhythm(e, bpm: bpm)
        case .ear(let level, let index): stage = .ear(level: level, index: index)
        case .touch(let r):
            if let pack = TouchLessons.pack, let lesson = r.touchLesson.flatMap(TouchLesson.Kind.init(rawValue:)).flatMap(pack.lesson) { stage = .touch(lesson) } else { act { $0.skipPart() } }
        case .end(let e): stage = .end(e)
        default: if let turn = s.turn { stage = .practice(turn) } else { act { $0.skipPart() } }
        }
    }

    func goOn() {
        guard case .between = stage else { return }
        stopsListening()
        go { self.show() }
    }

    /// Any key goes on from the card between two parts, once there was time to see it.
    private func listens() {
        let from = Date()
        app.practiceHandler = { [weak self] message, _ in
            guard message.type == .noteOn, Date().timeIntervalSince(from) > 1.2 else { return }
            self?.goOn()
        }
    }
    private func stopsListening() { if case .between = stage { app.practiceHandler = nil } }

    func rhythmDone(_ report: AttemptReport, _ e: RhythmExercise, bpm: Int) {
        guard report.result.isGraded, !isMoving else { return }
        var best = app.progress.rhythm
        if best.record(e.id, bpm: bpm, report: report) { app.progress.rhythm = best }
        let line = e.song.score.timeline(passage: e.song.score.wholePassage, tempoPercent: bpm * 100 / RhythmExercise.fullBPM), progress = app.progress
        act(isPlayed: true, after: 3) { $0.played(report, timeline: line, seconds: Date().timeIntervalSince(self.began), progress: progress) }
    }
    func earDone(_ correct: Bool) { act(isPlayed: true, after: 2) { $0.heard(correct, seconds: Date().timeIntervalSince(self.began)) } }
    func touchDone(_ met: Bool) { act(isPlayed: true) { $0.went(seconds: Date().timeIntervalSince(self.began), met: met) } }
    func skipPart() { leavesCard(); act { $0.skipPart() } }
    func go(to part: WholePart) { leavesCard(); act { $0.go(to: part) } }
    func open(_ rung: WarmUpRung) { leavesCard(); act { $0.open(rung) } }
    private func leavesCard() { stopsListening() }

    func connected() {
        guard var s = session else { return }
        s.connected(canPlay)
        session = s
        if canPlay { asksForPiano = false }
    }

    // MARK: Keeping it

    /// The place is kept after every step, so a lesson closed at any moment goes on there. What the song's lessons learnt is
    /// kept only when it was played.
    private func save() {
        guard let s = session else { return }
        var p = app.progress
        p.wholeLesson = s.saved
        // The day's reading is done, as after the eight bars of the Songs page, which then says so.
        if s.hasRead { p.markSightReadingDone(day: s.today) }
        if canPlay {
            p.ear = s.ear
            if let lead = s.lead, let id = s.goal?.id {
                p.lead[id] = lead.state
                var teach = p.teachMe[id] ?? TeachProgress()
                teach.done.formUnion(lead.teachDone)
                if let lesson = lead.plan.teachLesson(lead.lesson) { teach.lesson = lesson; teach.day = s.today }
                p.teachMe[id] = teach
            }
        }
        if p != app.progress { app.progress = p }
    }

    func felt(_ r: SessionReflection) {
        guard !isKept else { return }
        reflection = r
        keep(r)
    }
    private func keep(_ r: SessionReflection?) {
        guard !isKept, let record = session?.record(r, now: Date()) else { return }
        isKept = true
        app.progress.recordSession(record)
    }

    /// Leaving in the middle, or after the end.
    func close() {
        making?.cancel()
        stopsListening()
        guard session?.log.isEmpty == false else { return }
        session?.stop()
        save()
        keep(nil)
    }

    func scripted() {
        guard robot == nil, let script = LaunchScreen.autoPlay, script.hasPrefix("whole-") else { return }
        robot = WholeRobot(self, script)
        robot?.tick()
    }
}
