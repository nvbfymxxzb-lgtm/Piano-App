import XCTest
@testable import MusicModel
@testable import PracticeEngine

/// Audit B11: a wrong key in Wait for me is shown on the note that was due when it was played.
final class SlipMarksTests: XCTestCase {
    func testAWrongKeySitsOnTheNoteThatWasDue() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4:w")
        let t = s.timeline(passage: s.wholePassage)
        var w = WaitModeSession(timeline: t, hand: .right)
        _ = w.handle(.noteOn(60, at: 0, seq: 1))
        _ = w.handle(.noteOn(65, at: 10, seq: 2))   // F while D is due
        for (i, p) in [62, 64, 65, 67].enumerated() { _ = w.handle(.noteOn(p, at: Int64(20 + i), seq: Int64(3 + i))) }
        let r = w.report()
        XCTAssertEqual(r.result, .pass)
        let slips = SlipMarks.make(r)
        XCTAssertEqual(slips.count, 1)
        let d = try XCTUnwrap(t.attacks(for: .right).first { $0.midi == 62 })
        XCTAssertEqual(slips.first?.matchKey, d.matchKey, "on the D, not the C before it or the E after")
        XCTAssertEqual(slips.first?.playedMidi, 65)
        XCTAssertEqual(slips.first?.expectedMidi, 62)
    }

    func testACleanRunHasNoSlipsAndAStoppedRunPlacesTheLastOne() throws {
        let s = try tiny("C4:q D4 E4 F4")
        let t = s.timeline(passage: s.wholePassage)
        var clean = WaitModeSession(timeline: t, hand: .right)
        for (i, p) in [60, 62, 64, 65].enumerated() { _ = clean.handle(.noteOn(p, at: Int64(i), seq: Int64(i + 1))) }
        XCTAssertEqual(SlipMarks.make(clean.report()), [])
        var stopped = WaitModeSession(timeline: t, hand: .right)
        _ = stopped.handle(.noteOn(60, at: 0, seq: 1))
        _ = stopped.handle(.noteOn(61, at: 5, seq: 2))   // C sharp while D is due, then the run stops
        let slips = SlipMarks.make(stopped.report())
        XCTAssertEqual(slips.map(\.expectedMidi), [62], "the missed D carries the slip")
    }
}
