import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum
@testable import TheoryKit

/// Review T10: a transparent, saved, reversible starting point.
final class T10PlacementTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    func profile(_ ids: String...) -> PlacementProfile { PlacementProfile(canDo: Set(ids)) }
    func rec(_ p: PlacementProfile, started: Set<String> = []) -> PlacementProfile.Recommendation {
        p.recommendation(songs: pack.songs, started: { started.contains($0) })
    }
    func assertExists(_ r: PlacementProfile.Recommendation, file: StaticString = #filePath, line: UInt = #line) {
        switch r.action {
        case .lesson(let id): XCTAssertNotNil(pack.lesson(id), "lesson \(id)", file: file, line: line)
        case .song(let id): XCTAssertNotNil(pack.songs.first { $0.id == id }, "song \(id)", file: file, line: line)
        }
        XCTAssertFalse(r.reason.isEmpty, file: file, line: line)
    }

    func testNoExperienceStartsWithReading() {
        let p = profile()
        XCTAssertEqual(p.startLevel, 1)
        let r = rec(p)
        XCTAssertEqual(r.action, .lesson(PlacementProfile.readingLesson))
        assertExists(r)
    }

    func testGoodReaderWithWeakChordsStartsWithTriads() {
        let p = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "hands.held")
        XCTAssertEqual(p.weakestArea, .chords)
        XCTAssertEqual(p.startLevel, 1, "the weakest area sets the level")
        XCTAssertEqual(rec(p).action, .lesson("p3.1"))
        assertExists(rec(p))
    }

    func testChordPlayerWithWeakReadingStartsWithReading() {
        let p = profile("chords.triads", "chords.inversions", "hands.held", "hands.independent", "rhythm.basic")
        XCTAssertEqual(p.weakestArea, .reading)
        XCTAssertEqual(rec(p).action, .lesson(PlacementProfile.readingLesson))
    }

    func testPedalOnlyDoesNotRaiseTheLevel() {
        // The old placement put this learner at level 4.
        let p = profile("pedal.use")
        XCTAssertEqual(p.startLevel, 1)
        XCTAssertEqual(rec(p).action, rec(profile()).action)
    }

    func testReturningPlayerStartsWithASongAtLevelThree() throws {
        let all = PlacementProfile.statements.map { $0.id }
        let p = PlacementProfile(canDo: Set(all))
        XCTAssertNil(p.weakestArea)
        XCTAssertEqual(p.startLevel, 3, "a self-report never places above level 3")
        guard case .song(let id) = rec(p).action else { return XCTFail("expected a song") }
        XCTAssertEqual(pack.songs.first { $0.id == id }?.level, 3)
        // Once that song is started, the next unstarted one is offered: a stable continuation.
        guard case .song(let next) = rec(p, started: [id]).action else { return XCTFail("expected a song") }
        XCTAssertNotEqual(next, id)
    }

    func testSecondStatementAloneCountsAsTheBasics() {
        XCTAssertEqual(profile("hands.independent").score(.coordination), 1)
        XCTAssertEqual(profile("hands.held", "hands.independent").score(.coordination), 2)
    }

    func testHandIndependenceNoLongerPointsAtThePracticeLesson() {
        // The old question sent "two hands with different rhythms" to p4.4, "How to practise".
        for area in PlacementArea.allCases {
            for score in 0...1 { XCTAssertNotEqual(PlacementProfile.bridgeLesson(for: area, score: score), "p4.4") }
        }
        let p = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "chords.triads", "chords.inversions", "hands.held")
        XCTAssertEqual(rec(p).action, .lesson("p3.4"), "a left hand that moves on its own: broken chords under a tune")
        // Hands together from nothing starts at the piano with an easy song, not a lesson.
        let q = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "chords.triads", "chords.inversions")
        guard case .song(let id) = rec(q).action else { return XCTFail("expected a song") }
        XCTAssertEqual(pack.songs.first { $0.id == id }?.level, 1)
    }

    func testEasierAndHarderOverride() {
        var p = PlacementProfile(canDo: Set(PlacementProfile.statements.map { $0.id }))
        p.adjustment = -1
        XCTAssertEqual(p.startLevel, 2)
        p.adjustment = 5
        XCTAssertEqual(p.startLevel, 5, "clamped to the library")
        p.adjustment = -9
        XCTAssertEqual(p.startLevel, 1)
    }

    func testSavedProfileSurvivesARestartAndGrantsNoMastery() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(canDo: ["read.landmarks", "chords.triads"], adjustment: 1, savedAt: Date(timeIntervalSince1970: 1_000))
        let back = try ProgressStore.decodeBackup(try ProgressStore.encodeBackup(progress))
        XCTAssertEqual(back.placement, progress.placement)
        XCTAssertTrue(back.skills.isEmpty, "placement never marks skills as learned")
        XCTAssertTrue(back.lessons.isEmpty)
        // Older progress files have no placement and still load.
        let old = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1}"#.utf8))
        XCTAssertNil(old.placement)
        // A damaged placement does not lose the rest.
        let damaged = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1,"practiceSeconds":12,"placement":{"canDo":7}}"#.utf8))
        XCTAssertNil(damaged.placement)
        XCTAssertEqual(damaged.practiceSeconds, 12)
    }
}

/// Review T11: reading and rhythm bridges, with rhythm-only practice that ignores pitch.
final class T11BridgeTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func taps(_ t: PassageTimeline, shift: [Int: Int64] = [:], skip: Set<Int> = [], extra: [Int64] = [], pitch: (Int) -> Int = { 40 + $0 % 30 }) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        for (i, a) in t.attacks.enumerated() where !skip.contains(i) {
            let at = a.timeUs + (shift[i] ?? 0)
            out.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: pitch(i), velocity: 64, timeUs: at))
            out.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: pitch(i), velocity: 0, timeUs: at + 100_000))
        }
        for x in extra { out.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 50, velocity: 64, timeUs: x)) }
        return renumber(out)
    }

    func song(_ id: String) throws -> SongEntry { try XCTUnwrap(pack.songs.first { $0.id == id }) }

    func phrase(_ id: String, _ a: Int, _ b: Int, tempo: Int = 100) throws -> (Score, PassageTimeline, PassageTimeline) {
        let s = try song(id).score
        let t = s.timeline(passage: s.passage(measures: a, b), tempoPercent: tempo)
        return (s, t, RhythmOnly.timeline(t, hand: .right))
    }

    func testAnyKeysInTimePassAndPitchIsIgnored() throws {
        let (_, t, taps_) = try phrase("ode-to-joy", 0, 1, tempo: 80)
        XCTAssertEqual(taps_.attacks.count, 8, "Ode to Joy, measures 1–2: eight quarter notes")
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_))
        XCTAssertEqual(r.result, .pass)
        XCTAssertTrue(r.isErrorFree)
    }

    func testChordsCountAsOneTap() throws {
        let s = try tiny(twoHandPiece.rh, twoHandPiece.lh)
        let t = s.timeline(passage: s.passage(measures: 0, 0))
        let both = RhythmOnly.timeline(t, hand: .both)
        XCTAssertEqual(both.attacks.count, 4, "melody and chord on the same beat are one tap")
        // Two keys pressed together count once, not as an extra tap.
        var events = taps(both)
        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 48, velocity: 64, timeUs: both.attacks[0].timeUs + 20_000))
        XCTAssertEqual(RhythmOnly.evaluate(timeline: t, hand: .both, events: renumber(events)).extraCount, 0)
    }

    func testPickupInThreeFourIsBeatThree() throws {
        let (score, t, taps_) = try phrase("amazing-grace", 0, 2)
        XCTAssertEqual(RhythmOnly.position(onset: taps_.attacks[0].onsetInMeasure, in: score.measures[0]), "beat 3")
        // Late on the pickup: the remark names measure, beat and the amount, from the saved evaluation.
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, shift: [0: 120_000]))
        let remarks = RhythmOnly.remarks(report: r, timeline: taps_, score: score)
        XCTAssertEqual(remarks.count, r.evaluations.filter { [.early, .late, .missed, .extra].contains($0.classification) }.count)
        let late = try XCTUnwrap(remarks.first { $0.kind == .late })
        XCTAssertEqual(late.position, "beat 3")
        XCTAssertEqual(late.measureNumber, score.measures[0].number)
        let saved = try XCTUnwrap(r.evaluations.first { $0.classification == .late }?.onsetErrorUs)
        XCTAssertEqual(late.offMs, Int((Double(saved) / 1000).rounded()), "the explanation agrees with the saved events")
    }

    func testSixEightCountsInDottedQuarters() throws {
        let (score, _, taps_) = try phrase("greensleeves", 0, 2)
        XCTAssertEqual(RhythmOnly.position(onset: taps_.attacks[0].onsetInMeasure, in: score.measures[0]), "between beats 2 and 3",
                       "the pickup eighth is the last third of beat 2")
        let m1 = taps_.attacks.filter { $0.measureIndex == 1 }.map { RhythmOnly.position(onset: $0.onsetInMeasure, in: score.measures[1]) }
        XCTAssertEqual(m1.first, "beat 1")
        XCTAssertTrue(m1.contains("beat 2"), "\(m1)")
    }

    func testRestsMeanNoTapAndADelayedStartIsHeard() throws {
        let (score, t, taps_) = try phrase("when-the-saints", 2, 3)
        XCTAssertEqual(RhythmOnly.position(onset: taps_.attacks[0].onsetInMeasure, in: score.measures[2]), "beat 2", "the line starts after a rest")
        XCTAssertEqual(RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_)).result, .pass)
        // Tapping on the rest is an extra tap, named as such.
        let onRest = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, extra: [t.measureStartsUs[0]]))
        XCTAssertEqual(onRest.extraCount, 1)
        XCTAssertTrue(RhythmOnly.remarks(report: onRest, timeline: taps_, score: score).contains { $0.kind == .extra })
        // Coming in late on the first tap is reported against beat 2.
        let lateStart = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, shift: [0: 150_000]))
        XCTAssertEqual(RhythmOnly.remarks(report: lateStart, timeline: taps_, score: score).first { $0.kind == .late }?.position, "beat 2")
    }

    func testTiedNotesAreOneTap() throws {
        let (_, t, taps_) = try phrase("amazing-grace", 7, 8)
        // D5 dotted half tied to D5 half, then B4: two taps, not three.
        XCTAssertEqual(taps_.attacks.count, 2)
        let tapOnTie = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, extra: [t.measureStartsUs[1]]))
        XCTAssertEqual(tapOnTie.extraCount, 1, "re-striking a tied note is a tap the music does not have")
    }

    func testFourFourMissedTapIsNamed() throws {
        let (score, t, taps_) = try phrase("ode-to-joy", 0, 1)
        let r = RhythmOnly.evaluate(timeline: t, hand: .right, events: taps(taps_, skip: [2]))
        let missed = RhythmOnly.remarks(report: r, timeline: taps_, score: score).filter { $0.kind == .missed }
        XCTAssertEqual(missed.map { "\($0.measureNumber) \($0.position)" }, ["1 beat 3"])
    }

    func testBridgeLessonsLoadAndStartWithAOneStaffFirstSuccess() throws {
        XCTAssertTrue(pack.problems.isEmpty, "\(pack.problems)")
        let first = try XCTUnwrap(pack.lesson("b1.1"))
        let phraseBlock = try XCTUnwrap(first.blocks.first { $0.type == .phrase })
        XCTAssertEqual(phraseBlock.hand, .right, "the first success reads one staff only")
        XCTAssertEqual(phraseBlock.phraseMode, .wait)
        let m = try XCTUnwrap(phraseBlock.measures)
        XCTAssertLessThanOrEqual(m[1] - m[0] + 1, 2)
        // Every bridge lesson says it can be skipped, and phrases count as tasks.
        for id in ["b1.1", "b1.2", "b1.3"] {
            let lesson = try XCTUnwrap(pack.lesson(id))
            XCTAssertTrue(lesson.blocks.first?.text?.contains("Skip") == true, id)
            XCTAssertTrue(LessonScoring.requiredTasks(lesson).contains { lesson.blocks[$0].type == .phrase }, id)
        }
        // Rhythm-only covers 4/4, 3/4 with a pickup, a rest start, a tie and 6/8.
        let rhythm = try XCTUnwrap(pack.lesson("b1.3")).blocks.filter { $0.phraseMode == .rhythmOnly }
        XCTAssertEqual(Set(rhythm.compactMap { $0.songId }), ["ode-to-joy", "amazing-grace", "when-the-saints", "greensleeves"])
        // Placement sends new readers and new counters here.
        XCTAssertEqual(PlacementProfile.bridgeLesson(for: .reading, score: 0), "b1.1")
        XCTAssertEqual(PlacementProfile.bridgeLesson(for: .rhythm, score: 0), "b1.3")
    }

    func testStaffQuestionsAskForTheNoteShown() {
        for clef in ["treble", "bass"] {
            let notes = clef == "treble" ? ["C4", "G4", "C5"] : ["C3", "F3", "C4"]
            for e in ExerciseGenerator.make(GeneratorSpec(kind: .staffNote, count: 6, notes: notes, clef: clef), seed: 3) {
                XCTAssertEqual(e.kind, .playNote)
                XCTAssertEqual(SpelledPitch(e.staffNotes![0])?.midi, e.rootMidi)
                XCTAssertEqual(ExerciseChecker.note(held: [e.rootMidi!], midi: e.rootMidi!), .correct)
                XCTAssertEqual(ExerciseChecker.note(held: [e.rootMidi! + 12], midi: e.rootMidi!), .wrongNotes(extra: [e.rootMidi! + 12]), "the octave shown matters")
            }
        }
        // Landmark positions.
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("G4")!, clef: "treble"), 2, "second line")
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("C4")!, clef: "treble"), -2, "ledger line below")
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("F3")!, clef: "bass"), 6, "fourth line")
        XCTAssertEqual(Exercise.staffStep(SpelledPitch("C4")!, clef: "bass"), 10, "ledger line above")
    }

    func testStepSkipAnswersMatchTheStaff() {
        for e in ExerciseGenerator.make(GeneratorSpec(kind: .stepSkip, count: 20), seed: 9) {
            let a = SpelledPitch(e.staffNotes![0])!, b = SpelledPitch(e.staffNotes![1])!
            let gap = abs(Exercise.staffStep(a, clef: nil) - Exercise.staffStep(b, clef: nil))
            XCTAssertEqual(e.answer, [0: 0, 1: 1, 2: 2][gap], "\(a) → \(b)")
        }
    }
}
