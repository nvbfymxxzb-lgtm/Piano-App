import XCTest
@testable import Curriculum
@testable import MusicModel

/// Original rock, metal, boogie and blues pieces written for this app (tools/original_rock.py).
/// They copy no existing song. A parallel batch of songs can land beside them.
final class RockSongsTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    /// id, assigned level, the genre named on the song page.
    let pieces: [(id: String, level: Int, genre: String)] = [
        ("gravel-road", 2, "driving rock"),
        ("piston-row", 2, "palm-muted rock"),
        ("ember-hymn", 2, "a rock power ballad"),
        ("foundation-fire", 3, "heavy rock"),
        ("cold-iron-signal", 3, "metal"),
        ("dust-and-diesel", 4, "blues-rock"),
        ("iron-hooves", 5, "metal"),
        ("uneven-ground", 6, "progressive rock"),
        ("neon-pinwheel-boogie", 3, "rock-and-roll boogie"),
        ("tidewater-lantern", 2, "a power-chord ballad"),
        ("cypress-porch-shuffle", 3, "Southern rock"),
        ("rusted-weathervane-blues", 3, "a slow minor blues"),
    ]

    /// Named by the owner as music he likes. None of these may appear: the pieces are in the style of a genre.
    let bandNames = ["Metallica", "Queen", "Nirvana", "Dream Theater", "Led Zeppelin", "The Beatles", "Beatles"]

    func song(_ id: String) throws -> SongEntry {
        try XCTUnwrap(pack.songs.first { $0.id == id }, id)
    }

    func testThePiecesAreOriginalsInTheStyleOfAGenre() throws {
        let ours = Set(pieces.map(\.id))
        XCTAssertTrue(pack.problems.filter { ours.contains($0.file) }.isEmpty, "\(pack.problems)")
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertEqual(song.level, piece.level, piece.id)
            XCTAssertEqual(song.score.composer, "Original", piece.id)
            XCTAssertTrue(song.about.contains("An original piece in the style of \(piece.genre)"), song.about)
            XCTAssertTrue(song.about.contains("does not copy an existing song"), piece.id)
            XCTAssertTrue(song.rights.contains("Original composition"), piece.id)
            XCTAssertTrue(song.rights.contains("no existing song"), piece.id)
            let record = try XCTUnwrap(song.provenance, piece.id)
            XCTAssertNil(record.referenceEdition, piece.id)
            XCTAssertNil(record.measureMap, piece.id)
            XCTAssertNil(record.signedOffBy, piece.id)
            XCTAssertFalse(record.isChecked, piece.id)
            XCTAssertEqual(record.pendingChecks, SongProvenance.checkNames, piece.id)
            XCTAssertTrue(record.melodySource.contains("Original composition"), piece.id)
            XCTAssertTrue(record.melodySource.contains("in the style of \(piece.genre)"), piece.id)
            XCTAssertEqual(song.reviewState, .draft, piece.id)
            XCTAssertEqual(song.intent.melody, .right, piece.id)
            let page = [song.title, song.about, song.rights, record.melodySource, record.arrangementChanges.joined(separator: " ")].joined(separator: "\n")
            for band in bandNames {
                XCTAssertNil(page.range(of: band, options: [.caseInsensitive]), "\(piece.id) names \(band)")
            }
        }
    }

    func testTheyWorkAsPracticeStepsWithChordNamesAndFingering() throws {
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertTrue(song.steps.contains { $0.id == "listen" }, piece.id)
            XCTAssertTrue(song.steps.contains { $0.id == "p0.rh" && $0.hand == .right }, piece.id)
            XCTAssertTrue(song.steps.contains { $0.id == "p0.lh" && $0.hand == .left }, piece.id)
            XCTAssertTrue(song.steps.contains { $0.id == "p0.both.wait" && $0.hand == .both }, piece.id)
            XCTAssertTrue(song.steps.contains { $0.kind == .mix }, "\(piece.id) has more than one phrase")
            XCTAssertTrue(song.steps.contains { $0.id == "whole.100" }, piece.id)
            // The boogie's left hand (fifth, sixth, flat seventh) is not a plain chord, so it shows no names rather than wrong ones.
            if piece.id == "neon-pinwheel-boogie" {
                XCTAssertTrue(song.chordNames.isEmpty, piece.id)
            } else {
                XCTAssertFalse(song.chordNames.isEmpty, "\(piece.id) should name its chords")
            }
            XCTAssertFalse(song.difficulty.topReasons.isEmpty, piece.id)
            let fingers = song.score.notes.filter { $0.finger != nil }
            XCTAssertTrue(fingers.allSatisfy { (1...5).contains($0.finger!) }, piece.id)
            XCTAssertTrue(fingers.contains { $0.hand == .right }, "\(piece.id) right hand")
            // Single-note riffs are fingered in the left hand too. Block-chord basses are not.
            if ["piston-row", "cold-iron-signal", "iron-hooves", "uneven-ground", "rusted-weathervane-blues"].contains(piece.id) {
                XCTAssertTrue(fingers.contains { $0.hand == .left }, "\(piece.id) left hand")
            }
        }
        let shuffle = try song("dust-and-diesel")
        XCTAssertEqual(shuffle.score.measures.first?.time.beats, 12)
        XCTAssertEqual(shuffle.score.measures.first?.time.beatType, 8)
        let prog = try song("uneven-ground")
        XCTAssertEqual(prog.score.measures.first?.time.beats, 7)
        XCTAssertEqual(prog.score.measures.first?.time.beatType, 8)
        XCTAssertEqual(prog.score.measures.count, 16)
    }
}
