import XCTest
@testable import Curriculum
@testable import PracticeEngine

/// "How this piece is built" on the song page.
final class PieceOutlineTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    private func outline(_ id: String) -> PieceOutline { PieceOutline.make(Self.pack.songs.first { $0.id == id }!) }

    func testOdeToJoyIsTwoTunesAndTheirRepeats() {
        let o = outline("ode-to-joy")
        XCTAssertEqual(o.form, "A A′ B A′")
        XCTAssertEqual(o.newParts, 2)
        XCTAssertEqual(o.parts[1].kind, .nearly(as: 0, changed: 7), "Bars 5–8 change the ending of bars 1–4")
        XCTAssertEqual(o.parts[3].kind, .same(as: 1))
        XCTAssertEqual(o.parts[0].chords.first, "C")
        XCTAssertEqual(o.keyName, "C major")
        XCTAssertNil(o.keySignature)
        XCTAssertEqual(o.summary, "16 bars in 4 parts. Only 2 of them are new music: the other 2 repeat or nearly repeat a part you will already know.")
    }

    func testTheEntertainerIsMostlyRepeats() {
        let o = outline("the-entertainer")
        XCTAssertGreaterThan(o.parts.count, 30)
        XCTAssertLessThan(o.newParts * 2, o.parts.count, "Its repeats are written out")
        XCTAssertEqual(o.parts.reduce(0) { $0 + $1.measures.count }, Self.pack.songs.first { $0.id == "the-entertainer" }!.score.measures.count)
    }

    func testARepeatingBassIsNamed() {
        let o = outline("canon-in-d")
        XCTAssertEqual(o.parts[1].kind, .new)
        XCTAssertEqual(o.parts[1].sameLeftHandAs, 0, "The canon's eight-chord bass comes back under a new tune")
        XCTAssertEqual(o.summary, "13 bars in 3 parts. No part repeats an earlier one, so each one is new music.")
    }

    func testKeySignatureInWords() {
        XCTAssertEqual(PieceOutline.keySignatureLine(2), "Two sharps in the key signature: every F and C is played as F♯ and C♯, unless the music marks it otherwise.")
        XCTAssertEqual(PieceOutline.keySignatureLine(-1), "One flat in the key signature: every B is played as B♭, unless the music marks it otherwise.")
        XCTAssertEqual(PieceOutline.keySignatureLine(-3), "Three flats in the key signature: every B, E and A is played as B♭, E♭ and A♭, unless the music marks it otherwise.")
        XCTAssertNil(PieceOutline.keySignatureLine(0))
    }

    func testLettersCarryOnPastZ() {
        XCTAssertEqual(PieceOutline.letter(0), "A")
        XCTAssertEqual(PieceOutline.letter(25), "Z")
        XCTAssertEqual(PieceOutline.letter(26), "A2")
    }

    func testHandMovesFollowTheFingers() {
        let still = outline("first-spark")
        XCTAssertEqual(still.handMoves[.right], [], "A five-finger piece")
        let moving = outline("prelude-in-c")
        XCTAssertGreaterThan(moving.handMoves[.right]?.count ?? 0, 10)
        XCTAssertEqual(moving.handMoves[.right], moving.handMoves[.right]?.sorted(), "In playing order")
    }

    func testEverySongHasAnOutlineCoveringEachBarOnce() {
        for song in Self.pack.songs {
            let o = PieceOutline.make(song)
            let covered = o.parts.flatMap { Array($0.measures) }
            XCTAssertEqual(covered, Array(song.score.measures.indices), song.id)
            XCTAssertEqual(o.parts.first?.kind, .new, song.id)
        }
    }
}
