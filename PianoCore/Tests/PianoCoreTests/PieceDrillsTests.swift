import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// "New in this piece": the practice spot the song page offers for each skill. Automated checks of where the spots fall;
/// whether they are good spots to practise is for a teacher (they are drafts chosen from the notes).
final class PieceDrillsTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    var pack: ContentPack { Self.pack }

    func attacks(_ score: Score, _ hand: Hand, _ first: Int, _ last: Int) -> Int {
        score.notes.filter { $0.isAttack && $0.hand == hand && (first...last).contains($0.measureIndex) }.count
    }

    /// Every spot in every bundled song is inside the piece, and the hand it names plays there.
    func testEverySpotIsInsideThePieceAndItsHandPlaysThere() {
        var spots = 0
        for song in pack.songs {
            let score = song.score
            for (skill, d) in PieceDrills.all(for: song) {
                let at = "\(song.id) \(skill)"
                XCTAssertTrue(song.skillIds.contains(skill), at)
                XCTAssertEqual(d.skillId, skill, at)
                XCTAssertTrue(0 <= d.first && d.first <= d.last && d.last < score.measures.count, at)
                XCTAssertLessThanOrEqual(d.last - d.first, 1, "\(at): a spot is one or two bars")
                XCTAssertFalse(d.reason.isEmpty, at)
                XCTAssertTrue(PieceDrills.barsText(d, in: score).hasPrefix("bar"), at)
                switch d.kind {
                case .play(let hand), .tapRhythm(let hand):
                    if hand != .left { XCTAssertGreaterThan(attacks(score, .right, d.first, d.last), 0, at) }
                    if hand != .right { XCTAssertGreaterThan(attacks(score, .left, d.first, d.last), 0, at) }
                case .warmUp:
                    XCTAssertTrue(["m.majorKeys", "m.minorKeys"].contains(skill), at)
                }
                spots += 1
            }
        }
        XCTAssertGreaterThan(spots, 100, "most skills in the songs get a spot")
    }

    /// The rhythm to tap comes from the first sixteen bars, so it is met before it is played in the piece.
    func testTheRhythmSpotIsInTheFirstSixteenBars() {
        var found = 0
        for song in pack.songs {
            guard let d = PieceDrills.all(for: song)["m.rhythm"] else { continue }
            XCTAssertLessThan(d.first, 16, song.id)
            XCTAssertFalse(song.score.measures[d.first].isPickup, song.id)
            XCTAssertEqual(d.kind, .tapRhythm(hand: .right), song.id)
            found += 1
        }
        XCTAssertGreaterThan(found, 0)
    }

    func testTheFirstChordIsFoundInTheHandThatPlaysIt() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4:w | E4:w", "C3:w | [C3 E3 G3]:w | C3:w")
        let d = try XCTUnwrap(PieceDrills.drill(for: "p.blockChords", in: score))
        XCTAssertEqual(d.kind, .play(hand: .left))
        XCTAssertEqual(d.first, 1)
        XCTAssertEqual(d.last, 2)
        XCTAssertEqual(PieceDrills.barsText(d, in: score), "bars 2–3")
        let triad = try XCTUnwrap(PieceDrills.drill(for: "m.triads", in: score))
        XCTAssertEqual(triad.first, 1)
    }

    func testBrokenChordsScalesAndLegatoInAMelody() throws {
        let score = try tiny("D4:w | C4:q E4 G4 C5 | C4:e D4 E4 F4 G4 A4 B4 C5", "C3:w | C3:w | C3:w")
        let broken = try XCTUnwrap(PieceDrills.drill(for: "p.brokenChords", in: score))
        XCTAssertEqual(broken.kind, .play(hand: .right))
        XCTAssertEqual(broken.first, 1)
        let scale = try XCTUnwrap(PieceDrills.drill(for: "p.scales", in: score))
        XCTAssertEqual(scale.first, 2)
        let legato = try XCTUnwrap(PieceDrills.drill(for: "p.legato", in: score))
        XCTAssertEqual(legato.first, 2)
    }

    func testHandsInDifferentRhythmsAreFoundAsBothHands() throws {
        let score = try tiny("C4:h E4 | C4:q D4 E4 F4", "C3:h G3 | C3:w")
        let d = try XCTUnwrap(PieceDrills.drill(for: "p.handIndependence", in: score))
        XCTAssertEqual(d.kind, .play(hand: .both))
        XCTAssertEqual(d.first, 1)
    }

    func testCompoundMeterIsTappedAndKeysAreWarmedUp() throws {
        let score = try tiny("C4:q D4:e E4:q F4:e | G4:h.", "r:h. | r:h.", time: "6/8")
        let d = try XCTUnwrap(PieceDrills.drill(for: "m.compoundMeter", in: score))
        XCTAssertEqual(d.kind, .tapRhythm(hand: .right))
        XCTAssertEqual(PieceDrills.drill(for: "m.minorKeys", in: score)?.kind, .warmUp)
    }

    /// Pedalling and loudness are not in the notes the app reads, so they keep only their lesson, and say why.
    func testSkillsTheNotesDoNotShowHaveNoSpot() throws {
        let score = try tiny("C4:q D4 E4 F4", "[C3 E3 G3]:w")
        for skill in ["p.pedal", "p.dynamics", "t.posture", "m.romanNumerals"] {
            XCTAssertNil(PieceDrills.drill(for: skill, in: score), skill)
        }
        XCTAssertTrue(PieceDrills.noSpotText("p.pedal").contains("pedal"))
        XCTAssertTrue(PieceDrills.noSpotText("p.dynamics").contains("loudness"))
        XCTAssertTrue(PieceDrills.noSpotText("m.romanNumerals").contains("lesson"))
    }

    func testTheSameSpotsEachTime() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "fur-elise" })
        XCTAssertEqual(PieceDrills.all(for: song), PieceDrills.all(for: song))
    }
}
