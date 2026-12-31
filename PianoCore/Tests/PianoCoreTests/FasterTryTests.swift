import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

/// The one faster try of a lesson (docs/technique/RESEARCH-ADDITIONS.md, part 4).
final class FasterTryTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    private static let ode = pack.songs.first { $0.id == "ode-to-joy" }.flatMap { LeadPlan.make($0) }!

    /// The lesson about bars 1 to 4, up to its turn with the beat at 60%; `slips` make that turn one that did not pass.
    private struct Desk {
        var s = LeadSession(plan: FasterTryTests.ode, progress: LeadProgress(), done: [], today: "day 1")!
        var ticks: Set<String> = []
        var turn: LeadTurn? { if case .turn(let t) = s.now { return t }; return nil }
        mutating func go(slips: [Int] = [], passed: Bool? = nil, counts: Bool = true, seconds: Double = 10) {
            while case let n = s.now { if case .end = n { return }; if case .turn(let t) = n, t.ask.isGraded { break }; s.went(seconds: 5) }
            guard let t = turn else { return }
            var r = LeadResult(passed: passed ?? slips.isEmpty)
            r.counts = counts
            for b in slips { r.slips[b, default: 0] += 1 }
            if r.passed, r.counts, let id = t.step { ticks.insert(id) }
            s.played(r, seconds: seconds, ticked: ticks)
        }
        /// Up to the faster try at bar 4.
        static func atTry() -> Desk {
            var d = Desk()
            while d.turn?.ask.mode != .rhythm { d.go(); while case .card = d.s.now { d.s.went() }; while case .find = d.s.now { d.s.went() }; while case .memory = d.s.now { d.s.went() } }
            d.go(slips: [3])
            d.go(); d.go()
            return d
        }
    }

    func testAfterTwiceInARowTheBarComesOnceFaster() throws {
        var d = Desk.atTry()
        let t = try XCTUnwrap(d.turn)
        XCTAssertEqual(t.ask.kind, .faster); XCTAssertEqual(t.ask.bars, 3...3); XCTAssertEqual(t.ask.percent, 80); XCTAssertEqual(t.ask.mode, .rhythm)
        XCTAssertEqual(t.why, "Twice in a row without a slip. Now once faster, just to feel it. A slip here does not count.")
        XCTAssertEqual(t.line, "Only bar 4, faster, at 80% speed.")
        XCTAssertEqual(t.demos, [LeadDemo(bars: 3...3, hand: .both, percent: 80)], "the app plays it first at that speed")
        XCTAssertNil(t.step)
        d.go()
        XCTAssertEqual(d.turn?.ask.kind, .around); XCTAssertEqual(d.turn?.ask.percent, 60); XCTAssertEqual(d.turn?.ask.bars, 2...3)
        // Once in a lesson.
        d.go(slips: [2, 3]); while d.turn?.ask.place != nil { XCTAssertNotEqual(d.turn?.ask.kind, .faster); d.go() }
    }

    func testWhatItSaysAfterIt() {
        for (slips, passed, words) in [([], true, "No slips, and faster."), ([], false, "Every note was there."), ([3], false, "That was only a try."), ([3], true, "That was only a try.")] as [([Int], Bool, String)] {
            var d = Desk.atTry()
            d.go(slips: slips, passed: passed)
            XCTAssertEqual(d.turn?.why, words + " Now at 60% speed again.")
        }
    }

    /// The line, at both speeds.
    func testTheLineAtFullSpeed() {
        let words = LeadWords(plan: Self.ode)
        XCTAssertEqual(words.line(LeadAsk(.faster, 3...3, .both, .rhythm, 100, place: 3...3), nil, rights: 0), "Only bar 4, faster, at full speed.")
        XCTAssertEqual(LeadSession.fasterFrom, [60: 80, 70: 100])
    }

    /// Four slips in it change nothing: no bar waits, no dots come back, nothing slipped, and it is not asked again.
    func testASlipInItLeavesNothingBehind() throws {
        for slips in [[], [3], [3, 3, 3, 3]] {
            var d = Desk.atTry()
            let was = d.s.state, ask = try XCTUnwrap(d.turn?.ask), ticks = d.ticks
            d.go(slips: slips)
            XCTAssertEqual(LeadTrial.kept(was, d.s.state, ask), [], "\(slips)")
            XCTAssertEqual(d.s.state.places["3"]?.goes, was.places["3"]!.goes + 1, "it is one of the ten goes")
            XCTAssertEqual(d.s.state.places["3"]?.tries, was.places["3"]?.tries, "and none of the tries before it came twice in a row")
            XCTAssertEqual(d.s.state.seconds, was.seconds + 10)
            XCTAssertEqual(d.ticks, ticks); XCTAssertTrue(d.s.state.left.isEmpty)
        }
    }

    /// Stopped or passed over: the same turn waits, or the calm version comes.
    func testStoppedOrPassedOver() {
        var d = Desk.atTry()
        d.go(counts: false)
        XCTAssertEqual(d.turn?.ask.kind, .faster)
        for change in [{ $0.skip() }, { $0.slower() }] as [(inout LeadSession) -> Void] {
            var d = Desk.atTry()
            change(&d.s)
            XCTAssertEqual(d.turn?.ask.kind, .around); XCTAssertEqual(d.turn?.ask.percent, 60)
        }
        d.s.leaveOutFaster()
        XCTAssertEqual(d.turn?.ask.kind, .around); XCTAssertEqual(d.turn?.why, "Twice in a row without a slip.")
    }

    /// The cloud build's scripted lesson plays every note of bar 4 a key too high, once: the real grader says no to that turn.
    func testWhatTheScriptPlaysDoesNotPass() throws {
        let score = try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" }).score
        let line = score.timeline(passage: score.passage(measures: 0, 3), tempoPercent: 60)
        let report = RhythmEvaluator.evaluate(timeline: line, hand: .both, events: line.attacks.map { .noteOn($0.midi + ($0.measureIndex == 3 ? 1 : 0), at: $0.timeUs) }, tolerances: Tolerances())
        XCTAssertNotEqual(report.result, .pass)
        let r = LeadResult(report, LeadAsk(.route, 0...3, .both, .rhythm, 60), timeline: line, score: score)
        XCTAssertFalse(r.passed); XCTAssertEqual(Set(r.slips.keys), [3])
    }

    /// Closed and opened again it is at the same turn, and still only once.
    func testItIsSavedWithItsPlace() throws {
        let d = Desk.atTry()
        let kept = try JSONDecoder().decode(LeadProgress.self, from: JSONEncoder().encode(d.s.state))
        XCTAssertEqual(kept, d.s.state); XCTAssertTrue(kept.hadFaster)
        let again = try XCTUnwrap(LeadSession(plan: Self.ode, progress: kept, done: d.ticks, today: "day 1"))
        guard case .turn(let t) = again.now else { return XCTFail() }
        XCTAssertEqual(t.ask.kind, .faster)
        // What was saved before there was such a thing reads as it did.
        let old = try JSONDecoder().decode(LeadProgress.self, from: Data(#"{"lesson": "a", "places": {"3": {"slips": 1, "goes": 2, "tried": [], "rightHand": 0, "leftHand": 0, "isRight": true}}}"#.utf8))
        XCTAssertFalse(old.hadFaster); XCTAssertEqual(old.places["3"]?.tries, 2)
    }

    /// Not where the bar needed something easier, not with the beat waiting, not on the look back of a new day.
    func testItComesOnlyWhereTheSlowTriesWentWell() {
        var d = Desk()
        while d.turn?.ask.mode != .rhythm { d.go(); while d.turn == nil { d.s.went() } }
        d.go(slips: [3])
        for _ in 0..<3 { d.go(slips: [3]) }
        while d.turn?.ask.place == [3, 3] { XCTAssertNotEqual(d.turn?.ask.kind, .faster); d.go() }
        // Nor when that was before the beat came: something easier once in this lesson is enough.
        var h = Desk()
        while h.turn?.ask.hand != .both { h.go(); while h.turn == nil { h.s.went() } }
        XCTAssertEqual(h.turn?.ask.mode, .wait)
        for _ in 0..<3 { h.go(slips: [3]) }
        XCTAssertTrue(h.s.state.eased.contains(3), "both hands of bar 4 needed something easier")
        var n = 0
        while h.turn?.ask.mode != .rhythm || h.turn?.ask.kind != .route {
            if h.turn == nil { h.s.went() } else { h.go() }
            n += 1
            guard n < 30 else { return XCTFail("the beat never came") }
        }
        h.go(slips: [3]); XCTAssertEqual(h.turn?.ask.place, [3, 3])
        while h.turn?.ask.place != nil { XCTAssertNotEqual(h.turn?.ask.kind, .faster); h.go() }
        // As slowly as you like there is no speed to raise.
        var e = Desk()
        e.go(slips: [3]); e.go(); e.go()
        XCTAssertEqual(e.turn?.ask.mode, .wait); XCTAssertNotEqual(e.turn?.ask.kind, .faster)
    }

    // MARK: The song's records, the reviews and the level

    /// The minutes, and nothing else: also a whole song of one line at full speed, which as a run would begin its reviews and
    /// raise the learner's level.
    func testItNeverReachesTheSongsRecordsTheReviewsOrTheLevel() throws {
        let songs = Self.pack.songs, song = try XCTUnwrap(songs.first { $0.level == 5 }), now = Date(timeIntervalSince1970: 1_798_000_000)
        var p = AppProgress()
        p.songs[song.id] = { var s = SongProgress(songId: song.id); s.completedSteps = [song.steps[0].id]; return s }()
        p.recordPracticeTime(seconds: 60, gradedRun: true, now: now)
        let was = p
        p.recordTry(seconds: 7, now: now)
        XCTAssertEqual(p.practiceSeconds, was.practiceSeconds + 7)
        XCTAssertEqual(p.practiceLog.entries.last?.seconds, was.practiceLog.entries.last!.seconds + 7)
        XCTAssertEqual(p.practiceLog.entries.last?.gradedRuns, was.practiceLog.entries.last?.gradedRuns)
        XCTAssertEqual(SongShelves.level(songs: songs, progress: p), SongShelves.level(songs: songs, progress: was))
        var same = p; same.practiceSeconds = was.practiceSeconds; same.practiceLog = was.practiceLog
        XCTAssertEqual(same, was, "songs, reviews, skills, steps, technique: all as before")
        // The same bars as an ordinary run would do all of that, so the test means something.
        let whole = LeadAsk(.route, 0...(song.score.measures.count - 1), .both, .rhythm, 100)
        let line = song.score.timeline(passage: song.score.wholePassage, tempoPercent: 100)
        let report = RhythmEvaluator.evaluate(timeline: line, hand: .both, events: line.attacks.map { PerformanceEvent.noteOn($0.midi, at: $0.timeUs) }, tolerances: Tolerances())
        XCTAssertEqual(report.result, .pass)
        WholeTrial.save(&p, song: song, step: nil, ask: whole, report: report, seconds: 7, now: now)
        XCTAssertGreaterThan(SongShelves.level(songs: songs, progress: p), SongShelves.level(songs: songs, progress: was))
    }

    /// Weeks of whole lessons: every run in the songs' records is a turn that is not a faster try, and some of those came.
    func testTheRunsCountedAreAllTheOthers() {
        var tries = 0
        for learner in [WholeLearner.weakLeft, .ordinary, .worse] {
            let t = WholeTrial(learner, songs: Self.pack.songs, song: "minuet-in-g", days: 14)
            XCTAssertEqual(t.faults, [])
            var runs = 0
            for e in t.days.flatMap(\.entries) {
                guard case .played(_, _, true) = e.did else { continue }
                switch e.moment.now {
                case .lead(.turn(let x)): if x.ask.isOnlyATry { tries += 1 } else { runs += 1 }
                case .review, .spot, .passage: runs += 1
                default: break
                }
            }
            // The time of the day never comes between the try and the calm turn after it.
            for day in t.days {
                for (i, e) in day.entries.enumerated() {
                    guard case .lead(.turn(let x)) = e.moment.now, x.ask.isOnlyATry, case .played(_, _, true) = e.did else { continue }
                    guard i + 1 < day.entries.count, case .lead(.turn(let next)) = day.entries[i + 1].moment.now else { XCTFail("\(learner), day \(day.number): nothing after the faster try"); continue }
                    XCTAssertTrue(next.ask.first <= x.ask.first && next.ask.last >= x.ask.last && next.ask.hand == x.ask.hand && next.ask.percent < x.ask.percent, "\(learner), day \(day.number): \(next.line)")
                }
            }
            XCTAssertEqual(t.kept.songs.values.reduce(0) { $0 + $1.gradedRuns }, runs, "\(learner)")
        }
        XCTAssertGreaterThan(tries, 0)
    }

    /// An untrue word about it is found.
    func testTheCheckerReadsItsSentences() throws {
        for (slips, passed) in [([], true), ([], false), ([3], false)] as [([Int], Bool)] {
            var d = Desk.atTry()
            d.go(slips: slips, passed: passed); d.go()
            let check = LeadCheck(Self.ode), log = d.s.log
            XCTAssertEqual(check.faults([log]), [])
            for (from, to) in [("faster, at 80%", "faster, at full"), ("Only bar 4, faster", "Only bar 3, faster"), ("Now once faster, just to feel it", "Now once slower, just to feel it"), ("at 60% speed again", "at 80% speed again"),
                               ("No slips, and faster", "That was only a try"), ("Every note was there", "No slips, and faster"), ("That was only a try", "Every note was there")] {
                for i in log.indices {
                    guard case .turn(var t) = log[i].now, (t.why + t.line).contains(from), t.ask.kind == .faster || i > 0 && { if case .turn(let u) = log[i - 1].now { return u.ask.kind == .faster }; return false }() else { continue }
                    t.why = t.why.replacingOccurrences(of: from, with: to); t.line = t.line.replacingOccurrences(of: from, with: to)
                    var x = log; x[i].now = .turn(t)
                    XCTAssertFalse(check.faults([x]).isEmpty, "“\(to)” went unnoticed")
                }
            }
        }
    }
}
