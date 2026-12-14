import XCTest
@testable import MusicModel
@testable import Curriculum

/// The opening notes each song's cover is drawn from (docs/UX-PLAN.md 8.6).
final class OpeningMelodyTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    func testOdeToJoyOpensWithItsTune() throws {
        let song = try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" })
        // E E F G G F E D C C, as written in the song's source.
        XCTAssertEqual(song.score.openingMelody(count: 10), [64, 64, 65, 67, 67, 65, 64, 62, 60, 60])
    }

    func testAChordCountsOnceByItsTopNoteAndTiesAndRestsAreLeftOut() throws {
        let score = try tiny("[C4 E4 G4]:q D4 E4:h~ | E4:q F4 r:h")
        XCTAssertEqual(score.openingMelody(count: 10), [67, 62, 64, 65])
        XCTAssertEqual(score.openingMelody(count: 2), [67, 62])
        XCTAssertEqual(score.openingMelody(count: 0), [])
    }

    func testTheLeftHandServesWhenTheRightHandHasNoNotes() throws {
        let score = try tiny("r:w", "C3:q D3 E3 F3")
        XCTAssertEqual(score.openingMelody(count: 10), [48, 50, 52, 53])
    }

    func testEveryBundledSongHasEnoughNotesForItsCover() {
        for song in Self.pack.songs {
            XCTAssertGreaterThanOrEqual(song.score.openingMelody(count: 10).count, 8, song.id)
        }
    }
}
