import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Audit C6 and C12: the step strip folds other phrases, and the step line has one kind of separator.
final class StepGroupTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func testPhrasesFoldIntoGroups() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "clair-de-lune" })
        let groups = StepGroup.make(song.steps)
        XCTAssertEqual(groups.flatMap(\.steps).map(\.id), song.steps.map(\.id), "every step once, in order")
        XCTAssertLessThan(groups.count, song.steps.count / 3, "a long piece has far fewer groups than steps")
        let phrase = try XCTUnwrap(groups.first { $0.steps.count > 1 })
        XCTAssertNotNil(phrase.heading)
        let first = phrase.steps[0].id
        XCTAssertTrue(phrase.summary(done: [first]).hasSuffix("1 of \(phrase.steps.count) done"))
        XCTAssertEqual(phrase.entry(done: [first])?.id, phrase.steps[1].id, "opens the first step not done")
    }

    func testStepLineHasOneSeparator() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        let step = try XCTUnwrap(song.steps.first { $0.title.contains(": ") })
        let line = try XCTUnwrap(StepStripLabel.line(of: step, in: song.steps))
        XCTAssertFalse(line.contains(":"), line)
        XCTAssertTrue(line.hasPrefix("Step "), line)
        XCTAssertNil(StepStripLabel.line(of: nil, in: song.steps))
    }

    /// Large text in a narrow window: fewer words, still the hand, the mode and the speed, and never longer than fits.
    func testShortChoiceWordsSayAllThree() {
        XCTAssertEqual(PracticeChoiceWords.full(hand: .both, mode: .wait, tempoPercent: 100), "Both hands · Wait for me · Speed 100%")
        XCTAssertEqual(PracticeChoiceWords.short(hand: .both, mode: .wait, tempoPercent: 100), "Both · Wait · 100%")
        XCTAssertEqual(PracticeChoiceWords.short(hand: .right, mode: .rhythm, tempoPercent: 85), "Right · In time · 85%")
        for hand in HandSelection.allCases {
            for mode in PracticeMode.allCases {
                XCTAssertLessThanOrEqual(PracticeChoiceWords.short(hand: hand, mode: mode, tempoPercent: 120).count, 22)
            }
        }
    }
}
