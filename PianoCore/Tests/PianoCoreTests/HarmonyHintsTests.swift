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

    func testCMajorRolesAndNumerals() {
        let key = HarmonyHints.Key(fifths: 0, minor: false)
        XCTAssertEqual(key.roman(of: ChordSpec(root: "G", quality: .dominant7)), "V7")
        XCTAssertEqual(key.role(of: ChordSpec(root: "G")), "Pulls back home to C.")
        XCTAssertEqual(key.role(of: ChordSpec(root: "A", quality: .minor)), "Partner of the home chord C: they share two notes.")
        XCTAssertEqual(key.roman(of: ChordSpec(root: "B", quality: .diminished)), "vii°")
        XCTAssertEqual(HarmonyHints.Key(fifths: 1, minor: false).signatureText, "Every F is played as F♯.")
        XCTAssertEqual(HarmonyHints.Key(fifths: -2, minor: false).signatureText, "Black keys from the key signature: B♭, E♭.")
        XCTAssertEqual(HarmonyHints.Key(fifths: 1, minor: true).name, "E minor")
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
