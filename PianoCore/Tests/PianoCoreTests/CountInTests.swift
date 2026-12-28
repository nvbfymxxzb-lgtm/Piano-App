import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Audit finding 1 (16 December 2026): keys pressed during an In time count-in are not graded (grader eval-3). Before,
/// a chord found during the count-in made a perfect run "Not yet", and tapping along with the count-in failed a rhythm
/// tap. Recordings of earlier graders keep their grade.
final class CountInTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    /// Ode to Joy, bars 1–4, both hands, at 80%: the right hand's E4 and the left hand's C major chord start together.
    private func odeTimeline() throws -> PassageTimeline {
        let song = try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" })
        return song.score.timeline(passage: song.score.passage(measures: 0, 3), tempoPercent: 80)
    }

    /// A perfect run with `extra` keys pressed (and let go) at the given times before the first beat.
    private func perfect(_ t: PassageTimeline, plus extra: [(pitch: Int, timeUs: Int64)]) -> [PerformanceEvent] {
        var events = play(t, hand: .both)
        for k in extra {
            events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: k.pitch, velocity: 40, timeUs: k.timeUs))
            events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: k.pitch, velocity: 0, timeUs: k.timeUs + 300_000))
        }
        return renumber(events)
    }

    func testCurrentAndOlderCountInRules() {
        XCTAssertEqual(Evaluator.version, "eval-4")
        XCTAssertTrue(Evaluator.ignoresCountIn(grader: "eval-3"))
        XCTAssertTrue(Evaluator.ignoresCountIn(grader: Evaluator.version))
        XCTAssertFalse(Evaluator.ignoresCountIn(grader: "eval-2"))
        XCTAssertFalse(Evaluator.ignoresCountIn(grader: "eval-1"))
    }

    func testAChordFoundDuringTheCountInIsNotGraded() throws {
        let t = try odeTimeline()
        let first = t.attacks(for: .both).filter { $0.timeUs == 0 }.map(\.midi)
        XCTAssertEqual(first.count, 4, "E4 over the C major chord")
        let events = perfect(t, plus: first.map { (pitch: $0, timeUs: -1_500_000) })
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events)
        XCTAssertEqual(r.extraCount, 0)
        XCTAssertTrue(r.isErrorFree, RunLabel(r).title)
        XCTAssertEqual(RunLabel(r).title, "No mistakes")
    }

    func testAKeyAnywhereInTheCountInIsNotGraded() throws {
        let t = try odeTimeline()
        for at: Int64 in [-3_000_000, -800_000, -210_000] {
            let r = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: perfect(t, plus: [(pitch: 70, timeUs: at)]))
            XCTAssertTrue(r.isErrorFree, "a key at \(at) µs: \(RunLabel(r).title)")
        }
    }

    func testAKeyJustBeforeTheFirstBeatStillCounts() throws {
        let t = try odeTimeline()
        // A wrong key within the acceptance window of the first notes is still a mistake: only the count-in is left out.
        let wrong = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: perfect(t, plus: [(pitch: 70, timeUs: -150_000)]))
        XCTAssertEqual(wrong.mistakeCount, 1, RunLabel(wrong).title)
        // The first note played a little early is that note, early: not dropped as a count-in key, and not missed.
        var events = play(t, hand: .both)
        let firstRight = try XCTUnwrap(t.attacks(for: .right).first)
        events = events.map { e in
            var e = e
            if e.pitch == firstRight.midi && e.timeUs == firstRight.timeUs && e.type == .noteOn { e.timeUs = -150_000 }
            return e
        }
        let early = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: renumber(events))
        XCTAssertEqual(early.missedCount, 0)
        XCTAssertEqual(early.extraCount, 0)
        XCTAssertTrue(early.evaluations.contains { $0.expectedId == firstRight.id && $0.classification == .early })
    }

    func testOlderRecordingsKeepTheirGrade() throws {
        let t = try odeTimeline()
        let first = t.attacks(for: .both).filter { $0.timeUs == 0 }.map(\.midi)
        let events = perfect(t, plus: first.map { (pitch: $0, timeUs: -1_500_000) })
        // As eval-2 graded it: four extra notes, "Not yet".
        let old = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events, grader: "eval-2")
        XCTAssertEqual(old.extraCount, 4)
        XCTAssertEqual(old.result, .fail)
        // A recording made by eval-2 replays with eval-2 and matches its saved grade exactly.
        let song = try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" })
        var header = TraceHeader(songId: song.id, passage: t.passage, hand: .both, mode: .rhythm, tempoPercent: 80,
                                 tolerances: Tolerances(), helpLevel: "some", score: song.score, originalReport: old)
        header.evaluatorVersion = "eval-2"
        let replay = try XCTUnwrap(Replay.run(PerformanceTrace(header: header, events: events), fallbackScore: nil))
        XCTAssertEqual(replay.report.result, .fail)
        XCTAssertEqual(replay.matchesOriginal, true)
    }

    func testTappingAlongWithTheCountInDoesNotFailARhythmTap() throws {
        let t = try odeTimeline()
        let taps = RhythmOnly.timeline(t, hand: .right)
        let beat = t.beatTimesUs[1] - t.beatTimesUs[0]
        var events: [PerformanceEvent] = []
        for i in 1...4 { events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 60, velocity: 60, timeUs: -Int64(i) * beat)) }
        for a in taps.attacks { events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 60, velocity: 60, timeUs: a.timeUs)) }
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: renumber(events))
        XCTAssertEqual(r.extraCount, 0)
        XCTAssertEqual(RhythmOnly.headline(r), "Every tap in time.")
        XCTAssertTrue(RhythmOnly.remarks(report: r, timeline: taps, score: Self.pack.songs.first { $0.id == "ode-to-joy" }!.score).isEmpty)
    }

    func testTheTapCountLeavesOutTheCountIn() throws {
        let t = try odeTimeline()
        var session = RhythmOnlySession(timeline: t, hand: .right, tolerances: Tolerances())
        session.keyDown(pitch: 60, velocity: 60, timeUs: -1_500_000)
        session.keyDown(pitch: 60, velocity: 60, timeUs: -750_000)
        XCTAssertEqual(session.taps, 0, "taps during the count-in are not counted")
        session.keyDown(pitch: 60, velocity: 60, timeUs: -100_000)
        session.keyDown(pitch: 60, velocity: 60, timeUs: 750_000)
        XCTAssertEqual(session.taps, 2, "a tap a little early on the first beat counts")
    }

    func testGoingBackStillLeavesOutItsOwnCountIn() throws {
        // Unchanged since before eval-3: after a tap back, keys before that bar's acceptance window are not graded.
        let t = try odeTimeline()
        let bar2 = t.measureStartsUs[1]
        var events = play(t, hand: .both)
        events.append(PerformanceEvent(seq: 0, type: .seek, timeUs: bar2))
        events = renumber(events)
        // Pressed after the tap (a later sequence number), during the count-in back into bar 2.
        events.append(PerformanceEvent(seq: Int64(events.count + 1), type: .noteOn, pitch: 70, velocity: 40, timeUs: bar2 - 900_000))
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events)
        XCTAssertTrue(r.rewound)
        XCTAssertFalse(r.evaluations.contains { $0.classification == .extra && $0.playedMidi == 70 })
    }
}
