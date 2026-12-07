import XCTest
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
}
