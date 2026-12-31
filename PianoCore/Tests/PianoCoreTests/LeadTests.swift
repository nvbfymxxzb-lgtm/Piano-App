import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

/// "The app leads" (docs/THE-APP-LEADS.md): what comes next, the help on the keys, what is saved.
final class LeadTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    private func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id) }
    private static let ode = pack.songs.first { $0.id == "ode-to-joy" }.flatMap { LeadPlan.make($0) }
    private func plan(_ id: String) throws -> LeadPlan { try XCTUnwrap(id == "ode-to-joy" ? Self.ode : LeadPlan.make(try song(id)), id) }

    /// Plays a lesson by hand: right, or with slips in these bars.
    private struct Desk {
        var s: LeadSession
        var ticks: Set<String> = []

        init(_ plan: LeadPlan, lesson: Int? = nil, progress: LeadProgress = LeadProgress(), ticks: Set<String> = [], today: String = "day 1") throws {
            s = try XCTUnwrap(LeadSession(plan: plan, lesson: lesson.map { plan.lessons[$0 - 1].id }, progress: progress, done: ticks, today: today))
            self.ticks = ticks
        }
        var turn: LeadTurn? { if case .turn(let t) = s.now { return t }; return nil }
        var end: LeadEnd? { if case .end(let e) = s.now { return e }; return nil }
        /// Reads cards, finds shapes, up to the next turn that is graded, or the end.
        mutating func read() { while end == nil, turn?.ask.isGraded != true { s.went(seconds: 5) } }
        mutating func go(slips: [Int] = [], passed: Bool? = nil, counts: Bool = true, graded: Bool = true, seconds: Double = 10) {
            read()
            guard let t = turn else { return }
            var r = LeadResult(passed: passed ?? slips.isEmpty)
            r.counts = counts; r.isGraded = graded
            for b in slips { r.slips[b, default: 0] += 1; if t.ask.hand != .both { r.byHand[b, default: [:]][t.ask.hand == .left ? .left : .right, default: 0] += 1 } else { r.unsure.insert(b) } }
            if r.passed, r.isGraded, r.counts, let id = t.step { ticks.insert(id) }
            s.played(r, seconds: seconds, ticked: ticks)
        }
        var why: String {
            switch s.now {
            case .card(_, let w), .find(_, let w), .memory(_, let w): return w
            case .turn(let t): return t.why
            case .end(let e): return e.why
            }
        }
    }

    // MARK: The button that opens a lesson

    func testTheButtonPromisesWhatThenHappens() throws {
        let plan = try plan("ode-to-joy")
        func offer(_ p: LeadProgress, _ ticks: Set<String>, _ day: String) -> LeadOffer? { LeadOffer(plan: plan, progress: p, done: ticks, today: day) }
        let first = try XCTUnwrap(offer(LeadProgress(), [], "day 1"))
        XCTAssertEqual(first.title, "Start lesson 1"); XCTAssertEqual(first.short, "Lesson 1: bars 1–4")
        XCTAssertTrue(first.line.hasPrefix("Bars 1–4: ") && first.line.hasSuffix("About \(plan.lessons[0].minutes) min."), first.line)
        var d = try Desk(plan)
        d.go()
        XCTAssertEqual(offer(d.s.state, d.ticks, "day 1")?.title, "Go on: lesson 1")
        XCTAssertEqual(offer(d.s.state, d.ticks, "day 1")?.line, "It goes on where you stopped.")
        while d.end == nil { d.go() }
        XCTAssertEqual(LeadOffer.count(plan: plan, progress: d.s.state, done: d.ticks), 1)
        XCTAssertEqual(offer(d.s.state, d.ticks, "day 1")?.title, "Go on: lesson 2")
        XCTAssertEqual(offer(d.s.state, d.ticks, "day 2")?.line, "First bars 1–4 again, to see what stayed.")
        // Every lesson done: only the song is left to play.
        XCTAssertNil(offer(LeadProgress(), Set(try song("ode-to-joy").steps.map(\.id)), "day 1"))
    }

    func testABarLeftForTomorrowIsPromisedFirst() throws {
        let plan = try plan("ode-to-joy")
        var d = try Desk(plan)
        for _ in 0..<2 { d.go() }
        for _ in 0..<40 where d.end == nil && d.s.state.left.isEmpty { d.go(slips: [3]) }
        XCTAssertFalse(d.s.state.left.isEmpty)
        XCTAssertEqual(LeadOffer(plan: plan, progress: d.s.state, done: d.ticks, today: "day 2")?.line, "First bar 4, left from last time.")
    }

    /// Every song's button, in words the bars and the plan say too.
    func testEverySongHasAButton() throws {
        for s in Self.pack.songs {
            guard let plan = LeadPlan.make(s) else { continue }
            let o = try XCTUnwrap(LeadOffer(plan: plan, progress: LeadProgress(), done: [], today: "day 1"), s.id)
            XCTAssertEqual(o.title, "Start lesson 1", s.id)
            XCTAssertFalse(o.line.contains("..") || o.line.contains("  ") || o.line.contains(": :"), "\(s.id): \(o.line)")
            print("offer:", s.id, o.line)
        }
    }

    // MARK: What comes next

    func testRightEveryTimeGoesStraightThrough() throws {
        var d = try Desk(plan("ode-to-joy"))
        var asked: [LeadAsk] = []
        while d.end == nil { d.read(); if let t = d.turn { asked.append(t.ask); d.go() } }
        XCTAssertTrue(asked.allSatisfy { $0.kind == .route }, "\(asked.map(\.kind))")
        XCTAssertEqual(asked.map(\.hand), [.left, .right, .both, .both])
        XCTAssertEqual(d.end?.isDone, true)
        XCTAssertEqual(d.end?.next?.number, 2)
        XCTAssertEqual(d.ticks, ["p0.lh", "p0.rh", "p0.both.wait", "p0.both.60"], "The song's own steps are ticked, and nothing else")
    }

    func testTheFirstSlipAtABarOfATurnThatPassedAsksItOnce() throws {
        var d = try Desk(plan("ode-to-joy"))
        d.go(slips: [3], passed: true)
        XCTAssertEqual(d.turn?.ask.kind, .once); XCTAssertEqual(d.turn?.ask.bars, 3...3); XCTAssertEqual(d.turn?.demos.count, 1)
        XCTAssertEqual(d.turn?.line, "Only the left hand of bar 4, once without a slip.")
        d.go(); d.read()
        XCTAssertEqual(d.turn?.ask.kind, .route, "Once is enough, and no bars beside it"); XCTAssertEqual(d.turn?.ask.hand, .right)
        // A second slip there in the same lesson is worth the whole care.
        d.go(); d.go(slips: [3], passed: true)
        XCTAssertEqual(d.turn?.ask.kind, .spot); XCTAssertTrue(d.turn!.line.contains("twice in a row"), d.turn!.line)
    }

    func testASlipMakesTheAppGoToThatBarUntilItComesTwiceInARow() throws {
        var d = try Desk(plan("ode-to-joy"))
        d.go(slips: [3])
        XCTAssertEqual(d.turn?.ask.kind, .spot); XCTAssertEqual(d.turn?.ask.bars, 3...3); XCTAssertEqual(d.turn?.ask.hand, .left)
        XCTAssertEqual(d.turn?.demos.count, 1, "The app plays it first, slower")
        XCTAssertTrue(d.why.contains("bar 4"), d.why)
        d.go()
        XCTAssertEqual(d.turn?.ask.kind, .spot, "Once more: once can be luck"); XCTAssertEqual(d.turn?.demos, [])
        d.go(slips: [3])
        XCTAssertEqual(d.turn?.ask.kind, .spot, "A slip starts the two again")
        d.go(); d.go()
        XCTAssertNotEqual(d.turn?.ask.kind, .spot)
    }

    func testThreeSlipsAtAPlaceBringSomethingEasierThenTomorrow() throws {
        var d = try Desk(plan("ode-to-joy"))
        for _ in 0..<2 { d.go() }
        XCTAssertEqual(d.turn?.ask.hand, .both)
        d.go(slips: [3], passed: true)
        var kinds: [LeadAsk.Kind] = [], n = 0
        while d.turn?.ask.place == [3, 3], n < 20 { kinds.append(d.turn!.ask.kind); d.go(slips: [3]); n += 1 }
        XCTAssertTrue(kinds.contains(.hand), "\(kinds)")
        XCTAssertLessThanOrEqual(n, LeadSession.mostGoes)
        XCTAssertTrue(d.s.state.left.contains { $0.bars == 3...3 })
        XCTAssertTrue(d.why.contains("Bar 4 can wait for tomorrow"), d.why)
        // Not once more that day by itself, and first the next day.
        while d.end == nil { d.go(slips: [3], passed: true) }
        XCTAssertTrue(try XCTUnwrap(d.end).lines.joined().contains("Bar 4"), "\(d.end!.lines)")
        let next = try Desk(plan("ode-to-joy"), progress: d.s.state, ticks: d.ticks, today: "day 2")
        XCTAssertEqual(next.turn?.ask.kind, .left); XCTAssertEqual(next.turn?.ask.bars, 3...3)
    }

    /// A turn that did not go today holds back all that asks more of the same bars.
    func testNothingHarderAfterATurnThatDidNotGo() throws {
        var d = try Desk(plan("ode-to-joy"))
        for _ in 0..<3 { d.go() }
        d.read(); XCTAssertEqual(d.turn?.ask.percent, 60)
        var gone = false
        for _ in 0..<60 where d.end == nil {
            d.read()
            guard let t = d.turn else { break }
            if gone { XCTFail("asked after it did not go: \(t.line)"); break }
            let r = LeadResult(passed: t.ask.kind != .route && t.ask.kind != .again && t.ask.percent < 60)
            d.s.played(r, seconds: 10, ticked: d.ticks)
            gone = !d.s.state.held.isEmpty
        }
        XCTAssertTrue(gone); XCTAssertEqual(d.end?.isDone, false)
        XCTAssertEqual(d.end?.lines.last, "The beat of bars 1–4 waits for tomorrow.")
        // It comes back as its line, slower and then at its own speed, whatever comes of it.
        var next = try Desk(plan("ode-to-joy"), progress: d.s.state, ticks: d.ticks, today: "day 2")
        XCTAssertEqual(next.turn?.ask.kind, .beat); XCTAssertEqual(next.turn?.ask.bars, 0...3); XCTAssertEqual(next.turn?.ask.percent, 45)
        XCTAssertEqual(LeadOffer(plan: try plan("ode-to-joy"), progress: d.s.state, done: d.ticks, today: "day 2")?.line.hasPrefix("First the beat of bars 1–4, left from last time"), true)
        next.go(); XCTAssertEqual(next.turn?.ask.kind, .beat); XCTAssertEqual(next.turn?.ask.percent, 60)
        next.go(); next.read(); XCTAssertNotEqual(next.turn?.ask.kind, .beat)
        XCTAssertTrue(next.s.state.left.isEmpty)
    }

    /// About three minutes of looking back, and the lesson begins; what is left goes on waiting.
    func testLookingBackIsShort() throws {
        var d = try Desk(plan("ode-to-joy"))
        for _ in 0..<40 where d.end == nil { d.go(slips: [3], passed: true) }
        XCTAssertFalse(d.s.state.left.isEmpty)
        var next = try Desk(plan("ode-to-joy"), progress: d.s.state, ticks: d.ticks, today: "day 2")
        XCTAssertEqual(next.turn?.ask.kind, .left)
        next.go(slips: [3], passed: true, seconds: 170)
        next.read()
        XCTAssertFalse(next.s.state.isLookingBack); XCTAssertNotEqual(next.turn?.ask.kind, .left)
        XCTAssertFalse(next.s.state.left.isEmpty, "It waits still")
    }

    /// A bar opens a day twice at most: then it is met only with the bars around it, and nothing more is promised.
    func testABarOpensADayTwiceAtMost() throws {
        let plan = try plan("ode-to-joy")
        var state = LeadProgress(), ticks: Set<String> = [], opened = 0
        for day in 1...6 {
            guard LeadSession(plan: plan, progress: state, done: ticks, today: "day \(day)") != nil else { break }
            var d = try Desk(plan, progress: state, ticks: ticks, today: "day \(day)")
            if d.turn?.ask.kind == .left { opened += 1 }
            var last = ""
            for _ in 0..<60 { if d.end != nil { last = d.end!.lines.joined(separator: " "); break }; d.go(slips: d.turn?.ask.kind == .stayed || d.turn?.ask.bars.contains(3) != true ? [] : [3], passed: true) }
            if opened == 2 { XCTAssertFalse(last.contains("wait"), "Promised, and it will not come: \(last)") }
            state = d.s.state; ticks = d.ticks
        }
        XCTAssertLessThanOrEqual(opened, 2)
    }

    /// Every lesson done and a bar still waiting: the button brings that bar, and nothing else.
    func testWhatWaitsAfterTheLastLessonStillComes() throws {
        let song = try song("ode-to-joy"), plan = try plan("ode-to-joy"), all = Set(song.steps.map(\.id))
        var d = try Desk(plan)
        for _ in 0..<40 where d.end == nil { d.go(slips: [3], passed: true) }
        XCTAssertEqual(LeadOffer(plan: plan, progress: d.s.state, done: all, today: "day 2")?.title, "Once more: bar 4")
        var next = try Desk(plan, progress: d.s.state, ticks: all, today: "day 2")
        XCTAssertEqual(next.turn?.ask.bars, 3...3)
        for _ in 0..<10 where next.end == nil { next.go() }
        XCTAssertEqual(next.end?.reason, .back); XCTAssertNil(next.end?.next)
        XCTAssertEqual(next.end?.lines, ["Nothing waits any more."])
        XCTAssertNil(LeadOffer(plan: plan, progress: next.s.state, done: all, today: "day 3"))
    }

    /// With one wrong key in the bar the app says which, as the music spells it, and never guesses.
    func testOneWrongKeyIsNamed() throws {
        let plan = try plan("ode-to-joy")
        var d = try Desk(plan); d.read()
        var r = LeadResult(passed: true); r.slips[3] = 1; r.wrongKeys[3] = .init(played: "A", due: "G")
        d.s.played(r, seconds: 10, ticked: [])
        XCTAssertEqual(d.why, "You played A where G was due, so just bar 4.")
        // Another slip elsewhere: nothing is named.
        d = try Desk(plan); d.read(); r.slips[1] = 1
        d.s.played(r, seconds: 10, ticked: [])
        XCTAssertFalse(d.why.contains("You played"), d.why)
    }

    func testANewDayBeginsWithTheLastLineWithoutHelp() throws {
        var d = try Desk(plan("ode-to-joy"))
        while d.end == nil { d.go() }
        var next = try Desk(plan("ode-to-joy"), progress: d.s.state, ticks: d.ticks, today: "day 2")
        XCTAssertEqual(next.turn?.ask.kind, .stayed); XCTAssertEqual(next.turn?.ask.bars, 0...3)
        XCTAssertEqual(Set(next.turn!.help.values), [.music])
        XCTAssertEqual(next.s.heading, "From last time \u{00B7} Bars 1–4")
        next.go(); next.read()
        XCTAssertEqual(next.s.heading, "Lesson 2 \u{00B7} Bars 5–8")
        XCTAssertEqual(next.turn?.ask.bars, 7...7, "Then lesson 2, with its new bar")
    }

    func testTheSameDayGoesOnWhereItWas() throws {
        var d = try Desk(plan("ode-to-joy"))
        d.go(); d.go(slips: [1], passed: true); d.go()
        let kept = try JSONDecoder().decode(LeadProgress.self, from: JSONEncoder().encode(d.s.state))
        XCTAssertEqual(kept, d.s.state)
        let again = try Desk(plan("ode-to-joy"), progress: kept, ticks: d.ticks)
        XCTAssertEqual(again.turn?.line, d.turn?.line)
        XCTAssertEqual(again.turn?.help, d.turn?.help)
    }

    func testAStoppedTurnCountsForNothing() throws {
        var d = try Desk(plan("ode-to-joy")); d.read()
        let before = d.turn!
        d.go(counts: false)
        XCTAssertEqual(d.turn?.ask, before.ask); XCTAssertEqual(d.turn?.help, before.help); XCTAssertEqual(d.ticks, [])
    }

    func testWhatTheAppCannotGradeIsPassedBy() throws {
        var d = try Desk(plan("ode-to-joy")); d.read()
        let first = d.turn!.ask
        d.go(graded: false)
        XCTAssertTrue(d.why.contains("cannot check"), d.why)
        d.read()
        XCTAssertNotEqual(d.turn?.ask, first); XCTAssertEqual(d.ticks, [])
    }

    func testSkippingIsNeverDone() throws {
        var d = try Desk(plan("ode-to-joy"))
        d.s.skipLesson()
        XCTAssertEqual(d.s.lesson.number, 2)
        XCTAssertEqual(d.s.state.skipped, [d.s.plan.lessons[0].id])
        XCTAssertFalse(d.s.state.isDone(d.s.plan.lessons[0], in: d.s.plan, settled: []))
        // Opened by hand it is no longer skipped.
        let again = try Desk(plan("ode-to-joy"), lesson: 1, progress: d.s.state)
        XCTAssertEqual(again.s.state.skipped, [])
    }

    func testEveryTurnCanBeSkippedToTheEnd() throws {
        for id in ["ode-to-joy", "the-entertainer", "clair-de-lune", "minuet-in-g"] {
            let plan = try plan(id)
            for lesson in plan.lessons {
                var d = try Desk(plan, lesson: lesson.number), n = 0
                while d.end == nil, n < 60 { d.s.skip(); n += 1 }
                XCTAssertNotNil(d.end, "\(id) \(lesson.number)"); XCTAssertEqual(d.s.done, [])
            }
        }
    }

    func testSlowerAndTheDots() throws {
        var d = try Desk(plan("ode-to-joy"))
        for _ in 0..<3 { d.go() }
        d.read()
        XCTAssertEqual(d.turn?.ask.mode, .rhythm); XCTAssertEqual(d.turn?.ask.percent, 60)
        d.s.slower()
        XCTAssertEqual(d.turn?.ask.percent, 45); XCTAssertNil(d.turn?.step, "A slower turn is not the step")
        d.s.showDots()
        XCTAssertEqual(Set(d.turn!.help.values), [.all])
        d.go()
        XCTAssertEqual(d.turn?.ask.percent, 60, "Then the turn itself")
        XCTAssertFalse(d.ticks.contains("p0.both.60")); d.go(); XCTAssertTrue(d.ticks.contains("p0.both.60"))
    }

    func testAnyPartOfALessonCanBeOpened() throws {
        let plan = try plan("ode-to-joy"), items = plan.lessons[0].items
        for item in items {
            var d = try Desk(plan, lesson: 1)
            d.s.go(to: item.id)
            switch d.s.now {
            case .card(let i, _), .find(let i, _), .memory(let i, _): XCTAssertEqual(i.id, item.id)
            case .turn(let t): XCTAssertEqual(t.ask.bars, item.bars); XCTAssertEqual(t.ask.hand, item.hand)
            case .end: XCTFail(item.id)
            }
            for _ in 0..<40 where d.end == nil { d.go() }
            XCTAssertNotNil(d.end, "It goes on from \(item.id) to the end")
        }
        // Done already, and asked for by hand: it comes.
        var d = try Desk(plan, lesson: 2, ticks: Set(plan.lessons[1].songSteps))
        let last = try XCTUnwrap(plan.lessons[1].items.last { $0.kind == .play })
        d.s.go(to: last.id)
        XCTAssertEqual(d.turn?.step, last.songStep)
    }

    func testAShapeIsFoundWhenItsKeysAreHeldTogether() throws {
        let c = [48, 52, 55].map { TeachKey(pitch: SpelledPitch.from(midi: $0, preferFlats: false), finger: nil) }
        let g = [47, 50, 55].map { TeachKey(pitch: SpelledPitch.from(midi: $0, preferFlats: false), finger: nil) }
        var h = LeadHold(shapes: [c, g, g], cells: [], hand: .left)
        XCTAssertFalse(h.hear([48, 52])); XCTAssertFalse(h.hear([])); XCTAssertFalse(h.hear([48, 55]))
        XCTAssertTrue(h.hear([48, 50, 52, 55]), "A key too many does no harm"); XCTAssertEqual(h.at, 1)
        XCTAssertFalse(h.hear([48, 52, 55])); XCTAssertFalse(h.hear([55]))
        XCTAssertTrue(h.hear([47, 50, 55]), "One key may stay down")
        XCTAssertFalse(h.hear([47, 50, 55]), "The same keys again are pressed again")
        XCTAssertFalse(h.hear([47, 55])); XCTAssertTrue(h.hear([47, 50, 55]))
        XCTAssertTrue(h.isFinished); XCTAssertFalse(h.hear([47, 50, 55])); XCTAssertNil(h.box)
        // First Spark: G by itself, then C with the G. The thumb may stay where it is.
        let low = Array(c.dropFirst(2)), wide = [c[0], c[2]]
        var stays = LeadHold(shapes: [low, wide, low], cells: [], hand: .left)
        XCTAssertTrue(stays.hear([55])); XCTAssertTrue(stays.hear([48, 55]), "Adding the C is enough")
        XCTAssertFalse(stays.hear([48, 55]), "Nothing changed yet"); XCTAssertTrue(stays.hear([55]))
        for id in ["ode-to-joy", "minuet-in-g", "fur-elise"] {
            for item in try plan(id).lessons.flatMap(\.items) where item.kind == .find {
                var h = LeadHold(try XCTUnwrap(item.teach))
                XCTAssertFalse(h.isFinished, item.id)
                while !h.isFinished { XCTAssertNotNil(h.box); let keys = Set(h.wanted.map(\.midi)); _ = h.hear([]); XCTAssertTrue(h.hear(keys)) }
            }
        }
    }

    /// What the cloud build's scripted lessons (`-uiAutoPlay lead-…`) are asked: build.yml checks the app against the same.
    func testWhatTheScriptedLessonsAsk() throws {
        func asked(_ slips: (LeadTurn, Int) -> Bool, bar: Int, fails: Bool = false) throws -> (asked: [String], ticks: [String], left: [String]) {
            var d = try Desk(plan("ode-to-joy")), out: [String] = [], n = 0
            while d.end == nil {
                if let t = d.turn {
                    out.append("\(t.ask.kind.rawValue) \(t.ask.first + 1)-\(t.ask.last + 1) \(t.ask.hand.rawValue) \(t.ask.mode.rawValue) \(t.ask.percent)")
                    if t.ask.isGraded {
                        let slips = t.ask.hand != .right && t.ask.bars.contains(bar) && slips(t, n)
                        if slips { n += 1 }
                        d.go(slips: slips ? [bar] : [], passed: !slips || t.ask.bars.count > 1 && !fails); continue
                    }
                }
                d.s.went(seconds: 5)
            }
            return (out, d.ticks.sorted(), d.s.state.left.map { "\($0.bars.lowerBound + 1)-\($0.bars.upperBound + 1)" })
        }
        let right = try asked({ _, _ in false }, bar: 2), 
            // Bar 3 by itself is one note in the left hand: the right key that starts it ends it too.
            slip = try asked({ t, n in t.ask.mode == .wait && t.ask.bars.count > 1 && n < 2 }, bar: 2), left = try asked({ _, _ in true }, bar: 3)
        let begins = ["route 1-4 left wait 100"], then = ["route 1-4 right wait 100", "route 1-4 both wait 100", "route 1-4 both rhythm 60", "free 1-4 both wait 100"]
        func spot(_ b: Int) -> [String] { ["once \(b)-\(b) left wait 100", "spot \(b)-\(b) left wait 100", "spot \(b)-\(b) left wait 100"] }
        XCTAssertEqual(right.asked, begins + then); XCTAssertEqual(slip.asked, begins + ["once 3-3 left wait 100"] + then[..<2] + ["spot 3-3 both wait 100", "spot 3-3 both wait 100", "around 2-4 both wait 100"] + then[2...]); XCTAssertEqual(left.asked, begins + spot(4) + then)
        // Bar 4 wrong the first time with the beat: the turn did not go, and after two in a row comes the faster try.
        let fast = try asked({ t, n in t.ask.mode == .rhythm && n < 1 }, bar: 3, fails: true)
        XCTAssertEqual(fast.asked, begins + then[..<3] + ["spot 4-4 both rhythm 60", "spot 4-4 both rhythm 60", "faster 4-4 both rhythm 80", "around 3-4 both rhythm 60", "again 1-4 both rhythm 60", "free 1-4 both wait 100"])
        for r in [right, slip, left, fast] { XCTAssertEqual(r.ticks, ["p0.both.60", "p0.both.wait", "p0.lh", "p0.rh"]) }
        XCTAssertEqual(right.left, []); XCTAssertEqual(slip.left, []); XCTAssertEqual(left.left, ["4-4"])
    }

    func testEveryPartOfALessonHasItsOwnName() throws {
        for id in ["ode-to-joy", "minuet-in-g", "the-entertainer", "clair-de-lune"] {
            guard let p = try? plan(id) else { continue }
            for l in p.lessons {
                let names = l.items.map { p.name(of: $0) }
                XCTAssertEqual(Set(names).count, names.count, "\(id), lesson \(l.number): \(names)")
            }
        }
        let p = try plan("ode-to-joy")
        XCTAssertEqual(p.lessons[0].items.map { p.name(of: $0) }, ["What to see: left hand", "Find the chords", "Left hand alone", "What to see: right hand", "Right hand alone", "Both hands", "From memory", "Both hands, in time at 60%", "Bars 1–4 for yourself"])
    }

    func testTheStripSaysWhichBarsHaveWhichHelp() throws {
        var d = try Desk(plan("ode-to-joy"))
        d.read()
        XCTAssertTrue(try XCTUnwrap(d.turn).strip(back: []).isEmpty, "All alike: nothing to say")
        var t = try XCTUnwrap(d.turn)
        for bar in 0...3 { t.help[LeadSpot(bar, .left)] = bar == 3 ? .all : bar == 2 ? .hands : .music }
        func said(_ s: [(bars: ClosedRange<Int>, help: LeadHelp)]) -> [String] { s.map { "\(d.s.plan.bars($0.bars)): \($0.help.words)" } }
        XCTAssertEqual(said(t.strip(back: [])), ["bars 1 and 2: music only", "bar 3: hands on the keys", "bar 4: dots on the keys"])
        XCTAssertEqual(said(t.strip(back: [], hands: false)), ["bars 1–3: music only", "bar 4: dots on the keys"], "The hand guide is off")
        XCTAssertEqual(said(t.strip(back: [1])), ["bar 1: music only", "bar 2: dots on the keys", "bar 3: hands on the keys", "bar 4: dots on the keys"])
        XCTAssertEqual(t.shows(.left, in: 0), .music); XCTAssertEqual(t.shows(.left, in: 0, back: [0]), .all)
        for title in Set([LeadEnd.Reason.lesson, .long, .back].map { LeadEnd(reason: $0, lesson: d.s.lesson, isDone: false, lines: []).title }) { XCTAssertFalse(title.isEmpty) }
    }

    func testTheKeysShowLessWithoutMoving() throws {
        let score = try song("ode-to-joy").score
        let line = score.timeline(passage: score.passage(measures: 0, 3), tempoPercent: 100), attacks = line.attacks(for: .both)
        let guide = HandGuide.Prepared(attacks: attacks, handSize: .average, chordNumbers: [:])
        let at = try XCTUnwrap(attacks.first?.timeUs), due = attacks.filter { $0.timeUs == at }
        let all = PracticeHands(shapes: guide.shapes(atUs: at), due: due, cues: [])
        XCTAssertEqual(all.parts.count, 2); XCTAssertEqual(all.showing(bare: [], gone: []), all)
        let bare = all.showing(bare: [.left], gone: [])
        XCTAssertEqual(bare.parts.map(\.thumb), all.parts.map(\.thumb)); XCTAssertEqual(bare.parts.first { $0.hand == .left }?.targets, [])
        XCTAssertNotNil(bare.parts.first { $0.hand == .left }?.asset, "The hand at rest is drawn")
        XCTAssertEqual(bare.parts.first { $0.hand == .right }, all.parts.first { $0.hand == .right })
        XCTAssertEqual(all.showing(bare: [], gone: [.left]).parts.map(\.hand), [.right])
    }

    func testARunWhoseDotsCameBackIsSavedWithNamesShown() {
        var life = AttemptLifecycle()
        life.namesShown(); XCTAssertNil(life.spec)
        let token = life.begin(AttemptSpec(songId: "a", firstMeasure: 0, lastMeasure: 1, hand: .left, mode: .wait, tempoPercent: 100, helpLevel: "some"))
        life.namesShown()
        XCTAssertEqual(life.spec?.noteNamesShown, true); XCTAssertTrue(life.isCurrent(token), "It is the same run")
    }

    func testMoreThanFifteenMinutesIsAGoodPlaceToStop() throws {
        var d = try Desk(plan("ode-to-joy"))
        d.go(seconds: 950)
        XCTAssertEqual(d.end?.reason, .long); XCTAssertEqual(d.end?.isDone, false)
        d.s.went(); d.read()
        XCTAssertEqual(d.turn?.ask.hand, .right, "Go on goes on")
    }

    func testAFinishedLessonCanBePlayedAgain() throws {
        var d = try Desk(plan("ode-to-joy"))
        while d.end == nil { d.go() }
        var again = try Desk(plan("ode-to-joy"), lesson: 1, progress: d.s.state, ticks: d.ticks)
        again.read()
        XCTAssertEqual(again.turn?.ask.hand, .left, "All of it is asked again")
    }

    // MARK: "First try" is only said when it was

    /// Everything the lessons say of a first try, with the turn it is about, until every lesson is through.
    private func firstTries(_ d: inout Desk, slips: (Int) -> [Int] = { _ in [] }) -> [(said: String, ask: LeadAsk, of: Bool)] {
        var out: [(said: String, ask: LeadAsk, of: Bool)] = [], n = 0
        while d.s.state.isLookingBack || d.end == nil, n < 200 {
            d.read()
            guard let t = d.turn else { break }
            let isLine = d.s.state.item?.hasPrefix("line.") == true
            d.go(slips: slips(n), passed: true); n += 1
            if d.why.hasPrefix("First try") { out.append((d.why, t.ask, isLine)) }
        }
        return out
    }

    func testALinePlayedOnceMoreBeforeAJoinIsNoFirstTry() throws {
        var lines = 0, firsts = 0
        for id in ["ode-to-joy", "when-the-saints", "neon-pinwheel-boogie", "amazing-grace"] {
            let plan = try plan(id); var progress = LeadProgress(), ticks: Set<String> = []
            for (n, lesson) in plan.lessons.enumerated() {
                var d = try Desk(plan, lesson: n + 1, progress: progress, ticks: ticks)
                let said = firstTries(&d)
                XCTAssertFalse(said.contains(where: \.of), "\(id): \(said)")
                firsts += said.count; progress = d.s.state; ticks = d.ticks
                lines += lesson.items.filter { $0.kind == .line }.count
            }
        }
        XCTAssertGreaterThan(lines, 3); XCTAssertGreaterThan(firsts, 3, "It is still said when it is true")
    }

    func testALessonComeBackToIsNoFirstTry() throws {
        let plan = try plan("ode-to-joy")
        var d = try Desk(plan)
        // The left hand does not go; then another lesson is opened, and on another day the first one again.
        d.go(slips: [0, 1, 2, 3], passed: false)
        XCTAssertEqual(d.s.state.tried?.count, 1)
        let other = try Desk(plan, lesson: 3, progress: d.s.state, ticks: d.ticks)
        var back = try Desk(plan, lesson: 1, progress: other.s.state, ticks: d.ticks)
        back.read(); XCTAssertEqual(back.turn?.ask.hand, .left)
        back.go()
        XCTAssertEqual(back.why.components(separatedBy: ". ").first, "No slips", back.why)
        // The right hand was never tried.
        XCTAssertTrue(back.s.state.isFirstTry(LeadAsk(.route, 0...3, .right, .wait, 100)))
    }

    /// Two lines right, then one with a slip whose time runs out before its end: the next one does not say "Two lines at
    /// the first try".
    func testALessonLeftWithASlipIsNoSmoothOne() throws {
        for slip in [false, true] {
            let plan = try plan("ode-to-joy"); var progress = LeadProgress(), ticks: Set<String> = []
            for n in 1...2 {
                var d = try Desk(plan, lesson: n, progress: progress, ticks: ticks)
                while d.end == nil { d.go() }
                progress = d.s.state; ticks = d.ticks
            }
            XCTAssertEqual(progress.smooth, 2)
            var left = try Desk(plan, lesson: 3, progress: progress, ticks: ticks)
            left.go(slips: slip ? [left.turn?.ask.bars.lowerBound ?? 8] : [], passed: true)
            let next = try Desk(plan, lesson: 4, progress: left.s.state, ticks: left.ticks)
            XCTAssertEqual(next.s.state.smooth, slip ? 0 : 2)
            XCTAssertEqual(next.why.contains("Two lines at the first try"), !slip && plan.lessons[3].canStartTogether, next.why)
        }
    }

    /// "The rest went well" is true when the bars that slipped were left for tomorrow at a lesson's end, and only then.
    func testTheCheckerReadsWhatWaitsAtALessonsEnd() throws {
        let plan = try plan("ode-to-joy"), lesson = plan.lessons[0]
        func fault(_ line: String) -> [String] {
            let ask = LeadAsk(.route, 0...3, .both, .wait, 100), next = LeadAsk(.route, 0...3, .both, .rhythm, 60)
            var r = LeadResult(passed: true); r.slips = [1: 1]
            let end = LeadEnd(reason: .lesson, lesson: lesson, isDone: false, lines: [line], next: nil)
            func turn(_ a: LeadAsk, _ why: String) -> LeadTurn { LeadTurn(ask: a, demos: [], help: [:], step: nil, line: "Bars 1–4 with \(a.mode == .rhythm ? "the beat, at 60% speed" : "both hands, as slowly as you like").", why: why) }
            let day = [LeadEntry(now: .end(end), lesson: 1, did: .went, places: [:]), LeadEntry(now: .turn(turn(ask, "")), lesson: 2, did: .played, result: r, places: [:]),
                       LeadEntry(now: .turn(turn(next, "The rest went well, so on we go.")), lesson: 2, did: .played, result: LeadResult(passed: true), places: [:])]
            return LeadCheck(plan).faults([day]).filter { $0.contains("The rest") }
        }
        for line in ["Bar 2 waits for tomorrow.", "Bars 1 and 2 wait for tomorrow.", "The beat of bar 2 waits for tomorrow.", "Bar 4, and the beat of bars 1 and 2, wait for tomorrow."] { XCTAssertEqual(fault(line), [], line) }
        XCTAssertFalse(fault("Bar 4 waits for tomorrow.").isEmpty)
    }

    func testWhatWasTriedIsKeptShort() throws {
        var p = LeadProgress()
        for hand in [HandSelection.left, .right, .both] { p.note(tried: LeadAsk(.route, 0...3, hand, .wait, 100)) }
        XCTAssertEqual(p.tried, [LeadAsk(.route, 0...3, .both, .wait, 100)], "Both hands had each hand in them")
        p.note(tried: LeadAsk(.route, 0...3, .both, .rhythm, 60))
        XCTAssertEqual(p.tried?.count, 1)
        XCTAssertTrue(p.isFirstTry(LeadAsk(.route, 0...3, .both, .rhythm, 70)), "Faster is new")
        XCTAssertTrue(p.isFirstTry(LeadAsk(.route, 0...7, .both, .rhythm, 60)), "So is more")
        XCTAssertFalse(p.isFirstTry(LeadAsk(.route, 1...2, .left, .rhythm, 60)))
    }

    /// Saved before it was kept: what was tried then is not known, so nothing is claimed. A song not begun knows.
    func testProgressSavedBeforeClaimsNoFirstTry() throws {
        var d = try Desk(plan("ode-to-joy")); d.go()
        var saved = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(d.s.state)) as? [String: Any])
        XCTAssertNotNil(saved["tried"])
        saved["tried"] = nil
        let old = try JSONDecoder().decode(LeadProgress.self, from: JSONSerialization.data(withJSONObject: saved))
        XCTAssertNil(old.tried)
        XCTAssertEqual(try JSONDecoder().decode(LeadProgress.self, from: JSONEncoder().encode(old)), old)
        var on = try Desk(plan("ode-to-joy"), progress: old, ticks: d.ticks)
        XCTAssertEqual(on.turn?.ask, d.turn?.ask, "It goes on where it was")
        XCTAssertEqual(firstTries(&on).count, 0)
        XCTAssertFalse(on.end?.lines.contains { $0.contains("first try") } ?? true)
        XCTAssertEqual(try JSONDecoder().decode(LeadProgress.self, from: Data("{}".utf8)).tried, [])
    }

    // MARK: Help on the keys

    func testHelpFadesOneStepForEachRightTimeAndComesBackWithASlip() {
        var m = LeadMark()
        let wait = LeadAsk(.route, 0...3, .left, .wait, 100)
        XCTAssertEqual(m.help(for: wait), .all)
        m.played(wait, shown: .all, slipped: false); XCTAssertEqual(m.help(for: wait), .hands)
        m.played(wait, shown: .hands, slipped: false); XCTAssertEqual(m.help(for: wait), .music)
        m.played(wait, shown: .music, slipped: true); XCTAssertEqual(m.help(for: wait), .hands)
        m.played(wait, shown: .hands, slipped: nil); XCTAssertEqual(m.help(for: wait), .hands, "Not known: it stays")
    }

    func testOneNewThingAtATime() {
        var m = LeadMark()
        m.played(LeadAsk(.route, 0...3, .left, .wait, 100), shown: .all, slipped: false)
        XCTAssertEqual(m.help(for: LeadAsk(.route, 0...3, .both, .wait, 100)), .all, "Both hands are new, so the help is what it was")
        XCTAssertEqual(LeadMark(saved: m.saved), m)
    }

    // MARK: Saved

    func testADamagedEntryLosesOnlyItself() throws {
        var p = AppProgress()
        p.songs["ode-to-joy"] = SongProgress(songId: "ode-to-joy")
        var d = try Desk(plan("ode-to-joy")); d.go(slips: [3], passed: true)
        p.lead["ode-to-joy"] = d.s.state; p.lead["other"] = d.s.state
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as? [String: Any])
        XCTAssertEqual(try JSONDecoder().decode(AppProgress.self, from: JSONSerialization.data(withJSONObject: json)), p)
        var lead = try XCTUnwrap(json["lead"] as? [String: Any])
        lead["other"] = 7
        var ode = try XCTUnwrap(lead["ode-to-joy"] as? [String: Any]); ode["left"] = "x"; ode["rights"] = "y"; lead["ode-to-joy"] = ode
        json["lead"] = lead
        let read = try JSONDecoder().decode(AppProgress.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(read.lead["other"]); XCTAssertNotNil(read.songs["ode-to-joy"])
        XCTAssertEqual(read.lead["ode-to-joy"]?.lesson, d.s.state.lesson)
        XCTAssertEqual(read.lead["ode-to-joy"]?.rights, 0)
        json["lead"] = nil
        XCTAssertEqual(try JSONDecoder().decode(AppProgress.self, from: JSONSerialization.data(withJSONObject: json)).lead, [:], "An older file has none")
    }

    func testASongFromChordsTakesItsLessonsWithIt() throws {
        var here = AppProgress(), backup = AppProgress()
        let id = try XCTUnwrap(here.finishChordSong("a", sheet: .example, way: .held))
        var state = LeadProgress(); state.lesson = "x"; here.lead[id] = state; here.lead["ode-to-joy"] = state
        backup.lead["ode-to-joy"] = nil
        XCTAssertEqual(backup.restored(over: here).lead, [id: state])
        here.deleteChordSong("a")
        XCTAssertEqual(Set(here.lead.keys), ["ode-to-joy"])
    }

    // MARK: Teach me and the lessons stand on the same steps

    func testEveryStepOfEverySongHasItsLesson() throws {
        for s in Self.pack.songs {
            guard let p = LeadPlan.make(s) else { XCTFail(s.id); continue }
            let own = Set(p.lessons.flatMap(\.songSteps)), ids = Set(s.steps.map(\.id))
            XCTAssertTrue(own.isSubset(of: ids), s.id)
            // With every step of its lessons ticked nothing of the song is left to ask, but for listening.
            let left = ids.subtracting(p.needs.settled(own)).filter { id in s.steps.first { $0.id == id }!.kind != .listen }
            XCTAssertEqual(left, [], s.id)
            XCTAssertEqual(p.lessons.map(\.number), Array(1...p.lessons.count), s.id)
            XCTAssertEqual(Set(p.lessons.map(\.id)).count, p.lessons.count, s.id)
        }
    }
}

/// Steps without a tick that nobody needs any more, and what the app says of them.
final class StepNeedsTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    private func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id) }
    private func step(_ id: String, _ kind: LearningStep.Kind, _ r: ClosedRange<Int>, _ hand: HandSelection, _ mode: PracticeMode, _ percent: Int) -> LearningStep {
        LearningStep(id: id, kind: kind, title: id, detail: "", firstMeasure: r.lowerBound, lastMeasure: r.upperBound, hand: hand, mode: mode, tempoPercent: percent)
    }

    func testWhatCoversWhat() {
        let both60 = step("a", .phrase, 0...3, .both, .rhythm, 60)
        XCTAssertTrue(StepNeeds.covers(both60, step("b", .phrase, 0...3, .left, .wait, 100)), "Both hands in time cover one hand that waits")
        XCTAssertTrue(StepNeeds.covers(both60, step("b", .phrase, 1...2, .both, .wait, 100)))
        XCTAssertTrue(StepNeeds.covers(step("b", .phrase, 0...3, .both, .wait, 100), step("c", .phrase, 0...3, .right, .wait, 100)))
        XCTAssertFalse(StepNeeds.covers(both60, step("b", .phrase, 0...3, .both, .rhythm, 80)), "Slower does not cover faster")
        XCTAssertFalse(StepNeeds.covers(step("b", .phrase, 0...3, .both, .wait, 100), both60), "Waiting does not cover the beat")
        XCTAssertFalse(StepNeeds.covers(step("b", .phrase, 0...3, .left, .rhythm, 100), both60), "One hand does not cover both")
        XCTAssertFalse(StepNeeds.covers(both60, step("b", .phrase, 2...4, .both, .rhythm, 60)), "Bar 5 was not played")
        XCTAssertFalse(StepNeeds.covers(both60, step("b", .perform, 0...3, .both, .rhythm, 60)), "Perform is never covered")
        XCTAssertFalse(StepNeeds.covers(step("b", .listen, 0...9, .both, .rhythm, 100), both60), "Listening covers nothing")
    }

    func testAPhraseThatComesBackIsNotAskedTwice() throws {
        // Bars 13–16 of Ode to Joy are bars 5–8 again.
        let ode = try song("ode-to-joy"), needs = StepNeeds(ode)
        let twin = needs.notNeeded(["p1.rh"])
        XCTAssertTrue(twin.contains("p3.rh"), "\(twin)")
        XCTAssertFalse(twin.contains("p1.rh"), "A ticked step is done, not \u{201C}not needed\u{201D}")
        XCTAssertFalse(needs.notNeeded(["p3.rh"]).contains("p1.rh"), "Only a later one is let off")
        XCTAssertEqual(needs.notNeeded([]), [])
        XCTAssertEqual(needs.notNeeded(["listen"]), [])
    }

    func testTheWholeSongLeavesListenAndPerform() {
        for s in Self.pack.songs {
            guard let whole = s.steps.first(where: { $0.kind == .wholeFull }) else { continue }
            let settled = StepNeeds(s).settled([whole.id])
            let left = s.steps.filter { !settled.contains($0.id) }.map(\.kind)
            XCTAssertTrue(left.allSatisfy { $0 == .listen || $0 == .perform }, "\(s.id): \(left)")
        }
    }

    func testTheAppSaysNotNeededAndNeverDone() throws {
        let ode = try song("ode-to-joy")
        var p = AppProgress(), s = SongProgress(songId: ode.id)
        s.completedSteps = ["listen", "whole.100"]; p.songs[ode.id] = s
        let far = s.far(in: ode)
        XCTAssertEqual(far.done, 2); XCTAssertEqual(far.total, ode.steps.count); XCTAssertEqual(far.settled, ode.steps.count - 1)
        XCTAssertEqual(far.line, "2 of \(ode.steps.count) steps done, \(ode.steps.count - 3) not needed")
        XCTAssertEqual(s.nextStep(in: ode)?.kind, .perform)
        XCTAssertFalse(SongShelves.isFinished(ode, p))
        s.completedSteps.insert(ode.steps.last!.id); p.songs[ode.id] = s
        XCTAssertTrue(SongShelves.isFinished(ode, p)); XCTAssertNil(s.nextStep(in: ode))
        XCTAssertFalse(s.far(in: ode).isAllDone)
        let row = try XCTUnwrap(ProgressCharts.songSteps(songs: [ode], progress: p).first)
        XCTAssertTrue(row.isFinished); XCTAssertEqual(row.text, "3 of \(ode.steps.count) steps, \(ode.steps.count - 3) not needed")
        // Every step ticked: the old words.
        s.completedSteps = Set(ode.steps.map(\.id))
        XCTAssertTrue(s.far(in: ode).isAllDone); XCTAssertEqual(s.far(in: ode).notNeeded, 0)
    }

    func testSongFinishedDoesNotClaimEveryStep() throws {
        let ode = try song("ode-to-joy"), needs = StepNeeds.of(ode)
        let before: Set<String> = ["listen", "whole.100"], perform = ode.steps.last!.id
        func said(_ b: Set<String>, _ a: Set<String>) -> String? {
            StepCelebration.message(stepId: perform, steps: ode.steps, completedNow: true, doneBefore: b, doneAfter: a, settled: needs.settled)
        }
        XCTAssertEqual(said(before, before.union([perform])), StepCelebration.songFinishedSome)
        let all = Set(ode.steps.map(\.id))
        XCTAssertEqual(said(all.subtracting([perform]), all), StepCelebration.songFinished)
        XCTAssertEqual(said([], ["listen"]), StepCelebration.stepDone)
        XCTAssertEqual(said(before.union([perform]), before.union([perform, "p0.rh"])), StepCelebration.stepDone, "Finished before: not said again")
    }

    func testAFoldedPhraseSaysWhatWasNotNeeded() throws {
        let ode = try song("ode-to-joy"), group = try XCTUnwrap(StepGroup.make(ode.steps).first { $0.heading == "Phrase 1" })
        XCTAssertEqual(group.summary(done: ["p0.rh"], notNeeded: ["p0.lh"]), "Phrase 1 · 1 of \(group.steps.count) done, 1 not needed")
        XCTAssertEqual(group.summary(done: ["p0.rh"]), "Phrase 1 · 1 of \(group.steps.count) done")
    }

    /// The Songs page asks for every song each time it is drawn.
    func testItCostsLittle() {
        var p = SongProgress(songId: "x")
        let one = processorSeconds { yardstick() }
        var most = 0.0
        for s in Self.pack.songs {
            p.completedSteps = Set(s.steps.prefix(s.steps.count / 2).map(\.id))
            _ = p.settled(in: s)
            most += processorSeconds { for _ in 0..<10 { _ = p.settled(in: s) } }
        }
        print("StepNeeds: every song ten times \(most), yardstick \(one)")
        XCTAssertLessThan(most, one * 40)
    }
}

/// The made-up learners, played through the app's own grader (docs/THE-APP-LEADS.md, "Checks").
final class LeadTrialTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    /// Every song with these learners: no rule broken, every sentence true, and for those who learn, every step reached.
    private func all(_ kinds: [LeadLearner.Kind], songs: [SongEntry] = LeadTrialTests.pack.songs, finishes: Bool, line: UInt = #line) -> [LeadLearner.Kind: (goes: Int, listed: Int)] {
        var out: [LeadLearner.Kind: (goes: Int, listed: Int)] = [:]
        let lock = NSLock(), work = songs.flatMap { s in kinds.map { (s, $0) } }
        var faults: [String] = []
        DispatchQueue.concurrentPerform(iterations: work.count) { i in
            let (song, kind) = work[i]
            guard let plan = LeadPlan.make(song) else { lock.lock(); faults.append("\(song.id): no lessons"); lock.unlock(); return }
            let t = LeadTrial(song, plan: plan, kind), settled = plan.needs.settled(t.done)
            let open = plan.lessons.filter { !t.progress.isDone($0, in: plan, settled: settled) }
            lock.lock(); defer { lock.unlock() }
            faults += t.faults.prefix(5).map { "\(song.id), \(kind.rawValue): \($0)" }
            if finishes, !open.isEmpty { faults.append("\(song.id), \(kind.rawValue): lessons \(open.map(\.number)) are left") }
            out[kind, default: (0, 0)].goes += t.goes; out[kind]!.listed += t.listed
        }
        XCTAssertEqual(faults, [], line: line)
        return out
    }

    func testThoseWhoPlayItRightNeedFewerGoesThanTheList() throws {
        let n = all([.right, .oneBar, .late], finishes: true)
        print("Goes, led and listed: \(n)")
        for k in [LeadLearner.Kind.right, .oneBar, .late] { XCTAssertLessThan(n[k]!.goes, n[k]!.listed, "\(k)") }
    }
    /// The slower learners take many more turns: every sort of song, not every song, and all of them in `pianotool lead`.
    private static let some = ["ode-to-joy", "minuet-in-g", "fur-elise", "clair-de-lune", "when-the-saints", "gymnopedie-1", "prelude-in-c", "greensleeves", "chopin-prelude-e-minor"]
    func testThoseWhoSlipGetThereToo() throws {
        let songs = Self.pack.songs.filter { Self.some.contains($0.id) }
        XCTAssertEqual(songs.count, Self.some.count)
        _ = all([.weakLeft, .uneven], songs: songs, finishes: true)
    }
    func testThoseWhoSlipAnywhereAreToldTheTruth() throws {
        _ = all([.lot, .worse], songs: Self.pack.songs.filter { Self.some.contains($0.id) }, finishes: false)
    }
    func testSongsFromChordsAreLedToo() throws {
        for way in ChordWay.allCases {
            var p = AppProgress()
            _ = try XCTUnwrap(p.finishChordSong("a", sheet: .example, way: way))
            _ = all(LeadLearner.Kind.allCases.filter { $0 != .lot && $0 != .worse }, songs: [try XCTUnwrap(p.chordSongs["a"]?.entry())], finishes: true)
        }
    }
    func testNothingIsProvenBossyOrOverPraised() throws {
        for id in ["ode-to-joy", "fur-elise"] {
            let song = try XCTUnwrap(Self.pack.songs.first { $0.id == id }), plan = try XCTUnwrap(LeadPlan.make(song))
            for kind in LeadLearner.Kind.allCases {
                for e in LeadTrial(song, plan: plan, kind).days.flatMap(\.entries) {
                    var said: [String]
                    switch e.now {
                    case .card(_, let w), .find(_, let w), .memory(_, let w): said = [w]
                    case .turn(let t): said = [t.line, t.why]
                    case .end(let x): said = [x.why] + x.lines
                    }
                    let text = said.joined(separator: " ").lowercased()
                    for w in ["measure", "proven", "great", "amazing", "well done", "perfect", "must", "wrong", "fail", "mistake", "!", "  ", ".."] { XCTAssertFalse(text.contains(w), "\(w): \(text)") }
                }
            }
        }
    }

    /// A sentence made false on purpose is caught: every one the checker reads, with another bar, number, speed or verdict in it.
    func testTheCheckerCatchesAFalseSentence() throws {
        let song = try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" }), plan = try XCTUnwrap(LeadPlan.make(song)), check = LeadCheck(plan)
        let swaps = [("bar 4", "bar 7"), ("Bar 4", "Bar 7"), ("bars 1–4", "bars 1–3"), ("Bars 1–4", "Bars 5–8"), ("60%", "80%"), ("left hand", "right hand"), ("First try", "Every note was there, but not yet on the beat"),
                     ("The rest went well", "Twice in a row without a slip"), ("three tries", "four tries"), ("twice in a row", "three times in a row"), ("One more makes two in a row", "Twice in a row without a slip"), ("bar 8", "bar 6"),
                     ("Another slip", "The third time"), ("No slips", "Only bar 2 had a slip"), ("waits for tomorrow", "had no slips"), ("until it comes twice in a row without a slip", "once without a slip"), ("once without a slip", "until it comes twice in a row without a slip"),
                     ("The keys went well last time", "Bar 2 stayed"), ("where", "for"), ("No slips.", "That is right.")]
        var tried: [String: Int] = [:]
        for kind in LeadLearner.Kind.allCases {
            let days = LeadTrial(song, plan: plan, kind).days.map(\.entries)
            XCTAssertEqual(check.faults(days), [])
            for (d, day) in days.enumerated() {
                for (i, e) in day.enumerated() {
                    for (a, b) in swaps where tried["\(kind) \(a)", default: 0] < 3 {
                        var x = e, changed = false
                        func swap(_ s: String) -> String { let t = s.replacingOccurrences(of: a, with: b); if t != s { changed = true }; return t }
                        switch e.now {
                        case .card(let c, let w): x.now = .card(c, why: swap(w))
                        case .find(let c, let w): x.now = .find(c, why: swap(w))
                        case .memory(let c, let w): x.now = .memory(c, why: swap(w))
                        case .turn(var t): t.line = swap(t.line); t.why = swap(t.why); x.now = .turn(t)
                        case .end(var n): n.why = swap(n.why); n.lines = n.lines.map(swap); x.now = .end(n)
                        }
                        guard changed else { continue }
                        tried["\(kind) \(a)", default: 0] += 1; tried[a, default: 0] += 1
                        var all = days; all[d][i] = x
                        XCTAssertFalse(check.faults(all).isEmpty, "“\(a)” → “\(b)” not caught: \(e.now)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(tried.keys.filter { k in swaps.contains { $0.0 == k } }.count, 11, "\(tried)")
    }
}
