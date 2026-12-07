import XCTest
@testable import MusicModel
@testable import TheoryKit
@testable import Curriculum

final class HarmonyHintsTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    func song(_ id: String) -> SongEntry { Self.pack.songs.first { $0.id == id }! }
    func hints(_ id: String) -> [Int: HarmonyHint] {
        let s = song(id)
        return HarmonyHints.make(score: s.score, chordNames: s.chordNames)
    }

    func testNightDriveNamesTheChordsAndThePattern() {
        let h = hints("night-drive")
        XCTAssertEqual(h[0]?.title, "A minor")
        XCTAssertEqual(h[0]?.roman, "i")
        XCTAssertEqual(h[0]?.role, "Home chord of A minor.")
        XCTAssertEqual(h[0]?.pattern, "Am → F → C → G")
        XCTAssertEqual(h[0]?.patternBars, "Bars 1–4", "the label names the bars, not \"this line\"")
        XCTAssertEqual(h[4]?.patternBars, "Bars 5–8")
        XCTAssertEqual(h[0]?.tip, "Next: F major. Keep A and C; only the other note moves.")
        XCTAssertEqual(h[1]?.roman, "VI")
        XCTAssertEqual(h[3]?.title, "G major")
        XCTAssertEqual(h[3]?.tip, "Next: A minor. No notes are shared, so the whole hand moves.")
        // The second line has the same chords as the first.
        XCTAssertEqual(h[4]?.tip, "Same chords as bars 1–4: play this line the same way.")
    }

    func testTheScoreSpellsItsOwnNotes() {
        // A flat key names its black keys as flats; the score's own spelling wins over the sharp default.
        let flats = Self.pack.songs.first { ($0.score.measures.first?.keyFifths ?? 0) < 0 }
        if let s = flats {
            XCTAssertTrue(s.score.prefersFlats)
            for (midi, p) in s.score.spellings() { XCTAssertEqual(p.midi, midi) }
        }
        XCTAssertFalse(song("night-drive").score.prefersFlats)
    }

    func testALineThatMovesToANeighbouringKeyIsReadInIt() {
        let g = HarmonyHints.Key(fifths: 1, minor: false)
        // D, A7, D, A7: two chords with C sharp. They all belong to D major, one sharp more than G.
        let moved = HarmonyHints.localKey(written: g, chords: [ChordSpec(root: "D"), ChordSpec(root: "A", quality: .dominant7),
                                                               ChordSpec(root: "D"), ChordSpec(root: "A", quality: .dominant7)])
        XCTAssertEqual(moved.name, "D major")
        XCTAssertEqual(moved.roman(of: ChordSpec(root: "A", quality: .dominant7)), "V7")
        // One borrowed chord among the key's own is not a change of key.
        let stays = HarmonyHints.localKey(written: g, chords: [ChordSpec(root: "G"), ChordSpec(root: "C"), ChordSpec(root: "A"), ChordSpec(root: "D")])
        XCTAssertEqual(stays.name, "G major")
    }

    func testCMajorRolesAndNumerals() {
        let key = HarmonyHints.Key(fifths: 0, minor: false)
        XCTAssertEqual(key.roman(of: ChordSpec(root: "G", quality: .dominant7)), "V7")
        XCTAssertEqual(key.role(of: ChordSpec(root: "G")), "Pulls back home to C.")
        XCTAssertEqual(key.role(of: ChordSpec(root: "A", quality: .minor)), "Partner of the home chord C: they share two notes.")
        XCTAssertEqual(key.roman(of: ChordSpec(root: "B", quality: .diminished)), "vii°")
        XCTAssertEqual(HarmonyHints.Key(fifths: 1, minor: false).signatureText, "Every F is played as F♯.")
        XCTAssertEqual(HarmonyHints.Key(fifths: -2, minor: false).signatureText, "Black keys from the key signature: B♭, E♭.")
        XCTAssertEqual(HarmonyHints.Key(fifths: 1, minor: true).name, "E minor")
        // Audit B10: the role follows the chord's type, a major seventh is "maj7", a borrowed chord has no numeral.
        let d = HarmonyHints.Key(fifths: 2, minor: false)
        XCTAssertNotEqual(d.role(of: ChordSpec(root: "D", quality: .dominant7)), "Home chord of D major.")
        XCTAssertEqual(d.roman(of: ChordSpec(root: "D", quality: .dominant7)), nil, "C natural is not in D major")
        let g = HarmonyHints.Key(fifths: 1, minor: false)
        XCTAssertEqual(g.roman(of: ChordSpec(root: "C", quality: .major7)), "IVmaj7")
        XCTAssertEqual(g.roman(of: ChordSpec(root: "D", quality: .dominant7)), "V7")
        XCTAssertEqual(key.role(of: ChordSpec(root: "C", quality: .minor)), "Borrowed from outside C major.")
        XCTAssertEqual(key.role(of: ChordSpec(root: "F")), "Built on the 4th note of the scale; it often leads back to C.")
        XCTAssertEqual(HarmonyHints.Key(fifths: 0, minor: true).roman(of: ChordSpec(root: "E")), "V", "raised 7th in minor")
    }

    func testASongWithoutChordNamesGetsItsKey() {
        let s = song("neon-pinwheel-boogie")
        XCTAssertTrue(s.chordNames.isEmpty)
        let h = HarmonyHints.make(score: s.score, chordNames: s.chordNames)
        XCTAssertEqual(h[0]?.title, "Key of G major")
        XCTAssertEqual(h[0]?.role, "Every F is played as F♯.")
    }

    func testEverySongHasAHintForEveryMeasureQuickly() {
        let start = Date()
        for s in Self.pack.songs {
            let h = HarmonyHints.make(score: s.score, chordNames: s.chordNames)
            for m in s.score.measures { XCTAssertNotNil(h[m.index], "\(s.id) m\(m.number)") }
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 2.0)
    }
}
