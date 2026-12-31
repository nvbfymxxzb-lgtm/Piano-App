import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

/// The one line about resting the hands (docs/technique/RESEARCH-ADDITIONS.md, part 2).
final class TimeAtPianoTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    func testTwentyMinutesWithoutAPauseOfFive() {
        let start = Date(timeIntervalSince1970: 1_798_000_000)
        func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }
        var t = TimeAtPiano()
        XCTAssertFalse(t.needsRest(at: start))
        for m in stride(from: 0.0, through: 20, by: 0.5) { t.played(at: at(m)) }
        XCTAssertFalse(t.needsRest(at: at(20)), "more than twenty, not twenty")
        XCTAssertTrue(t.needsRest(at: at(20.1)))
        // Two lessons add up over a pause of four minutes.
        t.played(at: at(24)); XCTAssertTrue(t.needsRest(at: at(24)))
        // Five minutes away begin it again.
        XCTAssertFalse(t.needsRest(at: at(29)))
        t.played(at: at(29)); XCTAssertFalse(t.needsRest(at: at(29)))
        for m in stride(from: 29.0, through: 50, by: 1) { t.played(at: at(m)) }
        XCTAssertTrue(t.needsRest(at: at(50)))
        // A clock put back is no long stretch.
        t.played(at: at(10)); XCTAssertFalse(t.needsRest(at: at(10)))
    }

    func testTheLineStandsByItselfOnTheLastPageOnly() throws {
        XCTAssertEqual(TimeAtPiano.restLine, "More than twenty minutes at the piano without a break. Rest your hands for about five before you play more.")
        let ode = try XCTUnwrap(LeadPlan.make(try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" })))
        for isLong in [false, true] {
            var s = try XCTUnwrap(LeadSession(plan: ode, progress: LeadProgress(), done: [], today: "day 1"))
            s.needsRest = isLong
            loop: while true {
                switch s.now {
                case .end: break loop
                case .turn(let t) where t.ask.isGraded: s.played(LeadResult(passed: true), seconds: 10, ticked: [])
                default: s.went(seconds: 5)
                }
            }
            guard case .end(let e) = s.now else { return XCTFail() }
            XCTAssertEqual(e.rest, isLong ? TimeAtPiano.restLine : nil)
            XCTAssertFalse(e.lines.contains(TimeAtPiano.restLine))
            XCTAssertEqual(LeadCheck(ode).faults([s.log + [LeadEntry(now: s.now, lesson: 1, did: .went, places: [:])]]), [])
            var other = e; other.rest = "Stop now."
            if isLong { XCTAssertEqual(LeadCheck(ode).faults([s.log + [LeadEntry(now: .end(other), lesson: 1, did: .went, places: [:])]]).count, 1) }
        }
        let songs = Self.pack.songs, plans = WholeTrial.Plans()
        for isLong in [false, true] {
            var s = WholeLessonSession(length: .ten, songs: songs, progress: AppProgress(), saved: WholeLessonProgress(), now: Date(timeIntervalSince1970: 1_798_000_000), plans: { plans.of($0) })
            s.needsRest = isLong
            while !s.isEnd { s.skipPart() }
            guard case .end(let e) = s.asked.now else { return XCTFail() }
            XCTAssertEqual(e.rest, isLong ? TimeAtPiano.restLine : nil); XCTAssertFalse(e.lines.contains(TimeAtPiano.restLine))
        }
        // In today's lesson the end of the whole lesson says it, and the song's lesson inside it does not.
        var said = 0, quiet = 0
        for learner in [WholeLearner.ordinary, .five] {
            let t = WholeTrial(learner, songs: Self.pack.songs, days: 10)
            XCTAssertEqual(t.faults, [])
            for day in t.days {
                if case .end(let e)? = day.end?.now { if e.rest == nil { quiet += 1 } else { said += 1 } }
                for e in day.lead { if case .end(let x) = e.now { XCTAssertNil(x.rest) } }
            }
        }
        XCTAssertGreaterThan(quiet, 0)
        print("The line about resting: \(said) of \(said + quiet) made-up lessons, one a day")
    }
}
