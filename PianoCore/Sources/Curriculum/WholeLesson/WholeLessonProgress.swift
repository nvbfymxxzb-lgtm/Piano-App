import Foundation

/// A part of today's lesson, in the order they come.
public enum WholePart: String, Codable, CaseIterable, Hashable, Sendable {
    case warmUp, stayed, song, reading, minute, known
}

/// The minute that is something else each time. (Until 30 December 2026 reading took turns with them; an entry that says
/// so is left out when it is read, and rhythm is next, as it was.)
public enum WholeMinute: String, Codable, CaseIterable, Hashable, Sendable {
    case rhythm, ear
}

/// What today's lesson keeps (docs/WHOLE-LESSON.md, "What is saved"). Nothing here is a grade: steps, reviews, rhythm,
/// ear and reading are saved where they always were. Read leniently: a damaged part loses only itself.
public struct WholeLessonProgress: Codable, Hashable, Sendable {
    /// Where a learner is with one warm-up.
    public struct Rung: Codable, Hashable, Sendable {
        /// The days it went from memory (`PracticeLog.dayKey`), and the key it was in on each.
        public var days: [String] = [], keys: [String] = []
        /// Days every note was right from memory, but not on the beat.
        public var sure: [String] = []
        /// Honest tries at the beat: every note right, from memory, and not in time.
        public var beatTries = 0
        /// It went with the music on the stand.
        public var hasLooked = false
        /// The lessons it came in.
        public var came = 0
        /// Passed over by the learner. It can be opened again.
        public var isSkipped = false
        public init() {}

        enum CodingKeys: String, CodingKey { case days, keys, sure, beatTries, hasLooked, came, isSkipped }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            days = Array(((try? c.decodeIfPresent([String].self, forKey: .days)) ?? []).prefix(3))
            keys = Array(((try? c.decodeIfPresent([String].self, forKey: .keys)) ?? []).prefix(3))
            sure = Array(((try? c.decodeIfPresent([String].self, forKey: .sure)) ?? []).prefix(3))
            beatTries = min(max((try? c.decodeIfPresent(Int.self, forKey: .beatTries)) ?? 0, 0), 10_000)
            hasLooked = (try? c.decodeIfPresent(Bool.self, forKey: .hasLooked)) ?? false
            came = min(max((try? c.decodeIfPresent(Int.self, forKey: .came)) ?? 0, 0), 10_000)
            isSkipped = (try? c.decodeIfPresent(Bool.self, forKey: .isSkipped)) ?? false
        }
    }
    /// Lessons running on one song that brought nothing new, those that brought no tick, and the day last counted.
    struct Still: Codable, Hashable, Sendable { var days = 0, unticked = 0; var day = "" }

    /// The day of the lesson at work, its length in minutes, its song.
    public var day: String?
    public var minutes: Int?
    public var song: String?
    /// This 10-minute lesson has the minute of rhythm or ear in place of the known piece; and how many 10-minute lessons
    /// there were.
    var hasMinute = false
    var tens = 0
    /// The weakest bars of a look back that slipped, still to come once.
    var spot: Spot?
    struct Spot: Codable, Hashable, Sendable { var song = "", first = 0, last = 0 }
    /// The lesson of that song at work (`LeadLesson.id`): the song's own entry keeps the place in it.
    var lesson: String?
    /// The parts that are over today.
    public var ended: Set<WholePart> = []
    /// Seconds of the lesson so far, and of the part at work.
    public var seconds: Double = 0
    var partSeconds: Double = 0
    /// The lesson at work was made with a part for reading. One saved before there was such a part is taken up as it stands.
    var hasReading = false
    /// The new bars were opened in this lesson; and how many pieces were read in lessons today, so that the next is another.
    var isReading = false
    var reads = 0
    /// The bars read in lessons so far (`SightReading.Piece.mark`), newest last: new bars are never any of them.
    var seen: [Int] = []
    static let mostSeen = 400
    /// Goes at the thing at work: the warm-up, the new bars, the rhythm, the melody.
    var goes = 0
    /// The warm-up at work today.
    var rung: String?
    /// By `WarmUpRung.id`.
    public var rungs: [String: Rung] = [:]
    /// The warm-up it began with: the earlier ones are too easy for the songs played, and come only when opened.
    var firstRung: Int?
    /// What the last minute was, and the one at work today.
    var lastMinute: WholeMinute?
    var minute: WholeMinute?
    /// When each song was last played for oneself, at the end or in its own lesson.
    var known: [String: String] = [:]
    var still: [String: Still] = [:]
    /// Songs that rest, and since when.
    var resting: [String: String] = [:]
    /// Songs whose steps are not all done and whose lessons are: the rest was passed over. For today's card, which makes no lessons.
    var closed: Set<String> = []

    public init() {}

    enum CodingKeys: String, CodingKey { case day, minutes, song, lesson, hasMinute, tens, spot, ended, seconds, partSeconds, goes, rung, rungs, firstRung, lastMinute, minute, known, still, resting, closed, hasReading, isReading, reads, seen }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ otherwise: T) -> T { (try? c.decodeIfPresent(T.self, forKey: key)) ?? otherwise }
        func seconds(_ key: CodingKeys) -> Double { let s: Double = read(key, 0); return s.isFinite ? min(max(s, 0), 86_400) : 0 }
        day = read(.day, nil); minutes = read(.minutes, nil); song = read(.song, nil); lesson = read(.lesson, nil)
        hasMinute = read(.hasMinute, false); tens = min(max(read(.tens, 0), 0), 1_000_000); spot = read(.spot, nil)
        ended = Set((read(.ended, []) as [Lossy<WholePart>]).compactMap(\.value))
        self.seconds = seconds(.seconds); partSeconds = seconds(.partSeconds)
        goes = min(max(read(.goes, 0), 0), 100); rung = read(.rung, nil)
        rungs = (read(.rungs, [:]) as [String: Lossy<Rung>]).compactMapValues(\.value)
        firstRung = read(.firstRung, nil)
        lastMinute = read(.lastMinute, nil); minute = read(.minute, nil)
        known = read(.known, [:])
        still = (read(.still, [:]) as [String: Lossy<Still>]).compactMapValues(\.value)
        resting = read(.resting, [:]); closed = read(.closed, [])
        hasReading = read(.hasReading, false); isReading = read(.isReading, false); reads = min(max(read(.reads, 0), 0), 1000)
        seen = Array(read(.seen, []).suffix(WholeLessonProgress.mostSeen))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(day, forKey: .day); try c.encodeIfPresent(minutes, forKey: .minutes); try c.encodeIfPresent(song, forKey: .song)
        try c.encodeIfPresent(lesson, forKey: .lesson)
        if hasMinute { try c.encode(true, forKey: .hasMinute) }
        if tens > 0 { try c.encode(tens, forKey: .tens) }
        try c.encodeIfPresent(spot, forKey: .spot)
        if !ended.isEmpty { try c.encode(ended.sorted { $0.rawValue < $1.rawValue }, forKey: .ended) }
        if seconds > 0 { try c.encode(seconds, forKey: .seconds) }
        if partSeconds > 0 { try c.encode(partSeconds, forKey: .partSeconds) }
        if goes > 0 { try c.encode(goes, forKey: .goes) }
        try c.encodeIfPresent(rung, forKey: .rung)
        if !rungs.isEmpty { try c.encode(rungs, forKey: .rungs) }
        try c.encodeIfPresent(firstRung, forKey: .firstRung)
        try c.encodeIfPresent(lastMinute, forKey: .lastMinute); try c.encodeIfPresent(minute, forKey: .minute)
        if !known.isEmpty { try c.encode(known, forKey: .known) }
        if !still.isEmpty { try c.encode(still, forKey: .still) }
        if !resting.isEmpty { try c.encode(resting, forKey: .resting) }
        if !closed.isEmpty { try c.encode(closed.sorted(), forKey: .closed) }
        if hasReading { try c.encode(true, forKey: .hasReading) }
        if isReading { try c.encode(true, forKey: .isReading) }
        if reads > 0 { try c.encode(reads, forKey: .reads) }
        if !seen.isEmpty { try c.encode(seen, forKey: .seen) }
    }

    /// A lesson begun today before there was a part for reading goes on where it stood. Reading comes after the song if the
    /// lesson had not got further than that; what had begun after it, or was over, is not held up.
    mutating func takeUp(today: String) {
        guard day == today, !hasReading else { return }
        hasReading = true
        if minute != nil || !ended.isDisjoint(with: [.minute, .known]) || minutes == 5 && ended.contains(.song) { ended.insert(.reading) }
        else if ended.contains(.song) { partSeconds = 0; goes = 0 }
    }

    // MARK: The warm-ups

    /// Honest tries at the beat after which sure notes are enough.
    static let mostBeatTries = 4

    /// From memory and in time on its days; or the notes sure on its days, after a few honest tries at the beat.
    public func isDone(_ r: WarmUpRung) -> Bool { isInTime(r) || isSure(r) }
    public func isInTime(_ r: WarmUpRung) -> Bool { (rungs[r.id]?.days.count ?? 0) >= r.days }
    /// Done by its notes alone: the beat can come later. Never called in time.
    public func isSure(_ r: WarmUpRung) -> Bool {
        guard let p = rungs[r.id], !isInTime(r), p.beatTries >= WholeLessonProgress.mostBeatTries else { return false }
        return Set(p.days + p.sure).count >= r.days
    }

    /// Lessons a warm-up comes in before the next one has its turn.
    static let mostCame = 5

    /// The warm-up for today. One that will not go makes way after five lessons and comes back when the others have had
    /// their turn. Nil when all are done or skipped. `touch`: the two touch lessons can be opened.
    public func nextRung(touch: Bool = false) -> WarmUpRung? {
        WarmUpRung.all.filter { r in
            !isDone(r) && rungs[r.id]?.isSkipped != true && r.number >= WarmUpRung.Number(firstRung ?? 1) && (touch || r.touchLesson == nil)
                // The arpeggio is the harder form of it: whoever has done that one meets it only from the list.
                && !(r.kind == .brokenChord && isDone(WarmUpRung(kind: .arpeggio)))
        }.min { a, b in
            let x = (rungs[a.id]?.came ?? 0) / WholeLessonProgress.mostCame, y = (rungs[b.id]?.came ?? 0) / WholeLessonProgress.mostCame
            return (x, a.number) < (y, b.number)
        }
    }

    /// The learner opens a warm-up by hand, skipped or done or not yet come: it is today's, and nothing is locked.
    public mutating func open(_ r: WarmUpRung) {
        rungs[r.id, default: Rung()].isSkipped = false
        rung = r.id; goes = 0; ended.remove(.warmUp); partSeconds = 0
    }
}
