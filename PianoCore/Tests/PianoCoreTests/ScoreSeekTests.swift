import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine

/// Tapping the sheet music to go back. The decision, the count-in, and the grade all live here so the
/// iPad screen only has to follow them.
final class ScoreSeekTests: XCTestCase {
    func timeline(_ rh: String, time: String = "4/4", pickup: Bool = false) throws -> (Score, PassageTimeline) {
        let s = try tiny(rh, time: time, pickup: pickup)
        return (s, s.timeline(passage: s.wholePassage))
    }

    func testATapDoesNothingUntilARunHasStarted() throws {
        let (_, t) = try timeline("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let d = ScoreSeek.decide(tappedMeasure: 0, playing: false, passageFirst: 0, passageLast: 1, playheadUs: 1_000_000, timeline: t, hand: .right)
        XCTAssertEqual(d, .ignore(.notPlaying))
    }

    func testATapOutsideTheStepIsIgnored() throws {
        let (_, t) = try timeline("C4:w | D4 | E4 | F4")
        let end = t.measureStartsUs.last! + 500_000
        let d = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 2, passageLast: 3, playheadUs: end, timeline: t, hand: .right)
        XCTAssertEqual(d, .ignore(.outsideStep))
    }

    func testTappingAheadDoesNothing() throws {
        let (_, t) = try timeline("C4:w | D4 | E4")
        let d = ScoreSeek.decide(tappedMeasure: 2, playing: true, passageFirst: 0, passageLast: 2, playheadUs: 100_000, timeline: t, hand: .right)
        XCTAssertEqual(d, .ignore(.ahead))
    }

    func testTheMeasureYouHaveOnlyJustReachedDoesNotRestart() throws {
        let (_, t) = try timeline("C4:w | D4 | E4")
        let start = t.measureStartsUs[1]
        let tooSoon = ScoreSeek.decide(tappedMeasure: 1, playing: true, passageFirst: 0, passageLast: 2,
                                       playheadUs: start + ScoreSeek.sameMeasureSlackUs - 1, timeline: t, hand: .right)
        XCTAssertEqual(tooSoon, .ignore(.alreadyThere))
        let atTheDownbeat = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 0, passageLast: 2, playheadUs: 0, timeline: t, hand: .right)
        XCTAssertEqual(atTheDownbeat, .ignore(.alreadyThere))
    }

    func testATapSnapsToTheStartOfAnEarlierMeasure() throws {
        let (_, t) = try timeline("C4:q D4 E4 F4 | G4 A4 B4 C5 | C5 B4 A4 G4")
        let playhead = t.measureStartsUs[2] + 400_000
        let d = ScoreSeek.decide(tappedMeasure: 1, playing: true, passageFirst: 0, passageLast: 2, playheadUs: playhead, timeline: t, hand: .right)
        guard case .jump(let jump) = d else { return XCTFail("\(d)") }
        XCTAssertEqual(jump.measureIndex, 1)
        XCTAssertEqual(jump.timeUs, t.measureStartsUs[1])
        XCTAssertEqual(jump.occurrenceSlot, 1)
    }

    func testTheCurrentMeasureRestartsOnceYouArePastItsStart() throws {
        let (_, t) = try timeline("C4:q D4 E4 F4 | G4:w")
        let start = t.measureStartsUs[0]
        let d = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 0, passageLast: 1,
                                 playheadUs: start + ScoreSeek.sameMeasureSlackUs, timeline: t, hand: .right)
        guard case .jump(let jump) = d else { return XCTFail("\(d)") }
        XCTAssertEqual(jump.timeUs, start)
    }

    func testWaitModeDoesNotRestartTheNoteItIsStillWaitingFor() throws {
        // A half rest, then a note. The clock is past the barline, but Wait-for-me has not left that note.
        let (_, t) = try timeline("r:h C4:h")
        let note = try XCTUnwrap(t.attacks(for: .right).first)
        let waiting = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 0, passageLast: 0,
                                       playheadUs: note.timeUs, timeline: t, hand: .right, waitingAtUs: note.timeUs)
        XCTAssertEqual(waiting, .ignore(.alreadyThere))
        // In time, the same moment really is part-way through the bar, so the tap goes back to the start.
        let inTime = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 0, passageLast: 0,
                                      playheadUs: note.timeUs, timeline: t, hand: .right)
        guard case .jump(let jump) = inTime else { return XCTFail("\(inTime)") }
        XCTAssertEqual(jump.timeUs, 0)
    }

    func testARepeatedBarGoesBackToTheMostRecentTimeItStarted() throws {
        let (s, t) = try timeline("|: C4:w | D4 :| E4:w")
        let slots = t.measureIndexes.indices.filter { t.measureIndexes[$0] == 0 }
        XCTAssertEqual(slots.count, 2)
        let second = t.measureStartsUs[slots[1]]
        let last = s.measures.count - 1
        let goneBack = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 0, passageLast: last,
                                        playheadUs: second + 1_000_000, timeline: t, hand: .right)
        guard case .jump(let jump) = goneBack else { return XCTFail("\(goneBack)") }
        XCTAssertEqual(jump.timeUs, second)
        XCTAssertEqual(jump.occurrenceSlot, slots[1])
        let justArrived = ScoreSeek.decide(tappedMeasure: 0, playing: true, passageFirst: 0, passageLast: last,
                                           playheadUs: second + 50_000, timeline: t, hand: .right)
        XCTAssertEqual(justArrived, .ignore(.alreadyThere), "a tap as the repeat starts must not leap to the first time through")
    }

    func testCountInMatchesTheMeter() throws {
        let four = try tiny("C4:q D4 E4 F4")
        XCTAssertEqual(ScoreSeek.countInBeats(for: four.measures[0]), 4)
        let three = try tiny("C4:q D4 E4", "r:h.", time: "3/4")
        XCTAssertEqual(ScoreSeek.countInBeats(for: three.measures[0]), 3)
        let six = try tiny("C4:q. C4:q.", "r:h.", time: "6/8")
        XCTAssertEqual(ScoreSeek.countInBeats(for: six.measures[0]), 2, "6/8 counts two dotted quarters")
        let pickup = try tiny("G4:q | C4:w", "r:q | r:w", pickup: true)
        XCTAssertEqual(ScoreSeek.countInBeats(for: pickup.measures[0]), 3, "one pickup beat in 4/4 leaves a three-beat count")
        XCTAssertEqual(ScoreSeek.countInBeats(for: pickup.measures[1]), 4)
    }
}

final class RewindGradingTests: XCTestCase {
    func sixteen() throws -> (Score, PassageTimeline) {
        let rh = Array(repeating: "C4:w", count: 16).joined(separator: " | ")
        let s = try tiny(rh)
        return (s, s.timeline(passage: s.wholePassage))
    }

    func testAShortJumpIsNotACleanFullRun() throws {
        // One bar out of sixteen is under the "too much excluded" line. Without an explicit rule this would pass.
        let (score, t) = try sixteen()
        let resume = t.measureStartsUs[1]
        let replay = t.attacks(for: .right).filter { $0.timeUs >= resume }
        var seq: Int64 = 1
        var events: [PerformanceEvent] = []
        events.append(PerformanceEvent(seq: seq, type: .noteOn, pitch: replay[0].midi, velocity: 80, timeUs: replay[0].timeUs))
        seq += 1
        events.append(PerformanceEvent(seq: seq, type: .seek, timeUs: resume))
        seq += 1
        for a in replay {
            events.append(PerformanceEvent(seq: seq, type: .noteOn, pitch: a.midi, velocity: 80, timeUs: a.timeUs))
            seq += 1
            events.append(PerformanceEvent(seq: seq, type: .noteOff, pitch: a.midi, velocity: 0, timeUs: a.timeUs + 10_000))
            seq += 1
        }
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: events)
        XCTAssertEqual(r.result, .inconclusive)
        XCTAssertTrue(r.rewound)
        XCTAssertFalse(r.result.isGraded)
        XCTAssertFalse(r.isErrorFree)
        XCTAssertEqual(r.missedCount, 0)
        XCTAssertEqual(r.extraCount, 0, "the note played before the jump must not be counted again")
        XCTAssertEqual(r.matchedCount, replay.count)
        XCTAssertEqual(r.evaluations.filter { $0.excludedReason == .rewound }.count, 1)
        var progress = SongProgress(songId: "s")
        progress.record(r)
        XCTAssertEqual(progress.attempts, 1)
        XCTAssertEqual(progress.gradedRuns, 0)
        XCTAssertEqual(progress.passedRuns, 0)
        XCTAssertEqual(progress.errorFreeRuns, 0)
        var coach = Coach()
        let advice = coach.record(r, score: score, firstMeasure: 0, lastMeasure: 15, hand: .right, tempoPercent: 100)
        XCTAssertTrue(advice.message.contains("practice only"))
        XCTAssertEqual(RunLabel(r).title, "Practice only: you went back")
    }

    func testAStraightRunIsStillAPassAndEncodesAsBefore() throws {
        let s = try tiny("C4:q D4 E4 F4")
        let t = s.timeline(passage: s.wholePassage)
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(t, hand: .right))
        XCTAssertEqual(report.result, .pass)
        XCTAssertTrue(report.isErrorFree)
        XCTAssertFalse(report.rewound)
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        let data = try enc.encode(report)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("rewound"))
        struct Ordinary: Codable {
            var assisted: Bool
            var evaluations: [Evaluation]
            var excludedCount: Int
            var extraCount: Int
            var matchedCount: Int
            var meanOnsetErrorUs: Int64?
            var missedCount: Int
            var mode: PracticeMode
            var onTimeCount: Int
            var result: AttemptResult
            var scoredCount: Int
            var troubleMeasures: [Int]
            var wrongCount: Int
        }
        let ordinary = Ordinary(assisted: report.assisted, evaluations: report.evaluations, excludedCount: report.excludedCount,
                                extraCount: report.extraCount, matchedCount: report.matchedCount, meanOnsetErrorUs: report.meanOnsetErrorUs,
                                missedCount: report.missedCount, mode: report.mode, onTimeCount: report.onTimeCount, result: report.result,
                                scoredCount: report.scoredCount, troubleMeasures: report.troubleMeasures, wrongCount: report.wrongCount)
        XCTAssertEqual(data, try enc.encode(ordinary))
        XCTAssertEqual(try JSONDecoder().decode(AttemptReport.self, from: data), report)
    }

    func testWaitModeJumpIsPracticeOnlyAndReplaysTheSame() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let t = s.timeline(passage: s.wholePassage)
        let notes = t.attacks(for: .right)
        let resume = t.measureStartsUs[1]
        var live = WaitModeSession(timeline: t, hand: .right)
        var events: [PerformanceEvent] = []
        var seq: Int64 = 1
        func feed(_ pitch: Int, _ time: Int64) {
            let e = PerformanceEvent.noteOn(pitch, at: time, seq: seq)
            seq += 1
            events.append(e)
            _ = live.handle(e)
        }
        // Play the first bar and the first note of the second, then go back to the start of the second bar.
        for a in notes where a.timeUs <= resume { feed(a.midi, a.timeUs) }
        let mark = PerformanceEvent(seq: seq, type: .seek, timeUs: resume)
        seq += 1
        events.append(mark)
        _ = live.handle(mark)
        for a in notes where a.timeUs >= resume { feed(a.midi, a.timeUs) }
        let report = live.report()
        XCTAssertEqual(report.result, .inconclusive)
        XCTAssertTrue(report.rewound)
        XCTAssertFalse(report.isErrorFree)
        XCTAssertEqual(report.evaluations.filter { $0.excludedReason == .rewound }.count, 4, "the first bar is set aside")
        XCTAssertEqual(report.matchedCount, 4)
        var replay = WaitModeSession(timeline: t, hand: .right)
        for e in events { _ = replay.handle(e) }
        XCTAssertEqual(replay.report(), report)
        _ = s
    }

    func testHintsFromTheAbandonedTakeDoNotStick() throws {
        let s = try tiny("C4:w | D4:w")
        let t = s.timeline(passage: s.wholePassage)
        var w = WaitModeSession(timeline: t, hand: .right)
        _ = w.handle(.noteOn(60, at: 0, seq: 1))
        for i in 0..<3 { _ = w.handle(.noteOn(61, at: Int64(i + 1), seq: Int64(i + 2))) }
        XCTAssertTrue(w.needsHint)
        XCTAssertTrue(w.rewind(toTimeUs: 0))
        XCTAssertFalse(w.report().assisted)
        _ = w.handle(.noteOn(60, at: 10, seq: 9))
        _ = w.handle(.noteOn(62, at: 11, seq: 10))
        XCTAssertFalse(w.report().assisted)
        XCTAssertTrue(w.report().rewound)
        _ = s
    }

    func testADisconnectStillOutranksGoingBack() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let t = s.timeline(passage: s.wholePassage)
        let resume = t.measureStartsUs[1]
        var events = play(t, hand: .right).filter { $0.timeUs >= resume }
        events.insert(PerformanceEvent(seq: 0, type: .seek, timeUs: resume), at: 0)
        events.append(PerformanceEvent(seq: 0, type: .disconnect, timeUs: t.totalUs / 2))
        events = renumber(events)
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: events)
        XCTAssertEqual(r.result, .interrupted)
        XCTAssertFalse(r.rewound)
        XCTAssertFalse(r.result.isGraded)
    }

    func testGoingBackToTheStartAfterANoteIsNotAPass() throws {
        let s = try tiny("C4:q D4 E4 F4")
        let t = s.timeline(passage: s.wholePassage)
        var w = WaitModeSession(timeline: t, hand: .right)
        _ = w.handle(.noteOn(60, at: 0, seq: 1))
        XCTAssertTrue(w.rewind(toTimeUs: 0))
        for (i, a) in t.attacks(for: .right).enumerated() {
            _ = w.handle(.noteOn(a.midi, at: a.timeUs, seq: Int64(i + 2)))
        }
        let r = w.report()
        XCTAssertEqual(r.result, .inconclusive)
        XCTAssertTrue(r.rewound)
        XCTAssertEqual(r.matchedCount, 4)
        XCTAssertEqual(r.missedCount, 0)
    }
}
