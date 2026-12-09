import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Timing advice that says what went wrong and how to fix it, and offers a bar to tap the rhythm of.
final class TimingAdviceTests: XCTestCase {
    static let score = ContentPack.loadBundled().songs.first { $0.id == "ode-to-joy" }!.score
    static let timeline = score.timeline(passage: score.passage(measures: 0, 5), tempoPercent: 100)

    /// The right hand of Ode to Joy, measures 1–6, each note moved by `offsetMs(attack)`.
    private func run(_ offsetMs: (ExpectedAttack) -> Int64) -> AttemptReport {
        let t = Self.timeline
        var events: [PerformanceEvent] = []
        for a in t.attacks(for: .right) {
            let at = a.timeUs + offsetMs(a) * 1000
            events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 80, timeUs: at))
            events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, velocity: 0, timeUs: at + a.durationUs / 2))
        }
        return RhythmEvaluator.evaluate(timeline: t, hand: .right, events: renumber(events))
    }

    private func advise(_ r: AttemptReport, measure: Int? = nil) -> TimingAdvice.Advice? {
        TimingAdvice.advise(report: r, firstMeasure: 0, lastMeasure: 5, tempoPercent: 80, measure: measure)
    }

    private func firstOnset(_ a: ExpectedAttack) -> Bool {
        Self.timeline.attacks(for: .right).filter { $0.measureIndex == a.measureIndex }.map(\.onsetInMeasure).min() == a.onsetInMeasure
    }

    func testOnTimeGetsNoTimingAdvice() {
        XCTAssertNil(advise(run { _ in 0 }))
        XCTAssertNil(advise(run { _ in 40 }), "Within the on-time window everywhere")
    }

    func testFallingBehindIsDragging() throws {
        let a = try XCTUnwrap(advise(run { Int64($0.measureIndex) * 30 }))
        XCTAssertEqual(a.kind, .dragging)
        XCTAssertEqual(a.measureIndex, 3, "The first measure whose notes are typically past the on-time window")
        XCTAssertTrue(TimingAdvice.message(a, name: { "\($0 + 1)" }).hasPrefix("You fell behind the click from measure 4 on"))
    }

    func testSpeedingUpIsRushing() throws {
        let a = try XCTUnwrap(advise(run { -Int64($0.measureIndex) * 30 }))
        XCTAssertEqual(a.kind, .rushing)
    }

    func testLateFirstNoteIsAHandMove() throws {
        let a = try XCTUnwrap(advise(run { $0.measureIndex == 3 && self.firstOnset($0) ? 150 : 0 }))
        XCTAssertEqual(a.kind, .lateAfterMove)
        XCTAssertEqual(a.measureIndex, 3)
        XCTAssertEqual(a.tapFirst, 2, "Tap across the bar line, from the measure before")
        XCTAssertEqual(a.tapLast, 3)
        XCTAssertEqual(a.offMs, 150)
        XCTAssertTrue(TimingAdvice.message(a, name: { "\($0 + 1)" }).contains("Move your hand during the last note of measure 3"))
    }

    func testLateFirstNoteOfThePassageHasNoMeasureBefore() throws {
        let a = try XCTUnwrap(advise(run { $0.measureIndex == 0 && self.firstOnset($0) ? 150 : 0 }))
        XCTAssertEqual(a.kind, .lateAfterMove)
        XCTAssertEqual(a.tapFirst, 0)
        XCTAssertTrue(TimingAdvice.message(a, name: { "\($0 + 1)" }).contains("before you start"))
    }

    func testLateThroughoutSuggestsSlowerSpeed() throws {
        let a = try XCTUnwrap(advise(run { $0.measureIndex == 2 ? 120 : 0 }))
        XCTAssertEqual(a.kind, .lateThroughout)
        XCTAssertEqual(a.measureIndex, 2)
        XCTAssertEqual(a.slowerPercent, 70)
    }

    func testEarlyThroughoutIsRushedMeasure() throws {
        let a = try XCTUnwrap(advise(run { $0.measureIndex == 2 ? -120 : 0 }))
        XCTAssertEqual(a.kind, .earlyThroughout)
    }

    func testMixedIsUneven() throws {
        var flip = false
        let a = try XCTUnwrap(advise(run { att in
            guard att.measureIndex == 2 else { return 0 }
            flip.toggle(); return flip ? 120 : -120
        }))
        XCTAssertEqual(a.kind, .uneven)
    }

    func testWaitModeGetsNone() {
        var r = run { $0.measureIndex == 2 ? 120 : 0 }
        r.mode = .wait
        XCTAssertNil(advise(r))
    }

    /// The coach's message after a failed run: the cause, the fix, a slower speed, and the measure to tap.
    func testCoachOffersTheFixAndATapBar() throws {
        let r = run { (1...3).contains($0.measureIndex) ? 120 : 0 }
        XCTAssertEqual(r.result, .fail)
        var coach = Coach()
        let s = coach.record(r, score: Self.score, firstMeasure: 0, lastMeasure: 5, hand: .right, tempoPercent: 80)
        XCTAssertEqual(s.action, .slowDown)
        XCTAssertEqual(s.tempoPercent, 70)
        XCTAssertNotNil(s.tapFirstMeasure)
        XCTAssertEqual(s.tapFirstMeasure, s.tapLastMeasure)
        XCTAssertTrue(s.message.contains("after the click"), s.message)
        XCTAssertTrue(s.message.contains("Slow to 70%"), s.message)
    }
}
