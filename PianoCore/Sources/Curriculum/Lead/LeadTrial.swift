import Foundation
import MusicModel
import PracticeEngine

// Made-up learners play the lessons through the real grader (docs/THE-APP-LEADS.md, "How it is checked"): used by the
// tests and by `pianotool lead`, never by the app.

public struct LeadLearner: Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case right, oneBar, weakLeft, uneven, late, lot, worse
        public var words: String {
            switch self {
            case .right: return "always right"
            case .oneBar: return "always wrong in one bar"
            case .weakLeft: return "a weak left hand that gets better"
            case .uneven: return "right keys, uneven beat"
            case .late: return "late after a move"
            case .lot: return "slips by lot"
            case .worse: return "worse and worse as it goes"
            }
        }
    }
    public let kind: Kind
    /// The bar that never goes right for `oneBar`.
    let bar: Int
    private var seed: UInt64
    /// Times through each bar with each hand; in time.
    private var had: [LeadSpot: Int] = [:], timed: [Int: Int] = [:]

    init(_ kind: Kind, plan: LeadPlan, seed: UInt64 = 7) {
        self.kind = kind; self.seed = seed
        let playing = (0..<plan.score.measures.count).filter { plan.plays(.both, $0) }
        bar = playing.count > 3 ? playing[3] : playing.last ?? 0
    }

    private mutating func chance() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 33) / Double(1 << 31)
    }

    /// One time through, as the keys send it. `seconds`: played so far today.
    mutating func play(_ ask: LeadAsk, _ timeline: PassageTimeline, seconds: Double) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        func press(_ midi: Int, _ at: Int64) { out.append(PerformanceEvent(seq: Int64(out.count + 1), type: .noteOn, pitch: midi, velocity: 70, timeUs: at)) }
        let own = timeline.attacks(for: ask.hand).filter { !$0.unscored }.strikes
        let all = Set(timeline.attacks.map(\.midi))
        var groups: [[ExpectedAttack]] = []
        for a in own { if groups.last?.first?.timeUs == a.timeUs { groups[groups.count - 1].append(a) } else { groups.append([a]) } }
        var begun: Set<Int> = [], opened: Set<Int> = []
        var side: Int64 = 1
        for g in groups {
            let bar = g[0].measureIndex
            let isFirst = begun.insert(bar).inserted
            var weak: ExpectedAttack?
            switch kind {
            case .right, .uneven, .late: break
            case .oneBar: if bar == self.bar, isFirst { weak = g[0] }
            case .weakLeft:
                if let l = g.first(where: { $0.hand == .left }), chance() < 0.3 * pow(0.7, Double(had[LeadSpot(bar, .left)] ?? 0)) { weak = l }
            case .lot: if chance() < 0.04 { weak = g[Int(chance() * Double(g.count)) % g.count] }
            case .worse: if chance() < 0.004 + seconds / 900 * 0.12 { weak = g[0] }
            }
            var off: Int64 = 0
            if ask.mode == .rhythm {
                if kind == .uneven { off = Int64(max(0, (ask.percent < 55 ? 60 : 115) - 6 * (timed[bar] ?? 0))) * 1000 * side; side = -side }
                if kind == .late, isFirst, opened.count % 2 == 1, (timed[bar] ?? 0) < 2 { off = 140_000 }
            }
            opened.insert(bar)
            // A key nobody plays here, next to the right one.
            let stray = weak.flatMap { w in [1, -1, 2, -2, 3, -3, 4, -4, 6, -6].map { w.midi + $0 }.first { !all.contains($0) } } ?? 21
            if ask.mode == .wait {
                if weak != nil { press(stray, g[0].timeUs) }
                for a in g { press(a.midi, g[0].timeUs + 1000) }
            } else {
                for a in g { press(a.id == weak?.id ? stray : a.midi, max(0, a.timeUs + off)) }
            }
        }
        for bar in begun { timed[bar, default: 0] += ask.mode == .rhythm ? 1 : 0; for h in [Hand.left, .right] where ask.hand == .both || TeachMaker.select(h) == ask.hand { had[LeadSpot(bar, h), default: 0] += 1 } }
        return out
    }
}

/// Lessons from the first day on, played by a made-up learner.
public struct LeadTrial {
    public struct Day {
        public var name: String
        public var entries: [LeadEntry] = []
        public var ticks: [Int: String] = [:]
        public var seconds = 0.0
        /// How long the day looked back before the lesson.
        public var lookBack = 0.0
        public var before: LeadProgress
    }
    public private(set) var days: [Day] = []
    public private(set) var done: Set<String> = []
    public private(set) var progress = LeadProgress()
    public private(set) var faults: [String] = []
    /// Times through that were graded, and those the same learner needs for every step of the list once.
    public private(set) var goes = 0
    public let listed: Int
    public let plan: LeadPlan
    /// Turns that asked more after one that did not go that day, and those of them that passed: none, by the rule.
    public private(set) var harder = 0, harderPassed = 0
    /// Faster tries that came.
    public private(set) var faster = 0
    /// Lessons gone through at least once.
    public private(set) var ended = 0

    /// `mostDays`: enough for every lesson once, and a second round for what was left.
    public init(_ song: SongEntry, plan: LeadPlan, _ kind: LeadLearner.Kind, mostDays: Int = 200, lessonsADay: Int = 2, seed: UInt64 = 7) {
        self.plan = plan
        listed = song.steps.reduce(0) { $0 + ($1.kind == .listen ? 0 : ($1.segments?.count).map { $0 * 2 } ?? 1) }
        var learner = LeadLearner(kind, plan: plan, seed: seed), teachDone: Set<String> = []
        var lines: [LeadAsk: PassageTimeline] = [:]
        // Days running that brought nothing new.
        var last: Set<String> = [], idle = 0
        for n in 0..<mostDays {
            var clock = Double(n) * 86_400, atPiano = TimeAtPiano()
            let today = "day \(n + 1)"
            guard var s = LeadSession(plan: plan, progress: progress, done: done, teachDone: teachDone, today: today) else { break }
            // All done; or every lesson has been gone through, and a round of those left (three days at least) brought nothing new.
            let settled = plan.needs.settled(done)
            // With every lesson done it goes on for what still waits, as the button does.
            let isThrough = plan.lessons.allSatisfy { progress.isDone($0, in: plan, settled: settled) || progress.passed.contains($0.id) }
            idle = isThrough && last == done ? idle + 1 : 0
            if idle >= LeadTrial.mostIdle + plan.lessons.filter({ !progress.isDone($0, in: plan, settled: settled) }).count / 2 { break }
            last = done
            var day = Day(name: today, before: progress), lessons = 0, steps = 0
            var saved = s.state
            playing: while true {
                steps += 1
                if steps > 400 { faults.append("\(today): does not come to an end"); break }
                switch s.now {
                case .card, .find, .memory: s.went(seconds: 25)
                case .turn(let t):
                    var key = t.ask; key.kind = .route; key.place = nil; key.dots = false
                    let line = lines[key] ?? song.score.timeline(passage: song.score.passage(measures: t.ask.first, t.ask.last), tempoPercent: t.ask.percent)
                    lines[key] = line
                    let length = Double(line.totalUs) / 1_000_000
                    let took = 3 + (t.ask.mode == .wait ? length * 1.6 : length + 3) + t.demos.reduce(0) { $0 + plan.seconds($1.bars) * 100 / Double($1.percent) }
                    guard t.ask.isGraded else { s.went(seconds: took); continue }
                    let events = learner.play(t.ask, line, seconds: s.state.seconds)
                    let report = LeadTrial.grade(t.ask, line, events)
                    goes += 1
                    if t.ask.isOnlyATry, t.step != nil { faults.append("\(today): the faster try has a step") }
                    let was = s.state
                    // The tick the app gives: the step's own task, passed.
                    let spec = AttemptSpec(songId: song.id, firstMeasure: t.ask.first, lastMeasure: t.ask.last, hand: t.ask.hand, mode: t.ask.mode, tempoPercent: t.ask.percent, helpLevel: "", noteNamesShown: t.showsNames)
                    if let id = t.step {
                        if let step = song.steps.first(where: { $0.id == id }), TaskAssignment(songId: song.id, step: step).isSatisfied(by: spec) {
                            if report.result == .pass { if done.insert(id).inserted { day.ticks[s.log.count] = id } }
                        } else { faults.append("\(today): \(id) is not what was asked") }
                    }
                    if s.state.isLookingBack {
                        if s.state.seconds > 180 { faults.append("\(today): still looking back after three minutes (\(t.line))") }
                        day.lookBack = s.state.seconds + took
                    }
                    clock += took + LeadTrial.between
                    atPiano.played(at: Date(timeIntervalSince1970: clock))
                    s.needsRest = atPiano.needsRest(at: Date(timeIntervalSince1970: clock))
                    s.played(report, timeline: line, seconds: took, ticked: done)
                    if t.ask.isOnlyATry { faults += LeadTrial.kept(was, s.state, t.ask).map { "\(today): \($0) (\(t.line))" } }
                case .end(let e):
                    lessons += e.reason == .lesson ? 1 : 0
                    if e.reason == .long || lessons >= lessonsADay || e.next == nil || s.state.seconds > 600 { break playing }
                    ended += 1
                    s.went()
                }
                // Left and opened again now and then: it goes on at the same turn.
                if steps % 7 == 3, case .turn(let t) = s.now {
                    let kept = (try? JSONDecoder().decode(LeadProgress.self, from: JSONEncoder().encode(s.state))) ?? LeadProgress()
                    if kept != s.state { faults.append("\(today): what is saved is not what is read") }
                    if let again = LeadSession(plan: plan, lesson: s.isBackOnly ? nil : s.lesson.id, progress: kept, done: done, teachDone: s.teachDone, today: today) {
                        if case .turn(let u) = again.now, u.ask.isSame(as: t.ask), u.ask.kind == t.ask.kind {} else { faults.append("\(today): opened again it is not at the same turn (\(t.line))") }
                    }
                }
                saved = s.state
            }
            _ = saved
            s.stop()
            day.entries = s.log; day.seconds = s.log.isEmpty ? 0 : s.state.seconds
            progress = s.state; teachDone = s.teachDone
            days.append(day)
        }
        // The day after the last one: what was promised comes.
        let waits = progress.left.filter { !$0.isOver }
        if !waits.isEmpty {
            let next = LeadSession(plan: plan, progress: progress, done: done, teachDone: teachDone, today: "the day after")
            if case .turn(let t)? = next?.now, waits.contains(where: { $0.bars == t.ask.bars }) {} else { faults.append("the day after the last does not begin with what waits") }
        }
        check(song)
        faults += LeadCheck(plan).faults(days.map(\.entries))
    }

    static let mostIdle = 3
    /// Seconds to read a line and find the keys, on top of the playing.
    static let between = 4.0

    /// What a faster try changed that it must not: all but its go, the minutes, what comes next, and that it was tried.
    static func kept(_ was: LeadProgress, _ now: LeadProgress, _ ask: LeadAsk) -> [String] {
        var a = was, b = now
        for bar in ask.bars { b.places["\(bar)"]?.goes = a.places["\(bar)"]?.goes ?? 0; b.places["\(bar)"]?.faster = a.places["\(bar)"]?.faster }
        a.ahead.removeFirst(); a.tried = nil; b.tried = nil; a.seconds = 0; b.seconds = 0
        // Where there is no more time at all the lesson ends for today with what was to come still there.
        return a == b ? [] : ["the faster try left something behind"]
    }

    private static func grade(_ ask: LeadAsk, _ line: PassageTimeline, _ events: [PerformanceEvent]) -> AttemptReport {
        guard ask.mode == .wait else { return RhythmEvaluator.evaluate(timeline: line, hand: ask.hand, events: events, tolerances: Tolerances()) }
        var wait = WaitModeSession(timeline: line, hand: ask.hand, tolerances: Tolerances())
        for e in events { _ = wait.handle(e) }
        return wait.report()
    }

    /// The same learner with the list of steps instead: each one again until it passes, ten times at most, a new day
    /// after fifteen minutes. The times through, and the steps that never passed.
    public static func list(_ song: SongEntry, plan: LeadPlan, _ kind: LeadLearner.Kind, seed: UInt64 = 7) -> (goes: Int, open: Int, minutes: Double) {
        var learner = LeadLearner(kind, plan: plan, seed: seed), goes = 0, open = 0, seconds = 0.0, all = 0.0
        for step in song.steps where step.kind != .listen {
            for part in (step.segments.map { $0 + $0 } ?? [step.firstMeasure...step.lastMeasure]) {
                let ask = LeadAsk(.route, part, step.hand, step.mode, step.tempoPercent)
                let line = song.score.timeline(passage: song.score.passage(measures: part.lowerBound, part.upperBound), tempoPercent: step.tempoPercent)
                var passed = false
                for _ in 0..<10 where !passed {
                    if seconds > 900 { seconds = 0 }
                    let r = grade(ask, line, learner.play(ask, line, seconds: seconds))
                    let took = 3 + Double(line.totalUs) / 1_000_000 * (step.mode == .wait ? 1.6 : 1) + (step.mode == .wait ? 0 : 3)
                    goes += 1; seconds += took; all += took
                    // What the app cannot check is played once and left.
                    passed = r.result == .pass || !r.result.isGraded
                }
                open += passed ? 0 : 1
            }
        }
        return (goes, open, all / 60)
    }

    /// The rules of the plan, read off what happened.
    private mutating func check(_ song: SongEntry) {
        var openings: [String: Int] = [:]
        let isStrict = true
        var shown: [LeadSpot: (help: LeadHelp, both: Bool, beat: Bool)] = [:]
        for (n, day) in days.enumerated() {
            func fault(_ s: String) { faults.append("\(day.name): \(s)") }
            let asked = day.entries.compactMap { e -> LeadAsk? in if case .turn(let t) = e.now { return t.ask }; return nil }
            // What an end card or a line promised for tomorrow opens this day; the rest of it goes on waiting.
            if n > 0 {
                // The last card of the day is the one that counts: a second lesson may have brought a bar back.
                if case .end(let end)? = days[n - 1].entries.last(where: { if case .end = $0.now { return true }; return false })?.now, end.lines.contains(where: { $0.hasSuffix("for tomorrow.") }),
                   asked.first.map({ [.left, .beat].contains($0.kind) }) != true { fault("something was promised, but the day begins elsewhere") }
                for l in day.before.left where !l.isOver && l.day != day.name && !asked.contains(where: { $0.bars == l.bars && [.left, .beat].contains($0.kind) }) {
                    // Two things at most, and three minutes.
                    if day.before.waiting(day.name).count <= 1 { fault("\(plan.bars(l.bars)) waited, and did not come") }
                }
            }
            // A bar opens a day twice at most, until it goes well; a beat comes back as its line, slower first.
            for (i, a) in asked.enumerated() {
                if a.kind == .beat, a.bars.count == 1, plan.lines.contains(where: { $0.contains(a.first) && $0.count > 1 }) { fault("the beat of \(plan.bars(a.bars)) comes back as one bar") }
                if a.kind == .beat || a.kind == .left, !asked[..<i].contains(where: { $0.kind == a.kind && $0.bars == a.bars }) {
                    for k in LeadSession.keys(a.bars, isBeat: a.kind == .beat) { openings[k, default: 0] += 1; if openings[k]! > LeadSession.mostOpened { fault("\(plan.bars(a.bars)) opens a day for the \(openings[k]!). time") } }
                }
            }
            for e in day.entries {
                guard case .turn(let t) = e.now, let r = e.result, r.isGraded else { continue }
                for k in openings.keys { if k.hasSuffix("b") ? r.passed && t.ask.mode == .rhythm && t.ask.first <= Int(k.dropLast())! && t.ask.last >= Int(k.dropLast())! : t.ask.bars.contains(Int(k)!) && r.slips[Int(k)!] == nil { openings[k] = 0 } }
            }
            // Never harder after a turn that did not go.
            var gone: [LeadAsk] = []
            for e in day.entries {
                guard e.did == .played, case .turn(let t) = e.now, let r = e.result, r.isGraded else { continue }
                // Those bars by themselves went, in any turn.
                guard [.route, .again, .stayed, .beat].contains(t.ask.kind) else { if r.passed { gone.removeAll(where: t.ask.covers) }; continue }
                if let f = gone.first(where: { t.ask.asksMore(than: $0) || t.ask.kind == .route && t.ask.isSame(as: $0) }) { harder += 1; if r.passed { harderPassed += 1 }; if isStrict { fault("\(t.line) comes after \(plan.bars(f.bars)) (\(f.hand.rawValue), \(f.percent)%) did not go") } }
                if r.passed { gone.removeAll(where: t.ask.covers) }
                else if !(t.ask.kind == .beat && t.why.contains("Now the beat")) { gone.append(t.ask) }
            }
            // The faster try: once in a lesson, after the same bars twice in a row at a slower beat, nothing easier before it, and the
            // same bars at their usual speed after it.
            var tries = 0, eased: Set<Int> = []
            for (i, e) in day.entries.enumerated() {
                if case .end(let end) = e.now, end.reason == .lesson { tries = 0; eased = [] }
                guard case .turn(let t) = e.now, e.did == .played, e.result?.counts == true else { continue }
                if [.hand, .oneBar, .slower, .noBeat, .chord].contains(t.ask.kind) { eased.formUnion(t.ask.place.map { Array($0[0]...$0[1]) } ?? []) }
                guard t.ask.isOnlyATry else { continue }
                tries += 1; faster += 1
                if tries > 1 { fault("a second faster try in one lesson") }
                if t.ask.bars.contains(where: eased.contains) { fault("faster at \(plan.bars(t.ask.bars)), which needed something easier") }
                let before = day.entries[..<i].compactMap { x -> (LeadAsk, LeadResult)? in if x.did == .played, case .turn(let u) = x.now, let r = x.result, r.counts { return (u.ask, r) }; return nil }.suffix(2)
                if before.count < 2 || !before.allSatisfy({ $0.1.isRight && $0.0.kind == .spot && $0.0.bars == t.ask.bars && LeadSession.fasterFrom[$0.0.percent] == t.ask.percent }) { fault("faster without the bar twice in a row before it") }
                guard let slow = before.last?.0, let next = day.entries.dropFirst(i + 1).first, case .turn(let u) = next.now, u.ask.covers(slow), u.ask.percent == slow.percent else { fault("the faster try is not followed by the same bars at their usual speed"); continue }
            }
            var running = 0, last: LeadAsk?, slipped: Set<Int> = [], goes: [Int: Int] = [:], lesson = 0
            if let l = day.before.left.first { _ = l; slipped.formUnion(day.before.left.flatMap { Array($0.bars) }) }
            for e in day.entries {
                guard e.did == .played, case .turn(let t) = e.now, let r = e.result else { if e.did == .went { last = nil; running = 0 }; continue }
                if e.lesson != lesson { lesson = e.lesson; goes = [:] }
                running = last.map { $0.isSame(as: t.ask) } == true ? running + 1 : 1
                last = t.ask
                if running >= 4 { fault("the same request \(running) times running: \(t.line)") }
                if [.spot, .once].contains(t.ask.kind), !t.ask.bars.contains(where: slipped.contains) { fault("\(plan.bars(t.ask.bars)) is asked alone, without a slip") }
                if let p = t.ask.place { for b in p[0]...p[1] { goes[b, default: 0] += 1; if goes[b]! > LeadSession.mostGoes { fault("more than ten goes at \(plan.bars(b...b))") } } }
                slipped.formUnion(r.slips.keys)
                // Slips in opening notes or an empty bar count for the bar beside them.
                for b in r.slips.keys where !plan.plays(t.ask.hand, b) || plan.score.measures[b].isPickup { slipped.formUnion([b - 1, b + 1]) }
                if r.isOffBeat { slipped.formUnion(t.ask.bars) }
                for (s, bars) in Dictionary(grouping: t.help.keys, by: plan.taught) {
                    let h = bars.compactMap { t.help[$0] }.min()!
                    if let was = shown[s], h > was.help, t.ask.kind != .stayed, t.ask.hand == .both && !was.both || t.ask.mode == .rhythm && !was.beat { fault("less help in \(plan.bars(s.bar...s.bar)) in the turn that adds something new") }
                    let was = shown[s]
                    shown[s] = (h, was?.both ?? false || t.ask.hand == .both, was?.beat ?? false || t.ask.mode == .rhythm)
                }
            }
        }
    }
}

extension LeadPlan {
    /// How long these bars last as written.
    public func seconds(_ r: ClosedRange<Int>) -> Double { r.reduce(0) { $0 + score.barSeconds($1) } }
}
