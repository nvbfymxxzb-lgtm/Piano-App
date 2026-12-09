import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import TheoryKit

/// "Warm up in this key" on the song page.
final class WarmUpTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    private func song(_ id: String) -> SongEntry { Self.pack.songs.first { $0.id == id }! }

    func testTheChordsAreThePiecesOwnInRootPosition() {
        XCTAssertEqual(WarmUp.chords(for: song("late-bus-swing")).map(\.symbol), ["F7", "B♭7", "C7", "F"])
        XCTAssertEqual(WarmUp.chords(for: song("october-steps")).map(\.symbol), ["Am7", "D7", "Gmaj7", "Em7"])
        for s in Self.pack.songs {
            let chords = WarmUp.chords(for: s)
            XCTAssertTrue((2...4).contains(chords.count), s.id)
            XCTAssertTrue(chords.allSatisfy { $0.inversion == 0 }, s.id)
        }
    }

    func testWithoutChordNamesItUsesTheKeysMainChords() {
        let canon = song("canon-in-d")
        XCTAssertTrue(canon.chordNames.isEmpty)
        XCTAssertEqual(WarmUp.chords(for: canon).map(\.symbol), ["D", "G", "A", "D"])
    }

    func testMinorScaleFollowsThePiece() {
        XCTAssertEqual(WarmUp.scaleType(for: song("fur-elise")), .harmonicMinor, "G sharp throughout")
        XCTAssertEqual(WarmUp.scaleType(for: song("night-drive")), .naturalMinor, "Rock in A minor, no G sharp")
        XCTAssertEqual(WarmUp.scaleType(for: song("ode-to-joy")), .major)
    }

    func testTheWarmUpIsTheScaleThenTheChords() throws {
        let s = song("amazing-grace")
        let w = WarmUp.entry(for: s)
        XCTAssertEqual(w.title, "G major warm-up")
        XCTAssertEqual(w.id, "warmup-amazing-grace")
        XCTAssertEqual(w.score.measures.map(\.number), w.score.measures.indices.map { "\($0 + 1)" })
        XCTAssertEqual(Set(w.score.notes.map(\.id)).count, w.score.notes.count, "Note ids stay unique")
        let first = try XCTUnwrap(w.score.notes.filter { $0.hand == .right }.min { ($0.measureIndex, $0.onset) < ($1.measureIndex, $1.onset) })
        XCTAssertEqual(first.midi, 67, "Starts on G")
        let lastBar = try XCTUnwrap(w.score.measures.last).index
        XCTAssertEqual(Set(w.score.notes.filter { $0.measureIndex == lastBar && $0.hand == .right }.map { $0.midi % 12 }), [7, 11, 2], "Ends on a G chord")
        XCTAssertTrue(w.score.notes.allSatisfy { $0.measureIndex < w.score.measures.count })
        XCTAssertFalse(w.score.notes.filter { $0.measureIndex < 4 }.contains { $0.hand == .left }, "Level 1: the scale in the right hand only")
        XCTAssertTrue(WarmUp.entry(for: song("fur-elise")).score.notes.filter { $0.measureIndex < 4 }.contains { $0.hand == .left },
                      "From level 3 the scale is hands together")
    }

    func testEveryWarmUpCanBePlayed() {
        for s in Self.pack.songs {
            let w = WarmUp.entry(for: s)
            XCTAssertGreaterThan(w.score.notes.count, 20, s.id)
            let t = w.score.timeline(passage: w.score.wholePassage, tempoPercent: 100)
            XCTAssertEqual(t.attacks(for: .both).count, w.score.notes.filter { !$0.isGrace && $0.tie != .stop && $0.tie != .continue }.count, s.id)
        }
    }
}
