import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

final class ExcludedSpanGradingTests: XCTestCase {
    /// A very wide opening chord makes the entire printed bar unscored. Its later chords
    /// share several keys with the first chord of bar 18.
    func testClairDeLunePlayingOrSkippingBar17IsNeutral() throws {
        let song = try XCTUnwrap(ContentPack.loadBundled().songs.first { $0.id == "clair-de-lune" })
        let score = song.score
        let bar = try XCTUnwrap(score.measures.first { $0.number == "17" }?.index)
        for passage in [score.passage(measures: bar - 1, bar + 1), score.passage(measures: bar, bar)] {
            let t = score.timeline(passage: passage)
            XCTAssertEqual(t.attacks.filter { $0.unscored }.count, 39)
            for hand in [HandSelection.both, .left, .right] {
                let notes = t.attacks(for: hand)
                let scored = notes.filter { !$0.unscored }
                for includeBar in [false, true] {
                    let played = includeBar ? notes : scored
                    let events = renumber(played.map { .noteOn($0.midi, at: $0.timeUs) })
                    var wait = WaitModeSession(timeline: t, hand: hand)
                    for e in events {
                        if case .chordTooSpread = wait.handle(e) {
                            XCTFail("An excluded chord started the clock for the following chord")
                        }
                    }
                    XCTAssertTrue(wait.isFinished)
                    let rhythm = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)
                    for r in [wait.report(), rhythm] {
                        let context = "\(hand), played bar 17 = \(includeBar), \(r.mode)"
                        XCTAssertEqual(r.excludedCount, notes.count - scored.count, context)
                        XCTAssertEqual(r.scoredCount, scored.count, context)
                        XCTAssertEqual(r.matchedCount, scored.count, context)
                        XCTAssertEqual(r.mistakeCount, 0, context)
                        XCTAssertTrue(r.troubleMeasures.isEmpty, context)
                        XCTAssertFalse(r.assisted, context)
                        // Even with its neighbours, more than a tenth of this passage is ungraded.
                        XCTAssertEqual(r.result, .inconclusive, context)
                    }
                }
            }
        }
    }

    private func threeBars() throws -> Score {
        var score = try tiny("C4:w | G4:w | A4:h B4")
        score.unscoredMeasures = [1]
        return score
    }

    func testInTimeSetsAsideOnlyTheWrittenStrikeNearItsTime() throws {
        let score = try threeBars()
        let t = score.timeline(passage: score.wholePassage)
        let skipped = try XCTUnwrap(t.attacks.first { $0.unscored })
        let played = play(t)
        for extra in [PerformanceEvent.noteOn(67, at: skipped.timeUs + 50_000),
                      .noteOn(67, at: t.measureStartsUs[2]), .noteOn(68, at: t.measureStartsUs[2])] {
            let r = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: renumber(played + [extra]))
            XCTAssertEqual(r.extraCount, 1)
            XCTAssertEqual(r.matchedCount, 3)
        }
        // G4 belongs in bar 2. Playing it in place of A4 in bar 3 is still a mistake.
        let wrong = played.filter { $0.pitch != 69 } + [.noteOn(67, at: t.measureStartsUs[2])]
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: renumber(wrong))
        XCTAssertEqual(r.wrongCount, 1)
        XCTAssertEqual(r.mistakeCount, 1)
        XCTAssertEqual(r.troubleMeasures, [2])
    }

    func testWaitKeepsRealMistakesAndDoesNotRequireTheUnscoredBar() throws {
        let score = try threeBars()
        let t = score.timeline(passage: score.wholePassage)
        var wait = WaitModeSession(timeline: t, hand: .both)
        // Wait for me has no fixed tempo. Play the intervening G well after its written time.
        _ = wait.handle(.noteOn(60, at: 0, seq: 1))
        _ = wait.handle(.noteOn(67, at: 8_000_000, seq: 2))
        XCTAssertEqual(wait.remainingPitches, [69])
        XCTAssertEqual(wait.wrongOnCurrent, 0)
        XCTAssertEqual(wait.handle(.noteOn(68, at: 8_500_000, seq: 3)), .wrong(midi: 68, octaveError: false))
        _ = wait.handle(.noteOn(69, at: 9_000_000, seq: 4))
        // Now inside the next bar, the previously excluded pitch is a real wrong key again.
        XCTAssertEqual(wait.handle(.noteOn(67, at: 9_500_000, seq: 5)), .wrong(midi: 67, octaveError: false))
        _ = wait.handle(.noteOn(71, at: 10_000_000, seq: 6))
        XCTAssertTrue(wait.isFinished)
        XCTAssertEqual(wait.report().wrongCount, 2)
    }

    func testNearbyRepeatUsesClosestStartEvenAcrossTheBoundary() throws {
        var score = try tiny("C4:q C4 C4 C4 | C4:w", tempo: 120)
        score.unscoredMeasures = [0]
        let t = score.timeline(passage: score.wholePassage)
        let last = try XCTUnwrap(t.attacks.last { $0.unscored })
        let required = try XCTUnwrap(t.attacks.last)
        var limits = Tolerances()
        limits.acceptUs = required.timeUs - last.timeUs + 1
        let live = LiveMatch(timeline: t, hand: .right)
        for a in [last, required] {
            let event = PerformanceEvent.noteOn(60, at: a.timeUs, seq: 1)
            let result = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: [event], tolerances: limits)
            XCTAssertEqual(result.missedCount, a.unscored ? 1 : 0)
            XCTAssertEqual(result.extraCount, 0)
            XCTAssertEqual(live.nearest(pitch: 60, timeUs: a.timeUs, windowUs: limits.acceptUs, excluding: [])?.id,
                           a.unscored ? nil : required.id)
        }
    }

    func testRewindDropsOptionalPressesButKeepsTheWrittenExclusion() throws {
        let score = try threeBars()
        var wait = WaitModeSession(timeline: score.timeline(passage: score.wholePassage), hand: .both)
        _ = wait.handle(.noteOn(60, at: 0, seq: 1))
        _ = wait.handle(.noteOn(67, at: 2_000_000, seq: 2))
        XCTAssertTrue(wait.rewind(toTimeUs: 0))
        XCTAssertEqual(wait.report().excludedCount, 1)
        XCTAssertFalse(wait.report().evaluations.contains { $0.observedSeqs.contains(2) })
    }

    func testOldRecordingsStillReproduceBothGrades() throws {
        let score = try threeBars()
        let t = score.timeline(passage: score.wholePassage)
        let events = play(t)
        var wait = WaitModeSession(timeline: t, hand: .both, grader: "eval-3")
        for e in events { _ = wait.handle(e) }
        let rhythm = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events, grader: "eval-3")
        for original in [wait.report(grader: "eval-3"), rhythm] {
            XCTAssertEqual(original.mistakeCount, 1, "Old graders counted the unscored G as a mistake")
            var header = TraceHeader(songId: "test", passage: score.wholePassage, hand: .both, mode: original.mode,
                                     tempoPercent: 100, tolerances: Tolerances(), score: score, originalReport: original)
            header.evaluatorVersion = "eval-3"
            let replay = try XCTUnwrap(Replay.run(PerformanceTrace(header: header, events: events), fallbackScore: nil))
            XCTAssertEqual(replay.matchesOriginal, true)
        }
    }
}
