import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import ScoreImport

/// Regressions for the 30 November audit, problem 1: a first bar marked as a pickup but as long as a full bar or longer
/// gave a negative count-in, and the practice screen stopped the app when it tried to count it.
final class AuditFixTests: XCTestCase {
    private func xml(firstBarWholeNotes: Int) -> Data {
        let notes = String(repeating: "<note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration><type>whole</type></note>",
                           count: firstBarWholeNotes)
        return Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <score-partwise version="3.1"><part-list><score-part id="P1"><part-name>P</part-name></score-part></part-list>
        <part id="P1"><measure number="0" implicit="yes"><attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time>
        <staves>1</staves><clef><sign>G</sign><line>2</line></clef></attributes>\(notes)</measure>
        <measure number="1"><note><pitch><step>D</step><octave>4</octave></pitch><duration>4</duration><type>whole</type></note></measure>
        </part></score-partwise>
        """.utf8)
    }

    func testOverlongImplicitFirstBarIsNotAPickup() throws {
        let score = try ScoreImporter.importXML(xml(firstBarWholeNotes: 3)).score
        let first = score.measures[0]
        XCTAssertFalse(first.isPickup)
        XCTAssertGreaterThanOrEqual(ScoreSeek.countInBeats(for: first), 1)
        // Now that it is not a pickup, the usual "much longer than its time signature" warning is shown.
        XCTAssertTrue(score.warnings.contains { $0.code == "longMeasure" && $0.measureIndex == 0 })
    }

    func testFullLengthImplicitFirstBarIsNotAPickup() throws {
        let score = try ScoreImporter.importXML(xml(firstBarWholeNotes: 1)).score
        XCTAssertFalse(score.measures[0].isPickup)
        XCTAssertEqual(ScoreSeek.countInBeats(for: score.measures[0]), 4)
    }

    func testCountInIsNeverBelowOneBeat() {
        let fourFour = TimeSignature(beats: 4, beatType: 4)
        // A pickup measure built by hand (not through the importer) that is far too long.
        let broken = Measure(index: 0, number: "0", length: Rational(3, 1), time: fourFour, isPickup: true)
        XCTAssertEqual(ScoreSeek.countInBeats(for: broken), 4)
        // Real pickups count as before.
        let oneBeat = Measure(index: 0, number: "0", length: Rational(1, 4), time: fourFour, isPickup: true)
        XCTAssertEqual(ScoreSeek.countInBeats(for: oneBeat), 3)
        let threeBeats = Measure(index: 0, number: "0", length: Rational(3, 4), time: fourFour, isPickup: true)
        XCTAssertEqual(ScoreSeek.countInBeats(for: threeBeats), 5)
        for beats in 1...12 {
            for d in [2, 4, 8] {
                let t = TimeSignature(beats: beats, beatType: d)
                for n in 1...40 {
                    let m = Measure(index: 0, number: "0", length: Rational(Int64(n), Int64(d)), time: t, isPickup: true)
                    XCTAssertGreaterThanOrEqual(ScoreSeek.countInBeats(for: m), 1, "\(beats)/\(d), pickup \(n)/\(d)")
                }
            }
        }
    }
}
