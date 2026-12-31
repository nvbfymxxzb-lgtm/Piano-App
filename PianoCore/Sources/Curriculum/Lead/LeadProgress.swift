import Foundation
import MusicModel
import PracticeEngine

/// One thing the app asks for: bars, hand, mode and speed, and why.
public struct LeadAsk: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable {
        /// The route's own turn, and the same once more after its slips were seen to.
        case route, again
        /// A bar's first slip, in a turn that passed: that bar once. From the second slip on: only that bar until it comes
        /// twice in a row, then with a bar on each side.
        case once, spot, around
        /// A place that has just come twice in a row, once at a faster beat: only a try (`isOnlyATry`).
        case faster
        /// Something easier for a place that slips again and again: one hand, one bar of two, slower, without the beat, the
        /// shape as a chord.
        case hand, oneBar, slower, noBeat, chord
        /// Less at once, where slips are all over a line: one hand, or half of it.
        case lessHand, half
        /// The beat: its rhythm tapped, the join alone, the whole of it slower.
        case tap, join, steady
        /// The last line from last time; a bar left then; a line whose beat was left then.
        case stayed, left, beat
        case free
    }
    public var kind: Kind
    public var first: Int
    public var last: Int
    public var hand: HandSelection
    public var mode: PracticeMode
    public var percent: Int
    /// For a spot and all that belongs to it: the place, as its first and last bar.
    public var place: [Int]?
    /// The learner asked for the dots.
    public var dots: Bool = false

    public init(_ kind: Kind, _ bars: ClosedRange<Int>, _ hand: HandSelection, _ mode: PracticeMode, _ percent: Int, place: ClosedRange<Int>? = nil) {
        self.kind = kind; first = bars.lowerBound; last = bars.upperBound; self.hand = hand; self.mode = mode
        self.percent = mode == .wait ? 100 : percent; self.place = place.map { [$0.lowerBound, $0.upperBound] }
    }

    public var bars: ClosedRange<Int> { min(first, last)...max(first, last) }
    var spot: ClosedRange<Int>? { place.flatMap { $0.count == 2 && $0[0] <= $0[1] ? $0[0]...$0[1] : nil } }
    /// The same thing to play, whatever it is for.
    public func isSame(as o: LeadAsk) -> Bool {
        first == o.first && last == o.last && hand == o.hand && mode == o.mode && percent == o.percent && (kind == .tap) == (o.kind == .tap) && (kind == .chord) == (o.kind == .chord)
    }
    /// Graded as a run. A tapped rhythm, a chord and playing for oneself are not.
    public var isGraded: Bool { switch kind { case .tap, .chord, .free: return false; default: return true } }

    /// Its slips do not count, and neither does its speed: nothing of it is kept for the song but the minutes. Not a run,
    /// not a step, not a review, and so nothing for the learner's level (docs/GRADING.md).
    public var isOnlyATry: Bool { kind == .faster }

    /// Asks for more than that one in bars they share: longer, both hands, the beat, or faster. The same is not more.
    func asksMore(than o: LeadAsk) -> Bool {
        guard bars.overlaps(o.bars), hand == .both || hand == o.hand, mode == .rhythm || o.mode == .wait else { return false }
        if mode == .rhythm, o.mode == .rhythm, percent < o.percent { return false }
        let isLonger = first < o.first || last > o.last
        return isLonger || hand != o.hand || mode != o.mode || mode == .rhythm && percent > o.percent
    }
    /// The same once more, or more: what does not come after a turn that was given up.
    func isPast(_ o: LeadAsk) -> Bool { isSame(as: o) || asksMore(than: o) }
    /// Passing this one means that one would pass too.
    func covers(_ o: LeadAsk) -> Bool {
        first <= o.first && last >= o.last && (hand == .both || hand == o.hand) && (mode == .rhythm || o.mode == .wait) && (o.mode == .wait || percent >= o.percent)
    }

    enum CodingKeys: String, CodingKey { case kind, first, last, hand, mode, percent, place }
}

/// What the app's lessons keep for one song (docs/THE-APP-LEADS.md, "What is saved"). The song's steps are ticked where
/// they always were (`SongProgress.completedSteps`); nothing here is a grade.
public struct LeadProgress: Codable, Hashable, Sendable {
    /// The lesson at work, and its place on the route (`LeadItem.id`).
    public var lesson: String?
    public var item: String?
    /// What is asked next, first to last, when it is not simply the route's next turn.
    var ahead: [LeadAsk] = []
    /// Right in a row at a spot; whole times through this turn; the same request running.
    var rights = 0, tries = 0, running = 0
    /// What was played last: never the same more than three times running.
    var before: LeadAsk?
    /// Each once in a turn: less at once, and the beat's remedies.
    var didLess = false, didBeat = false
    /// Slips, goes and easier things tried for each bar of this lesson that slipped.
    var places: [String: Place] = [:]
    /// The turns of this lesson that went right, and those right the first time.
    var right: [String] = [], clean: [String] = []
    /// The turn of the route that was tried last: the next time is not its first.
    var begun: String?
    /// Every turn of the route tried so far, on any day, without those that another one covers: only what none of them
    /// covers is a first try. Nil in a song begun before this was kept: what was tried then is not known.
    var tried: [LeadAsk]? = []
    /// Bars left for another day.
    public var left: [Left] = []
    /// How many days each bar has opened, and each line for its beat ("4", "4b"): twice at most, until it goes well.
    var opened: [String: Int] = [:]
    /// The turn at work that has not passed yet; those given up today. Nothing that asks more of their bars comes today.
    var failing: LeadAsk?
    var held: [LeadAsk] = []
    /// Lessons whose notes the app cannot check, once they were played.
    var unchecked: Set<String> = []
    /// How much the keys show, by bar and hand (`LeadMark`).
    var help: [String: Int] = [:]
    /// The learner chose the hints for this song: the lesson leaves them alone.
    public var ownHints = false
    /// Lines the learner skipped, and lessons gone through with something left open.
    public var skipped: Set<String> = []
    var passed: Set<String> = []
    /// Stretches of the whole song that are no step of it.
    var stretches: Set<String> = []
    /// Lessons running in which every turn was right the first time.
    var smooth = 0
    /// This lesson began with both hands because the last two went so well.
    var isFast = false
    /// A lesson already done was opened again: all of it is asked.
    var isRepeat = false
    /// The one faster try of this lesson has had its turn.
    var hadFaster = false
    /// Bars that needed something easier in this lesson, also where that was the other hand or is long done: no faster try there.
    var eased: Set<Int> = []
    /// A turn of this lesson was not right.
    var hadSlip = false
    /// A new day began with what stayed, and the lesson itself has not come yet.
    var isLookingBack = false
    /// The last line that went right with both hands, as it went.
    var last: LeadAsk?
    /// The day of the last turn (`PracticeLog.dayKey`), and the seconds of playing in this sitting.
    public var day: String?
    public var seconds: Double = 0

    /// A bar that slipped in this lesson.
    struct Place: Codable, Hashable, Sendable {
        var slips = 0, goes = 0
        /// What was tried to make it easier.
        var tried: [LeadAsk.Kind] = []
        /// The slips of each hand, where it could be known.
        var rightHand = 0, leftHand = 0
        /// It came right twice in a row.
        var isRight = false
        /// Those of its goes that were only a faster try. Nil in what was saved before there was one.
        var faster: Int?
        /// Its goes without that.
        var tries: Int { goes - (faster ?? 0) }
    }
    /// A bar left for another day, and how it was asked.
    public struct Left: Codable, Hashable, Sendable {
        public var ask: LeadAsk
        public var lesson: String
        public var day: String
        /// Its keys were right, its beat was not: it comes back as its line.
        public var isBeat = false
        /// It has opened two days already: enough for today, and it waits for nothing.
        var isOver = false
        public var bars: ClosedRange<Int> { ask.bars }
    }

    public init() {}

    enum CodingKeys: String, CodingKey {
        case lesson, item, ahead, rights, tries, running, didLess, didBeat, places, right, clean, left, help, ownHints, skipped, passed, stretches, smooth, isFast, isRepeat, hadSlip, isLookingBack, before, last, day, seconds, opened, failing, held, unchecked, hadFaster, eased, begun, tried
    }
    /// A damaged part loses only itself.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ otherwise: T) -> T { (try? c.decodeIfPresent(T.self, forKey: key)) ?? otherwise }
        lesson = read(.lesson, nil); item = read(.item, nil)
        ahead = (read(.ahead, []) as [Lossy<LeadAsk>]).compactMap(\.value)
        rights = read(.rights, 0); tries = read(.tries, 0); running = read(.running, 0)
        didLess = read(.didLess, false); didBeat = read(.didBeat, false)
        places = (read(.places, [:]) as [String: Lossy<Place>]).compactMapValues(\.value)
        right = read(.right, []); clean = read(.clean, [])
        left = (read(.left, []) as [Lossy<Left>]).compactMap(\.value)
        help = read(.help, [:]); ownHints = read(.ownHints, false)
        skipped = read(.skipped, []); passed = read(.passed, []); stretches = read(.stretches, [])
        smooth = read(.smooth, 0); isFast = read(.isFast, false); isRepeat = read(.isRepeat, false)
        hadFaster = read(.hadFaster, false); eased = read(.eased, [])
        hadSlip = read(.hadSlip, false); isLookingBack = read(.isLookingBack, false)
        begun = read(.begun, nil); opened = read(.opened, [:]); failing = read(.failing, nil); unchecked = read(.unchecked, [])
        held = (read(.held, []) as [Lossy<LeadAsk>]).compactMap(\.value)
        tried = c.contains(.tried) ? (read(.tried, []) as [Lossy<LeadAsk>]).compactMap(\.value) : lesson == nil && day == nil ? [] : nil
        before = read(.before, nil); last = read(.last, nil); day = read(.day, nil); seconds = read(.seconds, 0)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(lesson, forKey: .lesson)
        try c.encodeIfPresent(item, forKey: .item)
        if !ahead.isEmpty { try c.encode(ahead, forKey: .ahead) }
        for (n, key) in [(rights, CodingKeys.rights), (tries, .tries), (running, .running), (smooth, .smooth)] where n != 0 { try c.encode(n, forKey: key) }
        for (on, key) in [(didLess, CodingKeys.didLess), (didBeat, .didBeat), (ownHints, .ownHints), (isFast, .isFast), (isRepeat, .isRepeat), (hadSlip, .hadSlip), (hadFaster, .hadFaster), (isLookingBack, .isLookingBack)] where on { try c.encode(true, forKey: key) }
        if !places.isEmpty { try c.encode(places, forKey: .places) }
        if !eased.isEmpty { try c.encode(eased.sorted(), forKey: .eased) }
        if !right.isEmpty { try c.encode(right, forKey: .right) }
        if !clean.isEmpty { try c.encode(clean, forKey: .clean) }
        if !left.isEmpty { try c.encode(left, forKey: .left) }
        if !help.isEmpty { try c.encode(help, forKey: .help) }
        if !opened.isEmpty { try c.encode(opened, forKey: .opened) }
        if !held.isEmpty { try c.encode(held, forKey: .held) }
        try c.encodeIfPresent(failing, forKey: .failing)
        try c.encodeIfPresent(begun, forKey: .begun)
        if let tried, lesson != nil || day != nil || !tried.isEmpty { try c.encode(tried, forKey: .tried) }
        for (set, key) in [(skipped, CodingKeys.skipped), (passed, .passed), (stretches, .stretches), (unchecked, .unchecked)] where !set.isEmpty { try c.encode(set.sorted(), forKey: key) }
        try c.encodeIfPresent(before, forKey: .before)
        try c.encodeIfPresent(last, forKey: .last)
        try c.encodeIfPresent(day, forKey: .day)
        if seconds > 0 { try c.encode(seconds, forKey: .seconds) }
    }

    /// Nothing tried before had all of this in it.
    func isFirstTry(_ ask: LeadAsk) -> Bool { tried.map { !$0.contains { $0.covers(ask) } } ?? false }
    mutating func note(tried ask: LeadAsk) {
        guard let old = tried, isFirstTry(ask) else { return }
        tried = old.filter { !ask.covers($0) } + [ask]
    }

    // MARK: The lesson to open

    /// The lesson the big button opens: the first not done, not skipped and not yet gone through; then, for those with
    /// something left open, once more in turn. Nil when all are done or skipped. `today`: leaves out a lesson that only
    /// asks more of what was given up today.
    public func next(in plan: LeadPlan, settled: Set<String>, today: String? = nil) -> LeadLesson? {
        let given = today != nil && today == day ? held : []
        let open = plan.lessons.filter { l in
            !isDone(l, in: plan, settled: settled) && !skipped.contains(l.id) && !unchecked.contains(l.id)
                && (given.isEmpty || l.items.contains { i in
                    [.play, .join, .stretch].contains(i.kind) && !(i.songStep.map(settled.contains) ?? stretches.contains(i.id)) && !given.contains(where: i.ask.isPast)
                })
        }
        // The one at work goes on, unless it has come to its end.
        if let own = open.first(where: { $0.id == lesson }), item != nil { return own }
        // One hand at a time is passed over when the lines before went right the first time.
        return open.first { !passed.contains($0.id) && !(smooth >= 2 && $0.isOneHandAtATime) } ?? open.first { !passed.contains($0.id) }
            // A second round: the next one after the last played, so that one hard lesson does not keep the others waiting.
            ?? open.first { $0.number > (plan.lessons.first { $0.id == lesson }?.number ?? 0) } ?? open.first
    }

    /// A lesson begins with both hands when the last two went without a slip at the first try.
    func beginsTogether(_ lesson: LeadLesson, in plan: LeadPlan, settled: Set<String>) -> Bool {
        !isDone(lesson, in: plan, settled: settled) && smooth >= 2 && lesson.canStartTogether && !lesson.items.contains { $0.kind == .play && $0.hand != .both && settled.contains($0.songStep ?? "") }
    }
    /// What a lesson is about: Teach me's line, unless it begins with both hands.
    public func about(_ lesson: LeadLesson, in plan: LeadPlan, settled: Set<String>) -> String {
        beginsTogether(lesson, in: plan, settled: settled) ? "Both hands at once." : lesson.summary
    }

    /// What waits from another day, the oldest first.
    func waiting(_ today: String) -> [Left] { left.filter { $0.day != today && !$0.isOver }.sorted { $0.day < $1.day } }

    /// Its own steps are ticked or not needed, and its stretches played.
    public func isDone(_ lesson: LeadLesson, in plan: LeadPlan, settled: Set<String>) -> Bool { plan.isDone(lesson, settled: settled, stretches: stretches) }

    subscript(_ s: LeadSpot) -> LeadMark {
        get { help[s.key].map(LeadMark.init(saved:)) ?? LeadMark() }
        set { help[s.key] = newValue.saved }
    }
}
