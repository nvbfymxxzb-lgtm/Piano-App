import XCTest
import PianoCore   // not @testable: this file sees what the iPad app sees

/// The colours on the notes when an in-time run ends.
final class ResultMarksTests: XCTestCase {
    /// What the music page is left showing on the chord: the last mark given to any of its notes.
    private func chordColour(change: (inout [PerformanceEvent]) -> Void) throws -> (colour: String?, states: [String]) {
        let score = try tiny("[C4 E4 G4]:h D4:h | C4:w")
        let t = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        let chord = Set(t.attacks(for: .right).filter { $0.timeUs == 0 }.map(\.matchKey))
        XCTAssertEqual(chord.count, 3)
        var events = play(t, hand: .right)
        change(&events)
        let marks = ResultMarks.make(RhythmEvaluator.evaluate(timeline: t, hand: .right, events: renumber(events)))
        return (marks.last { !chord.isDisjoint(with: $0.keys) }?.state, marks.map(\.state))
    }

    func testAChordPlayedRightIsCorrect() throws {
        let r = try chordColour { _ in }
        XCTAssertEqual(r.colour, "correct")
        XCTAssertEqual(r.states, ["correct"])
    }

    func testAChordWithOneMissedNoteEndsUpMissed() throws {
        let r = try chordColour { events in events.removeAll { $0.pitch == 64 } }
        XCTAssertEqual(r.colour, "missed")
        XCTAssertEqual(r.states, ["correct", "missed"])
    }

    func testAChordWithOneWrongNoteEndsUpMissed() throws {
        let r = try chordColour { events in for i in events.indices where events[i].pitch == 64 { events[i].pitch = 65 } }
        XCTAssertEqual(r.colour, "missed")
    }

    func testMissedWinsOverLateAndLateOverCorrect() throws {
        func late(_ events: inout [PerformanceEvent]) {
            for i in events.indices where events[i].pitch == 67 && events[i].type == .noteOn { events[i].timeUs += 130_000 }
        }
        XCTAssertEqual(try chordColour { late(&$0) }.colour, "late")
        let r = try chordColour { events in late(&events); events.removeAll { $0.pitch == 64 } }
        XCTAssertEqual(r.colour, "missed")
        XCTAssertEqual(r.states, ["correct", "late", "missed"])
    }
}
