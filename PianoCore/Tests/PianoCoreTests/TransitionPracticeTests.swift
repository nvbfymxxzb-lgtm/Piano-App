import XCTest
import PianoCore
@testable import PracticeEngine

final class TransitionPracticeTests: XCTestCase {
    private static let song = ContentPack.loadBundled().songs.first { $0.id == "ode-to-joy" }!

    private func inspect(delay: Int64 = 120_000, offset: Int64 = 0, allLate: Bool = false,
                         oneKey: Bool = false, wrong: Bool = false, extra: Bool = false,
                         event: EventType? = nil, outsideMistake: Bool = false) -> (late: [TransitionObservation], onTime: Set<Int>) {
        let song = Self.song
        let t = song.score.timeline(passage: song.score.passage(measures: 0, 7), tempoPercent: 70)
        let entry = t.measureStartsUs[4]
        var tolerances = Tolerances()
        tolerances.calibrationOffsetUs = offset
        var events = t.attacks.enumerated().map { i, a in
            let late = allLate || (a.timeUs == entry && (!oneKey || a.midi == 64))
            let pitch = (wrong && a.timeUs == entry && a.midi == 64) || (outsideMistake && i == 0) ? 61 : a.midi
            return PerformanceEvent.noteOn(pitch, at: a.timeUs + offset + (late ? delay : 0), seq: Int64(i + 1))
        }
        if extra { events.append(.noteOn(61, at: entry - 400_000, seq: Int64(events.count + 1))) }
        if let event { events.append(PerformanceEvent(seq: Int64(events.count + 1), type: event, timeUs: entry + 10_000)) }
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events, tolerances: tolerances)
        return TransitionDetector.inspect(report: report, timeline: t, hand: .both, phrases: song.phrases, score: song.score, tolerance: tolerances)
    }

    func testOnlyRepeatedLateArrivalIsOffered() {
        let late = inspect().late
        XCTAssertEqual(late.map(\.arrivalBar), [4])
        XCTAssertEqual(late.first?.delayUs, 120_000)
        var history = TransitionHistory()
        XCTAssertTrue(history.record(late).isEmpty)
        XCTAssertEqual(history.record(late), [4])
        XCTAssertTrue(history.record([]).isEmpty)
        XCTAssertEqual(history.record(late), [4])
        history.clear(4)
        XCTAssertTrue(history.record(late).isEmpty)
    }

    func testSuppressesOtherTimingAndPitchProblems() {
        XCTAssertEqual(inspect(offset: 90_000).late.map(\.arrivalBar), [4])
        XCTAssertTrue(inspect(delay: 300_000).late.isEmpty)
        XCTAssertTrue(inspect(allLate: true).late.isEmpty)
        XCTAssertTrue(inspect(oneKey: true).late.isEmpty)
        XCTAssertTrue(inspect(wrong: true).late.isEmpty)
        XCTAssertTrue(inspect(extra: true).late.isEmpty)
        XCTAssertTrue(inspect(event: .seek).late.isEmpty)
        XCTAssertTrue(inspect(event: .disconnect).late.isEmpty)
    }

    func testOnTimeReturnIsAboutTheActualJoin() {
        XCTAssertEqual(inspect(delay: 0, outsideMistake: true).onTime, [4])
        XCTAssertTrue(inspect().onTime.isEmpty)
        XCTAssertTrue(inspect(delay: 0, extra: true).onTime.isEmpty)
    }

    func testRanksTiesByDelayThenBar() {
        var history = TransitionHistory()
        let a = TransitionObservation(arrivalBar: 4, delayUs: 120_000)
        let b = TransitionObservation(arrivalBar: 8, delayUs: 145_000)
        let c = TransitionObservation(arrivalBar: 12, delayUs: 145_000)
        XCTAssertEqual(history.record([a, b, c]), [])
        XCTAssertEqual(history.record([a, b, c]), [8, 12, 4])
        XCTAssertEqual(history.record([a, c]), [12, 4])
        XCTAssertEqual(history.record([a, b, c]), [12, 4, 8])
    }

    func testOdeToJoyIncludesSustainedApproachWithoutAddingAttacks() throws {
        let excerpt = try XCTUnwrap(TransitionExcerpt(score: Self.song.score, approach: 3, hand: .both, tempoPercent: 55))
        let short = try XCTUnwrap(excerpt.short)
        XCTAssertEqual(short.beatTimesUs.count, 3)
        XCTAssertLessThanOrEqual(abs(short.totalUs - short.beatTimesUs[2] - excerpt.countBeatUs), 1)
        XCTAssertEqual(short.downbeatTimesUs, [short.beatTimesUs[2]])
        XCTAssertEqual(short.attacks.count, 8)
        XCTAssertEqual(short.attacks.first?.onsetInMeasure, Rational(1, 2))
        for a in short.attacks {
            let written = try XCTUnwrap(excerpt.twoBars.attacks.first { $0.id == a.id })
            XCTAssertEqual(a.timeUs, written.timeUs - excerpt.twoBars.beatTimesUs[2])
            XCTAssertLessThanOrEqual(a.timeUs + a.durationUs, short.totalUs)
        }
        let oneHand = try XCTUnwrap(TransitionExcerpt(score: Self.song.score, approach: 3, hand: .right, tempoPercent: 40))
        XCTAssertEqual(oneHand.short?.attacks(for: .right).map(\.midi), [62, 64])
        XCTAssertEqual(oneHand.short?.tempoPercent, 40)
    }

    func testCompoundMeterAndUnsupportedBoundaries() throws {
        let time = TimeSignature(beats: 6, beatType: 8)
        let measures = (0..<2).map { Measure(index: $0, number: String($0 + 1), length: time.length, time: time) }
        let notes = [
            ScoreNote(id: "a", measureIndex: 0, staff: 1, voice: 1, pitch: SpelledPitch.from(midi: 60),
                      onset: Rational(3, 8), duration: Rational(3, 8), hand: .right),
            ScoreNote(id: "b", measureIndex: 1, staff: 1, voice: 1, pitch: SpelledPitch.from(midi: 62),
                      onset: .zero, duration: Rational(3, 8), hand: .right)
        ]
        var score = Score(title: "Exercise", measures: measures, notes: notes)
        let excerpt = try XCTUnwrap(TransitionExcerpt(score: score, approach: 0, hand: .right, tempoPercent: 100))
        XCTAssertEqual(excerpt.countBeatUs, 1_125_000)
        XCTAssertEqual(excerpt.short?.beatTimesUs, [0, 1_125_000])
        score.measures[1].tempoBPM = 90
        XCTAssertNil(TransitionExcerpt(score: score, approach: 0, hand: .right, tempoPercent: 100))
        score.measures[1].tempoBPM = nil
        score.measures[0].repeatEnd = true
        XCTAssertNil(TransitionExcerpt(score: score, approach: 0, hand: .right, tempoPercent: 100))
        score.measures[0].repeatEnd = false
        score.notes[0].tie = .stop
        score.notes[0].onset = .zero
        XCTAssertNil(TransitionExcerpt(score: score, approach: 0, hand: .right, tempoPercent: 100))
    }

    func testStartsEarlierForTieOrUsesFullBars() throws {
        var score = Self.song.score
        let index = try XCTUnwrap(score.notes.firstIndex { $0.measureIndex == 3 && $0.onset == .zero && $0.hand == .right })
        // A long held approach cannot be played from a later beat without inventing a new attack.
        score.notes[index].duration = Rational(1)
        score.notes[index].tie = .start
        let excerpt = try XCTUnwrap(TransitionExcerpt(score: score, approach: 3, hand: .both, tempoPercent: 55))
        XCTAssertNil(excerpt.short)
        XCTAssertEqual(TransitionDrill(excerpt: excerpt).stage, .twoBars)
    }

    func testExerciseAdvancesWithConsecutiveCleanTakesAndCapsRetries() throws {
        let excerpt = try XCTUnwrap(TransitionExcerpt(score: Self.song.score, approach: 3, hand: .both, tempoPercent: 55))
        var drill = TransitionDrill(excerpt: excerpt)
        drill.record(clean: true)
        drill.record(clean: false)
        XCTAssertEqual(drill.clean, 0)
        for _ in 0..<4 { drill.record(clean: false) }
        XCTAssertTrue(drill.needsBreak)
        drill.record(clean: true)
        XCTAssertEqual(drill.clean, 0)
        drill.beginAnotherSet()
        for _ in 0..<3 { drill.record(clean: true) }
        XCTAssertEqual(drill.stage, .twoBars)
        drill.record(clean: true)
        XCTAssertEqual(drill.stage, .finished)
    }
}
