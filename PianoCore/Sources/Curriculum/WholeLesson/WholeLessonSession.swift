import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

extension SessionPlan.Length {
    /// How the minutes are shared (docs/WHOLE-LESSON.md, "The minutes").
    public func minutes(_ part: WholePart) -> Int {
        switch (self, part) {
        case (.twenty, .warmUp), (.twenty, .stayed): return 2
        case (.twenty, .song): return 10
        case (.twenty, .minute): return 1
        case (.twenty, .known): return 4
        case (_, .reading): return 1
        case (.ten, .warmUp), (.ten, .stayed), (.ten, .known): return 1
        case (.ten, .song): return 6
        case (.ten, .minute): return 0
        case (.five, .stayed): return 1
        case (.five, .song): return 3
        case (.five, _): return 0
        }
    }
    /// Every third 10-minute lesson has the minute of rhythm or ear in place of the known piece.
    func minutes(_ part: WholePart, withMinute: Bool) -> Int {
        guard withMinute, self == .ten else { return minutes(part) }
        return part == .minute ? 1 : part == .known ? 0 : minutes(part)
    }
    public var parts: [WholePart] { WholePart.allCases.filter { minutes($0) > 0 } }
}

/// One go at a warm-up.
public struct WholeWarmUp: Sendable {
    public let rung: WarmUpRung
    public let key: WarmUpKey
    /// The small piece to play. In time at its own speed from memory; Wait for me with the music.
    public let piece: SongEntry
    /// The music and the dots are hidden.
    public let fromMemory: Bool
}

/// A passage from an earlier day, without help. Graded and saved like any run of its song.
public struct WholeReview: Sendable {
    public let song: SongEntry
    public let step: LearningStep
}

/// Bars to play for oneself: no marks, no result, nothing saved.
public struct WholePiece: Hashable, Sendable {
    public let songId: String
    public let bars: ClosedRange<Int>
    public let isWhole: Bool
}

public struct WholeEnd: Hashable, Sendable {
    /// True sentences about today, the first things first.
    public var lines: [String]
    /// "About 19 minutes."
    public var time: String
    /// After a long time at the piano (`TimeAtPiano`), a line of its own below the others.
    public var rest: String?
}

/// What is on the screen.
public enum WholeNow: Sendable {
    /// No piano: the same place waits, and no time is counted.
    case connect
    case warmUp(WholeWarmUp)
    /// A touch lesson as the warm-up (its own session and screens run it).
    case touch(WarmUpRung)
    /// Every warm-up is done: the scale and the chords of the song (`WarmUp`), for oneself.
    case ownWarmUp(SongEntry)
    case review(WholeReview)
    /// The weakest bar or two of that look back, by themselves, once without a slip.
    case spot(WholeReview)
    /// The app leads: `WholeLessonSession.lead` says the rest.
    case lead(LeadNow)
    /// A song the app has no lessons for: the practice plan's passage, and its check.
    case passage(SessionPlan.Item)
    case rhythm(RhythmExercise, bpm: Int)
    /// The level and the place in it (`EarMelody.levels`).
    case ear(level: Int, index: Int)
    case reading(SightReading.Piece)
    case known(WholePiece)
    case end(WholeEnd)
}

/// One moment of the lesson, with its words.
public struct WholeMoment: Sendable {
    public var part: WholePart?
    public var now: WholeNow
    /// Said once: how the last thing went, where nothing else says it.
    public var over = ""
    /// Said once, where a part begins: what comes now. On a line of its own.
    public var intro = ""
    /// What to do, and why. In the song's part they are the lead's own.
    public var line = "", why = ""
    /// About how long it takes.
    public var seconds = 0.0
}

/// One thing that happened, for the end, the printed lessons and the checks.
public struct WholeEntry: Sendable {
    public enum Did: Hashable, Sendable {
        case played(passed: Bool, slips: Int, isGraded: Bool), heard(Bool), went, skipped, stopped
    }
    public var moment: WholeMoment
    public var did: Did
    /// Seconds the lesson had lasted before it, and how long it took.
    public var at: Double, took: Double
    /// In the song's part: which song, and how it went there.
    public var song: String?
    /// After a look back with slips: how many in which bar.
    public var slips: [Int: Int]?
    /// Taps on time and taps in all, for a rhythm.
    public var taps: (onTime: Int, all: Int, extra: Int)?
}

/// Today's lesson as one: the lesson decides, the screen obeys (as `LeadSession` and `ByHeartSession` do). No screen,
/// sound or clock here. The app saves each run by its usual rules, then says how it went and hands over the progress as
/// it is now; after every call it saves `saved`, `lead?.state` with `lead?.teachDone`, `ear` and `reading`.
public struct WholeLessonSession: Sendable {
    /// Longer than the learner chose (`saved.minutes`) only for a warm-up opened by hand in five minutes.
    public private(set) var length: SessionPlan.Length
    public let today: String
    public private(set) var saved: WholeLessonProgress
    public private(set) var lead: LeadSession?
    public private(set) var ear: EarProgress
    /// How hard the new bars are by now, for the app to keep beside `ear`.
    public private(set) var reading: ReadingProgress
    public private(set) var log: [WholeEntry] = []
    /// The song of the lesson; nil when every song's lessons are done.
    public let goal: SongEntry?

    let songs: [SongEntry]
    private var progress: AppProgress
    private let date: Date, calendar: Calendar
    private let plan: LeadPlan?
    private let hasTouch: Bool
    private var isConnected: Bool
    private(set) var place = WholeMoment(part: nil, now: .connect)
    private var over = "", intro = ""
    /// Something has been played in the part at work.
    private var isOpen = false
    private var items: [SessionPlan.Item] = []
    /// What the song's part had already brought when this sitting began.
    private let before: Set<String>
    private var isNews = false, isTicked = false

    /// A song makes way for two weeks after so many lessons running with nothing new at all, or with no new tick.
    static let restDays = 14, mostStill = 4, mostUnticked = 8
    static let mostGoes = 3, mostMelodies = 2
    /// A spot at work may run on this long, from the minutes of the last part.
    static let grace = 45.0
    /// The weakest bars after a look back: two minutes at most.
    static let spotTime = 120.0
    static let leastKnown = 20.0, leastMinute = 40.0
    /// Looking four new bars over before the first key, a guess; and what a minute may come to.
    static let look = 20.0, mostMinute = 65.0

    /// `song`: the learner's choice; nil for the app's. `plans`: the song's lessons (the app keeps them made).
    /// `touchLessons`: the touch lessons can be opened as warm-ups. `another`: one more lesson on a day that has had one.
    public init(length: SessionPlan.Length, song: String? = nil, songs: [SongEntry], progress: AppProgress, saved: WholeLessonProgress,
                now date: Date, calendar: Calendar = .autoupdatingCurrent, isConnected: Bool = true, touchLessons: Bool = false, another: Bool = false,
                plans: (SongEntry) -> LeadPlan? = { LeadPlan.make($0) }) {
        let today = PracticeLog.dayKey(date, calendar: calendar)
        self.length = length; self.today = today; self.songs = songs; self.date = date; self.calendar = calendar; self.isConnected = isConnected; hasTouch = touchLessons
        var saved = saved
        let isNew = saved.day != today
        if isNew || another {
            saved.ended = isNew ? [] : [.warmUp]; saved.spot = nil
            saved.seconds = 0; saved.partSeconds = 0; saved.goes = 0; saved.minute = nil
            if isNew { saved.rung = nil; saved.lesson = nil }
            if length == .ten { saved.tens += 1 }
            saved.hasMinute = length == .ten && saved.tens % 3 == 0
            saved.hasReading = true; saved.isReading = false
            if isNew { saved.reads = 0 }
        } else { saved.takeUp(today: today) }
        // The song of a lesson left today goes on, unless another is chosen.
        let asked = song ?? (isNew || another ? nil : saved.song)
        if let song { saved.resting[song] = nil; saved.still[song] = nil }
        saved.resting = saved.resting.filter { WholeLessonSession.days(from: $0.value, to: today).map { $0 < WholeLessonSession.restDays } ?? false }
        let goal = asked.flatMap { id in songs.first { $0.id == id } } ?? WholeLessonSession.goal(songs: songs, progress: progress, resting: Set(saved.resting.keys), today: today, plans: plans)
        self.goal = goal; plan = goal.flatMap(plans)
        if let goal { saved.closed.remove(goal.id) }
        if goal?.id != saved.song { saved.lesson = nil }
        saved.day = today; saved.minutes = length.rawValue; saved.song = goal?.id
        if saved.firstRung == nil { saved.firstRung = WholeLessonSession.firstRung(songs: songs, progress: progress) }
        var ear = progress.ear
        ear.begin(day: today)
        self.saved = saved; self.progress = progress; self.ear = ear; reading = progress.reading
        before = goal.map { WholeLessonSession.reached($0, progress) } ?? []
        if let goal, plan == nil { items = SessionPlan.make(length: length, goal: goal, songs: songs, progress: progress, now: date).items.filter { $0.kind == .focus || $0.kind == .check } }
        isOpen = saved.partSeconds > 0
        advance()
    }

    // MARK: The song

    /// The song played last that still has a lesson; else the one the Today card would suggest; else one that rests.
    /// Nil when every song's lessons are done.
    static func goal(songs: [SongEntry], progress: AppProgress, resting: Set<String>, today: String, plans: (SongEntry) -> LeadPlan?) -> SongEntry? {
        return goal(songs: songs, progress: progress, resting: resting) { s in
            // Every step done and nothing waiting: no need to make its lessons, which takes a while.
            if progress.songs[s.id]?.far(in: s).isFinished == true, progress.lead[s.id]?.left.allSatisfy({ $0.isOver }) ?? true { return false }
            guard let plan = plans(s) else { return !(progress.songs[s.id]?.far(in: s).isFinished ?? false) }
            return LeadSession(plan: plan, progress: progress.lead[s.id] ?? LeadProgress(), done: progress.songs[s.id]?.completedSteps ?? [], today: today) != nil
        }
    }
    /// The same without making any song's lessons, for today's card: unlike the lesson's own choice only where every lesson
    /// left of a song was skipped by hand.
    static func likelyGoal(songs: [SongEntry], progress: AppProgress, today: String, saved id: String?) -> SongEntry? {
        if let s = id.flatMap({ id in songs.first { $0.id == id } }) { return s }
        let resting = progress.wholeLesson.resting.filter { days(from: $0.value, to: today).map { $0 < restDays } ?? false }
        return goal(songs: songs, progress: progress, resting: Set(resting.keys)) { s in
            !progress.wholeLesson.closed.contains(s.id) && (!(progress.songs[s.id]?.far(in: s).isFinished ?? false) || !(progress.lead[s.id]?.left.allSatisfy(\.isOver) ?? true))
        }
    }
    private static func goal(songs: [SongEntry], progress: AppProgress, resting: Set<String>, isOpen: (SongEntry) -> Bool) -> SongEntry? {
        func isBegun(_ s: SongEntry) -> Bool { !(progress.songs[s.id]?.completedSteps.isEmpty ?? true) || progress.lead[s.id]?.day != nil }
        let begun = songs.filter(isBegun).sorted { (progress.songs[$0.id]?.lastPracticed ?? .distantPast, $1.id) > (progress.songs[$1.id]?.lastPracticed ?? .distantPast, $0.id) }
        if let last = begun.first(where: { !resting.contains($0.id) && isOpen($0) }) { return last }
        if let new = TodayChoice.suggestedSong(songs: songs.filter { !resting.contains($0.id) }, underway: [], progress: progress, started: { id in begun.contains { $0.id == id } }) { return new }
        return begun.last { isOpen($0) }
    }
    /// All that a lesson can bring: steps ticked, stretches joined, lessons gone through.
    private static func reached(_ s: SongEntry, _ p: AppProgress) -> Set<String> {
        let lead = p.lead[s.id]
        return (p.songs[s.id]?.completedSteps ?? []).union((lead?.stretches ?? []).map { "s." + $0 }).union((lead?.passed ?? []).map { "p." + $0 })
    }
    /// Whole days between two day keys.
    static func days(from a: String, to b: String) -> Int? {
        func number(_ key: String) -> Int? {
            let p = key.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]), (1...9999).contains(p[0]) else { return nil }
            // Days since a fixed day, counted from March so that February's end comes last.
            let y = p[1] > 2 ? p[0] : p[0] - 1, m = (p[1] + 9) % 12
            return 365 * y + y / 4 - y / 100 + y / 400 + (m * 306 + 5) / 10 + p[2]
        }
        guard let x = number(a), let y = number(b) else { return nil }
        return y - x
    }
    /// Where the warm-ups begin: five keys, or later for someone at level 3 and up (`SongShelves.level`). Decided once, before the
    /// first lesson.
    static func firstRung(songs: [SongEntry], progress: AppProgress) -> Int {
        let level = SongShelves.level(songs: songs, progress: progress)
        return level >= 4 ? 7 : level == 3 ? 4 : 1
    }

    // MARK: What is on the screen

    public var now: WholeMoment {
        guard !isConnected, !isEnd else { return place }
        var m = place
        m.now = .connect; m.over = ""; m.intro = ""; m.why = ""; m.seconds = 0
        m.line = log.isEmpty && saved.seconds == 0 ? "Connect your piano, and the lesson begins." : "The piano is not connected. The lesson waits here, and no time is counted."
        if let listen, let goal { m.why = "Until then you can listen to \(WholeWords.passage(listen, goal))." }
        return m
    }
    public var isEnd: Bool { if case .end = place.now { return true }; return false }
    /// The bars of the song's next lesson, to hear while no piano is connected.
    public var listen: ClosedRange<Int>? {
        guard let goal, let plan else { return nil }
        let l = lead?.lesson ?? LeadSession(plan: plan, progress: progress.lead[goal.id] ?? LeadProgress(), done: progress.songs[goal.id]?.completedSteps ?? [], today: today)?.lesson
        return l?.bars
    }
    /// The learner has been at the piano for long (`TimeAtPiano`): said on the last page. The app knows the time.
    public var needsRest = false
    public mutating func connected(_ on: Bool) { isConnected = on }

    /// What a part has in it today, in a few words; nil when there is nothing.
    func what(_ part: WholePart) -> String? {
        let isOver = saved.ended.contains(part)
        switch part {
        case .warmUp:
            guard let r = WarmUpRung.of(saved.rung) ?? saved.nextRung(touch: hasTouch) else { return goal.map { "The key of \($0.title)" } }
            return "Number \(r.number.ofAll): \(TeachWords.small(r.title))"
        case .stayed:
            if let s = log.lazy.compactMap({ e -> String? in if case .review(let v) = e.moment.now { return v.song.title }; return nil }).first { return s }
            if isOver { return log.contains { $0.moment.part == .stayed } ? goal?.title : nil }
            if let s = saved.spot.flatMap({ p in songs.first { $0.id == p.song } }) { return s.title }
            if nextLead?.state.isLookingBack == true { return goal?.title }
            return review()?.song.title
        case .song:
            guard let goal else { return nil }
            guard let l = nextLead else { return plan == nil && !items.isEmpty ? goal.title : isOver ? goal.title : nil }
            return l.isBackOnly ? goal.title : "\(goal.title), lesson \(l.lesson.number)"
        case .reading: return saved.isReading || isReadingDue ? "Four new bars" : nil
        case .minute: return nextMinute().map { $0 == .ear ? "Playing by ear" : $0.rawValue.prefix(1).uppercased() + $0.rawValue.dropFirst() }
        case .known: return (isOver ? songs.first { saved.known[$0.id] == today } : pieces().first.flatMap { p in songs.first { $0.id == p.songId } })?.title
        }
    }
    private var nextLead: LeadSession? {
        if let lead { return lead }
        guard let goal, let plan else { return nil }
        return LeadSession(plan: plan, lesson: saved.lesson, progress: progress.lead[goal.id] ?? LeadProgress(), done: progress.songs[goal.id]?.completedSteps ?? [], today: today)
    }

    // MARK: Time

    private var total: Double { Double(length.rawValue) * 60 }
    private var left: Double { total - saved.seconds }
    private func budget(_ part: WholePart) -> Double { Double(length.minutes(part, withMinute: saved.hasMinute)) * 60 }
    func minutes(_ part: WholePart) -> Int { length.minutes(part, withMinute: saved.hasMinute) }
    /// The part at work, also while no piano is connected.
    public var here: WholePart? { place.part }
    /// What is asked now, also while no piano is connected.
    public var asked: WholeMoment { place }
    var partSeconds: Double { saved.partSeconds }
    private func has(_ part: WholePart) -> Bool { length.minutes(part, withMinute: saved.hasMinute) > 0 }
    /// Kept free for the new bars. In five minutes only for going through them once, 42 seconds at the slowest: the second
    /// go comes when the song leaves time for it.
    static func readingTime(_ l: SessionPlan.Length) -> Double { l == .five ? 42 : 60 }
    /// What the parts after the song still need.
    private var reserve: Double {
        (has(.reading) && !saved.ended.contains(.reading) && isReadingDue ? WholeLessonSession.readingTime(length) : 0)
            + (has(.minute) && !saved.ended.contains(.minute) && nextMinute() != nil ? 60 : 0) + (has(.known) && !saved.ended.contains(.known) && !pieces().isEmpty ? budget(.known) : 0)
    }

    /// About how long these bars take. Waiting for the keys takes longer than the music; the beat is counted in.
    static func seconds(_ music: Double, waits: Bool) -> Double { waits ? 3 + music * 1.6 : 6 + music }
    static func seconds(_ score: Score, _ bars: ClosedRange<Int>, percent: Int = 100) -> Double { bars.reduce(0) { $0 + score.barSeconds($1) } * 100 / Double(max(percent, 1)) }
    /// A lead's turn with the app's own turns before it; a card to read.
    static func seconds(_ now: LeadNow, _ score: Score) -> Double {
        switch now {
        case .card, .find, .memory: return 25
        case .end: return 8
        case .turn(let t):
            return seconds(seconds(score, t.ask.bars, percent: t.ask.percent), waits: t.ask.mode == .wait) + t.demos.reduce(0) { $0 + seconds(score, $1.bars, percent: $1.percent) }
        }
    }
    private func seconds(_ now: WholeNow) -> Double {
        switch now {
        case .connect, .end: return 0
        case .warmUp(let w): return WholeLessonSession.seconds(WholeLessonSession.seconds(w.piece.score, 0...(w.piece.score.measures.count - 1)), waits: !w.fromMemory)
        case .touch: return 240
        case .ownWarmUp(let s): return WholeLessonSession.seconds(WholeLessonSession.seconds(s.score, 0...(s.score.measures.count - 1)), waits: true)
        case .review(let r), .spot(let r): return WholeLessonSession.seconds(WholeLessonSession.seconds(r.song.score, r.step.firstMeasure...r.step.lastMeasure, percent: r.step.tempoPercent), waits: r.step.mode == .wait)
        case .lead(let n): return goal.map { WholeLessonSession.seconds(n, $0.score) } ?? 0
        case .passage(let i):
            guard let goal, let s = i.step else { return 0 }
            return WholeLessonSession.seconds(WholeLessonSession.seconds(goal.score, s.firstMeasure...s.lastMeasure, percent: s.tempoPercent), waits: s.mode == .wait)
        case .rhythm(let e, let bpm): return 6 + WholeLessonSession.seconds(e.song.score, 0...(e.song.score.measures.count - 1), percent: bpm * 100 / RhythmExercise.fullBPM)
        case .ear(let level, let index):
            let s = EarMelody.levels[level][index].score
            return 10 + 2 * WholeLessonSession.seconds(s, 0...(s.measures.count - 1))
        // The first time with a look at them before.
        case .reading(let p): return (saved.goes == 0 ? WholeLessonSession.look : 0) + WholeLessonSession.seconds(WholeLessonSession.seconds(p.entry.score, 0...(p.entry.score.measures.count - 1)), waits: false)
        case .known(let p): return songs.first { $0.id == p.songId }.map { WholeLessonSession.seconds(WholeLessonSession.seconds($0.score, p.bars), waits: true) } ?? 0
        }
    }

    // MARK: From part to part

    private mutating func advance() {
        for part in WholePart.allCases where has(part) && !saved.ended.contains(part) {
            if open(part) { return }
            close(part)
        }
        end()
    }
    private mutating func close(_ part: WholePart) {
        if part == .song { count() }
        if part == .reading { wasRead() }
        saved.ended.insert(part); saved.partSeconds = 0; saved.goes = 0; isOpen = false
    }
    /// This part is over: on to the next.
    private mutating func next(after part: WholePart) { close(part); advance() }

    private mutating func say(_ s: String) { over += (over.isEmpty || s.isEmpty ? "" : " ") + s }
    /// Puts it on the screen. `intro`: said when the part begins, or is opened again.
    private mutating func show(_ part: WholePart, _ now: WholeNow, intro: String = "", line: String = "", why: String = "") {
        if place.part != part { self.intro += (self.intro.isEmpty || intro.isEmpty ? "" : " ") + intro }
        place = WholeMoment(part: part, now: now, over: over, intro: self.intro, line: line, why: why, seconds: seconds(now))
        over = ""; self.intro = ""
    }

    private mutating func open(_ part: WholePart) -> Bool {
        switch part {
        case .warmUp: return openWarmUp(why: nil)
        case .stayed: return openStayed()
        case .song: return openSong()
        case .reading: return openReading(why: "")
        case .minute: return openMinute(why: "")
        case .known: return openKnown()
        }
    }

    // MARK: Warm up

    private mutating func openWarmUp(why: String?) -> Bool {
        if WarmUpRung.of(saved.rung) == nil { saved.rung = saved.nextRung(touch: hasTouch)?.id }
        guard let rung = WarmUpRung.of(saved.rung) else {
            guard let goal else { return false }
            let own = WarmUp.entry(for: goal)
            show(.warmUp, .ownWarmUp(own), intro: "To warm up, the key of \(goal.title).", line: "The \(WarmUpKey.of(goal).name) scale, then the song's chords, for yourself. Nothing is marked.")
            return true
        }
        var r = saved.rungs[rung.id] ?? WholeLessonProgress.Rung()
        if saved.goes == 0, !isOpen { r.came += 1; saved.rungs[rung.id] = r; isOpen = true }
        let intro = "To warm up, number \(rung.number.ofAll): \(TeachWords.small(rung.title))."
        if rung.touchLesson != nil { show(.warmUp, .touch(rung), intro: intro, line: rung.what(in: rung.key(for: goal))); return true }
        // The same key all day, also when it has just gone in it.
        let key = rung.key(for: goal, had: r.days.contains(today) || r.sure.contains(today) ? Array(r.keys.dropLast()) : r.keys)
        guard let piece = rung.entry(in: key) else { return false }
        let w = WholeWarmUp(rung: rung, key: key, piece: piece, fromMemory: r.hasLooked)
        show(.warmUp, .warmUp(w), intro: intro,
             line: rung.what(in: key) + (w.fromMemory ? " From memory, slowly: \(rung.bpm) beats a minute." : " With the music, as slowly as you like."),
             why: why ?? (r.days.isEmpty ? (r.sure.isEmpty || !w.fromMemory ? "" : "The notes came right from memory last time. Now with the beat.") : "It went from memory \(r.days.count == 1 ? "on one day" : "on two days") already."))
        return true
    }

    private mutating func afterWarmUp(_ w: WholeWarmUp, _ r: AttemptReport) {
        guard r.result.isGraded else { return again("That time does not count. The same again, when you are ready.") }
        saved.goes += 1
        let passed = r.result == .pass
        var why = WholeWords.went(r)
        if passed, w.fromMemory {
            if !(saved.rungs[w.rung.id]?.days.contains(today) ?? false) {
                saved.rungs[w.rung.id, default: WholeLessonProgress.Rung()].days.append(today)
                saved.rungs[w.rung.id]!.keys.append(w.key.name)
            }
            let had = saved.rungs[w.rung.id]!.days.count
            say("\(why) \(had >= w.rung.days ? "That warm-up is done." : had == w.rung.days - 1 ? "Once more from memory on another day, and it is done." : "From memory on \(TeachWords.number(w.rung.days - had)) more days, and it is done.")")
            return next(after: .warmUp)
        }
        // From memory every note was there, only not in time: the notes are known, and that counts for something.
        let isSure = w.fromMemory && !passed && r.mistakeCount == 0
        if isSure {
            var p = saved.rungs[w.rung.id] ?? WholeLessonProgress.Rung()
            p.beatTries += 1
            if !p.sure.contains(today), !p.days.contains(today) { p.sure.append(today); p.keys.append(w.key.name) }
            saved.rungs[w.rung.id] = p
            if saved.isSure(w.rung) { say("The notes are sure. The beat can come later."); return next(after: .warmUp) }
        }
        if passed { saved.rungs[w.rung.id, default: WholeLessonProgress.Rung()].hasLooked = true; why += " Now without the music." }
        else { why += w.fromMemory ? " Once more from memory." : " Once more with the music." }
        // Two goes from memory with slips: back to the music, today or next time. Sure notes need no music.
        if !passed, w.fromMemory, !isSure, saved.goes >= 2 { saved.rungs[w.rung.id]!.hasLooked = false; why = WholeWords.went(r) + " Once more with the music." }
        _ = openWarmUp(why: why)
        if saved.goes >= WholeLessonSession.mostGoes || saved.partSeconds + place.seconds > budget(.warmUp) {
            // Said as it is: how it went, and whether it comes again.
            say("\(WholeWords.went(r)) \(saved.nextRung(touch: hasTouch) == w.rung ? "It comes again next time." : "Next time another one has its turn.")")
            next(after: .warmUp)
        }
    }

    /// The learner passes over this warm-up for good. It stays in the list.
    public mutating func skipRung() {
        guard place.part == .warmUp, let id = saved.rung else { return skip() }
        note(.skipped)
        saved.rungs[id, default: WholeLessonProgress.Rung()].isSkipped = true
        saved.rung = nil; saved.goes = 0; isOpen = false
        guard saved.partSeconds == 0, saved.nextRung(touch: hasTouch) != nil else { return next(after: .warmUp) }
        place.part = nil
        _ = openWarmUp(why: "")
    }

    // MARK: What stayed

    private mutating func openLead() {
        guard lead == nil, let plan, let goal else { return }
        lead = LeadSession(plan: plan, lesson: saved.lesson, progress: progress.lead[goal.id] ?? LeadProgress(), done: progress.songs[goal.id]?.completedSteps ?? [],
                           teachDone: progress.teachMe[goal.id]?.done ?? [], today: today)
        keepLesson()
    }
    private mutating func keepLesson() { if let lead { saved.lesson = lead.isBackOnly ? nil : lead.lesson.id } }

    private func stayedIntro(_ s: SongEntry) -> String { saved.ended.contains(.song) ? "What stayed of \(s.title)?" : "Before any practice: what stayed of \(s.title)?" }
    private mutating func openStayed() -> Bool {
        openLead()
        if let lead, lead.state.isLookingBack, let goal {
            show(.stayed, .lead(lead.now), intro: stayedIntro(goal))
            return true
        }
        if let p = saved.spot, let s = songs.first(where: { $0.id == p.song }), p.first >= 0, p.first <= p.last, p.last < s.score.measures.count {
            isOpen = true
            openSpot(s, p.first...p.last, why: "")
            return true
        }
        guard !isOpen, let r = review() else { return false }
        isOpen = true
        show(.stayed, .review(r), intro: stayedIntro(r.song),
             line: "\(TeachWords.capital(WholeWords.passage(r.step.firstMeasure...r.step.lastMeasure, r.song))), \(WholeWords.how(r.step, r.song)), without help.", why: "It is due for a look back.")
        return true
    }

    private mutating func openSpot(_ s: SongEntry, _ bars: ClosedRange<Int>, why: String) {
        saved.spot = WholeLessonProgress.Spot(song: s.id, first: bars.lowerBound, last: bars.upperBound)
        let step = LearningStep(id: "whole-spot", kind: .trouble, title: "", detail: "", firstMeasure: bars.lowerBound, lastMeasure: bars.upperBound, hand: .both, mode: .wait, tempoPercent: 100)
        show(.stayed, .spot(WholeReview(song: s, step: step)), intro: "One thing first, from \(s.title).", line: "Only \(TeachWords(score: s.score).bars(bars)), once without a slip.", why: why)
    }

    /// The slips of each bar, as the lead places them.
    static func slips(_ r: AttemptReport, _ t: PassageTimeline, _ step: LearningStep) -> [Int: Int] {
        LeadResult(r, LeadAsk(.route, step.firstMeasure...step.lastMeasure, step.hand, step.mode, step.tempoPercent), timeline: t).slips
    }
    /// The bar with the most slips, with a neighbour that slipped too.
    static func weakest(_ r: AttemptReport, _ t: PassageTimeline, _ step: LearningStep) -> ClosedRange<Int>? {
        let slips = slips(r, t, step)
        guard let worst = slips.max(by: { ($0.value, $1.key) < ($1.value, $0.key) })?.key else { return nil }
        let beside = [worst - 1, worst + 1].filter { slips[$0] != nil }.max { slips[$0]! < slips[$1]! }
        return min(worst, beside ?? worst)...max(worst, beside ?? worst)
    }

    private mutating func afterReview(_ v: WholeReview, _ r: AttemptReport, _ t: PassageTimeline) {
        isOpen = true
        guard r.mistakeCount > 0, let bars = WholeLessonSession.weakest(r, t, v.step) else {
            say(r.result == .pass ? "It stayed: \(v.step.firstMeasure == 0 && v.step.lastMeasure == v.song.score.measures.count - 1 ? "the whole song" : WholeWords.passage(v.step.firstMeasure...v.step.lastMeasure, v.song, named: false)), no slips." : WholeWords.went(r))
            return next(after: .stayed)
        }
        // Its weakest place once by itself, before anything new.
        saved.goes = 0; saved.partSeconds = 0
        let slips = WholeLessonSession.slips(r, t, v.step), here = bars.reduce(0) { $0 + (slips[$1] ?? 0) }, all = slips.values.reduce(0, +)
        log[log.count - 1].slips = slips
        openSpot(v.song, bars, why: "\(WholeWords.went(r)) \(all == 1 ? "It was here." : here == all ? "They were all here." : here * 2 > all ? "Most of them were here." : "Some of them were here.")")
    }

    private mutating func afterSpot(_ v: WholeReview, _ r: AttemptReport) {
        saved.goes += 1
        let isClean = r.result == .pass && r.mistakeCount == 0
        if isClean || saved.goes >= WholeLessonSession.mostGoes || saved.partSeconds + place.seconds > WholeLessonSession.spotTime {
            say(WholeWords.went(r)); saved.spot = nil
            return next(after: .stayed)
        }
        openSpot(v.song, v.step.firstMeasure...v.step.lastMeasure, why: "\(WholeWords.went(r)) Once more, slowly.")
    }

    private static func fits(_ s: SongEntry, _ step: LearningStep, _ length: SessionPlan.Length) -> Bool {
        seconds(seconds(s.score, step.firstMeasure...step.lastMeasure, percent: step.tempoPercent), waits: step.mode == .wait) <= 120 * Double(length.minutes(.stayed))
    }
    static func dueSong(songs: [SongEntry], progress: AppProgress, not id: String?, length: SessionPlan.Length, now: Date) -> SongEntry? {
        progress.songsDueForReview(now: now).lazy.filter { $0 != id }.compactMap { id in songs.first { $0.id == id } }.first { s in s.steps.first { $0.kind == .wholeFull }.map { fits(s, $0, length) } ?? false }
    }
    /// The review the practice plan would give: a song that is due, once through, where that fits; else a short passage.
    private func review() -> WholeReview? {
        if let s = WholeLessonSession.dueSong(songs: songs, progress: progress, not: goal?.id, length: length, now: date), let full = s.steps.first(where: { $0.kind == .wholeFull }) { return WholeReview(song: s, step: full) }
        let focus = goal.map { SessionPlan.focusStep($0, progress: progress.songs[$0.id] ?? SongProgress(songId: $0.id)) }
            ?? LearningStep(id: "none", kind: .trouble, title: "", detail: "", firstMeasure: 0, lastMeasure: 0, hand: .both, mode: .wait, tempoPercent: 100)
        guard let p = PassageReview.next(songs: songs, progress: progress, goalID: goal?.id ?? "", focus: focus, now: date),
              let s = songs.first(where: { $0.id == p.songId }), WholeLessonSession.fits(s, p.step, length) else { return nil }
        return WholeReview(song: s, step: p.step)
    }

    // MARK: The song

    private mutating func openSong() -> Bool {
        openLead()
        guard let goal else { return false }
        if let lead {
            if case .end(let e) = lead.now, e.next == nil, e.reason != .lesson { return false }
            let isBack = lead.isBackOnly || lead.state.isLookingBack
            showLead(intro: isBack ? "Now \(goal.title)." : "Now \(goal.title), lesson \(lead.lesson.number): \(WholeWords.passage(lead.lesson.bars, goal, named: false)).")
            return true
        }
        guard plan == nil, let item = items.first, let step = item.step else { return false }
        show(.song, .passage(item), intro: "Now \(goal.title).",
             line: "\(TeachWords.capital(WholeWords.passage(step.firstMeasure...step.lastMeasure, goal))), \(WholeWords.how(step, goal))\(item.unassisted ? ", without help" : "").")
        return true
    }

    private mutating func showLead(intro: String = "") {
        guard let lead else { return }
        let isFirst = place.part != .song, time = seconds(.lead(lead.now))
        // The song's last lessons can be one long turn: said before it begins.
        let long = isFirst && !isOpen && time > left - reserve ? " The next turn takes about \(TeachWords.number(max(2, Int((time / 60).rounded())))) minutes." : ""
        show(.song, .lead(lead.now), intro: intro + long)
    }

    /// After anything in the song's lessons, also while they look back.
    private mutating func afterLead(from part: WholePart) {
        leaveOutFaster()
        guard let lead, let goal else { return next(after: part) }
        isOpen = true
        keepLesson()
        if part == .stayed {
            if lead.state.isLookingBack { return show(.stayed, .lead(lead.now)) }
            if case .end(let e) = lead.now, e.reason == .back || e.next == nil { close(.stayed); return next(after: .song) }
            return next(after: .stayed)
        }
        // Nothing left on any later day either: what was only given up for today, or waits for tomorrow, comes back.
        if case .end(let e) = lead.now, e.next == nil, e.reason != .long, let plan, progress.songs[goal.id]?.far(in: goal).isFinished != true,
           LeadSession(plan: plan, progress: lead.state, done: progress.songs[goal.id]?.completedSteps ?? [], today: "later") == nil { saved.closed.insert(goal.id) }
        if case .end(let e) = lead.now, e.reason == .long { return timeIsUp(goal) }
        let time = seconds(.lead(lead.now))
        var limit = total - reserve
        // A spot is not left between two tries, if the last part can spare it.
        if case .turn(let t) = lead.now, t.ask.place != nil, has(.known), limit < total { limit += min(WholeLessonSession.grace, budget(.known) / 2) }
        // After the faster try the bar comes once more at its usual speed, whatever the clock says.
        let wasFaster = lead.log.last.map { e in if e.did == .played, case .turn(let t) = e.now { return t.ask.isOnlyATry }; return false } ?? false
        if case .end = lead.now {} else if saved.seconds + time > limit, !wasFaster { return timeIsUp(goal) }
        showLead()
    }

    /// The faster try comes only where there is time for it and for the calm turn after it.
    private mutating func leaveOutFaster() {
        guard let lead, let goal, case .turn(let t) = lead.now, t.ask.isOnlyATry else { return }
        let after = lead.state.ahead.dropFirst().first.map { WholeLessonSession.seconds(WholeLessonSession.seconds(goal.score, $0.bars, percent: $0.percent), waits: false) } ?? 0
        if saved.seconds + seconds(.lead(lead.now)) + after > total - reserve { self.lead?.leaveOutFaster() }
    }

    private mutating func timeIsUp(_ goal: SongEntry) {
        lead?.stop()
        say("That is the time for \(goal.title) today. The lesson keeps its place.")
        next(after: .song)
    }

    /// Whether this day brought anything new; a song that brings nothing for days makes way for another.
    private mutating func count() {
        guard let goal, log.contains(where: { $0.moment.part == .song }) else { return }
        var p = progress
        if let lead { p.lead[goal.id] = lead.state }
        let new = WholeLessonSession.reached(goal, p).subtracting(before)
        isNews = isNews || !new.isEmpty
        isTicked = isTicked || new.contains { !$0.hasPrefix("s.") && !$0.hasPrefix("p.") }
        var s = saved.still[goal.id] ?? WholeLessonProgress.Still()
        if isNews { s.days = 0 } else if s.day != today { s.days += 1 }
        if isTicked { s.unticked = 0 } else if s.day != today { s.unticked += 1 }
        s.day = today
        saved.still[goal.id] = s
        if s.days >= WholeLessonSession.mostStill || s.unticked >= WholeLessonSession.mostUnticked { saved.still[goal.id] = nil; saved.resting[goal.id] = today }
    }

    // MARK: A minute of reading

    /// Nothing was read at sight today, here or from the Songs page: it is asked once a day.
    private var isReadingDue: Bool { saved.reads == 0 && !progress.sightReadingDays.contains(today) }
    /// Today's new bars were played: the day is ticked, as after the eight bars of the Songs page.
    public var hasRead: Bool { saved.reads > 0 || place.part == .reading && saved.goes > 0 }

    /// The bars for now: none that were read before. The same until they are read.
    private var newBars: SightReading.Piece? {
        let step = reading.step(on: today, most: SightReading.hardestStep(progress: progress, songs: songs))
        let some = (0..<20).lazy.compactMap { SightReading.piece(day: today, step: step, variant: saved.reads + $0, short: true) }
        return some.first { !saved.seen.contains($0.mark) } ?? some.first
    }

    /// Four bars never seen before, once slowly, and once more after a slip if the minute allows.
    private mutating func openReading(why: String) -> Bool {
        guard saved.isReading || isReadingDue, saved.goes > 0 || left >= WholeLessonSession.leastMinute,
              let p = newBars else { return false }
        show(.reading, .reading(p), intro: "Now a minute of reading.",
             line: saved.goes == 0 ? "Four new bars, in \(p.keyName). Look them over first, then play them slowly. After a slip, keep going."
                 : "The same four bars once more, slowly. After a slip, keep going.", why: why)
        saved.isReading = true; isOpen = true
        return true
    }

    /// Away from it by the list of the parts, between its two goes: it has been read.
    private mutating func leaveReading() {
        guard place.part == .reading, saved.goes > 0 else { return }
        wasRead(); saved.goes = 0; saved.ended.insert(.reading)
    }
    private mutating func wasRead() {
        guard saved.goes > 0, case .reading(let p) = place.now else { return }
        saved.seen = saved.seen.suffix(WholeLessonProgress.mostSeen - 1) + [p.mark]
        saved.reads += 1
    }

    private mutating func afterReading(_ r: AttemptReport) {
        guard r.result.isGraded else { return again("That time does not count. The same again, when you are ready.") }
        saved.goes += 1
        if case .reading(let p) = place.now { reading.record(p, r, day: today, most: SightReading.hardestStep(progress: progress, songs: songs)) }
        let isClean = r.result == .pass && r.mistakeCount == 0, isSecond = saved.goes > 1
        if !isClean, !isSecond, openReading(why: WholeWords.went(r)), minuteFits { return }
        say(isClean ? (isSecond ? "Read twice through, the second time without a slip." : "Read once through, without a slip.")
            : "Read \(isSecond ? "twice" : "once") through: that is all reading asks for.")
        next(after: .reading)
    }

    // MARK: A minute of something else

    /// The kinds with something left to ask, beginning after the last one.
    private func nextMinute() -> WholeMinute? {
        if let m = saved.minute { return m }
        let all = WholeMinute.allCases, from = saved.lastMinute.flatMap { all.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
        return (0..<all.count).map { all[(from + $0) % all.count] }.first { m in
            switch m {
            // All four clean at full speed: nothing left to ask.
            case .rhythm: return progress.rhythm.next() != nil
            case .ear: return true
            }
        }
    }

    private mutating func openMinute(why: String) -> Bool {
        guard left >= WholeLessonSession.leastMinute, let kind = nextMinute() else { return false }
        switch kind {
        case .rhythm:
            guard let n = progress.rhythm.next(), let e = RhythmExercise.all.first(where: { $0.id == n.exerciseID }) else { return false }
            show(.minute, .rhythm(e, bpm: n.bpm), intro: "Now a minute of rhythm.", line: "\(e.song.title): tap it on any key, at \(n.bpm) beats a minute. \(e.instruction)", why: why)
        case .ear:
            let m = EarMelody.levels[ear.level][ear.index]
            show(.minute, .ear(level: ear.level, index: ear.index), intro: "Now a minute of playing by ear.",
                 line: "Listen to \(TeachWords.number(m.notes.count)) notes, then play them with your right hand. The first is \(m.names[0]).", why: why)
        }
        // It has had its turn, whatever comes of it.
        saved.minute = kind; saved.lastMinute = kind; isOpen = true
        return true
    }
    private var minuteFits: Bool { saved.partSeconds + place.seconds <= WholeLessonSession.mostMinute && place.seconds <= left }

    // MARK: Something you know

    /// Songs and lines that went well: whole songs whose every step is done or not needed, and the lines of the others
    /// that went with both hands. The one not played here for longest first; of those alike, one that is due for review.
    private func pieces() -> [WholePiece] {
        let budget = min(left, self.budget(.known))
        let due = Set(progress.songsDueForReview(now: date))
        var out: [(piece: WholePiece, last: String, isDue: Bool, played: Date)] = []
        for s in songs {
            guard let p = progress.songs[s.id], !p.completedSteps.isEmpty, saved.known[s.id] != today else { continue }
            guard let r = WholeLessonSession.known(s, p, seconds: budget) else { continue }
            out.append((WholePiece(songId: s.id, bars: r, isWhole: r.count == s.score.measures.count), saved.known[s.id] ?? "", due.contains(s.id), p.lastPracticed ?? .distantPast))
        }
        return out.sorted { a, b in
            if a.last != b.last { return a.last < b.last }
            if a.isDue != b.isDue { return a.isDue }
            return (a.played, a.piece.songId) < (b.played, b.piece.songId)
        }.map(\.piece)
    }

    /// Lines that went with both hands, those side by side together. Asked for every song after every turn, so kept while
    /// the song and its ticks are the same (as `StepNeeds.of` keeps its own).
    private final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [String: (ticks: Set<String>, steps: Int, notes: Int, runs: [[ClosedRange<Int>]])] = [:]
        func runs(_ s: SongEntry, _ p: SongProgress) -> [[ClosedRange<Int>]] {
            lock.lock(); defer { lock.unlock() }
            if let k = all[s.id], k.ticks == p.completedSteps, k.steps == s.steps.count, k.notes == s.score.notes.count { return k.runs }
            let made = WholeLessonSession.runs(s, settled: p.settled(in: s))
            all[s.id] = (p.completedSteps, s.steps.count, s.score.notes.count, made)
            return made
        }
    }
    private static let kept = Kept()
    private static func runs(_ s: SongEntry, settled: Set<String>) -> [[ClosedRange<Int>]] {
        let hands = Set(s.score.notes.filter { $0.isAttack && !$0.isGrace }.map(\.hand))
        let went = s.steps.filter { settled.contains($0.id) && $0.kind != .listen && $0.segments == nil && ($0.hand == .both || hands == [$0.hand == .left ? .left : .right]) }
        let lines = s.phrases.filter { l in went.contains { $0.firstMeasure <= l.lowerBound && $0.lastMeasure >= l.upperBound } }.sorted { $0.lowerBound < $1.lowerBound }
        var runs: [[ClosedRange<Int>]] = []
        for l in lines { if let last = runs.last?.last, last.upperBound + 1 == l.lowerBound { runs[runs.count - 1].append(l) } else { runs.append([l]) } }
        return runs
    }
    /// The longest of them, as many lines from its start as fit.
    static func known(_ s: SongEntry, _ p: SongProgress, seconds budget: Double) -> ClosedRange<Int>? {
        func time(_ r: [ClosedRange<Int>]) -> Double { seconds(seconds(s.score, r[0].lowerBound...r.last!.upperBound), waits: true) }
        guard var run = kept.runs(s, p).max(by: { time($0) < time($1) }) else { return nil }
        while run.count > 1, time(run) > budget { run.removeLast() }
        return time(run) <= budget ? run[0].lowerBound...run.last!.upperBound : nil
    }

    private mutating func openKnown() -> Bool {
        guard left >= WholeLessonSession.leastKnown, let p = pieces().first, let s = songs.first(where: { $0.id == p.songId }) else { return false }
        // Played for a grade, or here for oneself: whichever was later.
        let last = [progress.songs[s.id]?.lastPracticed.map { PracticeLog.dayKey($0, calendar: calendar) }, saved.known[s.id]].compactMap { $0 }.max().flatMap { WholeLessonSession.days(from: $0, to: today) } ?? 0
        show(.known, .known(p), intro: "To end with, something you know.",
             line: "\(TeachWords.capital(WholeWords.passage(p.bars, s))), for yourself. Nothing is marked.", why: last >= 2 ? "You last played it \(TeachWords.number(last)) days ago." : "")
        return true
    }

    // MARK: What the learner does

    /// How a graded thing went. `after`: the progress once the app has saved the run by its usual rules.
    public mutating func played(_ report: AttemptReport, timeline: PassageTimeline, seconds: Double, progress after: AppProgress) {
        guard isConnected, let part = place.part else { return }
        note(.played(passed: report.result == .pass, slips: report.mistakeCount, isGraded: report.result.isGraded), took: seconds)
        progress = after
        switch place.now {
        case .warmUp(let w): afterWarmUp(w, report)
        case .lead:
            guard let goal else { return }
            lead?.played(report, timeline: timeline, seconds: seconds, ticked: after.songs[goal.id]?.completedSteps ?? [])
            afterLead(from: part)
        case .review(let r):
            guard report.result.isGraded else { return again("That time does not count. The same again, when you are ready.") }
            afterReview(r, report, timeline)
        case .spot(let r):
            guard report.result.isGraded else { return again("That time does not count. The same again, when you are ready.") }
            afterSpot(r, report)
        case .passage(let item): afterPassage(item, report)
        case .rhythm:
            log[log.count - 1].taps = (report.onTimeCount, report.scoredCount, report.mistakeCount)
            guard report.result.isGraded else { return again("That time does not count. The same again, when you are ready.") }
            saved.goes += 1
            let best = RhythmProgress.Best(onTime: report.onTimeCount, taps: report.scoredCount, mistakes: report.mistakeCount)
            if best.clean || saved.goes >= WholeLessonSession.mostGoes || !openMinute(why: best.line + ". Once more.") || !minuteFits { say(best.line + "."); next(after: .minute) }
        case .reading: afterReading(report)
        default: break
        }
    }

    /// The same thing waits: it counted for nothing.
    private mutating func again(_ why: String) { place.why = why; place.over = ""; place.intro = "" }

    private mutating func afterPassage(_ item: SessionPlan.Item, _ r: AttemptReport) {
        guard r.result.isGraded else { return again("That time does not count. The same again, when you are ready.") }
        isOpen = true; saved.goes += 1
        if r.result == .pass || saved.goes >= WholeLessonSession.mostGoes || item.unassisted {
            items.removeFirst(); saved.goes = 0
            // Not without help what did not go with it.
            if r.result != .pass { items = [] }
        }
        guard let next = items.first else { say(WholeWords.went(r)); return self.next(after: .song) }
        guard openSong() else { return self.next(after: .song) }
        place.why = WholeWords.went(r) + (next.unassisted ? " Now without help." : " Once more.")
        if saved.seconds + place.seconds > total - reserve { say(WholeWords.went(r)); self.next(after: .song) }
    }

    /// A melody played back by ear.
    public mutating func heard(_ correct: Bool, seconds: Double) {
        guard isConnected, case .ear = place.now else { return }
        note(.heard(correct), took: seconds)
        for _ in 0..<min(300, max(0, Int(seconds))) { ear.tick() }
        ear.answer(correct: correct)
        saved.goes += 1
        let isOver = correct || ear.attempts >= WholeLessonSession.mostGoes
        if isOver { ear.next(advance: ear.promote) }
        let melodies = log.filter { if case .ear = $0.moment.now { return $0.did == .heard(true) }; return false }.count
        let said = correct ? "Those were the notes." : "Those were not the notes."
        if melodies >= WholeLessonSession.mostMelodies || saved.goes >= WholeLessonSession.mostGoes || !openMinute(why: said + (isOver ? " Now another." : " Listen once more.")) || !minuteFits { say(said); next(after: .minute) }
    }

    /// What nobody grades is over: a card read, a rhythm of the song tapped, playing for oneself, a touch lesson.
    /// `met`: the touch lesson's goal, twice in a row.
    public mutating func went(seconds: Double = 0, met: Bool = false) {
        guard isConnected, let part = place.part else { return }
        note(.went, took: seconds)
        switch place.now {
        case .touch(let r):
            if met, !(saved.rungs[r.id]?.days.contains(today) ?? false) { saved.rungs[r.id, default: WholeLessonProgress.Rung()].days.append(today) }
            next(after: .warmUp)
        case .ownWarmUp: next(after: .warmUp)
        case .lead(let n):
            // On from one lesson to the next only when there is time for some of it.
            if case .end(let e) = n, e.next == nil || e.reason != .lesson || left - reserve < 60 { return next(after: part) }
            // Played for oneself in the lesson: not once more at the end.
            if case .turn(let t) = n, t.ask.kind == .free, let goal { saved.known[goal.id] = today }
            lead?.went(seconds: seconds)
            afterLead(from: part)
        case .known(let p):
            saved.known[p.songId] = today
            isOpen = true
            if left >= WholeLessonSession.leastKnown, !pieces().isEmpty { intro = "There is time for one more."; _ = openKnown() } else { next(after: .known) }
        default: break
        }
    }

    /// On past what is asked now: in the song's lessons their next turn, elsewhere the next part.
    public mutating func skip() {
        guard let part = place.part else { return }
        guard case .lead(let n) = place.now else { return skipPart() }
        note(.skipped)
        if case .end = n { return next(after: part) }
        lead?.skip()
        afterLead(from: part)
    }
    /// "I know these bars": the song's lesson is left for its next one.
    public mutating func skipLesson() {
        guard let part = place.part, case .lead = place.now else { return skip() }
        note(.skipped)
        lead?.skipLesson()
        if part == .stayed { close(.stayed); place.part = nil; if !openSong() { next(after: .song) } } else { afterLead(from: part) }
    }
    /// On to the next part.
    public mutating func skipPart() {
        guard let part = place.part else { return }
        note(.skipped)
        // Skipping the look back is no reason to look back later: the song goes on where it was.
        if part == .stayed, lead != nil { while lead!.state.isLookingBack { let n = lead!.log.count; lead!.skip(); if lead!.log.count == n || lead!.log.count > 60 { break } } }
        if part == .stayed { saved.spot = nil }
        next(after: part)
    }

    /// In the song's lessons: a slower beat, or the app's turn once more, slower.
    public mutating func slower() { lead?.slower(); showsLead() }
    /// In the song's lessons: everything on the keys for this turn.
    public mutating func showDots() { lead?.showDots(); showsLead() }
    /// The learner chose the hints for this song by hand, or gave them back.
    public mutating func setOwnHints(_ on: Bool) { lead?.setOwnHints(on) }
    private mutating func showsLead() { if case .lead = place.now, let lead { place.now = .lead(lead.now); place.seconds = seconds(place.now) } }
    /// A warm-up asked for from memory, once more with the music.
    public mutating func withMusic() {
        guard case .warmUp(let w) = place.now, w.fromMemory else { return }
        saved.rungs[w.rung.id]?.hasLooked = false
        _ = openWarmUp(why: "")
    }
    /// The learner opens a warm-up from the list: it is the one for now.
    /// Five minutes have no warm-up, so this lesson then lasts ten; the length chosen stays for the next.
    public mutating func open(_ r: WarmUpRung) { if !has(.warmUp) { length = .ten }; leaveReading(); saved.open(r); isOpen = false; go(to: .warmUp) }

    /// The learner begins at a part, or goes back to one. Those before it are passed over; each can be opened again.
    public mutating func go(to part: WholePart) {
        guard has(part) else { return }
        leaveReading()
        for p in WholePart.allCases.prefix(while: { $0 != part }) { saved.ended.insert(p) }
        if part == .minute, saved.ended.contains(part) { saved.minute = nil }
        // Asked for by hand: other new bars, also on a day that has had some.
        if part == .reading { saved.isReading = true }
        saved.ended.remove(part); saved.partSeconds = 0; saved.goes = 0; isOpen = false
        over = ""; intro = ""; place.part = nil
        if !open(part) { close(part); advance() }
    }

    /// Leaving in the middle: everything stays as it is, for later today.
    public mutating func stop() {
        guard !isEnd else { return }
        note(.stopped); lead?.stop()
        if place.part == .song { count() }
    }

    private mutating func note(_ did: WholeEntry.Did, took: Double = 0) {
        log.append(WholeEntry(moment: place, did: did, at: saved.seconds, took: took, song: goal?.id))
        saved.seconds = (saved.seconds + took).rounded(); saved.partSeconds = (saved.partSeconds + took).rounded()
    }

    // MARK: The end

    private mutating func end() {
        var lines: [String] = []
        // Only what this sitting has seen.
        if let r = WarmUpRung.of(saved.rung), saved.isSure(r), saved.rungs[r.id]?.sure.last == today { lines.append("Warm-up \(r.number): the notes are sure. The beat can come later.") }
        else if let r = WarmUpRung.of(saved.rung), saved.rungs[r.id]?.days.last == today, log.contains(where: { if case .warmUp = $0.moment.now { return true }; return false }) {
            lines.append("Warm-up \(r.number) went from memory\(saved.isDone(r) ? ", and is done" : "").")
        }
        if let goal, let lead {
            let turns = lead.log.compactMap { e -> (ask: LeadAsk, r: LeadResult)? in if e.did == .played, case .turn(let t) = e.now, let r = e.result { return (t.ask, r) }; return nil }
            if let s = turns.last(where: { $0.ask.kind == .stayed }) { lines.append("\(TeachWords.capital(WholeWords.passage(s.ask.bars, goal))) \(s.r.isRight ? "stayed" : "did not stay without a slip").") }
            // The hardest thing that went without a slip.
            let best = turns.filter { $0.r.isRight && [.route, .again].contains($0.ask.kind) }.max { a, b in
                func rank(_ x: LeadAsk) -> Int { (x.hand == .both ? 2 : 0) + (x.mode == .rhythm ? 1 : 0) }
                return (rank(a.ask), a.ask.bars.count) < (rank(b.ask), b.ask.bars.count)
            }
            var isAll = false
            if case .end(let e) = lead.now { isAll = e.isAll }
            if !isAll, let b = best?.ask { lines.append("Without a slip today: \(WholeWords.passage(b.bars, goal)), \(WholeWords.how(hand: b.hand, waits: b.mode == .wait, percent: b.percent, goal)).") }
            if saved.resting[goal.id] != today, let l = lead.state.left.first(where: { !$0.isOver && $0.day == today }) { lines.append("\(TeachWords.capital(l.isBeat ? "the beat of " + WholeWords.passage(l.bars, goal) : WholeWords.passage(l.bars, goal))) can wait for next time.") }
            if isAll { lines.append("Every lesson of \(goal.title) is done.") }
        }
        if let goal, saved.resting[goal.id] == today { lines.append("\(goal.title) can rest for two weeks.") }
        if lines.isEmpty { lines.append(goal == nil ? "The lessons of every song are done. Songs that are due come back here." : "The lesson keeps its place.") }
        let minutes = Int((saved.seconds / 60).rounded())
        place = WholeMoment(part: nil, now: .end(WholeEnd(lines: lines, time: minutes < 1 ? "Less than a minute." : "About \(TeachWords.number(minutes)) minute\(minutes == 1 ? "" : "s").", rest: needsRest ? TimeAtPiano.restLine : nil)), over: over, line: "That is today's lesson.")
        over = ""; intro = ""
    }
}

/// The words the parts share. Every sentence is read back by `WholeLessonCheck`, which shares no code with this file.
enum WholeWords {
    /// "bars 5–8 of Ode to Joy", "all of Ode to Joy"; without the name "bars 5–8", "the whole song".
    static func passage(_ r: ClosedRange<Int>, _ s: SongEntry, named: Bool = true) -> String {
        if r.lowerBound == 0, r.upperBound == s.score.measures.count - 1 { return named ? "all of \(s.title)" : "the whole song" }
        return TeachWords(score: s.score).bars(r) + (named ? " of \(s.title)" : "")
    }
    static func how(_ step: LearningStep, _ s: SongEntry) -> String { how(hand: step.hand, waits: step.mode == .wait, percent: step.tempoPercent, s) }
    static func how(hand: HandSelection, waits: Bool, percent: Int, _ s: SongEntry) -> String {
        let h = hand == .both ? "both hands" : hand == .left ? "left hand" : "right hand"
        return h + (waits ? ", at your own speed" : ", in time at \(percent == 100 ? "full" : "\(percent)%") speed")
    }
    /// "No slips.", "It went, with two slips.", "There were three slips."
    static func went(_ r: AttemptReport) -> String {
        let n = r.mistakeCount
        if r.result == .pass { return n == 0 ? "No slips." : "It went, with \(TeachWords.number(n)) slip\(n == 1 ? "" : "s")." }
        if n == 0 { return "Every note was there, but not yet on the beat." }
        return n == 1 ? "There was one slip." : "There were \(TeachWords.number(n)) slips."
    }
}
