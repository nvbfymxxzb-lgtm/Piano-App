import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The pedal cue in Wait for me: which groups say Press, Lift, press or Lift.
final class PedalCueTests: XCTestCase {
    private func group(_ i: Int, measure: Int, onset: Rational = .zero) -> OnsetGroup {
        let a = ExpectedAttack(id: "n\(i)@0", noteId: "n\(i)", matchKey: "n\(i)", midi: 60, hand: .right, occurrenceIndex: 0,
                               measureIndex: measure, position: .zero, onsetInMeasure: onset, timeUs: Int64(i) * 500_000,
                               durationUs: 400_000, unscored: false)
        return OnsetGroup(index: i, timeUs: a.timeUs, attacks: [a])
    }

    func testFirstChangePressesThenLaterChangesLiftAndPress() {
        let half = Rational(1, 2)
        let groups = [group(0, measure: 0), group(1, measure: 0, onset: half), group(2, measure: 1), group(3, measure: 1, onset: half), group(4, measure: 2)]
        let changes = [ScorePosition(measureIndex: 0), ScorePosition(measureIndex: 1), ScorePosition(measureIndex: 2)]
        let cues = PedalCue.cues(groups: groups, changes: changes, tasks: [])
        XCTAssertEqual(cues, [0: .press, 2: .liftAndPress, 4: .liftAndPress])
    }

    func testReleaseOnlyLiftsAndTheNextChangePresses() {
        let groups = (0..<4).map { group($0, measure: $0) }
        let changes = (0..<4).map { ScorePosition(measureIndex: $0) }
        let cues = PedalCue.cues(groups: groups, changes: changes, tasks: [.clearAndRepedal, .releaseOnly, .unknown, .clearAndRepedal])
        XCTAssertEqual(cues, [0: .press, 1: .lift, 3: .press], "unknown says nothing")
    }

    func testChangeInsideAHeldNoteShowsAtTheNextGroup() {
        let groups = [group(0, measure: 0), group(1, measure: 2)]
        let changes = [ScorePosition(measureIndex: 0), ScorePosition(measureIndex: 1, onset: Rational(1, 4))]
        XCTAssertEqual(PedalCue.cues(groups: groups, changes: changes, tasks: []), [0: .press, 1: .liftAndPress])
    }

    func testARepeatStartsANewPass() {
        let groups = [group(0, measure: 0), group(1, measure: 1), group(2, measure: 0), group(3, measure: 1)]
        let changes = [ScorePosition(measureIndex: 0), ScorePosition(measureIndex: 1)]
        XCTAssertEqual(PedalCue.cues(groups: groups, changes: changes, tasks: []),
                       [0: .press, 1: .liftAndPress, 2: .liftAndPress, 3: .liftAndPress])
    }

    func testNoChangesNoCues() {
        XCTAssertTrue(PedalCue.cues(groups: [group(0, measure: 0)], changes: [], tasks: []).isEmpty)
    }

    /// Going back to the first bar with the foot still down: that chord's "Press" becomes "Lift, press".
    func testPressBecomesLiftPressWhenThePedalIsDownAfterGoingBack() {
        var box = PedalCueBox([0: .press, 2: .liftAndPress])
        XCTAssertEqual(box.cue(at: 0, pedalDown: false), .press)
        XCTAssertNil(box.cue(at: 1, pedalDown: true))
        XCTAssertEqual(box.cue(at: 2, pedalDown: true), .liftAndPress)
        box.startOver()
        XCTAssertEqual(box.cue(at: 0, pedalDown: true), .liftAndPress)
        box.startOver()
        XCTAssertEqual(box.cue(at: 0, pedalDown: false), .press, "back again with the foot up")
    }

    /// A new round or Start with the pedal held is a new box; the first chord comes up with the pedal down.
    func testStartWithThePedalHeldSaysLiftPress() {
        var box = PedalCueBox([0: .press])
        XCTAssertEqual(box.cue(at: 0, pedalDown: true), .liftAndPress)
    }

    /// The words are chosen as the chord comes up and stay: the pedal is not followed while a chord is waited for, not
    /// even when part of the chord is played and the box is asked again.
    func testTheBoxDoesNotFollowThePedalWhileAChordIsWaitedFor() {
        var box = PedalCueBox([0: .press, 1: .press])
        XCTAssertEqual(box.cue(at: 0, pedalDown: false), .press)
        XCTAssertEqual(box.cue(at: 0, pedalDown: true), .press)
        XCTAssertEqual(box.cue(at: 1, pedalDown: true), .liftAndPress)
        XCTAssertEqual(box.cue(at: 1, pedalDown: false), .liftAndPress)
    }

    /// Only "Press" depends on the pedal: every other cue stays as worked out, and a chord without one says nothing.
    func testOtherCuesDoNotDependOnThePedal() {
        for down in [true, false] {
            var box = PedalCueBox([0: .lift, 1: .liftAndPress])
            XCTAssertEqual(box.cue(at: 0, pedalDown: down), .lift)
            XCTAssertEqual(box.cue(at: 1, pedalDown: down), .liftAndPress)
            XCTAssertNil(box.cue(at: 2, pedalDown: down))
        }
    }

    /// The bundled pieces with chord changes get cues in Wait for me, both hands, from their first chord.
    func testBundledPiecesWithChordChangesGetCues() throws {
        let pack = ContentPack.loadBundled()
        for song in pack.songs where !song.chordChanges.isEmpty {
            let t = song.score.timeline(passage: song.score.wholePassage)
            let session = WaitModeSession(timeline: t, hand: .both, tolerances: Tolerances())
            let cues = PedalCue.cues(groups: session.groups, changes: song.chordChanges, tasks: song.pedalTasks)
            XCTAssertFalse(cues.isEmpty, song.id)
            XCTAssertEqual(cues.values.filter { $0 == .press }.count, 1, "\(song.id): pressed once, then changed")
        }
    }
}
