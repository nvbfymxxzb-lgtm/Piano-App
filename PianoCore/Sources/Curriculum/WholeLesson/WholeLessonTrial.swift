import Foundation
import MusicModel
import PracticeEngine

// Weeks of lessons played by made-up learners through the real session, the real grader and the app's saving rules
// (docs/WHOLE-LESSON.md, "How it is checked"): for the tests and `pianotool whole-lesson`, never for the app.

public enum WholeLearner: String, CaseIterable, Sendable {
    case ordinary, right, weakLeft, oneBar, uneven, late, worse, ten, five, mixed, seldom, skips, leaves, chords, finished, long, reads

    public var words: String {
        switch self {
        case .ordinary: return "slips by lot, 20 minutes every day, starting with nothing"
        case .right: return "always right, 20 minutes"
        case .weakLeft: return "a weak left hand that gets better, 20 minutes"
        case .oneBar: return "always wrong in one bar, 20 minutes"
        case .uneven: return "right keys, uneven beat, 20 minutes"
        case .late: return "late after a move, 20 minutes"
        case .worse: return "worse and worse as it goes, 20 minutes"
        case .ten: return "slips by lot, 10 minutes"
        case .five: return "slips by lot, 5 minutes"
        case .mixed: return "slips by lot, 20, 5 and 10 minutes by turns"
        case .seldom: return "slips by lot, every few days"
        case .skips: return "passes over something in every lesson"
        case .leaves: return "leaves in the middle and comes back; the piano comes unplugged"
        case .chords: return "a song made from chords"
        case .finished: return "every song's lessons are done"
        case .long: return "slips by lot, begins with the longest song"
        case .reads: return "slips by lot, 20, 5 and 10 minutes by turns, and has read on the Songs page every other day"
        }
    }
    var player: LeadLearner.Kind {
        switch self {
        case .right, .finished: return .right
        case .weakLeft: return .weakLeft
        case .oneBar: return .oneBar
        case .uneven: return .uneven
        case .late: return .late
        case .worse: return .worse
        default: return .lot
        }
    }
    func length(_ n: Int) -> SessionPlan.Length {
        switch self {
        case .ten: return .ten
        case .five: return .five
        case .mixed, .reads: return [.twenty, .five, .ten][n % 3]
        default: return .twenty
        }
    }
    /// Days until the next lesson.
    func gap(_ n: Int) -> Int { self == .seldom ? [1, 3, 6, 2][n % 4] : 1 }
}

public struct WholeTrial {
    public struct Day {
        public var number: Int
        public var length: SessionPlan.Length
        /// Seconds from the first turn to the last, with time to read between them.
        public var atPiano = 0.0
        var began: Double?
        public var goal: String?
        var hasMinute = false
        /// Eight bars of the Songs page were read before the lesson.
        var hasRead = false
        /// One below the learner's level, the hardest reading level allowed, when it ended.
        var mostReading = 1
        /// A rhythm was left to ask when it began.
        var hasRhythm = false
        /// What today's card would say for each length of this day's lesson, and the parts and the song it then has.
        struct Card { var line: String, minutes: Int, rows: [WholeRow], isBegun: Bool }
        var cards: [Card] = []
        public var entries: [WholeEntry] = []
        public var end: WholeMoment?
        /// What was shown while no piano was connected.
        public var waits: [WholeMoment] = []
        /// The lead's own turns, for its checker.
        var lead: [LeadEntry] = []
        public var seconds: Double { entries.last.map { $0.at + $0.took } ?? 0 }
        /// Once the song was over there was no minute left.
        var isFull: Bool { entries.last { $0.moment.part == .song }.map { Double(length.rawValue) * 60 - $0.at - $0.took < WholeLessonSession.leastMinute } ?? false }
        /// New bars were played in it.
        public var isRead: Bool { entries.contains { if case .reading = $0.moment.now, case .played(_, _, true) = $0.did { return true }; return false } }
        /// Steps ticked, by the entry that ticked them.
        public var ticks: [Int: String] = [:]
        /// Whether this lesson could look back, had something new, was begun with something known: before it began.
        var before: WholeLessonProgress
        var settled: [String: Set<String>] = [:]
    }
    public let learner: WholeLearner
    public private(set) var days: [Day] = []
    /// The longest any one step took on this computer, the made-up playing and its grading in it.
    public private(set) var slowest = 0.0
    public private(set) var faults: [String] = []
    public private(set) var progress = AppProgress()
    public private(set) var saved = WholeLessonProgress()
    /// All that the app would have kept.
    public var kept: AppProgress { var p = progress; p.wholeLesson = saved; return p }
    /// Sentences read back.
    public private(set) var sentences = 0
    public let songs: [SongEntry]

    /// Lesson plans take a while to make: made once.
    public final class Plans {
        private var made: [String: LeadPlan?] = [:]
        public init() {}
        public func of(_ s: SongEntry) -> LeadPlan? {
            if let p = made[s.id] { return p }
            let p = LeadPlan.make(s)
            made[s.id] = .some(p)
            return p
        }
    }

    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    /// A made-up first day.
    public static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// `song`: the song asked for on the first day; nil leaves it to the app.
    public init(_ learner: WholeLearner, songs all: [SongEntry], song: String? = nil, days count: Int = 28, seed: UInt64 = 7, start: Date = WholeTrial.start, plans: Plans = Plans(), progress before: AppProgress = AppProgress()) {
        self.learner = learner; progress = before
        var all = all, first = song
        if learner == .chords {
            var sheet = ChordSheet(name: "A made-up song", beats: .four, speed: 80)
            sheet.add(ChordText.read("[Verse]\nC G Am F\nC G F C\n\n[Chorus]\nF G C Am\nF G C C\n", beats: .four), to: nil)
            if let made = sheet.preview(.held) { all.append(made); first = made.id }
        }
        if learner == .long { first = all.max { $0.score.measures.count < $1.score.measures.count }?.id }
        songs = all
        if learner == .finished {
            // Everything ticked and played whole some time ago, a few reviews due each week.
            for (n, s) in all.enumerated() {
                var p = SongProgress(songId: s.id)
                p.completedSteps = Set(s.steps.map(\.id)); p.gradedRuns = s.steps.count; p.passedRuns = s.steps.count
                p.lastPracticed = start.addingTimeInterval(-86_400 * Double(20 + n % 9))
                p.recordFullRun(passed: true, clean: true, now: start.addingTimeInterval(-86_400 * Double(n % 12)))
                progress.songs[s.id] = p
            }
        }
        guard let stand = all.lazy.compactMap({ plans.of($0) }).first else { faults.append("no song has lessons"); return }
        var players: [String: LeadLearner] = [:]
        func player(_ s: SongEntry) -> LeadLearner {
            // A piece without lessons of its own (a warm-up, a rhythm, bars to read) is played as the first song would be.
            players[s.id] ?? LeadLearner(learner.player, plan: (all.contains { $0.id == s.id } ? plans.of(s) : nil) ?? stand, seed: seed &+ UInt64(s.id.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) % 100_003 }))
        }
        var offset = 0
        for n in 0..<count {
            let date = start.addingTimeInterval(86_400 * Double(offset)), today = PracticeLog.dayKey(date, calendar: WholeTrial.calendar)
            let number = offset + 1
            offset += learner.gap(n)
            func open(_ asked: String?) -> WholeLessonSession {
                WholeLessonSession(length: learner.length(n), song: asked, songs: all, progress: progress, saved: saved, now: date, calendar: WholeTrial.calendar, plans: { plans.of($0) })
            }
            let hasRead = learner == .reads && n % 2 == 1
            if hasRead { progress.markSightReadingDone(day: today) }
            // Today's card is worked out without any song's lessons: it has to name the song the lesson then has.
            progress.wholeLesson = saved
            let offer = WholeOffer.make(songs: all, progress: progress, now: date, calendar: WholeTrial.calendar)
            var day = Day(number: number, length: learner.length(n), before: saved)
            for s in all { if let p = progress.songs[s.id] { day.settled[s.id] = p.settled(in: s) } }
            // Ten minutes twice: every third such lesson has other parts.
            for (l, tens) in [(SessionPlan.Length.twenty, 0), (.ten, 0), (.ten, 2), (.five, 0)] {
                var asked = progress
                asked.wholeLesson.minutes = l.rawValue; asked.wholeLesson.tens = tens
                let lesson = WholeLessonSession(length: l, songs: all, progress: asked, saved: asked.wholeLesson, now: date, calendar: WholeTrial.calendar, touchLessons: true, plans: { plans.of($0) })
                let isBegun = lesson.goal.map { g in !(progress.songs[g.id]?.completedSteps.isEmpty ?? true) || days.contains { $0.entries.contains { $0.song == g.id } } } ?? false
                // On the Songs page before the lesson is opened, and on the lesson's own first page.
                for kept in [asked.wholeLesson, lesson.saved] {
                    asked.wholeLesson = kept
                    let card = WholeOffer.make(songs: all, progress: asked, now: date, calendar: WholeTrial.calendar)
                    day.cards.append(Day.Card(line: card.line, minutes: card.minutes, rows: lesson.rows, isBegun: isBegun))
                }
            }
            var s = open(n == 0 ? first : nil), steps = 0, hasLeft = false, skipped = 0, before: [WholeEntry] = [], leadBefore: [LeadEntry] = []
            day.goal = s.goal?.id; day.hasMinute = s.saved.hasMinute; day.hasRead = hasRead; day.hasRhythm = progress.rhythm.next() != nil
            func fault(_ text: String) { faults.append("\(learner.rawValue) day \(n + 1): \(text)") }

            if n > 0 || first == nil, offer.songId != s.goal?.id { fault("the card says \(offer.songId ?? "nothing"), the lesson \(s.goal?.id ?? "nothing")") }

            /// Grades one passage of a song and saves it as the app does.
            func go(_ song: SongEntry, _ ask: LeadAsk, step: LearningStep?, saves: Bool = true) -> (AttemptReport, PassageTimeline, Double) {
                let line = song.score.timeline(passage: song.score.passage(measures: ask.first, ask.last), tempoPercent: ask.percent)
                var p = player(song)
                let report = WholeTrial.grade(ask, line, p.play(ask, line, seconds: s.saved.seconds))
                players[song.id] = p
                let took = WholeLessonSession.seconds(Double(line.totalUs) / 1_000_000, waits: ask.mode == .wait)
                if ask.isOnlyATry { progress.recordTry(seconds: took, now: date) }
                else if saves { WholeTrial.save(&progress, song: song, step: step, ask: ask, report: report, seconds: took, now: date) }
                return (report, line, took)
            }
            // The clock of the day: it runs on between two turns, and when the lesson is left and opened again.
            var sitting = TimeAtPiano(), clock = 0.0
            func passed(_ seconds: Double) {
                clock += seconds + LeadTrial.between
                sitting.played(at: date.addingTimeInterval(clock))
                day.atPiano = clock - (day.began ?? clock)
                day.began = day.began ?? clock
                s.needsRest = sitting.needsRest(at: date.addingTimeInterval(clock))
            }
            func keep() {
                saved = s.saved; progress.ear = s.ear; progress.reading = s.reading
                if let lead = s.lead, let id = s.goal?.id { progress.lead[id] = lead.state }
                if s.hasRead { progress.markSightReadingDone(day: today) }
            }
            keep()
            while !s.isEnd {
                steps += 1
                if steps > 500 { fault("does not come to an end"); break }
                let m = s.now, clock = DispatchTime.now().uptimeNanoseconds
                defer { slowest = max(slowest, Double(DispatchTime.now().uptimeNanoseconds - clock) / 1_000_000_000) }
                switch m.now {
                case .rhythm, .ear, .touch, .connect: if s.turn != nil { fault("two screens for one thing") }
                default: if s.turn == nil { fault("no screen for \(WholeTrial.name(m))") }
                }
                let rows = s.rows, listed = rows.reduce(0) { $0 + $1.minutes }
                if !rows.contains(where: { $0.part == m.part && !$0.isOver }) { fault("the part at work is not in the list") }
                if !(1...learner.length(n).rawValue).contains(s.minutesLeft) { fault("\(s.minutesLeft) minutes left") }
                if let song = rows.first(where: { $0.part == .song }), rows.contains(where: { $0.part != .song && $0.minutes * 2 > song.minutes }) { fault("the song has no clear lead: \(rows.map(\.minutes))") }
                if rows.contains(where: { $0.part == .reading }) == hasRead { fault(hasRead ? "asked to read twice in a day" : "no reading in the list") }
                if rows.contains(where: { $0.part == .song || $0.part == .known }) ? listed != s.length.rawValue : listed > s.length.rawValue { fault("the list adds up to \(listed) minutes") }
                // One thing in every lesson, a different one each day.
                if learner == .skips, skipped < 2, steps > n % 9 {
                    skipped += 1
                    switch (n + skipped) % 4 { case 0: s.skipPart(); case 1: s.skipRung(); case 2: s.skipLesson(); default: s.skip() }
                    keep(); continue
                }
                if learner == .leaves, steps == 3 + n % 11 {
                    s.connected(false)
                    let was = s.saved
                    guard case .connect = s.now.now else { fault("without a piano it goes on"); break }
                    day.waits.append(s.now)
                    s.went(seconds: 30); s.heard(true, seconds: 30)
                    if s.saved != was { fault("time runs without a piano") }
                    s.connected(true)
                }
                passed(m.seconds)
                switch m.now {
                case .warmUp(let w):
                    let bars = 0...(w.piece.score.measures.count - 1)
                    let (r, line, took) = go(w.piece, LeadAsk(.route, bars, .both, w.fromMemory ? .rhythm : .wait, 100), step: nil, saves: false)
                    s.played(r, timeline: line, seconds: took, progress: progress)
                case .review(let v), .spot(let v):
                    let (r, line, took) = go(v.song, LeadAsk(.route, v.step.firstMeasure...v.step.lastMeasure, v.step.hand, v.step.mode, v.step.tempoPercent), step: v.song.steps.first { $0.id == v.step.id })
                    s.played(r, timeline: line, seconds: took, progress: progress)
                case .passage(let i):
                    guard let song = s.goal, let step = i.step else { fault("a passage without a step"); s.skip(); break }
                    let (r, line, took) = go(song, LeadAsk(.route, step.firstMeasure...step.lastMeasure, step.hand, step.mode, step.tempoPercent), step: song.steps.first { $0.id == step.id })
                    s.played(r, timeline: line, seconds: took, progress: progress)
                case .lead(let l):
                    guard let song = s.goal else { fault("the lead has no song"); s.skip(); break }
                    guard case .turn(let t) = l, t.ask.isGraded else { s.went(seconds: WholeLessonSession.seconds(l, song.score)); break }
                    let had = progress.songs[song.id]?.completedSteps ?? []
                    let (r, line, _) = go(song, t.ask, step: t.step.flatMap { id in song.steps.first { $0.id == id } })
                    if let new = progress.songs[song.id]?.completedSteps.subtracting(had).first { day.ticks[before.count + s.log.count] = new }
                    s.played(r, timeline: line, seconds: WholeLessonSession.seconds(l, song.score), progress: progress)
                case .rhythm(let e, let bpm):
                    let line = e.song.score.timeline(passage: e.song.score.wholePassage, tempoPercent: bpm * 100 / RhythmExercise.fullBPM)
                    var p = player(e.song)
                    let ask = LeadAsk(.route, 0...(e.song.score.measures.count - 1), .both, .rhythm, bpm * 100 / RhythmExercise.fullBPM)
                    let r = RhythmOnly.evaluate(timeline: line, hand: .both, events: p.play(ask, RhythmOnly.timeline(line, hand: .both), seconds: s.saved.seconds), tolerances: Tolerances())
                    players[e.song.id] = p
                    progress.rhythm.record(e.id, bpm: bpm, report: r)
                    s.played(r, timeline: line, seconds: m.seconds, progress: progress)
                case .ear: s.heard(learner.player == .right || (steps + n) % 3 != 0, seconds: m.seconds)
                case .reading(let p):
                    let bars = 0...(p.entry.score.measures.count - 1)
                    let (r, line, _) = go(p.entry, LeadAsk(.route, bars, .both, .rhythm, 100), step: nil, saves: false)
                    s.played(r, timeline: line, seconds: m.seconds, progress: progress)
                case .touch: s.went(seconds: 200, met: true)
                case .ownWarmUp, .known: s.went(seconds: m.seconds)
                case .connect, .end: break
                }
                keep()
                // Closed, and opened again: the same place, by what is saved alone.
                if !s.isEnd, steps % 5 == 2 || learner == .leaves && steps % 3 == 0 {
                    let kept = (try? JSONDecoder().decode(WholeLessonProgress.self, from: JSONEncoder().encode(saved))) ?? WholeLessonProgress()
                    if kept != saved { fault("what is saved is not what is read") }
                    let again = open(nil)
                    // A lesson's end is only a card: opened again, the next lesson may stand there.
                    if case .lead(.end) = s.now.now {} else if WholeTrial.name(again.now) != WholeTrial.name(s.now) { fault("opened again: \(WholeTrial.name(again.now)), not \(WholeTrial.name(s.now))") }
                    // This learner really leaves.
                    if learner == .leaves, !hasLeft, steps > 6 {
                        hasLeft = true; s.stop(); keep()
                        before += s.log; leadBefore += s.lead?.log ?? []
                        s = open(nil); keep()
                    }
                }
            }
            day.mostReading = max(1, min(4, SongShelves.level(songs: all, progress: progress) - 1))
            day.entries = before + s.log; day.lead = leadBefore + (s.lead?.log ?? []); day.end = s.now
            days.append(day)
            keep()
            if day.entries.isEmpty { fault("nothing at all to do") }
        }
        check(plans)
    }

    /// What is on the screen, for comparing.
    static func name(_ m: WholeMoment) -> String {
        switch m.now {
        case .lead(.turn(let t)): return "\(m.part?.rawValue ?? "") \(t.line)"
        case .lead(.end): return "\(m.part?.rawValue ?? "") end"
        case .lead(let l): return "\(m.part?.rawValue ?? "") \(String(describing: l).prefix(120))"
        default: return "\(m.part?.rawValue ?? "") \(m.line)"
        }
    }

    static func grade(_ ask: LeadAsk, _ line: PassageTimeline, _ events: [PerformanceEvent]) -> AttemptReport {
        guard ask.mode == .wait else { return RhythmEvaluator.evaluate(timeline: line, hand: ask.hand, events: events, tolerances: Tolerances()) }
        var wait = WaitModeSession(timeline: line, hand: ask.hand, tolerances: Tolerances())
        for e in events { _ = wait.handle(e) }
        return wait.report()
    }

    /// The app's own rules for a graded run of a song (`AppModel.recordAttempt`, which Linux cannot build).
    static func save(_ progress: inout AppProgress, song: SongEntry, step: LearningStep?, ask: LeadAsk, report: AttemptReport, seconds: Double, now: Date) {
        var p = progress.songs[song.id] ?? SongProgress(songId: song.id)
        var counted = report
        counted.troubleMeasures = song.whereTaught(report.troubleMeasures)
        let run = RunContext(firstMeasure: ask.first, lastMeasure: ask.last, hand: ask.hand, mode: ask.mode, tempoPercent: ask.percent, helpLevel: HelpLevel.some.rawValue)
        p.record(counted, context: song.whereTaught(run), now: now, phrases: song.phrases)
        if let step, report.result == .pass { p.completedSteps.insert(step.id) }
        let isWhole = ask.first == 0 && ask.last == song.score.measures.count - 1
        if report.result == .pass, ask.mode == .rhythm, isWhole { p.bestFullTempoPercent = max(p.bestFullTempoPercent, ask.percent) }
        if ask.mode == .rhythm, isWhole, ask.hand == .both, ask.percent >= 100, report.result.isGraded {
            p.recordFullRun(passed: report.result == .pass, clean: report.mistakeCount == 0, now: now)
        }
        progress.songs[song.id] = p
        progress.recordPracticeTime(seconds: seconds, gradedRun: report.result.isGraded, now: now)
    }

    // MARK: The rules, read off what happened

    private mutating func check(_ plans: Plans) {
        var rungs: [String: Int] = [:], rungDays: [String: Int] = [:], lastRung: String?, runningRung = 0
        var minutes: [(kind: WholeMinute, hasRhythm: Bool)] = []
        var idle: [String: Int] = [:]
        var step: Int?, cleanDays = 0, hardRuns = 0
        for d in days {
            func fault(_ s: String) { faults.append("\(learner.rawValue) day \(d.number): \(s)") }
            guard case .end? = d.end?.now else { fault("no end"); continue }
            // Within the minutes, by the app's own estimates. A turn begun first of all in the song may run on.
            let total = Double(d.length.rawValue) * 60
            if let last = d.entries.last, d.seconds > total + WholeLessonSession.grace, !(last.moment.part == .song && !d.entries.dropLast().contains { $0.moment.part == .song }) {
                fault("lasts \(Int(d.seconds / 60 * 10)) tenths of a minute, not \(d.length.rawValue) minutes")
            }
            // The parts in their order, and those of its length only.
            let order = d.entries.compactMap(\.moment.part).map { WholePart.allCases.firstIndex(of: $0)! }
            if order != order.sorted() { fault("the parts come out of order") }
            if let p = d.entries.compactMap(\.moment.part).first(where: { d.length.minutes($0, withMinute: d.hasMinute) == 0 }) { fault("\(p.rawValue) has no place in \(d.length.rawValue) minutes") }
            // The weakest bars of a look back: two of them, for two minutes at most, and before the song.
            let spots = d.entries.filter { if case .spot = $0.moment.now { return true }; return false }
            if spots.reduce(0, { $0 + $1.took }) > WholeLessonSession.spotTime { fault("the weakest bars take over two minutes") }
            // What is due is looked back at before any practice.
            let song = d.entries.first { $0.moment.part == .song }
            if case .lead(.turn(let t))? = song?.moment.now, [.left, .beat, .stayed].contains(t.ask.kind), learner != .skips { fault("looks back after the look back is over") }
            for (i, e) in d.entries.enumerated() {
                let begins = i == 0 || d.entries[i - 1].moment.part != e.moment.part
                if e.at + e.moment.seconds > total + WholeLessonSession.grace, !begins { fault("“\(e.moment.line)” begins too late") }
                switch e.moment.now {
                case .warmUp(let w):
                    if (rungDays[w.rung.id] ?? 0) >= w.rung.days || d.before.isDone(w.rung) { fault("warm-up \(w.rung.number) comes again though it is done") }
                    if begins {
                        rungs[w.rung.id, default: 0] += 1
                        runningRung = lastRung == w.rung.id ? runningRung + 1 : 1; lastRung = w.rung.id
                        if runningRung > WholeLessonProgress.mostCame { fault("warm-up \(w.rung.number) comes \(runningRung) lessons running") }
                    }
                    if w.fromMemory, case .played(true, _, _) = e.did { rungDays[w.rung.id, default: 0] += 1 }
                case .known(let p):
                    // Only what has gone.
                    if let s = songs.first(where: { $0.id == p.songId }), WholeLessonSession.known(s, progress.songs[s.id] ?? SongProgress(songId: s.id), seconds: .infinity) == nil { fault("\(s.title) is not known") }
                    if d.entries[..<i].contains(where: { if $0.did == .went, case .known(let q) = $0.moment.now { return q.songId == p.songId }; return false }) { fault("the same known song twice in a day") }
                case .rhythm: if begins { minutes.append((.rhythm, d.hasRhythm)) }
                case .ear: if begins { minutes.append((.ear, d.hasRhythm)) }
                case .passage(let item):
                    if let id = item.step?.id, d.settled[d.goal ?? ""]?.contains(id) == true { fault("\(id) is asked though it is done") }
                default: break
                }
            }
            // New bars in every lesson, whatever its length, and for a minute at most. Left out only where they were read
            // that day already, were passed over, or the song's own first turn left no time.
            let reading = d.entries.filter { $0.moment.part == .reading }, read = reading.filter { if case .played(_, _, true) = $0.did { return true }; return false }
            if d.hasRead ? !reading.isEmpty : read.isEmpty && learner != .skips && !d.isFull { fault(d.hasRead ? "asked to read twice in a day" : "nothing to read") }
            if reading.reduce(0, { $0 + $1.took }) > WholeLessonSession.mostMinute { fault("the minute of reading takes \(Int(reading.reduce(0) { $0 + $1.took })) seconds") }
            // They grow by one small step at a time, after three days without a slip, and never past what the level allows.
            if case .reading(let p)? = read.first?.moment.now, case .played(let passed, let slips, _)? = read.first?.did {
                if p.level > d.mostReading { fault("new bars of level \(p.level), and \(d.mostReading) is the most") }
                if let was = step, was != p.step {
                    if abs(was - p.step) > 1 { fault("new bars \(abs(was - p.step)) steps from the last") }
                    if p.step > was, cleanDays < 3 { fault("harder new bars after \(cleanDays) days without a slip") }
                    if p.step < was, hardRuns < 2 { fault("easier new bars after \(hardRuns) with many slips") }
                    cleanDays = 0; hardRuns = 0
                }
                step = p.step
                if slips >= 5 { hardRuns += 1; cleanDays = 0 } else { hardRuns = 0; if passed, slips == 0 { cleanDays += 1 } }
            }
            if read.count > 2 { fault("the same bars \(read.count) times") }
            if let g = d.goal, song != nil {
                idle[g] = d.ticks.isEmpty ? (idle[g] ?? 0) + 1 : 0
                if idle[g]! > 9 { fault("\(g) goes on for \(idle[g]!) lessons and brings nothing") }
            }
        }
        // By turns: never twice running, unless every rhythm is done and only the ear is left.
        for (a, b) in zip(minutes, minutes.dropFirst()) where a.kind == b.kind && b.hasRhythm { faults.append("\(learner.rawValue): \(a.kind.rawValue) twice running") }
        // The lead's own sentences, song by song, and the lesson's.
        for id in Set(days.compactMap(\.goal)) {
            guard let s = songs.first(where: { $0.id == id }), let plan = plans.of(s) else { continue }
            faults += LeadCheck(plan).faults(days.filter { $0.goal == id }.map(\.lead)).map { "\(learner.rawValue), \(id): \($0)" }
        }
        let read = WholeLessonCheck(songs: songs, plans: plans).faults(days)
        sentences = read.sentences
        faults += read.faults.map { "\(learner.rawValue) \($0)" }
    }
}
