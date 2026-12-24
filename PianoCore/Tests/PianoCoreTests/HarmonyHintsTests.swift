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

    func testUnlabelledMeasureShowsKeyAndBreaksChordAdvice() throws {
        let score = try tiny("[C4 E4 G4]:w | D4:w | [F4 A4 C5]:w")
        let chords = ChordFinder.labels(for: score).sorted { $0.key.measureIndex < $1.key.measureIndex }
            .map { (position: $0.key, chord: $0.value) }
        let hints = HarmonyHints.harmony(score: score, chordNames: chords)
        XCTAssertEqual(hints[0]?.title, "C major")
        XCTAssertNil(hints[0]?.picture.next)
        XCTAssertEqual(hints[1]?.title, "Key of C major")
        XCTAssertNil(hints[1]?.roman)
        XCTAssertEqual(hints[2]?.title, "F major")
    }

    func testRoleAndNumeralDescribeTheSameChordInASplitBar() throws {
        let score = try tiny("[C4 Eb4 G4]:h [F4 A4 C5]:h")
        let chords = ChordFinder.labels(for: score).sorted { $0.key.onset < $1.key.onset }
            .map { (position: $0.key, chord: $0.value) }
        let hint = try XCTUnwrap(HarmonyHints.harmony(score: score, chordNames: chords)[0])
        XCTAssertEqual(hint.title, "C minor, then F major")
        XCTAssertNil(hint.roman, "The borrowed C minor role must not be paired with IV for F major")
        XCTAssertEqual(hint.picture.role, .borrowed)
    }

    func testASongWithoutChordNamesGetsItsKey() {
        let s = song("neon-pinwheel-boogie")
        XCTAssertTrue(s.chordNames.isEmpty)
        let h = HarmonyHints.make(score: s.score, chordNames: s.chordNames)
        XCTAssertEqual(h[0]?.title, "Key of G major")
        XCTAssertEqual(h[0]?.role, "Every F is played as F♯.")
        XCTAssertEqual(h[0]?.picture, HintPicture(marked: [6], role: .key), "the small keyboard marks F sharp")
    }

    /// The hint strip's pictures say what the sentences say: the chord's notes, its job, the line's chords with this
    /// measure's lit, and the next chord with the notes kept.
    func testThePicturesMatchTheWords() {
        let h = hints("night-drive")
        let first = h[0]!.picture
        XCTAssertEqual(first.marked, [9, 0, 4], "A minor: A, C, E, root first")
        XCTAssertEqual(first.root, 9)
        XCTAssertEqual(first.role, .home)
        XCTAssertEqual(first.line, ["Am", "F", "C", "G"])
        XCTAssertEqual(first.now, [0])
        XCTAssertEqual(first.next, "F")
        XCTAssertEqual(first.keep, ["A", "C"])
        XCTAssertNil(first.sameAs)
        XCTAssertEqual(h[3]!.picture.now, [3])
        XCTAssertEqual(h[3]!.picture.role, .other, "G in A minor is chord VII: no icon, as its sentence has no job")
        XCTAssertEqual(h[3]!.picture.keep, [], "no notes shared with A minor")
        XCTAssertEqual(h[4]!.picture.sameAs, "Bars 1–4")
        XCTAssertNil(h[4]!.picture.next)
        let g = HarmonyHints.Key(fifths: 1, minor: false)
        XCTAssertEqual(g.describe(ChordSpec(root: "D", quality: .dominant7)).0, .leadsHome)
        XCTAssertEqual(g.describe(ChordSpec(root: "E", quality: .minor)).0, .partner)
        XCTAssertEqual(g.describe(ChordSpec(root: "C")).0, .four)
        XCTAssertEqual(g.describe(ChordSpec(root: "B", quality: .minor)).0, .other)
        XCTAssertEqual(g.describe(ChordSpec(root: "F")).0, .borrowed)
        XCTAssertEqual(HarmonyHints.Key(fifths: -3, minor: false).signatureNotes, [10, 3, 8], "B flat, E flat, A flat")
    }

    func testEveryLitChipIsInItsLine() {
        for s in Self.pack.songs {
            for (m, hint) in HarmonyHints.make(score: s.score, chordNames: s.chordNames) {
                let p = hint.picture
                for i in p.now { XCTAssertTrue(p.line.indices.contains(i), "\(s.id) m\(m)") }
                XCTAssertEqual(p.line.isEmpty, hint.pattern == nil, "\(s.id) m\(m): chips exactly when the pattern is written")
                if !p.line.isEmpty { XCTAssertEqual(p.line.joined(separator: " → "), hint.pattern) }
                XCTAssertEqual(hint.fingering, hint.fingeringTip?.text)
            }
        }
    }

    /// Every song has a hint for every bar, and working them all out stays quick. The time is counted in yardsticks
    /// (`Helpers.swift`), not seconds on the clock: a limit of 2.0 s failed by chance on a busy cloud Mac.
    func testEverySongHasAHintForEveryMeasureQuickly() {
        var made: [String: [Int: HarmonyHint]] = [:]
        let time = yardsticks {
            for s in Self.pack.songs { made[s.id] = HarmonyHints.make(score: s.score, chordNames: s.chordNames) }
        }
        XCTAssertFalse(Self.pack.songs.isEmpty)
        for s in Self.pack.songs {
            for m in s.score.measures { XCTAssertNotNil(made[s.id]?[m.index], "\(s.id) m\(m.number)") }
        }
        // Printed when it passes too, so the build log shows how much room is left under the limit.
        print(String(format: "Hints for every song worked out in %.3f s of processor time: %.1f yardsticks (limit %.0f)",
                     time.seconds, time.count, Self.hintLimit))
        XCTAssertLessThan(time.count, Self.hintLimit)
    }

    static let hintLimit = 40.0
}
