import Foundation
import MusicModel
import PracticeEngine

/// One of the app's own turns: what sounds before the learner's.
public struct LeadDemo: Hashable, Sendable {
    public var bars: ClosedRange<Int>
    public var hand: HandSelection
    public var percent: Int
}

/// "My turn" and "Your turn", ready to play.
public struct LeadTurn: Hashable, Sendable {
    public var ask: LeadAsk
    /// What the app plays first; empty where the learner begins.
    public var demos: [LeadDemo]
    /// What the keys show, by bar and hand.
    public var help: [LeadSpot: LeadHelp]
    /// The song's step this is, whose tick it earns by the usual rules.
    public var step: String?
    /// What to do, and why.
    public var line: String
    public var why: String
    /// For the shape of a bar as one chord: the keys of each, low to high.
    public var chords: [[TeachKey]] = []
    public var chordCells: [TeachCell] = []

    /// Any of its bars shows key names: what the run has to be saved with (`AttemptSpec.noteNamesShown`).
    public var showsNames: Bool { help.values.contains(.all) }
    /// The bars whose help is not alike, each with its words, for the strip; empty while all are the same.
    public var strip: [(bar: Int, help: LeadHelp)] {
        guard Set(help.values).count > 1 else { return [] }
        return Dictionary(grouping: help, by: \.key.bar).map { ($0.key, $0.value.map(\.value).min()!) }.sorted { $0.0 < $1.0 }.map { (bar: $0.0, help: $0.1) }
    }
}

public struct LeadEnd: Hashable, Sendable {
    public enum Reason: String, Hashable, Sendable {
        /// The route came to its end.
        case lesson
        /// Fifteen minutes of playing: a good place to stop, and the lesson goes on where it is.
        case long
    }
    public var reason: Reason
    public var lesson: LeadLesson
    /// Its own steps are ticked or not needed.
    public var isDone: Bool
    /// How the last turn went.
    public var why = ""
    /// True sentences about this lesson, the best first.
    public var lines: [String]
    /// The lesson "Go on" opens.
    public var next: LeadLesson?
}

/// What is on the screen.
public enum LeadNow: Hashable, Sendable {
    /// Teach me's card, its shapes on the keys and its pattern from memory. `why` stands over it.
    case card(LeadItem, why: String), find(LeadItem, why: String), memory(LeadItem, why: String)
    case turn(LeadTurn)
    case end(LeadEnd)
}

/// One thing that happened, for the end, the printed lessons and the checks.
public struct LeadEntry: Hashable, Sendable {
    public enum Did: String, Hashable, Sendable { case played, went, skipped, stopped }
    public var now: LeadNow
    public var lesson: Int
    public var item: String?
    public var did: Did
    public var result: LeadResult?
    /// Marks of each place before the run, for the checker.
    public var places: [Int: Int]
}

/// The lesson decides, the screen obeys (as `ByHeartSession` does). No screen, sound or clock here: the app tells it how
/// a turn went and asks what comes now.
public struct LeadSession: Sendable {
    public let plan: LeadPlan
    public private(set) var state: LeadProgress
    public private(set) var lesson: LeadLesson
    public private(set) var now: LeadNow
    public private(set) var log: [LeadEntry] = []
    /// The song's ticked steps, and Teach me's own (cards, shapes, small pieces, from memory).
    public private(set) var done: Set<String>
    public private(set) var teachDone: Set<String>
    let today: String
    let words: LeadWords
    private var settled: Set<String>
    /// Said before the next line, and what it is about.
    private var why = ""
    /// A last try after a much slower turn of the app.
    private var isLastTry = false
    /// What comes, after how it went: said only when it does come.
    private var follows = ""
    /// The verdict, then what else it showed, then what comes.
    private func afterAllFirst(_ why: String) -> String {
        guard ["Right", "No slips", "Every", "The rest"].contains(where: why.hasPrefix) else { return afterAllWords + " " + why }
        guard let stop = why.range(of: ". ") else { return why + " " + afterAllWords }
        return why[..<stop.lowerBound] + ". " + afterAllWords + " " + why[stop.upperBound...]
    }
    /// "Bar 4 is right after all.", said after how the turn went.
    private var afterAllWords = ""

    // Starting points; the made-up learners showed where they feel wrong (docs/THE-APP-LEADS.md, "As built").
    static let mostGoes = 10
    static let mostRunning = 3
    static let longSeconds = 900.0, tooLongSeconds = 1200.0
    static let slowerBy = 15, slowest = 40
    /// A turn of more bars has at most its two worst places looked at.
    static let longTurn = 8

    /// `lesson`: the one asked for; nil for the one the big button opens. Nil when there is nothing left to open.
    public init?(plan: LeadPlan, lesson id: String? = nil, progress: LeadProgress, done: Set<String>, teachDone: Set<String> = [], today: String) {
        let settled = plan.needs.settled(done)
        guard let lesson = id.map({ plan.lesson(id: $0) }) ?? progress.next(in: plan, settled: settled) else { return nil }
        self.plan = plan; self.lesson = lesson; self.done = done; self.teachDone = teachDone; self.today = today; self.settled = settled
        state = progress; words = LeadWords(plan: plan)
        now = .end(LeadEnd(reason: .lesson, lesson: lesson, isDone: false, lines: [], next: nil))
        begin(isNewDay: state.day != nil && state.day != today)
    }

    // MARK: Opening

    private var items: [LeadItem] { lesson.items }
    /// The thing on the route at work; nil while a new day looks back first.
    private var item: LeadItem? { state.isLookingBack ? nil : items.first { $0.id == state.item } }

    private mutating func begin(isNewDay: Bool) {
        state.seconds = 0
        let isAtWork = state.lesson == lesson.id && (state.item.map { id in items.contains { $0.id == id } } ?? (state.isLookingBack && !state.ahead.isEmpty))
        if !isAtWork { startLesson() }
        state.skipped.remove(lesson.id)
        if isNewDay {
            state.ahead = []; clearTurn()
            state.places = [:]
        }
        state.day = today
        why = ""
        if isNewDay { state.ahead = lookBack(); state.isLookingBack = !state.ahead.isEmpty } else if !isAtWork { state.isLookingBack = false }
        if let ask = state.ahead.first { show(ask) }
        else if isAtWork, let item = items.first(where: { $0.id == state.item }), !isSkipped(item) { enter(item) }
        else { advance(from: isAtWork ? state.item : nil) }
    }

    private mutating func startLesson() {
        state.lesson = lesson.id; state.item = nil; state.ahead = []
        state.right = []; state.clean = []; state.places = [:]; state.hadSlip = false
        clearTurn()
        state.isRepeat = state.isDone(lesson, in: plan, settled: settled)
        state.isFast = !state.isRepeat && state.smooth >= 2 && lesson.canStartTogether && !items.contains { $0.kind == .play && $0.hand != .both && settled.contains($0.songStep ?? "") }
    }
    private mutating func clearTurn() {
        state.rights = 0; state.tries = 0; state.didLess = false; state.didBeat = false; isLastTry = false
    }

    /// A new day: at most two bars left from before, then the last line, to see what stayed.
    private func lookBack() -> [LeadAsk] {
        var out = state.left.filter { $0.day != today }.sorted { $0.day < $1.day }.prefix(2).map { l -> LeadAsk in
            var a = l.ask; a.kind = .left; a.place = [a.first, a.last]; return a
        }
        if !lesson.isWhole, var last = state.last { last.kind = .stayed; last.place = nil; out.append(last) }
        return out
    }

    // MARK: The route

    /// Done before, or made pointless by what is.
    private func isSkipped(_ i: LeadItem) -> Bool {
        if state.isRepeat { return false }
        let isOneHand = i.hand != .both && !plan.hasOneHand
        switch i.kind {
        case .play:
            return i.songStep.map(settled.contains) ?? false || state.isFast && isOneHand
        case .join: return i.songStep.map(settled.contains) ?? false
        case .stretch:
            if let s = i.songStep { return settled.contains(s) }
            return state.stretches.contains(i.id) || plan.isCovered(i, by: done)
        case .line:
            guard let at = items.firstIndex(of: i) else { return false }
            return items[at...].first { $0.kind == .join }.map(isSkipped) ?? true
        case .card, .find, .piece:
            // A card that found no pattern only says to take the bars in small pieces, which this lesson does not.
            if state.isFast { return i.kind != .card || i.teach?.card?.isHonest == true || items.first(where: { $0.kind == .card })?.id != i.id }
            guard let at = items.firstIndex(of: i) else { return false }
            return items[at...].first { $0.kind == .play }.map(isSkipped) ?? false
        case .memory: return teachDone.contains(i.id)
        case .free: return state.right.isEmpty
        }
    }

    /// On to the next thing on the route.
    private mutating func advance(from id: String?) {
        state.ahead = []; clearTurn()
        let at = id.flatMap { id in items.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0
        let last = id.flatMap { id in items.first { $0.id == id } }
        guard let next = items.dropFirst(at).first(where: { !isSkipped($0) }) else { return endLesson() }
        state.item = next.id
        if state.seconds > LeadSession.longSeconds, next.kind != .free, last != nil { return end(.long) }
        if last == nil, state.isFast { why += (why.isEmpty ? "" : " ") + "Two lines right the first time, so this one begins with both hands." }
        else if last != nil || !why.isEmpty {
            let said = last == nil && !lesson.isWhole ? "Now \(words.bars(lesson.bars))." : words.next(next, in: lesson, after: last)
            if !said.isEmpty, !why.isEmpty || last?.isPlayed == true || last?.kind == .memory { why += (why.isEmpty ? "" : " ") + said }
        }
        enter(next)
    }

    private mutating func enter(_ item: LeadItem) {
        switch item.kind {
        case .card:
            var item = item
            if state.isFast { item.teach?.card?.lines.removeAll { $0.text.hasPrefix("Take these bars") } }
            now = .card(item, why: why); why = ""
        case .find: now = .find(item, why: why); why = ""
        case .memory: now = .memory(item, why: why); why = ""
        case .free: put([LeadAsk(.free, item.bars, .both, .wait, 100)])
        default:
            if let line = item.teach?.line, item.kind == .play || item.kind == .stretch { why += (why.isEmpty ? "" : " ") + line.text }
            put([LeadAsk(.route, item.bars, item.hand, item.mode, item.percent)])
        }
    }

    private mutating func put(_ asks: [LeadAsk]) {
        state.ahead = asks
        if let first = asks.first { show(first) }
    }

    /// After a turn: what is still ahead, or on along the route.
    private mutating func goOn() {
        if !afterAllWords.isEmpty { why = why.isEmpty ? afterAllWords : afterAllFirst(why); afterAllWords = "" }
        // Ten goes at a place are enough for one lesson, and the same thing three times running.
        while let next = state.ahead.first, let p = next.spot, goes(p) >= LeadSession.mostGoes {
            if next.kind == .around { state.ahead.removeFirst(); continue }
            leave(p, next, isBeat: false)
            why += (why.isEmpty ? "" : " ") + "\(words.capital(words.bars(p))) can wait for tomorrow: ten goes are enough."
            sayWhatFollows(p)
        }
        while let next = state.ahead.first, state.running >= LeadSession.mostRunning, state.before.map({ $0.isSame(as: next) }) == true { state.ahead.removeFirst(); follows = "" }
        if let next = state.ahead.first {
            if state.seconds > LeadSession.tooLongSeconds {
                // What would have come next does not; what waits for tomorrow is on the end card by itself.
                follows = ""; why = ""
                return end(.long)
            }
            why += (why.isEmpty || follows.isEmpty ? "" : " ") + follows; follows = ""
            return show(next)
        }
        follows = ""
        // What came before the lesson itself on a new day is over: the lesson goes on where it was.
        if state.isLookingBack {
            state.isLookingBack = false; clearTurn()
            if let item, !isSkipped(item) {
                let said = item.isPlayed ? words.next(item, in: lesson, after: nil) : "Now \(words.bars(lesson.bars))."
                why += (why.isEmpty || said.isEmpty ? "" : " ") + said
                return enter(item)
            }
        }
        advance(from: state.item)
    }

    // MARK: A turn

    private mutating func show(_ ask: LeadAsk) {
        if ask.kind == .left, state.rights == 0, why.isEmpty || !why.contains("beat"), state.left.contains(where: { $0.isBeat && $0.bars == ask.bars }) { why += (why.isEmpty ? "" : " ") + "Its keys were right last time. Now its beat." }
        var turn = LeadTurn(ask: ask, demos: demos(ask), help: help(ask), step: step(ask), line: words.line(ask, item, rights: state.rights), why: why)
        if ask.kind == .chord, ask.hand != .both, let c = plan.chords(ask.hand == .left ? .left : .right, ask.bars) { turn.chords = c.keys; turn.chordCells = c.cells }
        now = .turn(turn)
        why = ""
    }

    private func step(_ ask: LeadAsk) -> String? {
        guard ask.isGraded else { return nil }
        if let item, let own = item.songStep, item.bars == ask.bars, item.hand == ask.hand, item.mode == ask.mode, item.percent == ask.percent { return own }
        return plan.step(ask, settled: settled)
    }

    private func help(_ ask: LeadAsk) -> [LeadSpot: LeadHelp] {
        var out: [LeadSpot: LeadHelp] = [:]
        for bar in ask.bars {
            for hand in [Hand.right, .left] where ask.hand == .both || TeachMaker.select(hand) == ask.hand {
                guard plan.plays(TeachMaker.select(hand), bar) else { continue }
                let s = LeadSpot(bar, hand)
                out[s] = ask.dots ? .all : ask.kind == .stayed ? .music : state[plan.taught(s)].help(for: ask)
            }
        }
        return out
    }

    /// What the app plays first: nothing where the learner knows it, or it would take minutes.
    private func demos(_ ask: LeadAsk) -> [LeadDemo] {
        let r = ask.bars
        func one(_ percent: Int) -> [LeadDemo] { [LeadDemo(bars: r, hand: ask.hand, percent: percent)] }
        let slower = max(LeadSession.slowest, ask.percent - LeadSession.slowerBy)
        switch ask.kind {
        case .route:
            guard let item, item.kind != .line, item.kind != .stretch, r.count <= LeadSession.longTurn + 1 else { return [] }
            let own = one(ask.mode == .wait ? 70 : ask.percent)
            // The first time a line comes it sounds as it is.
            guard !lesson.isWhole, item.kind != .join, items.first(where: { $0.isPlayed && !isSkipped($0) })?.id == item.id, state.right.isEmpty else { return own }
            return [LeadDemo(bars: lesson.bars, hand: .both, percent: 100)] + own
        case .spot, .left:
            guard state.rights == 0 else { return [] }
            if isLastTry { return one(ask.mode == .wait ? 35 : max(30, ask.percent - 2 * LeadSession.slowerBy)) }
            return one(ask.mode == .wait ? 50 : slower)
        case .hand, .oneBar: return one(ask.mode == .wait ? 50 : slower)
        case .noBeat: return one(50)
        case .slower, .join, .steady, .tap: return one(ask.percent)
        case .lessHand, .half: return one(ask.mode == .wait ? 70 : ask.percent)
        case .again, .around, .stayed, .free, .chord: return []
        }
    }

    // MARK: What the learner does

    /// A card read, shapes found, the pattern remembered; a rhythm tapped, a chord held; the end card's "Go on".
    public mutating func went(seconds: Double = 0) {
        note(.went)
        state.seconds = (state.seconds + seconds).rounded()
        switch now {
        case .card(let i, _), .find(let i, _): teachDone.insert(i.id); advance(from: i.id)
        case .memory(let i, _): teachDone.insert(i.id); why = "";  advance(from: i.id)
        case .turn(let t):
            guard !t.ask.isGraded else { return }
            if t.ask.kind == .free { why = ""; return advance(from: state.item) }
            state.ahead.removeFirst(); state.before = nil
            why = ""
            follows = t.ask.kind == .tap ? (state.ahead.first?.kind == .steady ? "Now with a slower beat." : "Now all of it again.") : t.ask.kind == .chord ? "Now the same keys as they are written." : ""
            goOn()
        case .end(let e):
            if e.reason == .long { state.seconds = 0; why = ""; if let a = state.ahead.first { show(a) } else if let item { enter(item) } else { advance(from: nil) } }
            else if let next = e.next { open(next) }
        }
    }

    /// Another lesson in the same sitting.
    public mutating func open(_ next: LeadLesson) {
        lesson = next
        let seconds = state.seconds
        begin(isNewDay: false)
        state.seconds = seconds > LeadSession.longSeconds ? 0 : seconds
    }

    /// On past what is asked now. In a spot, past all of the spot.
    public mutating func skip() {
        note(.skipped)
        switch now {
        case .card(let i, _), .find(let i, _), .memory(let i, _): why = ""; advance(from: i.id)
        case .turn(let t):
            why = ""
            if let p = t.ask.place { state.ahead.removeAll { $0.place == p } } else if !state.ahead.isEmpty { state.ahead.removeFirst() }
            state.rights = 0; isLastTry = false
            if t.ask.kind == .free { return advance(from: state.item) }
            goOn()
        case .end: break
        }
    }

    /// "I know these bars": the lesson is left for the next one, and called skipped, never done.
    public mutating func skipLesson() {
        note(.skipped)
        if !state.isDone(lesson, in: plan, settled: settled) { state.skipped.insert(lesson.id) }
        state.item = nil; state.ahead = []; clearTurn(); state.smooth = 0
        if let next = state.next(in: plan, settled: settled) { open(next) } else { endLesson() }
    }

    /// The same turn with a slower beat first; where the music waits, the app's turn once more, slower.
    public mutating func slower() {
        guard case .turn(var t) = now else { return }
        let p = max(LeadSession.slowest, t.ask.percent - LeadSession.slowerBy)
        if t.ask.mode == .rhythm, t.ask.isGraded, p < t.ask.percent {
            state.ahead.insert(LeadAsk(.steady, t.ask.bars, t.ask.hand, .rhythm, p, place: t.ask.spot), at: 0)
            why = ""
            show(state.ahead[0])
        } else {
            let from = t.demos.last?.percent ?? 70
            t.demos = [LeadDemo(bars: t.ask.bars, hand: t.ask.hand, percent: max(30, from - 20))]
            now = .turn(t)
        }
    }

    /// Everything on the keys again, for this turn.
    public mutating func showDots() {
        guard case .turn(var t) = now, !state.ahead.isEmpty else { return }
        t.ask.dots = true; state.ahead[0].dots = true
        t.help = help(t.ask)
        now = .turn(t)
    }

    /// The learner picks the hints for this song by hand, or gives them back to the lesson.
    public mutating func setOwnHints(_ on: Bool) { state.ownHints = on }

    /// "Done for today", or leaving in the middle: everything stays as it is.
    public mutating func stop() { note(.stopped) }

    // MARK: How it went

    /// A run came to its end. `ticked`: the song's steps after it, by the usual rules.
    public mutating func played(_ report: AttemptReport, timeline: PassageTimeline, seconds: Double, ticked: Set<String>) {
        guard case .turn(let turn) = now else { return }
        played(LeadResult(report, turn.ask, timeline: timeline), seconds: seconds, ticked: ticked)
    }

    mutating func played(_ r: LeadResult, seconds: Double, ticked: Set<String>) {
        guard case .turn(let turn) = now, turn.ask.isGraded, state.ahead.first != nil else { return }
        let ask = turn.ask
        note(.played, r)
        state.seconds = (state.seconds + seconds).rounded()
        done = ticked; settled = plan.needs.settled(ticked)
        // Stopped, cut off or gone back: the same turn waits. It counts for nothing.
        guard r.counts else { why = "That time does not count. The same again, when you are ready."; return show(ask) }
        guard r.isGraded else {
            why = "The app cannot check these notes, so on we go."
            state.ahead.removeFirst()
            return goOn()
        }
        remember(turn, r)
        if !r.isRight, !state.isLookingBack { state.hadSlip = true }
        state.running = state.before.map { $0.isSame(as: ask) } == true ? state.running + 1 : 1
        state.before = ask
        afterAll(ask, r)
        switch ask.kind {
        case .spot, .left: afterSpot(ask, r)
        case .around: afterAround(ask, r)
        case .hand, .oneBar, .slower, .noBeat: afterEasier(ask, r)
        default: afterWhole(ask, r)
        }
    }

    /// Each bar's help, for the hands that played.
    private mutating func remember(_ turn: LeadTurn, _ r: LeadResult) {
        // The same notes in two bars of a turn are one thing to know: a slip in either is a slip in it.
        for (s, bars) in Dictionary(grouping: turn.help.keys, by: plan.taught) {
            var m = state[s]
            let slipped = bars.contains { r.slipped($0) != false }
            m.played(turn.ask, shown: bars.compactMap { turn.help[$0] }.min() ?? .all, slipped: slipped)
            if bars.contains(where: { r.dotsBack.contains($0.bar) && r.slipped($0) != false }) { m.level = .all }
            state[s] = m
        }
        // The last line that went right with both hands, the way it went.
        if r.isRight, turn.ask.hand == .both, !lesson.isWhole || state.last == nil, turn.ask.bars.count <= LeadSession.longTurn + 1, [.route, .again, .stayed].contains(turn.ask.kind),
           item?.kind != .piece { state.last = turn.ask }
    }

    /// Bars that wait for tomorrow anyway, for the hand that plays now.
    private func waits(_ bar: Int, _ hand: HandSelection) -> Bool {
        state.left.contains { $0.day == today && $0.bars.contains(bar) && ($0.ask.hand == hand || $0.ask.hand == .both || hand == .both) }
    }

    /// A bar that was to wait, right in a longer turn after all: it need not wait.
    private mutating func afterAll(_ ask: LeadAsk, _ r: LeadResult) {
        afterAllWords = ""
        guard ask.place == nil, ask.isGraded, r.passed || !r.isOffBeat else { return }
        let come = state.left.filter { l in
            l.day == today && ask.bars.lowerBound <= l.bars.lowerBound && ask.bars.upperBound >= l.bars.upperBound && ask.bars != l.bars
                && (ask.hand == l.ask.hand || ask.hand == .both) && (ask.mode == .rhythm && ask.percent >= l.ask.percent || l.ask.mode == .wait) && (!l.isBeat || r.isRight)
                && l.bars.allSatisfy { r.slips[$0] == nil }
        }
        guard !come.isEmpty else { return }
        state.left.removeAll(where: come.contains)
        // Not of a bar that still waits for the other hand.
        let b = Set(come.flatMap { Array($0.bars) }).filter { bar in !state.left.contains { $0.day == today && $0.bars.contains(bar) } }.sorted()
        guard !b.isEmpty else { return }
        afterAllWords = "\(words.capital(words.bars(b))) \(words.isOne(b) ? "is" : "are") right after all."
    }

    // MARK: Places

    private func slips(_ p: ClosedRange<Int>) -> Int { p.map { state.places["\($0)"]?.slips ?? 0 }.max() ?? 0 }
    private func goes(_ p: ClosedRange<Int>) -> Int { p.map { state.places["\($0)"]?.goes ?? 0 }.max() ?? 0 }
    private func tried(_ p: ClosedRange<Int>) -> Set<LeadAsk.Kind> { Set(p.flatMap { state.places["\($0)"]?.tried ?? [] }) }
    private mutating func change(_ p: ClosedRange<Int>, _ body: (inout LeadProgress.Place) -> Void) { for b in p { body(&state.places["\(b)", default: LeadProgress.Place()]) } }

    /// One more slip here, in the hand that made it.
    private mutating func slipped(_ p: ClosedRange<Int>, _ r: LeadResult) {
        let here = p.filter { r.slips[$0] != nil }
        for b in here.isEmpty ? Array(p) : here { change(b...b) { $0.slips += 1 } }
        change(p) { $0.isRight = false }
        for b in p { for (h, n) in r.byHand[b] ?? [:] { change(b...b) { if h == .left { $0.leftHand += n } else { $0.rightHand += n } } } }
    }

    /// The places of a run's slips, in order: one bar, or two side by side. The app cannot ask for a bar with nothing to play,
    /// or for opening notes alone: those go with a bar beside them.
    private func places(_ r: LeadResult, in ask: LeadAsk) -> [(bars: ClosedRange<Int>, count: Int)] {
        let own = ask.bars
        var count: [Int: Int] = [:]
        for (bar, n) in r.slips {
            var b = bar
            if !own.contains(b) || !plan.plays(ask.hand, b) {
                b = own.first { $0 >= bar && plan.plays(ask.hand, $0) } ?? own.last { plan.plays(ask.hand, $0) } ?? own.lowerBound
            }
            count[b, default: 0] += n
        }
        var out: [(bars: ClosedRange<Int>, count: Int)] = []
        for b in count.keys.sorted() where !waits(b, ask.hand) {
            if let last = out.last, last.bars.count == 1, last.bars.upperBound == b - 1 { out[out.count - 1] = (last.bars.lowerBound...b, last.count + count[b]!) }
            else { out.append((b...b, count[b]!)) }
        }
        return out.map { p in
            guard plan.score.measures[p.bars.lowerBound].isPickup, p.bars.count == 1, own.contains(p.bars.lowerBound + 1) else { return p }
            return (p.bars.lowerBound...(p.bars.lowerBound + 1), p.count)
        }
    }

    // MARK: The table

    /// A whole turn, or a part of it that is not one place.
    private mutating func afterWhole(_ ask: LeadAsk, _ r: LeadResult) {
        let isRoute = ask.kind == .route || ask.kind == .again
        let isFirst = ask.kind == .route && state.tries == 0
        if isRoute { state.tries += 1 }
        if r.isRight {
            state.ahead.removeFirst()
            switch ask.kind {
            case .route, .again:
                if isFirst, let item { state.clean.append(item.id) }
                why = words.praise(ask, firstTime: isFirst, state.right.count)
                // Just played, so nothing more to see there.
                if state.isLookingBack { state.ahead.removeAll { $0.kind == .stayed && $0.bars == ask.bars } }
                isThrough()
            case .stayed: why = "\(words.capital(words.bars(ask.bars))) stayed."
            case .lessHand: why = "Right."; follows = state.ahead.first.map { "Now \(LeadWords.hand($0.hand))\($0.kind == .lessHand ? "" : " again")." } ?? ""
            case .half: why = "Right."; follows = state.ahead.first.map { "Now \($0.kind == .half ? words.bars($0.bars) : "all of it again")." } ?? ""
            case .steady, .join: why = "Right, and on the beat."; follows = state.ahead.first.map { "Now at \($0.percent == 100 ? "full" : "\($0.percent)%") speed again." } ?? ""
            default: why = "Right."
            }
            return goOn()
        }
        if r.isOffBeat { return afterBeat(ask, r, isRoute: isRoute) }

        var found = places(r, in: ask)
        let wholeAgain = isRoute && !r.passed
        state.ahead.removeFirst()
        guard !found.isEmpty else {
            // Only in bars that wait for tomorrow anyway, or in no bar at all.
            if r.unplaced > 0, r.slips.isEmpty, wholeAgain, state.tries < 3 { why = "Not every note was right. Once more."; state.ahead.insert(again(ask), at: 0); return goOn() }
            why = r.passed ? "The rest was right, so on we go." : "On we go: \(words.bars(r.slips.keys.sorted())) can wait for tomorrow."
            if isRoute, r.passed { isThrough() } else if isRoute { clearTurn() }
            return goOn()
        }
        if isRoute, r.passed { isThrough() }
        // Enough of a turn that will not come today: its worst place waits, and the route goes on.
        let mostTries = ask.bars.count > LeadSession.longTurn ? 2 : 4
        if wholeAgain, state.tries >= mostTries {
            let worst = found.max { ($0.count, -$0.bars.lowerBound) < ($1.count, -$1.bars.lowerBound) }!.bars
            for p in found { slipped(p.bars, r) }
            leave(worst, LeadAsk(.left, worst, ask.hand, ask.mode, ask.percent), isBeat: false)
            why = "That is enough of \(words.place(ask.bars)) for today. \(words.capital(words.bars(worst))) can wait for tomorrow."
            clearTurn()
            return goOn()
        }
        // Ten goes at a bar are enough for one lesson: it waits, or it is passed by where the turn passed.
        let worn = found.filter { goes($0.bars) >= LeadSession.mostGoes - 1 }
        var waiting = ""
        if !worn.isEmpty {
            found.removeAll { f in worn.contains { $0.bars == f.bars } }
            for p in worn where wholeAgain { leave(p.bars, LeadAsk(.left, p.bars, ask.hand, ask.mode, ask.percent), isBeat: false) }
            if found.isEmpty {
                let b = worn.flatMap { Array($0.bars) }
                why = wholeAgain ? "\(words.capital(words.bars(b))) can wait for tomorrow." : "That is enough of \(words.bars(b)) for now."
                clearTurn()
                return goOn()
            }
            // Said, or "The rest was right" would hide it later.
            if wholeAgain { waiting = "\(words.capital(words.bars(worn.flatMap { Array($0.bars) }))) can wait for tomorrow. " }
        }
        let all = found.count
        if all > 2, wholeAgain, !state.didLess, ask.bars.count <= LeadSession.longTurn {
            state.didLess = true
            for p in found { slipped(p.bars, r) }
            lessAtOnce(ask, r)
            if case .turn(var t) = now, !waiting.isEmpty { t.why = waiting + t.why; now = .turn(t) }
            return
        }
        if all > 2 {
            found = found.sorted { ($0.count, -$0.bars.lowerBound) > ($1.count, -$1.bars.lowerBound) }.prefix(2).sorted { $0.bars.lowerBound < $1.bars.lowerBound }
        }
        let count = found.reduce(0) { $0 + $1.count }, isAll = r.slips.values.reduce(0, +) == count && all == found.count
        let again = found.count == 1 && slips(found[0].bars) > 0
        var asks: [LeadAsk] = []
        for p in found {
            slipped(p.bars, r)
            state.rights = 0
            asks += spot(p.bars, of: ask, alone: !wholeAgain)
        }
        if wholeAgain, asks.last.map({ $0.kind == .spot && $0.bars == ask.bars }) != true { asks.append(self.again(ask)) }
        why = words.slips(found.map(\.bars), count: count, of: all, again: again, isAll: isAll)
        if let first = asks.first, first.kind != .spot { why = easier(first, found[0].bars) }
        why = waiting + why
        state.ahead = asks + state.ahead
        goOn()
    }

    /// The whole turn passed, by the usual rules or without a slip.
    private mutating func isThrough() {
        clearTurn()
        guard let item else { return }
        state.right.append(item.id)
        if item.kind == .stretch { state.stretches.insert(item.id) }
        if item.kind == .piece { teachDone.insert(item.id) }
    }

    private func again(_ ask: LeadAsk) -> LeadAsk { var a = ask; a.kind = .again; a.dots = false; return a }

    /// The bar, right twice in a row; once with the bar on each side. Something easier first when it slips for the third time.
    private mutating func spot(_ p: ClosedRange<Int>, of ask: LeadAsk, alone: Bool) -> [LeadAsk] {
        let spot = LeadAsk(.spot, p, ask.hand, ask.mode, ask.percent, place: p)
        var out: [LeadAsk] = []
        if slips(p) >= 3, let e = nextEasier(spot) { out.append(e) }
        out.append(spot)
        let wide = max(ask.first, p.lowerBound - 1)...min(ask.last, p.upperBound + 1)
        if wide != p, alone || wide != ask.bars { out.append(LeadAsk(.around, wide, ask.hand, ask.mode, ask.percent, place: p)) }
        return out
    }

    /// The hand with more slips, then the whole; the first half and the second where one hand plays or neither had more.
    private mutating func lessAtOnce(_ ask: LeadAsk, _ r: LeadResult) {
        var n: [Hand: Int] = [:]
        for (_, by) in r.byHand { for (h, c) in by { n[h, default: 0] += c } }
        let right = n[.right] ?? 0, left = n[.left] ?? 0
        if ask.hand == .both, right != left {
            let hand: HandSelection = right > left ? .right : .left
            why = "Slips in several bars, most of them in \(LeadWords.hand(hand)). So less at once."
            put([LeadAsk(.lessHand, ask.bars, hand, ask.mode, ask.percent), again(ask)] + state.ahead)
            return
        }
        guard ask.bars.count > 1 else { return put([again(ask)] + state.ahead) }
        let mid = ask.first + (ask.last - ask.first) / 2 + (plan.score.measures[ask.first].isPickup && ask.bars.count > 2 ? 1 : 0)
        let halves = [ask.first...mid, (mid + 1)...ask.last].filter { r in r.contains { plan.plays(ask.hand, $0) } }
        why = "Slips in several bars, so less at once: first \(words.bars(halves[0]))."
        put(halves.map { LeadAsk(.half, $0, ask.hand, ask.mode, ask.percent) } + [again(ask)] + state.ahead)
    }

    private mutating func afterSpot(_ ask: LeadAsk, _ r: LeadResult) {
        let p = ask.spot ?? ask.bars
        change(p) { $0.goes += 1 }
        if r.isRight {
            state.rights += 1; isLastTry = false
            if state.rights >= 2 || state.running >= LeadSession.mostRunning || goes(p) >= LeadSession.mostGoes {
                let twice = state.rights >= 2
                change(p) { $0.isRight = twice }
                state.rights = 0
                state.ahead.removeFirst()
                if goes(p) >= LeadSession.mostGoes { state.ahead.removeAll { $0.spot == p } }
                if ask.kind == .left { cameBack(p, ask.hand) }
                why = twice ? "Right twice in a row." : "Right."
                sayWhatFollows(p)
                return goOn()
            }
            why = "Right. One more makes two in a row."
            return show(ask)
        }
        state.rights = 0
        slipped(p, r)
        if r.isOffBeat { why = "Every key was right, but not yet on the beat." }
        else { why = "Another slip in \(words.bars(p.filter { r.slips[$0] != nil }.isEmpty ? Array(p) : p.filter { r.slips[$0] != nil })). Once more, slowly." }
        stuck(ask, p, isBeat: r.isOffBeat)
    }

    /// After a slip at a spot: once more, or something easier, or tomorrow.
    private mutating func stuck(_ ask: LeadAsk, _ p: ClosedRange<Int>, isBeat: Bool) {
        let isOut = goes(p) >= LeadSession.mostGoes
        if !isOut, slips(p) < 3, state.running < LeadSession.mostRunning { return show(ask) }
        if !isOut, !isLastTry, let e = nextEasier(ask) {
            why = easier(e, p)
            state.ahead.insert(e, at: 0)
            return show(e)
        }
        if !isOut, !isLastTry, state.running < LeadSession.mostRunning {
            isLastTry = true
            why = "Once more after a much slower turn, and then it can wait."
            return show(ask)
        }
        isLastTry = false
        leave(p, ask, isBeat: isBeat)
        why = "\(words.capital(words.bars(p))) can wait for tomorrow. Next time begins with \(words.isOne(Array(p)) ? "it" : "them")."
        goOn()
    }

    private mutating func afterAround(_ ask: LeadAsk, _ r: LeadResult) {
        let p = ask.spot ?? ask.bars
        change(p) { $0.goes += 1 }
        let isHere = !r.isRight && !r.isOffBeat && places(r, in: ask).contains { $0.bars.overlaps(p) }
        state.ahead.removeFirst()
        if r.isRight || !isHere || goes(p) >= LeadSession.mostGoes {
            why = r.isRight ? "Right." : isHere ? "That is enough of \(words.bars(p)) for now." : r.isOffBeat ? "Every key was right." : "\(words.capital(words.bars(p))) \(words.isOne(Array(p)) ? "was" : "were") right."
            sayWhatFollows(p)
            return goOn()
        }
        slipped(p, r); state.rights = 0
        let spot = LeadAsk(.spot, p, ask.hand, ask.mode, ask.percent, place: p)
        why = "\(words.capital(words.bars(p))) again, so just \(words.that(p))."
        state.ahead.insert(spot, at: 0)
        if slips(p) >= 3, let e = nextEasier(spot) { why = easier(e, p); state.ahead.insert(e, at: 0) }
        goOn()
    }

    /// One of the easier things, once: right or not, back up to the bar.
    private mutating func afterEasier(_ ask: LeadAsk, _ r: LeadResult) {
        let p = ask.spot ?? ask.bars
        change(p) { $0.goes += 1 }
        state.ahead.removeFirst(); state.rights = 0
        guard let back = state.ahead.first, back.kind == .spot || back.kind == .left else { why = "Right."; return goOn() }
        if !r.isRight {
            if !r.isOffBeat { slipped(p, r) }
            if goes(p) >= LeadSession.mostGoes { return stuck(back, p, isBeat: r.isOffBeat) }
            if let e = nextEasier(back) { why = "Not there yet, so " + easierWords(e, p); state.ahead.insert(e, at: 0); return show(e) }
        }
        let how = ask.kind == .hand ? "with both hands" : ask.kind == .oneBar ? "together" : back.mode == .rhythm ? "at \(back.percent == 100 ? "full" : "\(back.percent)%") speed" : "as it is"
        why = r.isRight ? "Right." : ""
        follows = "Now \(words.bars(p)) \(how) again."
        goOn()
    }

    /// The next easier thing not yet tried here, and that it was.
    private mutating func nextEasier(_ spot: LeadAsk) -> LeadAsk? {
        let p = spot.spot ?? spot.bars, had = tried(p)
        let right = p.reduce(0) { $0 + (state.places["\($1)"]?.rightHand ?? 0) }, left = p.reduce(0) { $0 + (state.places["\($1)"]?.leftHand ?? 0) }
        let playing = [Hand.right, .left].filter { h in p.contains { plan.plays(TeachMaker.select(h), $0) } }
        let weak: Hand? = spot.hand == .left ? .left : spot.hand == .right ? .right : playing.count == 1 ? playing[0] : right == left ? nil : right > left ? .right : .left
        var out: LeadAsk?
        if spot.hand == .both, playing.count == 2, !had.contains(.hand) { out = LeadAsk(.hand, p, TeachMaker.select(weak ?? .left), spot.mode, spot.percent, place: p) }
        else if p.count == 2, !plan.score.measures[p.lowerBound].isPickup, !had.contains(.oneBar), p.allSatisfy({ plan.plays(spot.hand, $0) }) {
            let b = slips(p.upperBound...p.upperBound) > slips(p.lowerBound...p.lowerBound) ? p.upperBound : p.lowerBound
            out = LeadAsk(.oneBar, b...b, spot.hand, spot.mode, spot.percent, place: p)
        }
        else if spot.mode == .rhythm, !had.contains(.slower), spot.percent > LeadSession.slowest { out = LeadAsk(.slower, p, spot.hand, .rhythm, max(LeadSession.slowest, spot.percent - LeadSession.slowerBy), place: p) }
        else if spot.mode == .rhythm, !had.contains(.noBeat) { out = LeadAsk(.noBeat, p, spot.hand, .wait, 100, place: p) }
        else if !had.contains(.chord), let h = (weak.map { [$0] } ?? playing).first(where: { plan.chords($0, p) != nil }) { out = LeadAsk(.chord, p, TeachMaker.select(h), .wait, 100, place: p) }
        if let out { change(p) { $0.tried.append(out.kind) } }
        return out
    }

    /// "The third slip in bar 4, so something easier: only the left hand."
    private func easier(_ e: LeadAsk, _ p: ClosedRange<Int>) -> String {
        slips(p) == 3 ? "The third time in \(words.bars(p)), so \(easierWords(e, p))" : "Not there yet, so \(easierWords(e, p))"
    }
    private func easierWords(_ e: LeadAsk, _ p: ClosedRange<Int>) -> String {
        switch e.kind {
        case .hand: return "something easier: one hand."
        case .oneBar: return "something easier: one bar at a time."
        case .slower: return "something easier: a slower beat."
        case .noBeat: return "something easier: without the beat."
        default: return "something easier: its keys as \(e.hand == .both || (plan.chords(e.hand == .left ? .left : .right, p)?.keys.count ?? 1) == 1 ? "one chord" : "chords")."
        }
    }

    /// After a spot: with its neighbours, the next one, the whole again, or on along the route.
    private mutating func sayWhatFollows(_ p: ClosedRange<Int>) {
        guard let next = state.ahead.first else { return }
        follows = ""
        switch next.kind {
        // The line above says it.
        case .around, .left, .stayed: break
        case .spot: follows = "\(words.capital(words.bars(next.bars))) had a slip too."
        case .again: follows = "Now all of it again."
        case .half: follows = "Now \(words.bars(next.bars))."
        case .lessHand: follows = "Now \(LeadWords.hand(next.hand))."
        default: if next.spot != nil { follows = "Now \(words.bars(next.bars))." }
        }
    }

    /// In time, the right keys, off the beat.
    private mutating func afterBeat(_ ask: LeadAsk, _ r: LeadResult, isRoute: Bool) {
        state.ahead.removeFirst()
        guard isRoute else {
            why = "Every key was right."
            // Slower did not bring the beat: faster will not either.
            if ask.kind == .steady, state.didBeat, state.ahead.first?.kind == .again, let bar = r.beat?.measureIndex { state.ahead.removeFirst(); leaveBeat(bar, ask, percent: item?.percent ?? ask.percent) }
            else { sayWhatFollows(ask.bars) }
            return goOn()
        }
        let bar = r.beat?.measureIndex ?? ask.first
        // Its beat waits for tomorrow anyway.
        if state.left.contains(where: { $0.isBeat && $0.day == today && $0.bars.overlaps(ask.bars) }) {
            why = "Every key was right, so on we go."; clearTurn()
            return goOn()
        }
        guard !state.didBeat, state.tries < 3 else {
            leaveBeat(bar, ask, percent: ask.percent)
            return goOn()
        }
        state.didBeat = true
        let slower = max(LeadSession.slowest, ask.percent - LeadSession.slowerBy)
        if let b = r.beat, b.kind == .lateAfterMove, b.tapFirst != b.tapLast, b.tapFirst...b.tapLast != ask.bars {
            why = "Every key was right, but the first note of \(words.bars(bar...bar)) came late. So just the way into it."
            return put([LeadAsk(.join, b.tapFirst...b.tapLast, ask.hand, .rhythm, slower), again(ask)] + state.ahead)
        }
        why = "Every key was right, but not yet on the beat. First the rhythm alone."
        let tap = r.beat.map { max($0.tapFirst, ask.first)...max(max($0.tapFirst, ask.first), min($0.tapLast, ask.last)) } ?? ask.bars
        put([LeadAsk(.tap, tap, ask.hand, .rhythm, slower)] + (ask.bars.count <= LeadSession.longTurn + 1 ? [LeadAsk(.steady, ask.bars, ask.hand, .rhythm, slower)] : []) + [again(ask)] + state.ahead)
    }

    // MARK: Tomorrow

    private mutating func leaveBeat(_ bar: Int, _ ask: LeadAsk, percent: Int) {
        leave(bar...bar, LeadAsk(.left, bar...bar, ask.hand, .rhythm, percent), isBeat: true)
        why = "Every key was right. The beat can wait for tomorrow."
        clearTurn()
    }

    /// The bar waits for another day, and what belonged to it goes.
    private mutating func leave(_ p: ClosedRange<Int>, _ ask: LeadAsk, isBeat: Bool) {
        var a = LeadAsk(.left, p, ask.hand, ask.mode, ask.percent, place: p)
        // What it was left from keeps its lesson.
        let old = state.left.first { $0.bars.overlaps(p) && $0.ask.hand == ask.hand }
        a.dots = false
        state.left.removeAll { $0.bars.overlaps(p) && $0.ask.hand == ask.hand }
        state.left.append(LeadProgress.Left(ask: a, lesson: old?.lesson ?? lesson.id, day: today, isBeat: isBeat))
        state.ahead.removeAll { $0.spot.map { $0.overlaps(p) } ?? false }
        state.rights = 0
        // The other hand starts afresh there.
        change(p) { $0.slips = 0; $0.tried = []; $0.rightHand = 0; $0.leftHand = 0 }
    }

    /// A bar left before is right today: the steps it kept open come back.
    private mutating func cameBack(_ p: ClosedRange<Int>, _ hand: HandSelection) {
        guard let i = state.left.firstIndex(where: { $0.bars == p && $0.ask.hand == hand }) else { return }
        let from = plan.lesson(id: state.left[i].lesson)
        state.left.remove(at: i)
        guard let from, !from.isWhole else { return }
        // In the lesson at work only what lies behind: the rest comes by itself.
        let upTo = from.id == lesson.id ? from.items.firstIndex { $0.id == state.item } ?? 0 : from.items.count
        let open = from.items[..<upTo].filter { $0.kind == .play && $0.bars.overlaps(p) && $0.songStep.map { !settled.contains($0) } ?? false }
        state.ahead.insert(contentsOf: open.suffix(3).map { LeadAsk(.again, $0.bars, $0.hand, $0.mode, $0.percent) }, at: 0)
    }

    // MARK: The end

    private mutating func endLesson() {
        let isDone = state.isDone(lesson, in: plan, settled: settled)
        if state.hadSlip || !isDone { state.smooth = 0 }
        else if !state.isRepeat, !state.passed.contains(lesson.id), !state.clean.isEmpty, lesson.canStartTogether { state.smooth += 1 }
        if isDone { state.passed.remove(lesson.id) } else if !state.skipped.contains(lesson.id) { state.passed.insert(lesson.id) }
        state.item = nil; state.ahead = []; clearTurn()
        end(.lesson)
    }

    private mutating func end(_ reason: LeadEnd.Reason) {
        let isDone = state.isDone(lesson, in: plan, settled: settled)
        let next = reason == .lesson ? state.next(in: plan, settled: settled) : lesson
        let lines = endLines(reason, isDone: isDone)
        // The card says it already.
        if why.hasPrefix("Right the first time"), lines.contains(where: { $0.contains("right the first time") }) { why = "" }
        now = .end(LeadEnd(reason: reason, lesson: lesson, isDone: isDone, why: why.replacingOccurrences(of: ", so on we go.", with: "."), lines: lines, next: next?.id == lesson.id && reason == .lesson ? nil : next))
        why = ""
    }

    private func endLines(_ reason: LeadEnd.Reason, isDone: Bool) -> [String] {
        var out: [String] = []
        // The hardest thing that went right.
        let had = items.filter { state.right.contains($0.id) && $0.isPlayed }
        if let best = had.last(where: { $0.hand == .both && $0.mode == .rhythm }) ?? had.last(where: { $0.hand == .both }) ?? had.last {
            let clean = state.clean.contains(best.id) && !state.left.contains { $0.day == today && $0.bars.overlaps(best.bars) }
            let what = best.mode == .rhythm ? "in time at \(best.percent == 100 ? "full" : "\(best.percent)%") speed" : "at your own speed"
            out.append("\(words.capital(words.place(best.bars))): \(plan.hasOneHand ? "" : best.hand == .both ? "both hands, " : TeachWords.handName(best.hand == .left ? .left : .right) + ", ")\(what)\(clean ? ", right the first time" : "").")
        }
        else if reason == .lesson, why.hasPrefix("The app cannot check") { out.append("\(words.capital(words.place(lesson.bars))) played through.") }
        let hard = state.places.filter { $0.value.isRight }.compactMap { k, v in Int(k).map { ($0, v) } }.max { ($0.1.goes, -$0.0) < ($1.1.goes, -$1.0) }
        if let hard, hard.1.goes > 2 { out.append("\(words.capital(words.bars([hard.0]))) took \(TeachWords.number(hard.1.goes)) tries, and was right twice in a row.") }
        let left = state.left.filter { $0.day == today }
        let which = Set(left.flatMap { Array($0.bars) }).sorted(), bars = which.filter { !plan.score.measures[$0].isPickup }.count
        if bars > 3 { out.append("\(words.capital(TeachWords.number(bars))) bars wait for another day.") }
        else if !left.isEmpty { out.append("\(words.capital(words.bars(which))) \(words.isOne(which) ? "waits" : "wait") for tomorrow.") }
        if reason == .long { out.append("About fifteen minutes of playing: a good place to stop. The lesson keeps its place.") }
        return out
    }

    private mutating func note(_ did: LeadEntry.Did, _ r: LeadResult? = nil) {
        log.append(LeadEntry(now: now, lesson: lesson.number, item: item?.id, did: did, result: r, places: state.places.reduce(into: [:]) { $0[Int($1.key) ?? -1] = $1.value.slips }))
    }
}
