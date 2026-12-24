import XCTest
@testable import MusicModel
@testable import ScoreImport
@testable import PracticeEngine
@testable import Curriculum

/// Chords show finger numbers on the music (the same ones the drawn hands use), and chord names can be shown on
/// every bundled piece, including those drawn from their own converted file.
final class ChordFingerDisplayTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    static func song(_ id: String) -> SongEntry { pack.songs.first { $0.id == id }! }

    private func chordGroups(_ score: Score) -> [[ScoreNote]] {
        Dictionary(grouping: score.notes.filter(\.isAttack), by: { "\($0.measureIndex)|\($0.hand)|\($0.onset.n)/\($0.onset.d)" })
            .values.filter { Set($0.map(\.midi)).count >= 2 }
    }

    func testMarksGoIntoTheNoteAndKeepExistingFingers() {
        let xml = """
        <part><measure><note><pitch><step>C</step><octave>4</octave></pitch><notations><slur type="start"/></notations></note>\
        <note><chord/><pitch><step>E</step><octave>4</octave></pitch><lyric><text>la</text></lyric></note>\
        <note><pitch><step>G</step><octave>4</octave></pitch><notations><technical><fingering>3</fingering></technical></notations></note></measure></part>
        """
        let h = HarmonyLabel(rootStep: .c, rootAlter: 0, kind: "major", text: "")
        let out = MusicXMLMarks.add(to: xml, fingers: [0: 1, 1: 3, 2: 5], harmonies: [0: h])
        XCTAssertTrue(out.contains("<harmony placement=\"above\"><root><root-step>C</root-step></root><kind text=\"\">major</kind><staff>1</staff></harmony><note><pitch><step>C</step>"))
        XCTAssertTrue(out.contains("<slur type=\"start\"/><technical><fingering>1</fingering></technical></notations>"))
        XCTAssertTrue(out.contains("<notations><technical><fingering>3</fingering></technical></notations><lyric>"), "Before the lyric")
        XCTAssertFalse(out.contains("<fingering>5</fingering>"), "A note's own finger is kept")
    }

    /// Every chord the score leaves unfingered gets distinct fingers in pitch order, in every bundled song. One chord no
    /// hand takes at once, in Clair de lune (bar 17), has fingers on its outer keys alone (`FingerNumbersAgreeTests.gaps`).
    func testEveryUnfingeredChordGetsFingers() {
        for song in Self.pack.songs {
            let filled = ChordFingers.filled(song.score)
            for g in chordGroups(song.score) where g.allSatisfy({ $0.finger == nil }) && Set(g.map(\.midi)).count <= 5 {
                let after = g.map { n in filled.notes.first { $0.id == n.id }! }
                let without = after.filter { $0.finger == nil }.map(\.midi)
                XCTAssertEqual(without, song.id == "clair-de-lune" && Set(g.map(\.midi)) == [27, 39, 46] ? [39] : [], "\(song.id) bar \(g[0].measureIndex)")
                let byKey = Dictionary(after.compactMap { n in n.finger.map { (n.midi, $0) } }, uniquingKeysWith: { a, _ in a })
                var fingers = byKey.keys.sorted().map { byKey[$0]! }
                if g[0].hand == .left { fingers.reverse() }
                XCTAssertEqual(fingers, fingers.sorted(), "\(song.id) bar \(g[0].measureIndex)")
                XCTAssertEqual(Set(fingers).count, fingers.count, "\(song.id) bar \(g[0].measureIndex)")
            }
        }
    }

    /// The numbers on the music are the ones the hand guide draws.
    func testPrintedChordFingersMatchTheDrawnHand() {
        let s = Self.song("ode-to-joy").score
        let add = ChordFingers.suggested(for: s)
        XCTAssertFalse(add.isEmpty)
        for g in chordGroups(s) where g.allSatisfy({ $0.finger == nil }) {
            let keys = Set(g.map(\.midi)).sorted()
            let drawn = HandShape.suggestedChordFingers(keys, hand: g[0].hand)!
            XCTAssertEqual(keys.map { k in add[g.first { $0.midi == k }!.id]! }, drawn)
        }
    }

    func testTinyNotationSongShowsLeftHandChordFingers() throws {
        let song = Self.song("ode-to-joy")
        let xml = song.notation(chordNames: false, fingering: true)
        let back = try ScoreImporter.importXML(Data(xml.utf8), fallbackTitle: "x").score
        let left = chordGroups(back).filter { $0[0].hand == .left }
        XCTAssertFalse(left.isEmpty)
        XCTAssertTrue(left.allSatisfy { $0.allSatisfy { $0.finger != nil } })
        XCTAssertFalse(song.notation(chordNames: false, fingering: false).contains("<fingering>"))
    }

    /// A converted piece keeps its own file; the marks are added and nothing else about the notes moves.
    func testConvertedPieceGetsChordFingersAndNames() throws {
        for id in ["the-entertainer", "traumerei", "clair-de-lune", "rondo-alla-turca"] {
            let song = Self.song(id)
            XCTAssertFalse(song.noteElementIndex.isEmpty, id)
            let xml = song.notation(chordNames: true, fingering: true)
            let back = try ScoreImporter.importXML(Data(xml.utf8), fallbackTitle: id).score
            XCTAssertEqual(back.notes.map(\.id), song.score.notes.map(\.id), id)
            XCTAssertEqual(back.notes.map(\.midi), song.score.notes.map(\.midi), id)
            XCTAssertEqual(back.notes.map(\.onset), song.score.notes.map(\.onset), id)
            let add = ChordFingers.suggested(for: song.score)
            for n in back.notes {
                let was = song.score.notes.first { $0.id == n.id }!
                XCTAssertEqual(n.finger, was.finger ?? add[n.id], "\(id) \(n.id)")
            }
            let harmonies = xml.components(separatedBy: "<harmony").count - 1
            XCTAssertEqual(harmonies, song.chordNames.count, id)
        }
    }

    func testImportedFilesAreDrawnAsTheyCame() {
        let s = Self.song("ode-to-joy")
        let imported = SongEntry(id: "mine", origin: .imported, score: s.score, displayXML: "<x/>")
        XCTAssertEqual(imported.notation(chordNames: false, fingering: true), "<x/>")
    }
}
