import XCTest
@testable import Curriculum
import MusicModel
import PracticeEngine

final class ListenLoudnessTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()

    /// Every song and every lesson exercise without its own loudness: each note exactly as loud as before (78 right, 62 left).
    func testEverythingElseSoundsAsBefore() throws {
        var notes = 0, pieces = 0
        func check(_ s: SongEntry, _ written: [String: Int]) {
            XCTAssertTrue(written.isEmpty, s.id); pieces += 1
            for a in s.score.timeline(passage: s.score.wholePassage, tempoPercent: 100).attacks {
                XCTAssertEqual(ListenLoudness.velocity(a, written: written), a.hand == .right ? 78 : 62); notes += 1
            }
        }
        for s in Self.pack.songs { check(s, [:]) }
        for l in Self.pack.lessons where !l.id.hasPrefix("p8.") { XCTAssertTrue(l.blocks.allSatisfy { $0.loudness == nil }, l.id) }
        for b in Self.pack.lessons.flatMap(\.blocks) where b.type == .phrase && b.loudness == nil {
            guard let s = b.inlineSong else { continue }
            check(s, ListenLoudness.written(b.loudness, score: s.score, first: b.measures![0], last: b.measures![1]))
        }
        XCTAssertGreaterThan(pieces, 90)
        XCTAssertGreaterThan(notes, 1000)
    }

    /// The numbers land on the notes in order, in the lesson's own exercise and in a song's bars; a wrong count changes nothing.
    func testTheShapeLandsOnItsNotes() throws {
        func play(_ s: SongEntry, _ first: Int, _ last: Int, _ loud: [String: [Int]], _ h: Hand) -> [Int] {
            let w = ListenLoudness.written(loud, score: s.score, first: first, last: last)
            return s.score.timeline(passage: s.score.passage(measures: first, last), tempoPercent: 70).attacks.filter { $0.hand == h }.map { ListenLoudness.velocity($0, written: w) }
        }
        let hill = [48, 58, 68, 78, 90, 78, 68, 58, 48]
        let src = SongSource(title: "Hill", time: "4/4", tempo: 60, rh: "(C4:q/1 D4/2 E4/3 F4/4 | G4:q/5 F4/4 E4/3 D4/2 | C4:w/1)", lh: "r:w | r:w | r:w")
        let s = SongEntry(id: "hill", origin: .bundled, level: 3, score: try TinyNotation.parse(src))
        XCTAssertEqual(play(s, 0, 2, ["right": hill], .right), hill)
        XCTAssertEqual(play(s, 0, 2, ["right": [1, 2]], .right), Array(repeating: 78, count: 9))
        let auld = try XCTUnwrap(Self.pack.songs.first { $0.id == "auld-lang-syne" })
        let r = Array(50..<79), l = Array(repeating: 44, count: 31)
        XCTAssertEqual(play(auld, 0, 8, ["right": r, "left": l], .right), r)
        XCTAssertEqual(play(auld, 0, 8, ["right": r, "left": l], .left), l)
        let ode = try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" })
        XCTAssertEqual(play(ode, 0, 7, ["right": Array(40..<70)], .right), Array(40..<70))
    }
}
