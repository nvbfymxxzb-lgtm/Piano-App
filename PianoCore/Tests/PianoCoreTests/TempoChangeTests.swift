import XCTest
@testable import PianoCore
@testable import MusicModel
@testable import ScoreImport
@testable import PracticeEngine
@testable import Curriculum

/// A song may change speed on the way (`SongSource.tempos`). Everything that counts, clicks, plays or grades takes the
/// speed of the bar it is in.
final class TempoChangeTests: XCTestCase {
    /// Six bars of quarters, both hands: bars 1 and 2 at 60 (a beat is 1 s), 3 and 4 at 120 (0.5 s), 5 and 6 at 80 (0.75 s).
    private static let source = SongSource(
        title: "Changes", tempo: 60, rh: "C4:q D4 E4 F4 | G4 A4 B4 C5 | D5 C5 B4 A4 | G4 F4 E4 D4 | E4 F4 G4 A4 | B4 A4 G4 C5",
        lh: "C3:w | E3:w | G3:w | B2:w | C3:w | G2:w", tempos: [[2, 120], [4, 80]])
    private let phrases = [0...1, 2...3, 4...5]

    private func score() throws -> Score { try TinyNotation.parse(Self.source) }
    private func timeline(_ s: Score, _ a: Int = 0, _ b: Int = 5, percent: Int = 100) -> PassageTimeline {
        s.timeline(passage: s.passage(measures: a, b), tempoPercent: percent)
    }
    private func ms(_ us: [Int64]) -> [Int64] { us.map { $0 / 1000 } }

    // MARK: The song source

    func testASongWithOneSpeedIsWrittenAndReadAsBefore() throws {
        var plain = Self.source
        plain.tempos = nil
        let json = try JSONEncoder().encode(plain)
        XCTAssertFalse(String(decoding: json, as: UTF8.self).contains("tempos"))
        XCTAssertEqual(try JSONDecoder().decode(SongSource.self, from: json), plain)
        XCTAssertEqual(try TinyNotation.parse(plain).measures.map(\.tempoBPM), [60, nil, nil, nil, nil, nil])
        XCTAssertEqual(try JSONDecoder().decode(SongSource.self, from: JSONEncoder().encode(Self.source)), Self.source)
    }

    func testABadSpeedChangeIsRefused() {
        for bad in [[[0, 90]], [[6, 90]], [[-1, 90]], [[2, 0]], [[2, 1000]], [[2]], [[2, 90, 1]]] {
            var s = Self.source
            s.tempos = bad
            XCTAssertThrowsError(try TinyNotation.parse(s), "\(bad)")
        }
    }

    func testTheMusicShowsEachSpeedAndKeepsItWhenReadBack() throws {
        let s = try score()
        XCTAssertEqual((0..<6).map(s.tempo), [60, 60, 120, 120, 80, 80])
        let xml = MusicXMLWriter.write(s)
        XCTAssertEqual(xml.components(separatedBy: "<metronome>").count - 1, 3, "One mark where each speed starts")
        let back = try ScoreImporter.importXML(Data(xml.utf8)).score
        XCTAssertEqual((0..<6).map(back.tempo), [60, 60, 120, 120, 80, 80])
    }

    func testTheSongPageTellsTheRangeOfSpeeds() throws {
        XCTAssertEqual(try score().tempoText, "♩ = 60 to 120")
        XCTAssertEqual(try tiny("C4:w | D4:w", tempo: 90).tempoText, "♩ = 90")
        XCTAssertEqual(try tiny("C4:h. | D4:h.", "r:h. | r:h.", time: "6/8", tempo: 90).tempoText, "♩. = 60")
    }

    // MARK: Metronome and count-in

    func testTheMetronomeChangesAtTheBarLine() throws {
        let t = timeline(try score())
        XCTAssertEqual(ms(t.measureStartsUs), [0, 4000, 8000, 10_000, 12_000, 15_000])
        XCTAssertEqual(ms(t.beatTimesUs), [0, 1000, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 8500, 9000, 9500, 10_000, 10_500, 11_000, 11_500,
                                           12_000, 12_750, 13_500, 14_250, 15_000, 15_750, 16_500, 17_250])
        XCTAssertEqual(t.downbeatTimesUs, Set(t.measureStartsUs))
        XCTAssertEqual(t.totalUs, 18_000_000)
        // Every quarter of the right hand is on a click.
        XCTAssertEqual(t.attacks(for: .right).map(\.timeUs), t.beatTimesUs)
    }

    func testASlowerPracticeSpeedSlowsEveryPart() throws {
        let full = timeline(try score()), half = timeline(try score(), percent: 50)
        XCTAssertEqual(half.beatTimesUs, full.beatTimesUs.map { $0 * 2 })
    }

    /// The app counts in at the distance between the first two clicks from where the run starts.
    func testAPassageCountsInAtTheSpeedItStartsWith() throws {
        let s = try score()
        for (first, beat) in [(0, 1000), (1, 1000), (2, 500), (3, 500), (4, 750), (5, 750)] {
            let t = timeline(s, first, 5)
            XCTAssertEqual((t.beatTimesUs[1] - t.beatTimesUs[0]) / 1000, Int64(beat), "from bar \(first + 1)")
        }
        // Going back to a bar during a run: the clicks from there on.
        let t = timeline(s)
        for (bar, beat) in [(1, 1000), (2, 500), (4, 750)] {
            guard case .jump(let jump) = ScoreSeek.decide(tappedMeasure: bar, playing: true, passageFirst: 0, passageLast: 5, playheadUs: 17_000_000,
                                                          timeline: t, hand: .both) else { XCTFail("bar \(bar + 1)"); continue }
            XCTAssertEqual(jump.timeUs, t.measureStartsUs[bar])
            let next = t.beatTimesUs.filter { $0 >= jump.timeUs }.prefix(2)
            XCTAssertEqual((next.last! - next.first!) / 1000, Int64(beat), "back to bar \(bar + 1)")
        }
    }

    // MARK: Grading, and a hands-free set

    func testInTimeGradesEachBarAtItsOwnSpeed() throws {
        let s = try score()
        for percent in [50, 75, 100, 120] {
            let t = timeline(s, percent: percent)
            let good = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: play(t))
            XCTAssertTrue(good.isErrorFree, "\(percent)%: \(RunLabel(good).title)")
            XCTAssertEqual(good.onTimeCount, good.scoredCount)
        }
        // Someone who plays on at the first speed is on time up to the change and not after it.
        var steady = Self.source
        steady.tempos = nil
        let t = timeline(s), wrong = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(timeline(try TinyNotation.parse(steady)), hand: .right))
        XCTAssertNotEqual(wrong.result, .pass)
        XCTAssertFalse(wrong.troubleMeasures.contains { $0 < 2 }, "\(wrong.troubleMeasures)")
        XCTAssertTrue(wrong.troubleMeasures.contains(2), "\(wrong.troubleMeasures)")
    }

    func testAHandsFreeSetCarriesOnAcrossAChange() throws {
        let s = try score()
        let start = AttemptSpec(songId: "test", firstMeasure: 0, lastMeasure: 5, hand: .both, mode: .rhythm, tempoPercent: 60, helpLevel: "some")
        var set = try XCTUnwrap(HandsFreeSet(start: start, goal: 65))
        for percent in [60, 60, 65, 65] {
            XCTAssertNil(set.end)
            XCTAssertEqual(set.next.tempoPercent, percent)
            let t = timeline(s, percent: percent), played = set.next
            set.record(RhythmEvaluator.evaluate(timeline: t, hand: .both, events: play(t)), played: played, heardNotes: true, repeatedPitch: false)
        }
        XCTAssertNotNil(set.end)
    }

    // MARK: Hear the difference

    func testHearTheDifferenceKeepsTheBarsSpeeds() throws {
        let s = try score(), t = timeline(s)
        var events = play(t)
        // B4, the third note of bar 3, is played as a B flat.
        for i in events.indices where events[i].pitch == 71 && (9_000_000..<9_500_000).contains(events[i].timeUs) { events[i].pitch = 70 }
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events)
        let c = try XCTUnwrap(PerformanceComparison(score: s, timeline: t, hand: .both, events: events, report: report))
        func clicks(_ span: PerformanceComparison.Span, _ choice: ComparisonPlayback.Choice, speed: Int = 100) -> [Int64] {
            ComparisonPlayback.cues(c, span: span, page: c.page(span), choice: choice, speed: speed, clicks: true)
                .compactMap { if case .click = $0.action { return $0.timeUs / 1000 }; return nil }
        }
        for choice in [ComparisonPlayback.Choice.mine, .example] {
            // Bar 3 alone: two beats before it and its four, all at its own speed.
            XCTAssertEqual(clicks(.bar, choice), [0, 500, 1000, 1500, 2000, 2500])
            XCTAssertEqual(clicks(.bar, choice, speed: 50), [0, 1000, 2000, 3000, 4000, 5000])
            // With the bars beside it: bar 2 slow, bars 3 and 4 quick.
            XCTAssertEqual(clicks(.context, choice), [0, 1000, 2000, 3000, 4000, 5000, 6000, 6500, 7000, 7500, 8000, 8500, 9000, 9500])
        }
        let whole = clicks(.whole, .example)
        XCTAssertEqual(whole.count, 26)
        XCTAssertEqual(Array(whole.dropFirst(2)).map { $0 - 2000 }, ms(t.beatTimesUs))
    }

    // MARK: By heart, and phrase transitions

    func testByHeartJoinsPhrasesOfTwoSpeeds() throws {
        let s = try score(), plan = ByHeartPlan(score: s, phrases: phrases)
        XCTAssertEqual(plan.parts.map(\.id), ["0-1", "2-3", "0-3", "4-5", "2-5", "0-5"])
        for part in plan.parts {
            let t = timeline(s, part.range.lowerBound, part.range.upperBound)
            XCTAssertEqual(t.measureIndexes, Array(part.range))
            let inTime = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: play(t))
            XCTAssertTrue(inTime.isErrorFree, part.id)
            var session = try XCTUnwrap(ByHeartSession(plan: plan, today: "2026-12-25"))
            session.begin()
            _ = session.finish(inTime, today: "2026-12-25")
        }
    }

    /// Practising a join needs one steady beat across it, so the app does not offer it where the speed changes.
    func testPhraseTransitionsAreLeftOutOnlyWhereTheSpeedChanges() throws {
        let s = try score()
        XCTAssertNil(TransitionExcerpt(score: s, approach: 1, hand: .both, tempoPercent: 60))
        XCTAssertNil(TransitionExcerpt(score: s, approach: 3, hand: .both, tempoPercent: 60))
        XCTAssertNotNil(TransitionExcerpt(score: s, approach: 2, hand: .both, tempoPercent: 60))
        /// The bars whose first beat is told as a late arrival, with every first beat of a phrase 120 ms late.
        func late(_ phrases: [ClosedRange<Int>]) -> [Int] {
            let t = timeline(s), starts = Set(phrases.dropFirst().map { t.measureStartsUs[$0.lowerBound] })
            let events = t.attacks.enumerated().map { PerformanceEvent.noteOn($1.midi, at: $1.timeUs + (starts.contains($1.timeUs) ? 120_000 : 0), seq: Int64($0 + 1)) }
            let report = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events)
            return TransitionDetector.inspect(report: report, timeline: t, hand: .both, phrases: phrases, score: s, tolerance: Tolerances()).late.map(\.arrivalBar)
        }
        XCTAssertEqual(late(phrases), [])
        XCTAssertEqual(late([0...2, 3...5]), [3], "Bars 3 and 4 share a speed")
    }
}
