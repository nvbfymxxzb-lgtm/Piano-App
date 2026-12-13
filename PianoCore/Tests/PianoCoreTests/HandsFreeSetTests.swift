import XCTest
import PianoCore

final class HandsFreeSetTests: XCTestCase {
    private let start = AttemptSpec(songId: "test", firstMeasure: 0, lastMeasure: 1, hand: .right,
                                    mode: .rhythm, tempoPercent: 60, helpLevel: "some")

    private func grade(_ spec: AttemptSpec, miss: Bool = false) throws -> AttemptReport {
        let score = try tiny("C4:h D4 | E4:w")
        let t = score.timeline(passage: score.wholePassage, tempoPercent: spec.tempoPercent)
        return RhythmEvaluator.evaluate(timeline: t, hand: spec.hand,
                                        events: play(t).filter { !miss || $0.pitch != 62 })
    }

    func testRealGradesAdvanceInFivesAndStopAtExactGoal() throws {
        var set = try XCTUnwrap(HandsFreeSet(start: start, goal: 68))
        for speed in [60, 60, 65, 65, 68, 68] {
            XCTAssertNil(set.end)
            var expected = start
            expected.tempoPercent = speed
            XCTAssertEqual(set.next, expected)
            set.record(try grade(expected), played: expected, heardNotes: true, repeatedPitch: false)
        }
        XCTAssertEqual(set.end, .goal)
        XCTAssertTrue(set.message.contains("68%"))
        set.record(try grade(start), played: start, heardNotes: true, repeatedPitch: false)
        XCTAssertEqual(set.takes, 6)
    }

    func testLateAssistedOrMissedRunBreaksStreak() throws {
        let clean = try grade(start)
        var late = clean, assisted = clean
        late.onTimeCount -= 1
        assisted.assisted = true
        for slip in [late, assisted, try grade(start, miss: true)] {
            var set = try XCTUnwrap(HandsFreeSet(start: start, goal: 60))
            for report in [clean, slip, clean] {
                set.record(report, played: start, heardNotes: true, repeatedPitch: false)
            }
            XCTAssertNil(set.end)
            XCTAssertEqual(set.streak, 1)
            set.record(clean, played: start, heardNotes: true, repeatedPitch: false)
            XCTAssertEqual(set.end, .goal)
        }
    }

    func testRepeatedNoteHandsOffToPitchCorrection() throws {
        let miss = try grade(start, miss: true)
        var set = try XCTUnwrap(HandsFreeSet(start: start, goal: 80))
        var target: PitchCorrection?
        for _ in 1...2 {
            target = PitchCorrection.choose(miss, spec: start, previous: target)
            set.record(miss, played: start, heardNotes: true, repeatedPitch: target?.repeated == true)
        }
        XCTAssertEqual(target?.expected, 62)
        XCTAssertEqual(set.takes, 2)
        XCTAssertEqual(set.end, .fixNote)
    }

    func testNoInputOrSixUnsuccessfulTriesEndTheSet() throws {
        var empty = try XCTUnwrap(HandsFreeSet(start: start, goal: 80))
        let miss = try grade(start, miss: true)
        empty.record(miss, played: start, heardNotes: false, repeatedPitch: true)
        XCTAssertEqual(empty.end, .noInput)
        XCTAssertEqual(empty.message, "No notes heard in that run, so hands-free practice stopped.")
        // Nothing in the bars to grade: the set ends without claiming that nothing was played.
        var nothing = miss
        nothing.scoredCount = 0
        var blank = try XCTUnwrap(HandsFreeSet(start: start, goal: 80))
        blank.record(nothing, played: start, heardNotes: true, repeatedPitch: false)
        XCTAssertEqual(blank.end, .interrupted)
        var set = try XCTUnwrap(HandsFreeSet(start: start, goal: 80))
        for _ in 1...6 {
            XCTAssertNil(set.end)
            set.record(miss, played: start, heardNotes: true, repeatedPitch: false)
        }
        XCTAssertEqual(set.end, .takeABreak)
    }

    func testRewindDisconnectAndChangedTaskCannotAdvance() throws {
        let clean = try grade(start)
        var rewind = clean, interrupted = clean, changed = start
        rewind.rewound = true
        interrupted.result = .interrupted
        changed.hand = .both
        for (report, spec) in [(rewind, start), (interrupted, start), (clean, changed)] {
            var set = try XCTUnwrap(HandsFreeSet(start: start, goal: 60))
            set.record(report, played: spec, heardNotes: true, repeatedPitch: false)
            XCTAssertEqual(set.end, .interrupted)
            XCTAssertEqual(set.takes, 0)
        }
    }

    func testInvalidSettings() {
        var wait = start
        wait.mode = .wait
        XCTAssertNil(HandsFreeSet(start: wait, goal: 80))
        XCTAssertNil(HandsFreeSet(start: start, goal: 59))
        XCTAssertNil(HandsFreeSet(start: start, goal: 121))
    }

    func testPauseWaitsForKeysAndPedalAndQuietGap() {
        var gate = HandsFreePause(now: 10)
        XCTAssertEqual(gate.check(now: 10, valid: true, released: true), .wait)
        XCTAssertEqual(gate.check(now: 11, valid: true, released: true), .wait)
        XCTAssertEqual(gate.check(now: 12, valid: true, released: false), .release)
        XCTAssertEqual(gate.check(now: 13, valid: true, released: true), .wait)
        XCTAssertEqual(gate.check(now: 13.1, valid: true, released: false), .release)
        XCTAssertEqual(gate.check(now: 14, valid: true, released: true), .wait)
        XCTAssertEqual(gate.check(now: 14.3, valid: true, released: true), .start)
    }

    func testPauseExpiresOrCancelsOnInvalidState() {
        var gate = HandsFreePause(now: 0)
        XCTAssertEqual(gate.check(now: 3, valid: false, released: true), .cancel)
        XCTAssertEqual(gate.check(now: 20, valid: true, released: false), .cancel)
    }
}
