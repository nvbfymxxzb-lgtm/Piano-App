import XCTest
import PianoCore

final class PitchCorrectionTests: XCTestCase {
    private let spec = AttemptSpec(songId: "test", firstMeasure: 0, lastMeasure: 1,
                                   hand: .right, mode: .wait, tempoPercent: 100, helpLevel: "some")

    private func run(_ score: Score, _ notes: [Int]) -> AttemptReport {
        var w = WaitModeSession(timeline: score.timeline(passage: score.wholePassage), hand: .right)
        for (i, p) in notes.enumerated() { _ = w.handle(.noteOn(p, at: Int64(i * 30_000), seq: Int64(i))) }
        return w.report()
    }

    func testRepeatedSlipAndHonestPraise() throws {
        let score = try tiny("C4:h C4 | E4:w")
        let slip = run(score, [60, 61, 60, 64])
        let target = try XCTUnwrap(PitchCorrection.choose(slip, spec: spec, previous: nil))
        XCTAssertEqual(target.key, score.timeline(passage: score.wholePassage).attacks[1].matchKey)
        XCTAssertEqual(target.expected, 60)
        XCTAssertEqual(target.played, 61)
        XCTAssertFalse(target.repeated)
        XCTAssertTrue(try XCTUnwrap(PitchCorrection.choose(slip, spec: spec, previous: target)).repeated)
        XCTAssertFalse(target.fixed(in: slip, playing: spec)) // wait eventually records a hit too
        let correct = run(score, [60, 60, 64])
        XCTAssertTrue(target.fixed(in: correct, playing: spec))
        var changed = spec
        changed.hand = .both
        XCTAssertFalse(target.fixed(in: correct, playing: changed))
        XCTAssertFalse(try XCTUnwrap(PitchCorrection.choose(slip, spec: changed, previous: target)).repeated)
        XCTAssertNil(PitchCorrection.choose(correct, spec: spec, previous: target))
    }

    func testTwoCleanTakesAfterASlipAndReleaseBetweenTakes() throws {
        let score = try tiny("G4:w | C4:h D4", "G2:w | C3:w")
        let t = try XCTUnwrap(PitchCorrection.choose(run(score, [67, 61, 61, 60, 62]), spec: spec, previous: nil))
        XCTAssertTrue(t.repeated)
        var d = try XCTUnwrap(PitchDrill(score: score, target: t, tolerances: Tolerances()))
        XCTAssertEqual(d.timeline.measureIndexes, [1])
        XCTAssertEqual(d.timeline.tempoPercent, 70)
        XCTAssertEqual(d.attacks.map(\.midi), [60,62])
        func take() { d.play(60, timeUs: 1); d.play(62, timeUs: 2) }
        take()
        take()
        XCTAssertEqual(d.clean, 1)
        d.release()
        d.play(63, timeUs: 0)
        XCTAssertEqual(d.clean, 0)
        XCTAssertEqual(d.due, [60])
        take()
        d.release()
        XCTAssertEqual(d.clean, 0)
        take()
        d.release()
        d.play(60, timeUs: 0)
        d.restart() // partial bar lost on disconnect
        XCTAssertEqual(d.due, [60])
        XCTAssertEqual(d.clean, 1)
        take()
        XCTAssertFalse(d.finished)
        d.release()
        XCTAssertTrue(d.finished)
        XCTAssertTrue(d.due.isEmpty)
    }

    func testInTimeMissAndSlowerTempo() throws {
        let s = try tiny("C4:h D4 | E4:w")
        var original = spec
        original.mode = .rhythm
        original.tempoPercent = 80
        let timeline = s.timeline(passage: s.wholePassage, tempoPercent: 80)
        let events = play(timeline)
        let miss = RhythmEvaluator.evaluate(timeline: timeline, hand: .right, events: events.filter { $0.pitch != 62 })
        let target = try XCTUnwrap(PitchCorrection.choose(miss, spec: original, previous: nil))
        XCTAssertNil(target.played)
        XCTAssertEqual(target.expected, 62)
        let d = try XCTUnwrap(PitchDrill(score: s, target: target, tolerances: Tolerances()))
        XCTAssertEqual(d.timeline.tempoPercent, 55)
        let clean = RhythmEvaluator.evaluate(timeline: timeline, hand: .right, events: events)
        XCTAssertTrue(target.fixed(in: clean, playing: original))
        var late = clean
        let i = try XCTUnwrap(late.evaluations.firstIndex { $0.expectedMidi == 62 })
        late.evaluations[i].classification = .late
        XCTAssertFalse(target.fixed(in: late, playing: original))
        XCTAssertNil(PitchCorrection.choose(late, spec: original, previous: nil))
        var changed = original
        changed.tempoPercent = 100
        XCTAssertFalse(target.fixed(in: clean, playing: changed))
        XCTAssertNil(PitchDrill(score: s, target: target, tolerances: Tolerances(), kept: []))
    }

    func testNoCreditForInterruptedOrRewoundAttempts() throws {
        let s = try tiny("C4:w | E4:w")
        var r = run(s, [62, 60, 64])
        r.rewound = true
        XCTAssertNil(PitchCorrection.choose(r, spec: spec, previous: nil))
        r.rewound = false
        for result in [AttemptResult.interrupted, .inconclusive] {
            r.result = result
            XCTAssertNil(PitchCorrection.choose(r, spec: spec, previous: nil))
        }
    }

    func testChordMustBeTogetherWhenStrict() throws {
        let s = try tiny("[C4 E4]:w | G4:w")
        let t = try XCTUnwrap(PitchCorrection.choose(run(s, [61,60,64,67]), spec: spec, previous: nil))
        var d = try XCTUnwrap(PitchDrill(score: s, target: t, tolerances: Tolerances()))
        d.play(60, timeUs: 0)
        d.play(64, timeUs: 500_000)
        d.play(60, timeUs: 510_000)
        d.release()
        XCTAssertEqual(d.clean, 0)
        d.play(60, timeUs: 600_000)
        d.play(64, timeUs: 610_000)
        XCTAssertEqual(d.clean, 1)
    }
}
