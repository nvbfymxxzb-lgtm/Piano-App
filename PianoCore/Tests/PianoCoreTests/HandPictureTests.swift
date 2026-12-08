import XCTest
@testable import MusicModel
@testable import PracticeEngine

/// The drawn hands (Hand guide, Drawn hands): every fingertip and finger number sits on the key that finger plays.
final class HandPictureTests: XCTestCase {
    let w = 32.0, h = 112.0, rest = 46.0
    let lowestWhite = HandShape.centre(of: 48) - 0.5

    private func picture(_ hand: Hand, _ keys: [Int]) -> HandPicture {
        HandPicture(hand: hand, positions: keys.map { HandShape.centre(of: $0) }, lowestWhite: lowestWhite,
                    whiteWidth: w, keyHeight: h, rest: rest)
    }

    private func isBlack(_ midi: Int) -> Bool { [1, 3, 6, 8, 10].contains(midi % 12) }

    /// The key a point is over, or nil when it is in the strip below the keys.
    private func key(at x: Double, _ y: Double) -> Int? {
        guard y >= 0, y <= h else { return nil }
        let whitePosition = x / w + lowestWhite
        let white = Int(whitePosition.rounded(.down))
        if y <= h * 0.62 {
            // On a black key when within its width around the boundary between two white keys.
            let boundary = whitePosition.rounded()
            if abs(whitePosition - boundary) <= 0.31 {
                let below = HandGuide.midiOfWhite(Int(boundary) - 1)
                if isBlack(below + 1) { return below + 1 }
            }
        }
        return HandGuide.midiOfWhite(white)
    }

    func testFingertipsAndNumbersAreOnTheirKeys() {
        let examples: [(Hand, [Int])] = [(.right, [60, 62, 64, 65, 67]), (.left, [55, 53, 52, 50, 48]),
                                         (.right, [62, 66, 69, 71, 74]), (.left, [62, 61, 59, 57, 55]), (.right, [64, 67, 70, 72, 76])]
        for (hand, keys) in examples {
            let pic = picture(hand, keys)
            for i in 0..<5 {
                // The very end of the fingertip is just past the key's playing spot; a little back from it is on the key.
                let tip = pic.tips[i]
                XCTAssertEqual(key(at: tip.x, tip.y + 3), keys[i], "\(hand) finger \(i + 1) tip on \(MIDINote.name(keys[i]))")
                let number = pic.numbers[i]
                XCTAssertLessThan(number.y, h, "\(hand) finger \(i + 1)'s number is over the keys, not in the strip below")
                XCTAssertEqual(abs(number.x - tip.x) < w * 0.75, true, "\(hand) finger \(i + 1)'s number is near its key")
            }
        }
    }

    func testTheThumbComesFromTheLowSideForTheRightHandAndTheHighSideForTheLeft() {
        let right = picture(.right, [60, 62, 64, 65, 67]), left = picture(.left, [55, 53, 52, 50, 48])
        XCTAssertLessThan(right.tips[0].x, right.tips[1].x)
        XCTAssertGreaterThan(left.tips[0].x, left.tips[1].x)
        // The thumb plays nearer the front edge than the middle finger.
        XCTAssertGreaterThan(right.tips[0].y, right.tips[2].y)
    }

    /// The thumb's articulation, as in a real hand: it leaves the palm low down (its joint is well below the knuckles
    /// of the fingers), slants out to its key, and its tip is nearer the front of the keys than the fingertips.
    func testTheThumbComesFromLowOnThePalmAtASlant() {
        for (hand, keys) in [(Hand.right, [60, 62, 64, 65, 67]), (.left, [55, 53, 52, 50, 48])] {
            let pic = picture(hand, keys)
            XCTAssertGreaterThan(pic.knuckles[0].y, pic.knuckles[1].y + pic.fingerWidth * 0.5, "\(hand): thumb joint below the index knuckle")
            XCTAssertGreaterThan(pic.tips[0].y, pic.tips[1].y, "\(hand): thumb tip nearer the front than the index tip")
            let slant = abs(pic.tips[0].x - pic.knuckles[0].x)
            XCTAssertGreaterThan(slant, pic.fingerWidth * 0.5, "\(hand): the thumb slants out to its key")
            XCTAssertFalse(pic.thumbUnder)
        }
    }

    /// A thumb passing under the hand (a scale: thumb on F while fingers 2 and 3 are still on D and E) is drawn under.
    func testAThumbPassingUnderIsDrawnUnder() {
        XCTAssertTrue(picture(.right, [65, 62, 64, 67, 69]).thumbUnder)
        XCTAssertTrue(picture(.left, [55, 59, 57, 53, 52]).thumbUnder)
        XCTAssertFalse(picture(.right, [60, 62, 64, 65, 67]).thumbUnder)
    }

    func testABlackKeyIsReachedFurtherIn() {
        let white = picture(.right, [60, 62, 64, 65, 67]), black = picture(.right, [60, 63, 64, 65, 67])
        XCTAssertLessThan(black.tips[1].y, white.tips[1].y)
        XCTAssertLessThanOrEqual(black.tips[1].y, h * 0.62, "the index fingertip is on the black key")
    }

    func testEveryShapeIsClosedAndFinite() {
        let pic = picture(.left, [60, 55, 52, 50, 48])
        XCTAssertEqual(pic.skin.count, 5, "the palm and four fingers")
        XCTAssertEqual(pic.thumb.count, 2, "the thumb to its joint, and from the joint to the tip")
        XCTAssertEqual(pic.nails.count, 5)
        for shape in pic.skin + pic.thumb + pic.nails {
            XCTAssertEqual(shape.last, .close)
            for segment in shape {
                let points: [HandPicture.Point]
                switch segment {
                case .move(let p), .line(let p): points = [p]
                case .quad(let p, let c): points = [p, c]
                case .cubic(let p, let a, let b): points = [p, a, b]
                case .close: points = []
                }
                for p in points { XCTAssertTrue(p.x.isFinite && p.y.isFinite) }
            }
        }
    }
}
