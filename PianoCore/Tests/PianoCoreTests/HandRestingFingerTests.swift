import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Fingers that play nothing at a moment (UX plan 7.2, "The drawn hand at a stretch"): they rest evenly between the
/// playing fingers either side, so a stretched hand looks stretched rather than splayed.
final class HandRestingFingerTests: XCTestCase {
    /// Every song's hand shapes: each run of resting fingers between two playing ones is evenly spaced, and in order.
    func testRestingFingersAreEvenlySpacedInEverySong() {
        var runs = 0
        for song in ContentPack.loadBundled().songs {
            let prepared = HandGuide.Prepared(attacks: song.score.timeline(passage: song.score.wholePassage).attacks)
            for shape in (prepared.shapeTable.right.shapes + prepared.shapeTable.left.shapes).compactMap({ $0 }) {
                let sign: Double = shape.hand == .right ? 1 : -1
                let q = shape.positions.map { $0 * sign }
                let playing = (1...5).filter { !shape.resting.contains($0) }
                for (a, b) in zip(playing, playing.dropFirst()) where b - a > 1 {
                    runs += 1
                    let step = (q[b - 1] - q[a - 1]) / Double(b - a)
                    XCTAssertGreaterThan(step, 0, "\(song.id) \(shape.hand) \(shape.positions)")
                    for f in a..<b {
                        XCTAssertEqual(q[f] - q[f - 1], step, accuracy: 1e-9, "\(song.id) \(shape.hand) \(shape.positions): finger \(f + 1)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(runs, 100, "the songs have many hands with resting fingers between playing ones")
    }

    /// The Entertainer's first right-hand octave, thumb on D5 and little finger on D6 (cloud screenshot 47c): fingers 2,
    /// 3 and 4 play nothing. The hand is placed by the thumb and little finger; the three idle fingers cannot all
    /// rest at their evenly spaced places there (13 December 2026: they no longer decide where the hand goes), so they
    /// fan out evenly, each gap in proportion to how far that pair can spread, at the white keys' depth: no two touch
    /// while another leans away.
    func testTheEntertainersOctaveIsDrawnEvenlyStretched() throws {
        let song = try XCTUnwrap(ContentPack.loadBundled().songs.first { $0.id == "the-entertainer" })
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
        let prepared = HandGuide.Prepared(attacks: attacks)
        let first = try XCTUnwrap(attacks.filter { $0.hand == .right }.map(\.timeUs).min())
        let shape = try XCTUnwrap(prepared.shapes(atUs: first).first { $0.hand == .right })
        XCTAssertEqual(shape.keys, [74, nil, nil, nil, 86], "thumb on D5, little finger on D6")
        XCTAssertEqual(shape.resting, [2, 3, 4])

        for (w, h, rest) in [(37.0, 130.0, 46.0), (30.0, 96.0, 36.0)] {
            let pic = HandPicture(hand: .right, positions: shape.positions, lowestWhite: shape.positions[0].rounded(.down) - 3,
                                  whiteWidth: w, keyHeight: h, rest: rest, resting: shape.resting)
            XCTAssertEqual(pic.strain, [], "at \(Int(w))x\(Int(h))")
            let gaps = (1...4).map { pic.tips[$0].x - pic.tips[$0 - 1].x }
            XCTAssertTrue(gaps.allSatisfy { $0 > w * 0.9 }, "the tips in order, about a key or more apart: \(gaps)")
            XCTAssertEqual(pic.tips[1].y, pic.tips[3].y, accuracy: 0.01, "2 and 4 at the same depth")
            XCTAssertLessThan(pic.tips[2].y, pic.tips[1].y, "3, the longest, reaches a little further in")
            XCTAssertGreaterThan(pic.tips[2].y, pic.tips[1].y - h * 0.1, "but at the white keys' depth, not on the black key")
            let fans = Self.fans(pic, whiteWidth: w, keyHeight: h)
            // 13 December 2026: about 20, 18 and 24 degrees, in proportion to the pairs' spreads (28 : 26 : 34).
            // 11 December: about 20, 22 and 16. Before that, with the resting fingers on the white keys F, A and B,
            // about 28, 3 and 25: 3 and 4 touching, 2 and 5 wide apart.
            XCTAssertLessThan((fans.max() ?? 0) - (fans.min() ?? 0), 8, "fan between neighbours \(fans) at \(Int(w))x\(Int(h))")
            let spread = HandPicture.Limits.spread
            for i in 0..<2 {
                XCTAssertEqual(fans[i] / spread[i], fans[i + 1] / spread[i + 1], accuracy: 0.02, "in proportion to the spreads: \(fans)")
            }
            XCTAssertTrue(fans.allSatisfy { $0 > 10 }, "no two neighbours touch: \(fans)")
            for i in 0..<3 { XCTAssertLessThanOrEqual(fans[i], HandPicture.Limits.spread[i], "within a hand's spread: \(fans)") }
        }
    }

    /// How far each of fingers 3, 4 and 5 fans out from the one before it, in degrees, in the hand's real space (the
    /// drawing's slant undone).
    static func fans(_ pic: HandPicture, whiteWidth w: Double, keyHeight h: Double) -> [Double] {
        let c = HandPicture.slant(whiteWidth: w, keyHeight: h)
        let angles = (1...4).map { i -> Double in
            let v = pic.tips[i] - pic.knuckles[i]
            return atan2(v.x, -v.y / c) * 180 / .pi
        }
        return (1...3).map { angles[$0] - angles[$0 - 1] }
    }
}
