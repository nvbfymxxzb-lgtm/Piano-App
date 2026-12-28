import XCTest
import MusicModel
import PracticeEngine

final class SharedKeyTechniqueTests: XCTestCase {
    private func measurements(_ score: Score, _ events: [PerformanceEvent]) -> [TechniqueReport] {
        let timeline = score.timeline(passage: score.wholePassage)
        let input = renumber(events)
        var wait = WaitModeSession(timeline: timeline, hand: .both)
        for event in input { _ = wait.handle(event) }
        let timed = RhythmEvaluator.evaluate(timeline: timeline, hand: .both, events: input)
        return [timed, wait.report()].map { report in
            XCTAssertTrue(report.isErrorFree)
            return TechniqueMetrics.measure(timeline: timeline, report: report, events: input,
                                            intent: MusicalIntent(touch: .legato))
        }
    }

    func testUnisonsAloneGiveNoEvidenceAboutWhichHandsPlayed() throws {
        let score = try tiny("C4:h D4", "C4:h D4")
        for m in measurements(score, [
            .noteOn(60, at: 0), .noteOff(60, at: 950_000),
            .noteOn(62, at: 1_000_000), .noteOff(62, at: 2_000_000)
        ]) {
            XCTAssertNil(m.handSyncMs)
            XCTAssertNil(m.handBalance)
            XCTAssertNil(m.legatoShare)
        }
    }

    func testOnePhysicalStrikeAndTwoDistinctKeysAtTheSameTime() throws {
        // The right hand's written C lasts twice as long as the left's. It was released early.
        let score = try tiny("C4:h E4", "C4:q r:q C3:h")
        let results = measurements(score, [
            .noteOn(60, at: 60_000, velocity: 110), .noteOff(60, at: 500_000),
            .noteOn(48, at: 1_000_000, velocity: 40), .noteOn(64, at: 1_000_000, velocity: 60),
            .noteOff(48, at: 2_000_000), .noteOff(64, at: 2_000_000)
        ])
        for m in results {
            XCTAssertEqual(m.meanVelocity, 70)
            XCTAssertEqual(m.handBalance, 20)
            XCTAssertEqual(m.handSyncMs, 0)
        }
        XCTAssertEqual(try XCTUnwrap(results[0].timingSpreadMs), Double(800).squareRoot(), accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(results[0].heldFullShare), 2.0 / 3.0, accuracy: 0.001)
    }

    func testSharedKeyDoesNotDiluteGapBetweenSeparateHands() throws {
        let score = try tiny("C4:h E4", "C4:h C3")
        for m in measurements(score, [
            .noteOn(60, at: 0), .noteOn(48, at: 1_000_000), .noteOn(64, at: 1_060_000)
        ]) {
            XCTAssertEqual(m.handSyncMs, 60)
        }
    }
}
