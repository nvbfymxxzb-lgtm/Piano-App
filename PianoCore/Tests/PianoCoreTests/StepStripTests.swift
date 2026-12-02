import XCTest
@testable import MusicModel
@testable import PracticeEngine

/// The practice screen's step strip labels (docs/UX-PLAN.md step 2.2).
final class StepStripTests: XCTestCase {

    func testEveryGeneratedStepGetsAShortLabel() throws {
        let s = try tiny(Array(repeating: "C4:w", count: 9).joined(separator: " | "), Array(repeating: "C3:w", count: 9).joined(separator: " | "))
        let steps = LearningPath.generate(score: s, troubleSpots: [2...3])
        let labels = Dictionary(uniqueKeysWithValues: steps.map { ($0.id, StepStripLabel($0)) })
        XCTAssertEqual(labels["listen"], StepStripLabel(heading: nil, title: "Listen"))
        XCTAssertEqual(labels["p0.rh"], StepStripLabel(heading: "Phrase 1", title: "Right hand"))
        XCTAssertEqual(labels["p0.lh"], StepStripLabel(heading: "Phrase 1", title: "Left hand"))
        XCTAssertEqual(labels["p0.both.wait"], StepStripLabel(heading: "Phrase 1", title: "Hands together"))
        XCTAssertEqual(labels["p0.both.60"], StepStripLabel(heading: "Phrase 1", title: "In time, slowly"))
        XCTAssertEqual(labels["p1.both.80"], StepStripLabel(heading: "Phrase 2", title: "Nearly full speed"))
        XCTAssertEqual(labels["j1"], StepStripLabel(heading: nil, title: "Join phrases 1 and 2"))
        XCTAssertEqual(labels["mix"], StepStripLabel(heading: nil, title: "Mix the phrases"))
        XCTAssertEqual(labels["t0"], StepStripLabel(heading: nil, title: "Hardest spot 1"))
        XCTAssertEqual(labels["whole.70"], StepStripLabel(heading: "Whole piece", title: "Slowly"))
        XCTAssertEqual(labels["whole.100"], StepStripLabel(heading: "Whole piece", title: "Full speed"))
        XCTAssertEqual(labels["perform"], StepStripLabel(heading: nil, title: "Perform"))
        for step in steps {
            let label = StepStripLabel(step)
            XCTAssertLessThanOrEqual(label.title.count, 20, "\(step.id): \(label.title)")
            XCTAssertFalse(label.title.isEmpty)
        }
    }

    func testOneHandSongsSayFindTheNotes() throws {
        let s = try tiny("C4:w | D4:w | E4:w | F4:w")
        let step = try XCTUnwrap(LearningPath.generate(score: s).first { $0.id == "p0.both.wait" })
        XCTAssertEqual(StepStripLabel(step), StepStripLabel(heading: "Phrase 1", title: "Find the notes"))
    }

    func testPosition() throws {
        let s = try tiny("C4:w | D4:w | E4:w | F4:w")
        let steps = LearningPath.generate(score: s)
        XCTAssertEqual(StepStripLabel.position(of: "listen", in: steps), "Step 1 of \(steps.count)")
        XCTAssertEqual(StepStripLabel.position(of: "perform", in: steps), "Step \(steps.count) of \(steps.count)")
        XCTAssertNil(StepStripLabel.position(of: "focus", in: steps), "a step made up for the screen is not in the song")
        XCTAssertNil(StepStripLabel.position(of: nil, in: steps))
    }
}

/// The short "well done" after a run (docs/UX-PLAN.md step 3.3).
final class StepCelebrationTests: XCTestCase {
    private func steps() throws -> [LearningStep] {
        LearningPath.generate(score: try tiny("C4:w | D4:w | E4:w | F4:w"))
    }

    func testOnlyARunThatCompletesASongStepIsCelebrated() throws {
        let steps = try steps()
        XCTAssertEqual(StepCelebration.message(stepId: "p0.both.wait", steps: steps, completedNow: true, doneBefore: [], doneAfter: ["p0.both.wait"]),
                       "Step done")
        XCTAssertNil(StepCelebration.message(stepId: "p0.both.wait", steps: steps, completedNow: false, doneBefore: [], doneAfter: []),
                     "a failed run, or a pass in free practice, completes nothing")
        XCTAssertNil(StepCelebration.message(stepId: nil, steps: steps, completedNow: true, doneBefore: [], doneAfter: []))
        XCTAssertNil(StepCelebration.message(stepId: "focus", steps: steps, completedNow: true, doneBefore: [], doneAfter: []),
                     "a step made up for the screen is not one of the song's")
        XCTAssertEqual(StepCelebration.message(stepId: "p0.both.wait", steps: steps, completedNow: true,
                                               doneBefore: ["p0.both.wait"], doneAfter: ["p0.both.wait"]),
                       "Step done", "passing a step again is still a finished step")
    }

    func testTheLastStepFinishesTheSongOnce() throws {
        let steps = try steps()
        let all = Set(steps.map(\.id))
        let allButLast = all.subtracting(["perform"])
        XCTAssertEqual(StepCelebration.message(stepId: "perform", steps: steps, completedNow: true, doneBefore: allButLast, doneAfter: all),
                       "Song finished: every step done")
        XCTAssertEqual(StepCelebration.message(stepId: "perform", steps: steps, completedNow: true, doneBefore: all, doneAfter: all),
                       "Step done", "already finished: no second song celebration")
    }
}
