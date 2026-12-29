import XCTest
import Foundation
import MusicModel
import ScoreImport

/// `TinyNotation`'s slur and staccato signs, and the curve and the dot `MusicXMLWriter` writes for them.
final class SlurSignTests: XCTestCase {
    private func score(_ rh: String, lh: String = "r:w", time: String = "4/4", rh2: String? = nil) throws -> Score {
        try TinyNotation.parse(SongSource(title: "Slurs", time: time, rh: rh, lh: lh, rh2: rh2))
    }
    private func slurs(_ xml: String) -> [String] {
        xml.components(separatedBy: "<slur ").dropFirst().map { String($0.prefix { $0 != "/" }) }
    }

    func testTheSignSetsEachNotesPlaceAndChangesNothingElse() throws {
        let with = try score("(E4:q/3 D4/2) (F4/4 E4 | [C4/1 E4/3]:h) r:h", lh: "r:w | r:w")
        let without = try score("E4:q/3 D4/2 F4/4 E4 | [C4/1 E4/3]:h r:h", lh: "r:w | r:w")
        XCTAssertEqual(with.notes.filter { $0.hand == .right }.map(\.slur), [.start, .end, .start, .inside, .end, .end])
        var bare = with
        bare.notes = bare.notes.map { var n = $0; n.slur = nil; n.drawsMarks = nil; return n }
        XCTAssertEqual(bare.notes, without.notes)
        XCTAssertTrue(without.notes.allSatisfy { $0.slur == nil && $0.drawsMarks == nil })
    }

    func testMistakesAreRefusedWithAClearError() {
        for (rh, words) in [("(E4:q D4 F4 E4", "rh: the slur from '(E4:q' is never closed"),
                            ("(E4:q D4) F4) E4", "rh: a slur closes at 'F4)' but none is open"),
                            ("(E4:q D4)) F4 E4", "rh: a slur closes at 'D4))' but none is open"),
                            ("E4:q (D4 (F4 E4)", "rh: a slur opens at '(F4' but the one from '(D4' is still open"),
                            ("(E4:q) D4 F4 E4", "rh: the slur at '(E4:q)' needs two notes"),
                            ("(r:q D4) F4 E4", "rh: a slur starts or ends on the rest '(r:q'"),
                            ("(E4:q r) F4 E4", "rh: a slur starts or ends on the rest 'r)'")] {
            XCTAssertThrowsError(try score(rh), rh) { XCTAssertEqual(($0 as? TinyNotationError)?.message, words) }
        }
    }

    func testWrittenAndReadBack() throws {
        // Both hands at once, a second voice, a chord, a tie and a slur over the bar line.
        let s = try score("(E5:q/3 D5/2) F5 E5 | r:h (D5:h~/1 | D5:q [C5 E5]) r:h", lh: "(C3:h G3) | r:w | r:w", rh2: "r:h (G4:q F4) | r:w | r:w")
        let xml = MusicXMLWriter.write(s)
        XCTAssertEqual(slurs(xml).filter { $0.contains("start") }.count, 4)
        XCTAssertEqual(slurs(xml).filter { $0.contains("stop") }.count, 4)
        let back = try ScoreImporter.importXML(Data(xml.utf8)).score
        // The curve is written on the lowest note of a chord.
        func key(_ n: ScoreNote) -> String { "\(n.matchKey) \(n.hand) \(n.slur.map(\.rawValue) ?? "-")" }
        func keys(_ s: Score) -> [String] { s.notes.filter { $0.voice == 1 && $0.id.hasSuffix(".p0") }.map(key).sorted() }
        XCTAssertEqual(keys(back), keys(s))
        XCTAssertTrue(back.notes.allSatisfy { $0.drawsMarks == nil })
    }

    /// Imported slurs are read for the joined-notes measure, but the app's own writing of them stays as it was: no curves.
    func testImportedSlursAreStillNotWritten() throws {
        let back = try ScoreImporter.importXML(Data(MusicXMLWriter.write(try score("(E4:q D4) (F4 E4)")).utf8)).score
        XCTAssertEqual(back.notes.filter { $0.hand == .right }.map(\.slur), [.start, .end, .start, .end])
        XCTAssertEqual(slurs(MusicXMLWriter.write(back)), [])
    }

    func testTheStaccatoDot() throws {
        let s = try score("C4:q!/1 [E4/2 G4/4]! (D4 C4!/1) | D4:h r", lh: "C3:w | r:w")
        XCTAssertEqual(s.notes.filter { $0.hand == .right }.map(\.staccato), [true, true, true, nil, true, nil])
        XCTAssertEqual(s.notes.filter { $0.hand == .right }.map(\.finger), [1, 2, 4, nil, 1, nil])
        XCTAssertEqual(s.notes.last { $0.hand == .right }?.duration, Rational(1, 2), "the length still carries over")
        let xml = MusicXMLWriter.write(s)
        XCTAssertEqual(xml.components(separatedBy: "<staccato/>").count - 1, 3)
        let back = try ScoreImporter.importXML(Data(xml.utf8)).score
        XCTAssertEqual(back.notes.filter { $0.staccato == true }.map(\.matchKey), ["0:60:0/1", "0:64:1/4", "0:60:3/4"])
        // Read from a file, the dot is still not written.
        XCTAssertFalse(MusicXMLWriter.write(back).contains("staccato"))
        for rh in ["r:q! C4 D4 E4", "C4:q r! D4 E4", "C4:q!~ C4 D4 E4", "C4:q~! C4 D4 E4"] { XCTAssertThrowsError(try score(rh), rh) }
    }

    /// A few bars cut out of a piece: a slur with only one end inside them is left out.
    func testASlurCutByAnExcerptIsLeftOut() throws {
        var s = try score("E4:q D4 F4 (E4 | D4) (C4 D4) E4", lh: "r:w | r:w")
        XCTAssertEqual(slurs(MusicXMLWriter.write(s)).count, 4)
        s.notes.removeAll { $0.measureIndex == 0 }
        XCTAssertEqual(slurs(MusicXMLWriter.write(s)), ["type=\"start\" number=\"1\"", "type=\"stop\" number=\"1\""])
    }
}
