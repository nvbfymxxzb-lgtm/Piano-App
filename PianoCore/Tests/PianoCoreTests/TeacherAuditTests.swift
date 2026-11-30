import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine
@testable import TheoryKit

/// Locks the fingering corrections from the teacher-style review. These are suggestions in the score.
/// They are not a musician's sign-off.
final class TeacherAuditTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func song(_ id: String) throws -> SongEntry {
        try XCTUnwrap(pack.songs.first { $0.id == id }, id)
    }

    func fingered(_ id: String, _ hand: HandSelection) throws -> [ExpectedAttack] {
        let score = try song(id).score
        return score.timeline(passage: score.wholePassage).attacks(for: hand).filter { $0.finger != nil }
    }

    func testFlatKeyLeftHandScalesEndOnFingerTwo() {
        // The usual one-octave left-hand fingering ends on 2, so the octave is not played with the finger that starts the scale.
        for name in ["Bb", "Eb", "Ab"] {
            let fingers = Theory.scaleFingering(tonic: NoteName(name)!, type: .major, hand: .left)
            XCTAssertEqual(fingers?.first, 3, name)
            XCTAssertEqual(fingers?.last, 2, name)
        }
        XCTAssertEqual(Theory.scaleFingering(tonic: NoteName("Eb")!, type: .major, hand: .right), [3, 1, 2, 3, 4, 1, 2, 3])
        XCTAssertEqual(Theory.scaleFingering(tonic: NoteName("Bb")!, type: .major, hand: .right), [2, 1, 2, 3, 1, 2, 3, 4])
        XCTAssertEqual(Theory.scaleFingering(tonic: NoteName("F")!, type: .major, hand: .right), [1, 2, 3, 4, 1, 2, 3, 4])
        XCTAssertEqual(Theory.scaleFingering(tonic: NoteName("B")!, type: .major, hand: .left), [4, 3, 2, 1, 4, 3, 2, 1])
    }

    func testOdeToJoyStaysInOneFiveFingerPosition() throws {
        let rh = try fingered("ode-to-joy", .right)
        XCTAssertEqual(Array(rh.prefix(12).map { $0.finger! }), [3, 3, 4, 5, 5, 4, 3, 2, 1, 1, 2, 3])
        // The leap down to G3 is the one real move, and the hand comes back to finger 3 on E.
        XCTAssertEqual(rh[44].finger, 1)
        XCTAssertEqual(rh[45].finger, 2)
        XCTAssertEqual(rh[46].finger, 1)
        XCTAssertEqual(rh[46].midi, 55, "G3")
        XCTAssertTrue(HandGuide.shiftIds(rh).contains(rh[46].id))
        XCTAssertEqual(rh[47].finger, 3)
        let low = HandGuide.span(midi: rh[8].midi, finger: rh[8].finger!, hand: .right)
        XCTAssertEqual(low, HandSpan(hand: .right, lowMidi: 60, highMidi: 67), "thumb on C, five keys up to G")
    }

    func testHinehMaTovDoesNotAskTheHandToMove() throws {
        let rh = try fingered("hineh-ma-tov", .right)
        XCTAssertEqual(HandGuide.shiftIds(rh), [], "the tune stays in one five-key place, thumb on D")
        XCTAssertTrue(rh.allSatisfy { $0.midi != 62 || $0.finger == 1 }, "every D is the thumb")
        XCTAssertEqual(HandGuide.span(midi: rh[0].midi, finger: 1, hand: .right)?.lowMidi, 62)
    }

    func testFurEliseUsesTheUsualThemeFingering() throws {
        let rh = try fingered("fur-elise", .right)
        XCTAssertEqual(Array(rh.prefix(8).map { $0.finger! }), [2, 1, 2, 1, 2, 1, 2, 1])
        // The broken chord after the turn is 1 3 5, never a pinky on a note below the thumb.
        XCTAssertEqual(Array(rh[9...11].map { $0.finger! }), [1, 3, 5])
        XCTAssertFalse(rh.contains { $0.midi == 60 && $0.finger == 5 }, "C4 is not played with finger 5 under the thumb")
        let lh = try fingered("fur-elise", .left)
        XCTAssertEqual(Array(lh.prefix(3).map { $0.finger! }), [5, 3, 1], "the bass note is finger 5, not the thumb")
        XCTAssertEqual(Array(lh[3...5].map { $0.finger! }), [5, 3, 2], "G sharp takes finger 2, not the thumb")
    }

    func testMaozTzurOpensInAFiveFingerPosition() throws {
        let rh = try fingered("maoz-tzur", .right)
        XCTAssertEqual(Array(rh.prefix(7).map { $0.finger! }), [1, 5, 5, 4, 3, 2, 1])
    }

    func testPistonRowKeepsOneFingerOnTheRepeatedBass() throws {
        let lh = try fingered("piston-row", .left)
        let firstBar = lh.prefix(8).map { $0.finger! }
        XCTAssertEqual(Set(firstBar).count, 1, "eight repeated Ds use one finger")
        XCTAssertEqual(firstBar.first, 4)
    }

    func testTheFiveKeyOutlineMatchesTheFingeringForEverySong() throws {
        for song in pack.songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            var lastTime: [Hand: Int64] = [:]
            for attack in attacks.sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
                if lastTime[attack.hand] == attack.timeUs { continue }
                lastTime[attack.hand] = attack.timeUs
                guard let finger = attack.finger, let want = HandGuide.span(midi: attack.midi, finger: finger, hand: attack.hand) else { continue }
                let got = HandGuide.spans(in: attacks, atUs: attack.timeUs).first { $0.hand == attack.hand }
                XCTAssertEqual(got, want, "\(song.id) \(attack.hand) finger \(finger)")
                XCTAssertEqual(HandGuide.whiteSpan(want), 4, song.id)
            }
        }
    }
}

extension HandGuide {
    /// How many white keys lie between the ends of a span. A five-key outline is 4 steps wide.
    static func whiteSpan(_ span: HandSpan) -> Int {
        whiteIndex(span.highMidi) - whiteIndex(span.lowMidi)
    }
}
