import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// "Hear my run": the recorded keys, played back as they were pressed.
final class RunReplayTests: XCTestCase {
    private func on(_ p: Int, _ ms: Int64, seq: Int64, v: Int = 80) -> PerformanceEvent {
        PerformanceEvent(seq: seq, type: .noteOn, pitch: p, velocity: v, timeUs: ms * 1000)
    }
    private func off(_ p: Int, _ ms: Int64, seq: Int64) -> PerformanceEvent {
        PerformanceEvent(seq: seq, type: .noteOff, pitch: p, velocity: 0, timeUs: ms * 1000)
    }
    private func pedal(_ value: Int, _ ms: Int64, seq: Int64) -> PerformanceEvent {
        PerformanceEvent(seq: seq, type: .pedal, pedalValue: value, timeUs: ms * 1000)
    }

    func testNothingPlayedGivesNothing() {
        XCTAssertTrue(RunReplay.items(events: [], report: nil, shortenPauses: false).isEmpty)
        XCTAssertTrue(RunReplay.items(events: [pedal(127, 0, seq: 1), pedal(0, 500, seq: 2)], report: nil, shortenPauses: false).isEmpty)
    }

    func testStartsAtTheFirstKeyAndKeepsTheTiming() {
        let events = [on(60, 900, seq: 1), off(60, 1300, seq: 2), on(62, 1400, seq: 3), off(62, 1800, seq: 4)]
        let items = RunReplay.items(events: events, report: nil, shortenPauses: false)
        XCTAssertEqual(items.map(\.timeUs), [0, 400_000, 500_000, 900_000])
        XCTAssertEqual(items.map(\.isOn), [true, false, true, false])
        XCTAssertEqual(items[0].velocity, 80, "As hard as it was played")
        XCTAssertEqual(RunReplay.durationUs(items), 900_000)
    }

    func testWaitForMeShortensLongPausesButInTimeKeepsThem() {
        let events = [on(60, 0, seq: 1), off(60, 300, seq: 2), on(62, 5300, seq: 3), off(62, 5600, seq: 4)]
        let waited = RunReplay.items(events: events, report: nil, shortenPauses: true)
        XCTAssertEqual(waited.map(\.timeUs), [0, 300_000, 300_000 + RunReplay.longestWaitUs, 600_000 + RunReplay.longestWaitUs])
        let timed = RunReplay.items(events: events, report: nil, shortenPauses: false)
        XCTAssertEqual(timed.map(\.timeUs), [0, 300_000, 5_300_000, 5_600_000])
    }

    func testReleasesUnderThePedalSoundUntilThePedalComesUp() {
        let events = [pedal(127, 0, seq: 1), on(48, 100, seq: 2), off(48, 300, seq: 3), on(52, 400, seq: 4),
                      off(52, 600, seq: 5), pedal(0, 900, seq: 6), on(55, 1000, seq: 7), off(55, 1200, seq: 8)]
        let items = RunReplay.items(events: events, report: nil, shortenPauses: false)
        let offs48 = items.filter { $0.pitch == 48 && !$0.isOn }
        XCTAssertEqual(offs48.map(\.timeUs), [800_000], "Held by the pedal pressed before the first key, up at 900 ms")
        XCTAssertEqual(items.filter { $0.pitch == 52 && !$0.isOn }.map(\.timeUs), [800_000])
        XCTAssertEqual(items.filter { $0.pitch == 55 && !$0.isOn }.map(\.timeUs), [1_100_000], "Pedal up: released at once")
    }

    func testARestruckKeyUnderThePedalStopsTheOldSoundFirst() {
        let events = [pedal(127, 0, seq: 1), on(60, 0, seq: 2), off(60, 200, seq: 3), on(60, 400, seq: 4), off(60, 600, seq: 5)]
        let items = RunReplay.items(events: events, report: nil, shortenPauses: false)
        XCTAssertEqual(items.map(\.isOn), [true, false, true, false])
        XCTAssertEqual(items.map(\.timeUs), [0, 400_000, 400_000, 600_000 + RunReplay.tailUs],
                       "The second press ends the first sound; the pedal never comes up, so the last sound ends after the tail")
    }

    func testKeysStillDownAtTheEndAreReleased() {
        let items = RunReplay.items(events: [on(60, 0, seq: 1), on(64, 200, seq: 2)], report: nil, shortenPauses: false)
        XCTAssertEqual(items.filter { !$0.isOn }.map(\.pitch), [60, 64])
        XCTAssertTrue(items.filter { !$0.isOn }.allSatisfy { $0.timeUs == 200_000 + RunReplay.tailUs })
    }

    func testGoingBackOnTheMusicDoesNotRewindTheReplay() {
        // In time, times restart at the measure the learner went back to.
        let events = [on(60, 0, seq: 1), off(60, 400, seq: 2), on(62, 2000, seq: 3), off(62, 2400, seq: 4),
                      PerformanceEvent(seq: 5, type: .seek, timeUs: 0),
                      on(60, 300, seq: 6), off(60, 700, seq: 7)]
        let items = RunReplay.items(events: events, report: nil, shortenPauses: false)
        XCTAssertEqual(items.map(\.timeUs), [0, 400_000, 2_000_000, 2_400_000, 2_700_000, 3_100_000])
        XCTAssertEqual(items.map(\.timeUs), items.map(\.timeUs).sorted(), "Always forward")
    }

    func testEachKeyCarriesWhatTheGraderMadeOfIt() throws {
        let score = ContentPack.loadBundled().songs.first { $0.id == "ode-to-joy" }!.score
        let t = score.timeline(passage: score.passage(measures: 0, 1), tempoPercent: 100)
        let attacks = t.attacks(for: .right)
        var raw: [PerformanceEvent] = []
        for (i, a) in attacks.enumerated() {
            let late: Int64 = i == 2 ? 140_000 : 0
            raw.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 80, timeUs: a.timeUs + late))
            raw.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, velocity: 0, timeUs: a.timeUs + late + 200_000))
        }
        // A wrong key between the first two notes.
        raw.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 30, velocity: 80, timeUs: attacks[0].timeUs + 100_000))
        let events = renumber(raw)
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: events)
        let items = RunReplay.items(events: events, report: report, shortenPauses: false)
        let presses = items.filter(\.isOn)
        XCTAssertEqual(presses.count, attacks.count + 1)
        let right = presses.filter { $0.pitch != 30 }
        XCTAssertEqual(right.map { $0.matchKeys }, attacks.map { [$0.matchKey] }, "Followed on the music, note by note")
        XCTAssertEqual(right[2].verdict, .late)
        XCTAssertEqual(right[0].verdict, .right)
        let wrong = try XCTUnwrap(presses.first { $0.pitch == 30 })
        XCTAssertEqual(wrong.verdict, .wrong)
        XCTAssertTrue(wrong.matchKeys.isEmpty)
    }
}
