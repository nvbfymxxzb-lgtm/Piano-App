import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The coach's advice after a run (audit findings 2 and 5, 16 December 2026).
final class CoachAdviceTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    private func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.pack.songs.first { $0.id == id }) }

    /// A graded run of `scored` notes with these slips and hints.
    private func report(_ result: AttemptResult, mode: PracticeMode, slips: Int = 0, assisted: Bool = false) -> AttemptReport {
        AttemptReport(mode: mode, evaluations: [], scoredCount: 30, matchedCount: 30 - slips, missedCount: slips, extraCount: 0, wrongCount: 0,
                      onTimeCount: 30 - slips, excludedCount: 0, assisted: assisted, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    /// The line the result card shows under its headline.
    private func cardLine(_ r: AttemptReport, _ s: Suggestion) -> String { ResultCardText.line(headline: RunLabel(r).title, message: s.message) }

    // MARK: Finding 2: a free-practice pass is never sent on to the next step

    func testAPassThatEarnedTheStepGoesOnToTheNextStep() throws {
        let score = try song("ode-to-joy").score
        var coach = Coach()
        let r = report(.pass, mode: .wait)
        let s = coach.record(r, score: score, firstMeasure: 0, lastMeasure: 3, hand: .both, tempoPercent: 100)
        XCTAssertEqual(s.action, .nextStep)
        XCTAssertEqual(cardLine(r, s), "Every note right: on to the next step.")
    }

    func testAFreePracticePassOnAStepsScreenOffersTheStepAgain() throws {
        let score = try song("ode-to-joy").score
        for (r, line) in [(report(.pass, mode: .wait), "This was free practice, so the step is not ticked yet."),
                          (report(.pass, mode: .wait, slips: 1), "This was free practice, so the step is not ticked yet."),
                          (report(.pass, mode: .wait, assisted: true), "You got there with hints. This was free practice, so the step is not ticked yet.")] {
            var coach = Coach()
            let s = coach.record(r, score: score, firstMeasure: 0, lastMeasure: 3, hand: .right, tempoPercent: 100, credit: .offStep)
            XCTAssertEqual(s.action, .backToStep, RunLabel(r).title)
            XCTAssertEqual(cardLine(r, s), line)
        }
        // In time at full speed, on the second pass in a row, where a credited run would go on.
        var coach = Coach()
        let fast = report(.pass, mode: .rhythm)
        _ = coach.record(fast, score: score, firstMeasure: 0, lastMeasure: 3, hand: .right, tempoPercent: 100, credit: .offStep)
        XCTAssertEqual(coach.record(fast, score: score, firstMeasure: 0, lastMeasure: 3, hand: .right, tempoPercent: 100, credit: .offStep).action,
                       .backToStep)
    }

    func testAPassWithNoStepIsOfferedOnceMore() throws {
        let score = try song("ode-to-joy").score
        for (r, line) in [(report(.pass, mode: .wait), "Every note right."),
                          (report(.pass, mode: .wait, slips: 2), "Once more, aiming for no mistakes."),
                          (report(.pass, mode: .wait, assisted: true), "You got there with hints. Try once more without them.")] {
            var coach = Coach()
            let s = coach.record(r, score: score, firstMeasure: 2, lastMeasure: 2, hand: .both, tempoPercent: 100, credit: .noStep)
            XCTAssertEqual(s.action, .repeatSame, RunLabel(r).title)
            XCTAssertEqual(cardLine(r, s), line)
        }
    }

    func testNoAdviceAfterFreePracticeTalksOfMovingOn() throws {
        let score = try song("ode-to-joy").score
        for credit in [RunCredit.offStep, .noStep] {
            for mode in [PracticeMode.wait, .rhythm] {
                for tempo in [60, 100] {
                    var coach = Coach()
                    for r in [report(.pass, mode: mode), report(.pass, mode: mode, slips: 1), report(.pass, mode: mode, assisted: true),
                              report(.pass, mode: mode), report(.pass, mode: mode)] {
                        let s = coach.record(r, score: score, firstMeasure: 0, lastMeasure: 3, hand: .both, tempoPercent: tempo, credit: credit)
                        XCTAssertNotEqual(s.action, .nextStep)
                        let words = s.message.lowercased()
                        XCTAssertFalse(words.contains("next step") || words.contains("move on"), s.message)
                    }
                }
            }
        }
    }

    // MARK: Finding 5: notes named as the music writes them

    /// A failed run whose one slip is `attack` played as `played` (or missed when nil).
    private func slip(at attack: ExpectedAttack, played: Int?) -> AttemptReport {
        let e = Evaluation(expectedId: attack.id, observedSeqs: played == nil ? [] : [1], classification: played == nil ? .missed : .wrongPitch,
                           expectedMidi: attack.midi, playedMidi: played, octaveError: played.map { abs($0 - attack.midi) == 12 } ?? false,
                           measureIndex: attack.measureIndex)
        return AttemptReport(mode: .wait, evaluations: [e], scoredCount: 10, matchedCount: 9, missedCount: played == nil ? 3 : 0, extraCount: 0,
                             wrongCount: played == nil ? 0 : 3, onTimeCount: 9, excludedCount: 0, assisted: false, result: .fail,
                             troubleMeasures: [attack.measureIndex], meanOnsetErrorUs: nil)
    }

    func testAFlatKeysNotesAreNamedWithFlats() throws {
        let hatikvah = try song("hatikvah")
        XCTAssertTrue(hatikvah.score.prefersFlats)
        let t = hatikvah.score.timeline(passage: hatikvah.score.wholePassage)
        let bFlat = try XCTUnwrap(t.attacks(for: .both).first { $0.midi == 70 })
        let bar = hatikvah.score.measures[bFlat.measureIndex].number
        var coach = Coach()
        XCTAssertEqual(coach.record(slip(at: bFlat, played: 69), score: hatikvah.score, firstMeasure: 0, lastMeasure: 15, hand: .both, tempoPercent: 100).message,
                       "In measure \(bar) you played A4 where B♭4 is written. Try again.")
        var again = Coach()
        XCTAssertEqual(again.record(slip(at: bFlat, played: nil), score: hatikvah.score, firstMeasure: 0, lastMeasure: 15, hand: .both, tempoPercent: 100).message,
                       "In measure \(bar) the B♭4 was missed. Try again.")
        // A key the piece writes nowhere is named from the key signature: E♭, not D♯.
        let a4 = try XCTUnwrap(t.attacks(for: .both).first { $0.midi == 69 })
        var third = Coach()
        let wrongKey = third.record(slip(at: a4, played: 75), score: hatikvah.score, firstMeasure: 0, lastMeasure: 15, hand: .both, tempoPercent: 100).message
        XCTAssertTrue(wrongKey.contains("you played E♭5 where A4 is written"), wrongKey)
    }

    func testASharpKeysNotesKeepTheirSharps() throws {
        let elise = try song("fur-elise")
        let t = elise.score.timeline(passage: elise.score.wholePassage)
        let dSharp = try XCTUnwrap(t.attacks(for: .right).first { $0.midi == 75 })
        var coach = Coach()
        let message = coach.record(slip(at: dSharp, played: 74), score: elise.score, firstMeasure: 0, lastMeasure: 7, hand: .both, tempoPercent: 100).message
        XCTAssertTrue(message.contains("you played D5 where D♯5 is written"), message)
    }

    func testSpelledNameUsesTheWrittenNote() throws {
        let hatikvah = try song("hatikvah")
        let t = hatikvah.score.timeline(passage: hatikvah.score.wholePassage)
        let bFlat = try XCTUnwrap(t.attacks(for: .both).first { $0.midi == 70 })
        XCTAssertEqual(hatikvah.score.spelledName(70, attackId: bFlat.id), "B♭4")
        XCTAssertEqual(hatikvah.score.spelledName(70), "B♭4")
        // Every black key the piece never writes is named with a flat, from its key signature.
        let written = Set(hatikvah.score.notes.map(\.pitch.midi))
        let unwritten = (48...84).filter { [1, 3, 6, 8, 10].contains($0 % 12) && !written.contains($0) }
        XCTAssertFalse(unwritten.isEmpty)
        for midi in unwritten { XCTAssertTrue(hatikvah.score.spelledName(midi).contains("♭"), "\(midi): \(hatikvah.score.spelledName(midi))") }
    }

    /// The hand-position words name a key no note names (a thumb resting on a black key it does not play) from the
    /// piece's key: B♭ in Hatikvah, not A♯. The music's own spelling still comes first.
    func testHandPlacesSpellAnUnnamedKeyFromThePiecesKey() throws {
        let hatikvah = try song("hatikvah")
        XCTAssertTrue(hatikvah.score.prefersFlats)
        XCTAssertEqual(HandPlaces.name(70, noteId: nil, names: [:], preferFlats: hatikvah.score.prefersFlats), "B♭")
        XCTAssertEqual(HandPlaces.name(70, noteId: nil, names: [:]), "A♯", "a piece with sharps, or none, as before")
        XCTAssertEqual(HandPlaces.name(70, noteId: "n1", names: ["n1": "A♯"], preferFlats: true), "A♯")
    }
}
