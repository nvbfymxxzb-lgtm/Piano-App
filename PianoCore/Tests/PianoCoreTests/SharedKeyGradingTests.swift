import XCTest
import MusicModel
import PracticeEngine
import Curriculum

final class SharedKeyGradingTests: XCTestCase {
    /// Play each physical key once at a given instant, even when both staves ask for it.
    private func strikes(_ timeline: PassageTimeline, hand: HandSelection = .both) -> [PerformanceEvent] {
        let events = DueNow.groups(timeline.attacks(for: hand)).flatMap { group in
            group.pitches.sorted().map { PerformanceEvent.noteOn($0, at: group.timeUs) }
        }
        return renumber(events)
    }

    func testSharedKeysOnBothStavesAndInEachHandAlone() throws {
        let pack = ContentPack.loadBundled()
        // Printed bar number, including the pickup as bar 0, then the shared MIDI key.
        let cases = [
            ("ode-to-joy", "12", 55), ("ember-hymn", "14", 62),
            ("auld-lang-syne", "7", 60), ("auld-lang-syne", "15", 60),
            ("gershwin-rhapsody-highlights-fuller", "31", 55), ("uneven-ground", "16", 71)
        ]
        for (song, bar, pitch) in cases {
            let score = try XCTUnwrap(pack.songs.first { $0.id == song }).score
            let index = try XCTUnwrap(score.measures.firstIndex { $0.number == bar })
            let t = score.timeline(passage: score.passage(measures: index, index))
            let group = try XCTUnwrap(DueNow.groups(t.attacks).first { group in
                group.attacks.filter { $0.midi == pitch }.count == 2
            }, "\(song) bar \(bar)")
            for hand in HandSelection.allCases {
                let label = "\(song) bar \(bar) \(hand)"
                let ids = t.attacks(for: hand).filter { $0.timeUs == group.timeUs && $0.midi == pitch }.map(\.id)
                XCTAssertEqual(ids.count, hand == .both ? 2 : 1, label)
                let events = strikes(t, hand: hand)
                let strike = try XCTUnwrap(events.first { $0.pitch == pitch && $0.timeUs == group.timeUs }, label)
                var wait = WaitModeSession(timeline: t, hand: hand)
                for e in events { _ = wait.handle(e) }
                XCTAssertTrue(wait.isFinished, label)
                let timed = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)
                for report in [wait.report(), timed] {
                    XCTAssertTrue(report.isErrorFree, label)
                    for id in ids {
                        let hit = try XCTUnwrap(report.evaluations.first { $0.expectedId == id }, label)
                        XCTAssertEqual(hit.classification, report.mode == .wait ? .hit : .onTime, label)
                        XCTAssertEqual(hit.observedSeqs, [strike.seq], label)
                    }
                }
            }
        }
    }

    func testOneMistakeForASharedKeyAndNoCreditForTheNextC() throws {
        let s = try tiny("C4:q C4 D4 E4", "C4:q C3 D3 E3")
        let t = s.timeline(passage: s.wholePassage)
        let events = strikes(t)
        func grade(_ input: [PerformanceEvent]) -> AttemptReport {
            RhythmEvaluator.evaluate(timeline: t, hand: .both, events: renumber(input))
        }
        let missing = events.filter { $0.timeUs != 0 }
        let miss = grade(missing)
        XCTAssertEqual(miss.missedCount, 1)
        XCTAssertEqual(miss.mistakeCount, 1)
        let wrong = grade(missing + [.noteOn(61, at: 0)])
        XCTAssertEqual(wrong.wrongCount, 1)
        XCTAssertEqual(wrong.mistakeCount, 1)
        let extra = grade(events + [.noteOn(61, at: 0)])
        XCTAssertEqual(extra.extraCount, 1)
        XCTAssertEqual(extra.mistakeCount, 1)

        let repeated = try XCTUnwrap(t.attacks.first { $0.midi == 60 && $0.timeUs > 0 })
        let held = grade(events.filter { $0.pitch != 60 || $0.timeUs == 0 })
        XCTAssertEqual(held.missedCount, 1)
        XCTAssertTrue(held.evaluations.contains { $0.expectedId == repeated.id && $0.classification == .missed })
    }

    func testRecordingFromEval3KeepsItsOriginalSharedKeyMiss() throws {
        let s = try tiny("C4:w", "C4:w")
        let t = s.timeline(passage: s.wholePassage)
        let events = strikes(t)
        let old = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events, grader: "eval-3")
        XCTAssertEqual(old.missedCount, 1)
        XCTAssertTrue(RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events).isErrorFree)
        var header = TraceHeader(songId: "shared-key", passage: t.passage, hand: .both, mode: .rhythm,
                                 tempoPercent: t.tempoPercent, tolerances: Tolerances(), helpLevel: "some",
                                 score: s, originalReport: old)
        header.evaluatorVersion = "eval-3"
        let replay = try XCTUnwrap(Replay.run(PerformanceTrace(header: header, events: events), fallbackScore: nil))
        XCTAssertEqual(replay.matchesOriginal, true)
        XCTAssertEqual(replay.report.missedCount, 1)
    }
}
