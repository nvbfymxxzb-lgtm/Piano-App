import Foundation
import MusicModel
import PracticeEngine

/// One of the app's own turns: what sounds before the learner's.
public struct LeadDemo: Hashable, Sendable {
    public var bars: ClosedRange<Int>
    public var hand: HandSelection
    public var percent: Int
    public init(bars: ClosedRange<Int>, hand: HandSelection, percent: Int) { self.bars = bars; self.hand = hand; self.percent = percent }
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
    /// What the keys show for this hand in this bar. `back`: the bars whose dots came back during the turn.
    public func shows(_ hand: Hand, in bar: Int, back: Set<Int> = []) -> LeadHelp { back.contains(bar) ? .all : help[LeadSpot(bar, hand)] ?? .all }
    /// Bars one after the other with the same help, for the strip: "Bars 1–3, music only", "Bar 4, dots on the keys".
    /// Empty while all are the same. `hands` false: the hand guide is off, so nothing shows where the hands lie.
    public func strip(back: Set<Int>, hands: Bool = true) -> [(bars: ClosedRange<Int>, help: LeadHelp)] {
        var out: [(bars: ClosedRange<Int>, help: LeadHelp)] = []
        for bar in Set(help.keys.map(\.bar)).sorted() {
            var h = [Hand.left, .right].filter { help[LeadSpot(bar, $0)] != nil }.map { shows($0, in: bar, back: back) }.min() ?? .all
            if !hands, h == .hands { h = .music }
            // Bars in which this hand rests belong to the ones before them.
            if let last = out.last, last.help == h { out[out.count - 1].bars = last.bars.lowerBound...bar } else { out.append((bar...bar, h)) }
        }
        return Set(out.map(\.help)).count > 1 ? out : []
    }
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
        /// Every lesson is done, and what waited from last time was played once more.
        case back
    }
    public var reason: Reason
    public var lesson: LeadLesson
    /// Its own steps are ticked or not needed.
    public var isDone: Bool
    /// So is every lesson of the song.
    public var isAll = false
    /// How the last turn went.
    public var why = ""
    /// True sentences about this lesson, the best first.
    public var lines: [String]
    /// The lesson "Go on" opens, and what comes in it.
    public var next: LeadLesson?
    public var nextLine = ""
    /// After a long time at the piano (`TimeAtPiano`), a line of its own below the others.
    public var rest: String?

    /// The end card's heading.
    public var title: String {
        switch reason {
        case .lesson: return isAll ? "Every lesson done" : isDone ? "Lesson \(lesson.number) done" : "Lesson \(lesson.number), for today"
        case .long: return "A good place to stop"
        case .back: return "That was left from last time"
        }
    }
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
        guard ["First try", "No slips", "Every note was there", "Straight", "The rest"].contains(where: why.hasPrefix) else { return afterAllWords + " " + why }
        guard let stop = why.range(of: ". ") else { return why + " " + afterAllWords }
        return why[..<stop.lowerBound] + ". " + afterAllWords + " " + why[stop.upperBound...]
    }
    /// "Bar 4 came without a slip after all.", said after how the turn went.
    private var afterAllWords = ""
    /// The learner has been at the piano for long: said at a lesson's end. The app knows the time, and says so before a turn
    /// is handed in. Inside today's lesson it stays false, because the end of that one says it.
    public var needsRest = false
    /// Every lesson is done: only what waits is played again.
    private(set) var isBackOnly = false

    // Starting points; the made-up learners showed where they feel wrong (docs/THE-APP-LEADS.md, "As built").
    static let mostGoes = 10
    static let mostRunning = 3
    static let longSeconds = 900.0, tooLongSeconds = 1200.0
    static let slowerBy = 15, slowest = 40
    /// A turn of more bars has at most its two worst places looked at.
    static let longTurn = 8
    /// A new day looks back for about three minutes: no turn of it begins after this.
    static let mostLookedBack = 2
    static let lookBackSeconds = 150.0
    /// The faster try leaves out the middle: a drafted choice (docs/technique/RESEARCH-ADDITIONS.md, part 4).
    static let fasterFrom = [60: 80, 70: 100]
    /// A bar, or a line's beat, opens a day this often; after that it is met only in the turns it belongs to.
    static let mostOpened = 2

    /// `lesson`: the one asked for; nil for the one the big button opens. Nil when there is nothing left to open.
    public init?(plan: LeadPlan, lesson id: String? = nil, progress: LeadProgress, done: Set<String>, teachDone: Set<String> = [], today: String) {
        let settled = plan.needs.settled(done)
        // Given up today counts for the lesson that opens by itself; one asked for by hand, or the only one left, begins afresh.
        let own = id.map { plan.lesson(id: $0) } ?? progress.next(in: plan, settled: settled, today: today)
        let isBack = id == nil && own == nil && (!progress.waiting(today).isEmpty || progress.isLookingBack && progress.day == today && !progress.ahead.isEmpty)
            && progress.next(in: plan, settled: settled) == nil
        guard let lesson = own ?? (isBack ? progress.left.first.flatMap { plan.lesson(id: $0.lesson) } ?? plan.lessons.last : progress.next(in: plan, settled: settled)) else { return nil }
        var progress = progress
        if own == nil || id != nil, !isBack { progress.held = [] }
        self.plan = plan; self.lesson = lesson; self.done = done; self.teachDone = teachDone; self.today = today; self.settled = settled
        state = progress; words = LeadWords(plan: plan)
        now = .end(LeadEnd(reason: .lesson, lesson: lesson, isDone: false, lines: [], next: nil))
        isBackOnly = isBack
        begin(isNewDay: state.day != nil && state.day != today)
    }

    /// One turn by itself, so that a warm-up or a look back is played on the lesson's own screen. Who gives the turn says
    /// what comes after it (`WholeLessonSession`). `title` stands over it.
    public init(alone turn: LeadTurn, of song: SongEntry, title: String) {
        let one = LeadLesson(id: "alone", number: 0, title: title, summary: "", minutes: 0, bars: turn.ask.bars, isWhole: false, items: [])
        plan = LeadPlan(alone: song, one); lesson = one; done = []; teachDone = []; today = ""; settled = []
        state = LeadProgress(); state.ahead = [turn.ask]
        words = LeadWords(plan: plan)
        now = .turn(turn)
    }
    /// It stands alone: nothing of it is saved for the song's lessons.
    public var isAlone: Bool { lesson.number == 0 }

    // MARK: Opening

    private var items: [LeadItem] { lesson.items }
    /// The thing on the route at work; nil while a new day looks back first.
    private var item: LeadItem? { state.isLookingBack ? nil : items.first { $0.id == state.item } }

    private mutating func begin(isNewDay: Bool) {
        state.seconds = 0
        let isAtWork = state.lesson == lesson.id && (state.item.map { id in items.contains { $0.id == id } } ?? (state.isLookingBack && !state.ahead.isEmpty))
        if !isAtWork, !isBackOnly { startLesson() }
        state.skipped.remove(lesson.id)
        if isNewDay {
            state.ahead = []; clearTurn()
            state.places = [:]; state.held = []; state.failing = nil
            state.left.removeAll(where: \.isOver)
        }
        state.day = today
        why = ""
        if isNewDay { state.ahead = lookBack(); state.isLookingBack = !state.ahead.isEmpty } else if !isAtWork, !isBackOnly { state.isLookingBack = false }
        if let ask = state.ahead.first { show(ask) }
        else if isAtWork, let item = items.first(where: { $0.id == state.item }), !isSkipped(item) { enter(item) }
        else { advance(from: isAtWork ? state.item : nil) }
    }

    private mutating func startLesson() {
        // One left without its end, when the time was up: its slips count all the same.
        if state.hadSlip { state.smooth = 0 }
        state.lesson = lesson.id; state.item = nil; state.ahead = []
        state.right = []; state.clean = []; state.places = [:]; state.hadSlip = false; state.hadFaster = false; state.eased = []
        clearTurn()
        state.failing = nil; state.begun = nil
        state.isRepeat = state.isDone(lesson, in: plan, settled: settled)
        state.isFast = state.beginsTogether(lesson, in: plan, settled: settled)
    }
    private mutating func clearTurn() {
        state.rights = 0; state.tries = 0; state.didLess = false; state.didBeat = false; isLastTry = false
    }

    /// A new day: at most two things left from before, then the last line, to see what stayed. A beat comes back as its
    /// line, slower and then at its own speed.
    private func lookBack() -> [LeadAsk] {
        var out = state.waiting(today).prefix(LeadSession.mostLookedBack).flatMap { l -> [LeadAsk] in
            var a = l.ask; a.kind = l.isBeat ? .beat : .left; a.place = l.isBeat ? nil : [a.first, a.last]
            guard l.isBeat else { return [a] }
            var slow = a; slow.percent = max(LeadSession.slowest, a.percent - LeadSession.slowerBy)
            return slow.percent < a.percent ? [slow, a] : [a]
        }
        // Not the bars whose beat was just gone through.
        if !isBackOnly, !lesson.isWhole, var last = state.last, !out.contains(where: { $0.kind == .beat && $0.bars.contains(last.first) && $0.bars.contains(last.last) }) { last.kind = .stayed; last.place = nil; out.append(last) }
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
        case .free: return state.right.isEmpty && !state.unchecked.contains(lesson.id)
        }
    }

    /// It asks more of bars that were given up today: not after a turn that did not go. The line before a join goes with it.
    private func isHeld(_ i: LeadItem) -> Bool {
        guard i.isPlayed, !state.held.isEmpty else { return false }
        if i.kind == .line, let at = items.firstIndex(of: i), let join = items[at...].first(where: { $0.kind == .join }), isHeld(join) { return true }
        return state.held.contains(where: i.ask.isPast)
    }
    /// The app cannot check this lesson's notes: they are heard once, and played for oneself.
    private func isPastChecking(_ i: LeadItem) -> Bool { !lesson.isWhole && state.unchecked.contains(lesson.id) && i.kind != .free }

    /// "Play it for yourself": as much of it as went today.
    private func free(_ i: LeadItem) -> LeadAsk {
        guard !state.unchecked.contains(lesson.id), !items.contains(where: { $0.isPlayed && $0.hand == .both && !isHeld($0) && (state.right.contains($0.id) || $0.songStep.map(settled.contains) ?? false) }),
              let best = items.last(where: { state.right.contains($0.id) }) else { return LeadAsk(.free, i.bars, .both, .wait, 100) }
        return LeadAsk(.free, best.bars, best.hand, .wait, 100)
    }

    /// On to the next thing on the route.
    private mutating func advance(from id: String?) {
        state.ahead = []; clearTurn()
        let at = id.flatMap { id in items.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0
        let last = id.flatMap { id in items.first { $0.id == id } }
        guard let next = items.dropFirst(at).first(where: { !isSkipped($0) && !isHeld($0) && !isPastChecking($0) }) else { return endLesson() }
        state.item = next.id
        if state.seconds > LeadSession.longSeconds, next.kind != .free, last != nil { return end(.long) }
        if last == nil, state.isFast { why += (why.isEmpty ? "" : " ") + "Two lines at the first try, so this one begins with both hands." }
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
        case .free: put([free(item)])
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
            if next.kind == .around || next.kind == .once { state.ahead.removeFirst(); continue }
            leave(p, next, isBeat: false)
            why += (why.isEmpty ? "" : " ") + (opensAgain(p) ? "\(words.capital(words.bars(p))) can wait for tomorrow: ten goes are enough." : "That is enough of \(words.bars(p)) for today.")
            sayWhatFollows(p)
        }
        while let next = state.ahead.first, state.running >= LeadSession.mostRunning, state.before.map({ $0.isSame(as: next) }) == true { state.ahead.removeFirst(); follows = "" }
        // A turn that did not pass and does not come again today holds back all that asks more of its bars.
        if let f = state.failing, !state.ahead.contains(where: { $0.isSame(as: f) }) { state.failing = nil; state.held.append(f) }
        if !state.held.isEmpty {
            let n = state.ahead.count
            state.ahead.removeAll { a in [.again, .stayed, .beat].contains(a.kind) && state.held.contains(where: a.isPast) }
            if state.ahead.count != n { follows = "" }
        }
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
            if isBackOnly { return end(.back) }
            if let item, !isSkipped(item), !isHeld(item) {
                let said = item.isPlayed ? words.next(item, in: lesson, after: nil) : "Now \(words.bars(lesson.bars))."
                why += (why.isEmpty || said.isEmpty ? "" : " ") + said
                return enter(item)
            }
            // What was given up just now holds back all of this lesson: another one, or something to play for oneself.
            if !state.held.isEmpty, !items.contains(where: { $0.isPlayed && !isSkipped($0) && !isHeld($0) }) {
                if let next = state.next(in: plan, settled: settled, today: today), next.id != lesson.id { lesson = next; startLesson() }
                else if let f = state.held.last { why += (why.isEmpty ? "" : " ") + "Now play it for yourself."; state.isLookingBack = true; return put([LeadAsk(.free, f.bars, f.hand, .wait, 100)]) }
            }
        }
        advance(from: state.item)
    }

    private mutating func lookedBackEnough() {
        state.ahead = []; follows = ""; state.rights = 0; isLastTry = false
        // How the last turn went, and nothing of what would have come.
        if let stop = why.range(of: ". ") { why = String(why[..<stop.lowerBound]) + "." }
        if !["No slips", "Another slip", "Every note was there", "Not without", "On the beat", "That's it", "Twice in a row"].contains(where: why.hasPrefix) { why = "" }
        why += (why.isEmpty ? "" : " ") + "That is enough of last time."
    }

    // MARK: A turn

    /// About three minutes of looking back are enough: what is left goes on waiting, and the lesson begins.
    private mutating func show(_ ask: LeadAsk) {
        if state.isLookingBack, ask.kind != .free, state.seconds > LeadSession.lookBackSeconds { lookedBackEnough(); return goOn() }
        // Opened today: what waits is counted, and is not opened again before tomorrow.
        if ask.kind == .left || ask.kind == .beat, let i = state.left.firstIndex(where: { $0.day != today && $0.isBeat == (ask.kind == .beat) && $0.bars == ask.bars && $0.ask.hand == ask.hand }) {
            state.left[i].day = today
            for k in LeadSession.keys(ask.bars, isBeat: ask.kind == .beat) { state.opened[k, default: 0] += 1 }
            if ask.kind == .beat { why += (why.isEmpty ? "" : " ") + "The keys went well last time. Now the beat." }
        }
        var turn = LeadTurn(ask: ask, demos: demos(ask), help: help(ask), step: step(ask), line: words.line(ask, item, rights: state.rights), why: why)
        if ask.kind == .chord, ask.hand != .both, let c = plan.chords(ask.hand == .left ? .left : .right, ask.bars) { turn.chords = c.keys; turn.chordCells = c.cells }
        now = .turn(turn)
        why = ""
    }

    private func step(_ ask: LeadAsk) -> String? {
        guard ask.isGraded, !ask.isOnlyATry else { return nil }
        if let item, let own = item.songStep, item.bars == ask.bars, item.hand == ask.hand, item.mode == ask.mode, item.percent == ask.percent { return own }
        return plan.step(ask, settled: settled)
    }

    private func help(_ ask: LeadAsk) -> [LeadSpot: LeadHelp] {
        var out: [LeadSpot: LeadHelp] = [:]
        for bar in ask.bars {
            for hand in [Hand.right, .left] where ask.hand == .both || TeachMaker.select(hand) == ask.hand {
                guard plan.plays(TeachMaker.select(hand), bar) else { continue }
                let s = LeadSpot(bar, hand)
                let mark = state[plan.taught(s)]
                // The faster try has the help of the turn before it.
                out[s] = ask.dots ? .all : ask.kind == .stayed ? .music : ask.kind == .faster ? mark.shown : mark.help(for: ask)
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
        case .once: return one(ask.mode == .wait ? 50 : slower)
        case .beat: return state.ahead.dropFirst().first.map { $0.kind == .beat && $0.bars == ask.bars } ?? false ? one(ask.percent) : []
        case .spot, .left:
            guard state.rights == 0 else { return [] }
            if isLastTry { return one(ask.mode == .wait ? 35 : max(30, ask.percent - 2 * LeadSession.slowerBy)) }
            return one(ask.mode == .wait ? 50 : slower)
        case .hand, .oneBar: return one(ask.mode == .wait ? 50 : slower)
        case .noBeat: return one(50)
        case .faster, .slower, .join, .steady, .tap: return one(ask.percent)
        case .lessHand, .half: return one(ask.mode == .wait ? 70 : ask.percent)
        case .free: return state.unchecked.contains(lesson.id) ? one(70) : []
        case .again, .around, .stayed, .chord: return []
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
            if t.ask.kind == .free { return afterFree() }
            state.ahead.removeFirst(); state.before = nil
            why = ""
            follows = t.ask.kind == .tap ? (state.ahead.first?.kind == .steady ? "Now the keys too, slower." : "Now all of it again.") : t.ask.kind == .chord ? "Now the same keys as they are written." : ""
            goOn()
        case .end(let e):
            if e.reason == .long { state.seconds = 0; why = ""; if let a = state.ahead.first { show(a) } else if let item { enter(item) } else { advance(from: nil) } }
            else if let next = e.next { open(next) }
        }
    }

    private mutating func afterFree() {
        why = ""
        if state.isLookingBack { state.isLookingBack = false; return endLesson() }
        advance(from: state.item)
    }

    /// Another lesson in the same sitting.
    public mutating func open(_ next: LeadLesson) {
        lesson = next
        let seconds = state.seconds
        begin(isNewDay: false)
        state.seconds = seconds > LeadSession.longSeconds ? 0 : seconds
    }

    /// Any part of the lesson, in any order: what was at work is over, and the lesson goes on from there.
    public mutating func go(to id: String) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        state.ahead = []; clearTurn()
        state.failing = nil; state.held = []; state.isLookingBack = false
        state.item = id; why = ""; follows = ""; afterAllWords = ""
        enter(item)
    }

    /// On past what is asked now. In a spot, past all of the spot.
    public mutating func skip() {
        note(.skipped)
        switch now {
        case .card(let i, _), .find(let i, _), .memory(let i, _): why = ""; advance(from: i.id)
        case .turn(let t) where t.ask.isOnlyATry: leaveOutFaster(why: "")
        case .turn(let t):
            why = ""
            // What the learner passes over is not held against them.
            state.failing = nil
            if t.ask.kind == .beat { state.ahead.removeAll { $0.kind == .beat && $0.bars == t.ask.bars } }
            else if let p = t.ask.place { state.ahead.removeAll { $0.place == p } } else if !state.ahead.isEmpty { state.ahead.removeFirst() }
            state.rights = 0; isLastTry = false
            if t.ask.kind == .free { return afterFree() }
            goOn()
        case .end: break
        }
    }

    /// "I know these bars": the lesson is left for the next one, and called skipped, never done.
    public mutating func skipLesson() {
        note(.skipped)
        if !state.isDone(lesson, in: plan, settled: settled) { state.skipped.insert(lesson.id) }
        state.item = nil; state.ahead = []; clearTurn(); state.smooth = 0; state.failing = nil
        if isBackOnly { return end(.back) }
        if let next = state.next(in: plan, settled: settled, today: today) { open(next) } else { endLesson() }
    }

    /// The same turn with a slower beat first; where the music waits, the app's turn once more, slower.
    public mutating func slower() {
        guard case .turn(var t) = now else { return }
        // Slower than the faster try is its usual speed, which comes next anyway.
        if t.ask.isOnlyATry { return leaveOutFaster(why: "") }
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
        played(LeadResult(report, turn.ask, timeline: timeline, score: plan.score), seconds: seconds, ticked: ticked)
    }

    mutating func played(_ r: LeadResult, seconds: Double, ticked: Set<String>) {
        guard case .turn(let turn) = now, turn.ask.isGraded, state.ahead.first != nil else { return }
        let ask = turn.ask
        note(.played, r)
        state.seconds = (state.seconds + seconds).rounded()
        done = ticked; settled = plan.needs.settled(ticked)
        // Stopped, cut off or gone back: the same turn waits. It counts for nothing.
        guard r.counts else { why = "That time does not count. The same again, when you are ready."; return show(ask) }
        if ask.isOnlyATry { return afterFaster(ask, r) }
        guard r.isGraded else {
            state.ahead.removeFirst()
            guard !lesson.isWhole, !state.isLookingBack else { why = "The app cannot check these notes, so on we go."; return goOn() }
            // Said once: the rest of the line is heard, and played without the app's ear.
            why = "The app cannot check these notes."
            state.unchecked.insert(lesson.id); state.ahead = []
            return goOn()
        }
        remember(turn, r)
        let isWhole = [.route, .again, .stayed].contains(ask.kind) || ask.kind == .beat && !state.ahead.dropFirst().contains { $0.kind == .beat && $0.bars == ask.bars }
        if r.passed { state.held.removeAll(where: ask.covers); if state.failing.map(ask.covers) == true { state.failing = nil } }
        else if isWhole { state.failing = ask }
        if !r.isRight, !state.isLookingBack { state.hadSlip = true }
        state.running = state.before.map { $0.isSame(as: ask) } == true ? state.running + 1 : 1
        state.before = ask
        afterAll(ask, r)
        switch ask.kind {
        case .spot, .left: afterSpot(ask, r)
        case .around: afterAround(ask, r)
        case .once: afterOnce(ask, r)
        case .beat: afterLineBeat(ask, r)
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
        state.left.contains { $0.day == today && !$0.isBeat && $0.bars.contains(bar) && ($0.ask.hand == hand || $0.ask.hand == .both || hand == .both) }
    }

    /// A bar that was to wait, right in a longer turn after all: it need not wait.
    private mutating func afterAll(_ ask: LeadAsk, _ r: LeadResult) {
        afterAllWords = ""
        guard ask.place == nil, ask.isGraded, r.passed || !r.isOffBeat else { return }
        let come = state.left.filter { l in
            l.day == today && ask.bars.lowerBound <= l.bars.lowerBound && ask.bars.upperBound >= l.bars.upperBound && (l.isBeat || ask.bars != l.bars)
                && (ask.hand == l.ask.hand || ask.hand == .both) && (ask.mode == .rhythm && ask.percent >= l.ask.percent || l.ask.mode == .wait) && (!l.isBeat || r.isRight)
                && l.bars.allSatisfy { r.slips[$0] == nil }
        }
        guard !come.isEmpty else { return }
        state.left.removeAll(where: come.contains)
        for l in come { for k in LeadSession.keys(l.bars, isBeat: l.isBeat) { state.opened[k] = nil } }
        // Not of a bar that still waits for the other hand. A line's beat says enough by itself.
        let b = Set(come.filter { !$0.isBeat }.flatMap { Array($0.bars) }).filter { bar in !state.left.contains { $0.day == today && $0.bars.contains(bar) } }.sorted()
        guard !b.isEmpty else { return }
        afterAllWords = "\(words.capital(words.bars(b))) came without a slip after all."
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
        // The first try of all, not of today.
        let isOpened = state.isRepeat || state.passed.contains(lesson.id)
        let isFirst = ask.kind == .route && state.begun != state.item
        // Said only when it is known: a line played once more before a join, or a lesson come back to, was tried before.
        let isFirstOfAll = isFirst && !isOpened && item?.kind != .line && state.isFirstTry(ask)
        if isRoute { state.begun = state.item; state.note(tried: ask) }
        if isRoute { state.tries += 1 }
        if r.isRight {
            state.ahead.removeFirst()
            switch ask.kind {
            case .route, .again:
                if isFirstOfAll, let item { state.clean.append(item.id) }
                why = words.praise(ask, firstTime: isFirst, again: !isFirstOfAll, state.right.count)
                // Just played, so nothing more to see there.
                if state.isLookingBack { state.ahead.removeAll { $0.kind == .stayed && $0.bars == ask.bars } }
                isThrough()
            case .stayed: why = "\(words.capital(words.bars(ask.bars))) stayed."
            case .lessHand: why = "No slips."; follows = state.ahead.first.map { "Now \(LeadWords.hand($0.hand))\($0.kind == .lessHand ? "" : " again")." } ?? ""
            case .half: why = "No slips."; follows = state.ahead.first.map { "Now \($0.kind == .half ? words.bars($0.bars) : "all of it again")." } ?? ""
            case .steady, .join: why = "No slips, and on the beat."; follows = state.ahead.first.map { "Now at \($0.percent == 100 ? "full" : "\($0.percent)%") speed again." } ?? ""
            default: why = "No slips."
            }
            return goOn()
        }
        if r.isOffBeat { return afterBeat(ask, r, isRoute: isRoute) }

        var found = places(r, in: ask)
        let wholeAgain = isRoute && !r.passed
        state.ahead.removeFirst()
        guard !found.isEmpty else {
            // Only in bars that wait for tomorrow anyway, or in no bar at all.
            if r.unplaced > 0, r.slips.isEmpty, wholeAgain, state.tries < 3 { why = "There was a slip. Once more."; state.ahead.insert(again(ask), at: 0); return goOn() }
            let there = r.slips.keys.sorted()
            why = r.passed ? "The rest went well, so on we go." : opensAgain(there) ? "On we go: \(words.bars(there)) can wait for tomorrow." : "That is enough of \(words.bars(there)) for today."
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
            why = "That is enough of \(words.place(ask.bars)) for today." + (opensAgain(worst) ? " \(words.capital(words.bars(worst))) can wait for tomorrow." : "")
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
                why = !wholeAgain ? "That is enough of \(words.bars(b)) for now." : opensAgain(b) ? "\(words.capital(words.bars(b))) can wait for tomorrow." : "That is enough of \(words.bars(b)) for today."
                clearTurn()
                return goOn()
            }
            // Said, or "The rest went well" would hide it later.
            let b = worn.flatMap { Array($0.bars) }
            if wholeAgain { waiting = opensAgain(b) ? "\(words.capital(words.bars(b))) can wait for tomorrow. " : "That is enough of \(words.bars(b)) for today. " }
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
            asks += spot(p.bars, of: ask, alone: !wholeAgain, passed: r.passed)
        }
        if wholeAgain, asks.last.map({ $0.kind == .spot && $0.bars == ask.bars }) != true { asks.append(self.again(ask)) }
        why = words.slips(found.map(\.bars), count: count, of: all, again: again, isAll: isAll)
        if count == 1, isAll, let key = found[0].bars.compactMap({ r.wrongKeys[$0] }).first { why = "You played \(key.played) where \(key.due) was due, so just \(words.bars(found[0].bars))." }
        if let first = asks.first, first.kind != .spot, first.kind != .once { why = easier(first, found[0].bars) }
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
    private mutating func spot(_ p: ClosedRange<Int>, of ask: LeadAsk, alone: Bool, passed: Bool) -> [LeadAsk] {
        // The first slip there, in a turn that passed: a look at the bar, once, and on.
        if alone, passed, slips(p) == 1, goes(p) == 0 { return [LeadAsk(.once, p, ask.hand, ask.mode, ask.percent, place: p)] }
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

    /// The first slip at a place: without one it is over; with one it is a spot like any other.
    private mutating func afterOnce(_ ask: LeadAsk, _ r: LeadResult) {
        let p = ask.spot ?? ask.bars
        change(p) { $0.goes += 1 }
        state.ahead.removeFirst()
        guard !r.isRight else { why = "No slips."; sayWhatFollows(p); return goOn() }
        slipped(p, r); state.rights = 0
        why = r.isOffBeat ? "Every note was there, but not yet on the beat." : anotherSlip(p, r)
        var spot = ask; spot.kind = .spot
        state.ahead.insert(spot, at: 0)
        goOn()
    }
    private func anotherSlip(_ p: ClosedRange<Int>, _ r: LeadResult) -> String {
        let b = p.filter { r.slips[$0] != nil }
        return "Another slip in \(words.bars(b.isEmpty ? Array(p) : b)). Once more, slowly."
    }

    /// A line whose beat was left: once slower, once at its own speed, then on, whatever came of it.
    private mutating func afterLineBeat(_ ask: LeadAsk, _ r: LeadResult) {
        state.ahead.removeFirst()
        why = r.isRight ? "No slips, and on the beat." : r.passed ? "On the beat this time." : r.isOffBeat ? "Every note was there, but not yet on the beat." : "Not without slips yet."
        if let next = state.ahead.first, next.kind == .beat, next.bars == ask.bars {
            follows = "Now at \(next.percent == 100 ? "full" : "\(next.percent)%") speed."
            return goOn()
        }
        if r.passed { cameBack(ask.bars, ask.hand, isBeat: true) }
        else {
            leave(ask.bars, ask, isBeat: true)
            why += opensAgain(ask.bars, isBeat: true) ? " The beat can wait for tomorrow." : " That is enough of the beat for today."
        }
        goOn()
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
                if ask.kind == .left { cameBack(p, ask.hand, isBeat: false) }
                why = twice ? LeadSession.twice : "No slips."
                if twice, let f = faster(ask, p) {
                    state.hadFaster = true
                    why += " Now once faster, just to feel it. A slip here does not count."
                    state.ahead.insert(f, at: 0)
                    return goOn()
                }
                sayWhatFollows(p)
                return goOn()
            }
            why = "That's it. One more makes two in a row."
            return show(ask)
        }
        state.rights = 0
        slipped(p, r)
        why = r.isOffBeat ? "Every note was there, but not yet on the beat." : anotherSlip(p, r)
        stuck(ask, p, isBeat: r.isOffBeat)
    }

    private static let twice = "Twice in a row without a slip."

    /// The bar once at a faster beat, when it has just come twice in a row and will come again at its usual speed. Once in a
    /// lesson, and only where the slow tries went well: nothing easier was needed, and it is no bar from last time.
    private func faster(_ ask: LeadAsk, _ p: ClosedRange<Int>) -> LeadAsk? {
        guard !state.hadFaster, ask.kind == .spot, ask.mode == .rhythm, let percent = LeadSession.fasterFrom[ask.percent], p.count <= 2, slips(p) < 3, state.eased.isDisjoint(with: p),
              !state.isLookingBack, goes(p) < LeadSession.mostGoes - 2, state.seconds <= LeadSession.longSeconds,
              // It ends on the calm version: what comes next has all of these bars, with this hand and at this speed.
              let next = state.ahead.first, next.kind == .around || next.kind == .again, next.covers(ask), next.percent == ask.percent, !state.held.contains(where: next.isPast) else { return nil }
        var f = LeadAsk(.faster, p, ask.hand, .rhythm, percent, place: p)
        f.dots = ask.dots
        return f
    }

    /// Whatever came of it, it was only a try: no slip, no tick, nothing for tomorrow, and the keys show what they showed.
    private mutating func afterFaster(_ ask: LeadAsk, _ r: LeadResult) {
        change(ask.bars) { $0.goes += 1; $0.faster = ($0.faster ?? 0) + 1 }
        // Nothing is called a first try after it that it already had.
        state.note(tried: ask)
        state.ahead.removeFirst()
        why = r.isRight ? "No slips, and faster." : r.isOffBeat ? "Every note was there." : "That was only a try."
        follows = state.ahead.first.map { "Now at \($0.percent == 100 ? "full" : "\($0.percent)%") speed again." } ?? ""
        goOn()
    }

    /// Straight on to the same bars at their usual speed: the learner passes over the try, or today has no time for it.
    mutating func leaveOutFaster(why said: String? = nil) {
        guard case .turn(let t) = now, t.ask.isOnlyATry, state.ahead.first?.isOnlyATry == true else { return }
        state.ahead.removeFirst()
        why = said ?? LeadSession.twice; follows = ""
        goOn()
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
            why = "Hear it much slower, then one more try."
            return show(ask)
        }
        isLastTry = false
        leave(p, ask, isBeat: isBeat)
        let it = words.isOne(Array(p))
        why = opensAgain(p) ? "\(words.capital(words.bars(p))) can wait for tomorrow. Next time begins with \(it ? "it" : "them")."
            : ask.kind == .left ? "That is enough of \(words.bars(p)) by \(it ? "itself. From now on it comes" : "themselves. From now on they come") with the bars around \(it ? "it" : "them")."
            : "That is enough of \(words.bars(p)) for today."
        goOn()
    }

    private mutating func afterAround(_ ask: LeadAsk, _ r: LeadResult) {
        let p = ask.spot ?? ask.bars
        change(p) { $0.goes += 1 }
        let isHere = !r.isRight && !r.isOffBeat && places(r, in: ask).contains { $0.bars.overlaps(p) }
        state.ahead.removeFirst()
        if r.isRight || !isHere || goes(p) >= LeadSession.mostGoes {
            why = r.isRight ? "No slips." : isHere ? "That is enough of \(words.bars(p)) for now." : r.isOffBeat ? "Every note was there." : "\(words.capital(words.bars(p))) had no slips."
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
        guard let back = state.ahead.first, back.kind == .spot || back.kind == .left else { why = r.isRight ? "No slips." : ""; return goOn() }
        if !r.isRight {
            if !r.isOffBeat { slipped(p, r) }
            if goes(p) >= LeadSession.mostGoes { return stuck(back, p, isBeat: r.isOffBeat) }
            if let e = nextEasier(back) { why = "Not there yet, so " + easierWords(e, p); state.ahead.insert(e, at: 0); return show(e) }
        }
        let how = ask.kind == .hand ? "with both hands" : ask.kind == .oneBar ? "together" : back.mode == .rhythm ? "at \(back.percent == 100 ? "full" : "\(back.percent)%") speed" : "as it is"
        why = r.isRight ? "No slips." : ""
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
        if let out { change(p) { $0.tried.append(out.kind) }; state.eased.formUnion(p) }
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
            why = "Every note was there."
            // Slower did not bring the beat: faster will not either.
            if ask.kind == .steady, state.didBeat, state.ahead.first?.kind == .again, let bar = r.beat?.measureIndex { state.ahead.removeFirst(); leaveBeat(bar, ask, percent: item?.percent ?? ask.percent) }
            else { sayWhatFollows(ask.bars) }
            return goOn()
        }
        let bar = r.beat?.measureIndex ?? ask.first
        // Its beat waits for tomorrow anyway.
        if state.left.contains(where: { $0.isBeat && $0.day == today && $0.bars.overlaps(ask.bars) }) {
            why = "Every note was there, so on we go."; clearTurn()
            return goOn()
        }
        guard !state.didBeat, state.tries < 3 else {
            leaveBeat(bar, ask, percent: ask.percent)
            return goOn()
        }
        state.didBeat = true
        let slower = max(LeadSession.slowest, ask.percent - LeadSession.slowerBy)
        if let b = r.beat, b.kind == .lateAfterMove, b.tapFirst != b.tapLast, b.tapFirst...b.tapLast != ask.bars {
            why = "Every note was there, but the first note of \(words.bars(bar...bar)) came late. So just the way into it."
            return put([LeadAsk(.join, b.tapFirst...b.tapLast, ask.hand, .rhythm, slower), again(ask)] + state.ahead)
        }
        why = "Every note was there, but not yet on the beat. First the rhythm alone."
        let tap = r.beat.map { max($0.tapFirst, ask.first)...max(max($0.tapFirst, ask.first), min($0.tapLast, ask.last)) } ?? ask.bars
        put([LeadAsk(.tap, tap, ask.hand, .rhythm, slower)] + (ask.bars.count <= LeadSession.longTurn + 1 ? [LeadAsk(.steady, ask.bars, ask.hand, .rhythm, slower)] : []) + [again(ask)] + state.ahead)
    }

    // MARK: Tomorrow

    /// The line waits for its beat: the turn's own bars, or in a long stretch the line that bar is in.
    private mutating func leaveBeat(_ bar: Int, _ ask: LeadAsk, percent: Int) {
        let line = ask.bars.count <= LeadSession.longTurn + 1 ? ask.bars : (plan.lines.first { $0.contains(bar) } ?? bar...bar).clamped(to: ask.bars)
        leave(line, LeadAsk(.beat, line, ask.hand, .rhythm, percent), isBeat: true)
        why = "Every note was there. " + (opensAgain(line, isBeat: true) ? "The beat can wait for tomorrow." : "That is enough of the beat for today.")
        clearTurn()
    }

    /// "4" for a bar; "4b" for the beat of the line that begins there.
    static func keys(_ p: ClosedRange<Int>, isBeat: Bool) -> [String] { isBeat ? ["\(p.lowerBound)b"] : p.map { "\($0)" } }
    /// Whether tomorrow would begin with it: a promise is kept, or not made.
    private func opensAgain(_ p: ClosedRange<Int>, isBeat: Bool = false) -> Bool { LeadSession.keys(p, isBeat: isBeat).allSatisfy { (state.opened[$0] ?? 0) < LeadSession.mostOpened } }
    /// Bars that wait: those that will open a day.
    private func opensAgain(_ b: [Int]) -> Bool {
        let there = state.left.filter { l in !l.isBeat && l.day == today && b.contains(where: l.bars.contains) }
        return !there.isEmpty && !there.contains(where: \.isOver)
    }

    /// The bar waits for another day, and what belonged to it goes.
    private mutating func leave(_ p: ClosedRange<Int>, _ ask: LeadAsk, isBeat: Bool) {
        // Left for one hand and then for the other: tomorrow it is one thing, with both.
        let other = !isBeat && state.left.contains { !$0.isBeat && $0.day == today && $0.bars == p && $0.ask.hand != ask.hand }
        var a = LeadAsk(isBeat ? .beat : .left, p, other ? .both : ask.hand, ask.mode, ask.percent, place: isBeat ? nil : p)
        // What it was left from keeps its lesson.
        let old = state.left.first { $0.isBeat == isBeat && $0.bars.overlaps(p) && $0.ask.hand == ask.hand }
        a.dots = false
        state.left.removeAll { $0.isBeat == isBeat && ($0.bars.overlaps(p) && $0.ask.hand == ask.hand || other && $0.bars == p) }
        state.left.append(LeadProgress.Left(ask: a, lesson: old?.lesson ?? lesson.id, day: today, isBeat: isBeat, isOver: !opensAgain(p, isBeat: isBeat)))
        state.rights = 0
        if isBeat { return }
        state.ahead.removeAll { $0.spot.map { $0.overlaps(p) } ?? false }
        // The other hand starts afresh there.
        change(p) { $0.slips = 0; $0.tried = []; $0.rightHand = 0; $0.leftHand = 0 }
    }

    /// A bar left before is right today: the steps it kept open come back.
    private mutating func cameBack(_ p: ClosedRange<Int>, _ hand: HandSelection, isBeat: Bool) {
        for k in LeadSession.keys(p, isBeat: isBeat) { state.opened[k] = nil }
        guard let i = state.left.firstIndex(where: { $0.isBeat == isBeat && $0.bars == p && $0.ask.hand == hand }) else { return }
        let from = plan.lesson(id: state.left[i].lesson)
        state.left.remove(at: i)
        guard let from, !from.isWhole, !isBackOnly else { return }
        // In the lesson at work only what lies behind: the rest comes by itself.
        let upTo = from.id == lesson.id ? from.items.firstIndex { $0.id == state.item } ?? 0 : from.items.count
        let open = from.items[..<upTo].filter { $0.kind == .play && $0.bars.overlaps(p) && $0.songStep.map { !settled.contains($0) } ?? false }
        state.ahead.insert(contentsOf: open.suffix(3).map { LeadAsk(.again, $0.bars, $0.hand, $0.mode, $0.percent) }, at: 0)
    }

    // MARK: The end

    private mutating func endLesson() {
        let isDone = state.isDone(lesson, in: plan, settled: settled)
        if state.hadSlip || !isDone { state.smooth = 0 }
        else if !state.isRepeat, !state.passed.contains(lesson.id), !state.right.isEmpty, lesson.canStartTogether { state.smooth += 1 }
        if isDone { state.passed.remove(lesson.id) } else if !state.skipped.contains(lesson.id) { state.passed.insert(lesson.id) }
        state.item = nil; state.ahead = []; clearTurn()
        end(.lesson)
    }

    private mutating func end(_ reason: LeadEnd.Reason) {
        let isDone = state.isDone(lesson, in: plan, settled: settled)
        let next = reason == .back ? nil : reason == .lesson ? state.next(in: plan, settled: settled, today: today) : lesson
        let lines = endLines(reason, isDone: isDone)
        // The card says it already.
        if why.hasPrefix("First try"), lines.contains(where: { $0.contains("first try") }) { why = "" }
        if lines.contains(where: LeadWords.isWaiting) {
            why = why.components(separatedBy: ". ").filter { !LeadWords.isWaiting($0) }.joined(separator: ". ")
            if !why.isEmpty, !why.hasSuffix(".") { why += "." }
        }
        why = why.replacingOccurrences(of: ", so on we go.", with: ".")
        if lines.contains(where: { $0.contains("not checked") }) { why = "" }
        let isOther = next?.id != lesson.id || reason != .lesson
        now = .end(LeadEnd(reason: reason, lesson: lesson, isDone: isDone, isAll: plan.lessons.allSatisfy { state.isDone($0, in: plan, settled: settled) }, why: why, lines: Array(lines.prefix(why.isEmpty ? 3 : 2)), next: isOther ? next : nil,
                           nextLine: isOther ? next.map { state.about($0, in: plan, settled: settled) } ?? "" : "", rest: needsRest ? TimeAtPiano.restLine : nil))
        why = ""
    }

    /// True sentences, the most telling first: at most three are shown.
    private func endLines(_ reason: LeadEnd.Reason, isDone: Bool) -> [String] {
        var out: [String] = []
        // The hardest thing that went well.
        let had = reason == .back ? [] : items.filter { state.right.contains($0.id) && $0.isPlayed }
        if let best = had.last(where: { $0.hand == .both && $0.mode == .rhythm }) ?? had.last(where: { $0.hand == .both }) ?? had.last {
            // The whole song once more for the music is the same turn again: its first try counts.
            let clean = items.contains { state.clean.contains($0.id) && $0.ask.isSame(as: best.ask) } && !state.left.contains { $0.day == today && $0.bars.overlaps(best.bars) }
            let what = best.mode == .rhythm ? "in time at \(best.percent == 100 ? "full" : "\(best.percent)%") speed" : "at your own speed"
            out.append("\(words.capital(words.place(best.bars))): \(plan.hasOneHand ? "" : best.hand == .both ? "both hands, " : TeachWords.handName(best.hand == .left ? .left : .right) + ", ")\(what)\(clean ? ", at the first try" : "").")
        }
        else if reason == .lesson, state.unchecked.contains(lesson.id) { out.append("\(words.capital(words.place(lesson.bars))): played, not checked.") }
        // One line about waiting: only what tomorrow does begin with.
        let left = state.left.filter { !$0.isOver }.sorted { $0.day < $1.day }.prefix(LeadSession.mostLookedBack)
        let keys = Set(left.filter { !$0.isBeat }.flatMap { Array($0.bars) }).sorted(), beats = Set(left.filter(\.isBeat).flatMap { Array($0.bars) }).sorted()
        let bars = keys.filter { !plan.score.measures[$0].isPickup }.count
        var waits = ""
        if !keys.isEmpty { waits = bars > 3 ? "\(words.capital(TeachWords.number(bars))) bars" : words.capital(words.bars(keys)) }
        if !beats.isEmpty { waits += keys.isEmpty ? "The beat of \(words.bars(beats))" : ", and the beat of \(words.bars(beats)),"  }
        if !waits.isEmpty { out.append("\(waits) \((keys.isEmpty ? true : words.isOne(keys) && bars <= 3) && (keys.isEmpty || beats.isEmpty) ? "waits" : "wait") for tomorrow.") }
        if reason == .long { out.append("About fifteen minutes of playing: a good place to stop. The lesson keeps its place.") }
        let hard = state.places.filter { $0.value.isRight }.compactMap { k, v in Int(k).map { ($0, v) } }.max { ($0.1.tries, -$0.0) < ($1.1.tries, -$1.0) }
        if let hard, hard.1.tries > 2 { out.append("\(words.capital(words.bars([hard.0]))) took \(TeachWords.number(hard.1.tries)) tries, and then came twice in a row without a slip.") }
        if out.isEmpty { if reason == .back { out.append("Nothing waits any more.") } else if !isDone { out.append("This lesson goes on next time.") } }
        return out
    }

    private mutating func note(_ did: LeadEntry.Did, _ r: LeadResult? = nil) {
        log.append(LeadEntry(now: now, lesson: lesson.number, item: item?.id, did: did, result: r, places: state.places.reduce(into: [:]) { $0[Int($1.key) ?? -1] = $1.value.slips }))
    }
}
