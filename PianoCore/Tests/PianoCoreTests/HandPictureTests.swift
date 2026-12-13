import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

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

    /// The thumb is built like a thumb: its knuckle low on the palm and out to the side of the index finger's, its
    /// tip nearer the front of the keys than the fingertips, pointing a little in toward the fingers (not out, like
    /// a finger), and wider than the index finger.
    func testTheThumbIsBuiltLikeAThumb() {
        for (hand, keys) in [(Hand.right, [60, 62, 64, 65, 67]), (.left, [55, 53, 52, 50, 48]), (.right, [67, 69, 71, 72, 74])] {
            let pic = picture(hand, keys)
            let inward: Double = hand == .right ? 1 : -1
            XCTAssertGreaterThan(pic.knuckles[0].y, pic.knuckles[1].y + pic.fingerWidth * 0.5, "\(hand): thumb knuckle below the index knuckle")
            XCTAssertGreaterThan((pic.knuckles[1].x - pic.knuckles[0].x) * inward, pic.fingerWidth, "\(hand): thumb knuckle out to the side")
            XCTAssertGreaterThan(pic.tips[0].y, pic.tips[1].y, "\(hand): thumb tip nearer the front than the index tip")
            XCTAssertGreaterThan((pic.tips[0].x - pic.knuckles[0].x) * inward, 0, "\(hand): the thumb points in toward the fingers")
            XCTAssertGreaterThan(HandPicture.Anatomy.width[0].joint, HandPicture.Anatomy.width[1].joint * 1.1, "the thumb is wider than the index")
            XCTAssertLessThan(HandPicture.Anatomy.length[0], HandPicture.Anatomy.length[1] * 0.8, "and about three quarters of its length")
            XCTAssertFalse(pic.thumbUnder)
            XCTAssertEqual(pic.strain, [], "\(hand) \(keys)")
        }
    }

    /// Every hand position the songs' finger numbers give that an average adult hand can hold (fingertips of
    /// neighbouring fingers at most a third apart, the thumb at most an octave from the little finger, the index at
    /// most a sixth from the little finger and from the thumb) is drawn as a pose a real hand can make: no finger
    /// longer than it is, spread or swung past what a hand can do, or crossing its neighbour. Wider positions (spread
    /// chords and arpeggios, played by moving the hand) are drawn as the nearest stretch; they are counted here so a
    /// change that adds many shows.
    func testEveryHandPositionInTheSongsThatAHandCanHoldIsDrawnAsOne() {
        var seen = Set<[Double]>(), held = 0, wide = 0, wideStrained = 0
        for song in ContentPack.loadBundled().songs {
            let prepared = HandGuide.Prepared(attacks: song.score.timeline(passage: song.score.wholePassage).attacks)
            for shape in (prepared.shapeTable.right.shapes + prepared.shapeTable.left.shapes).compactMap({ $0 }) {
                guard seen.insert(shape.positions + [shape.hand == .right ? 1 : 0]).inserted else { continue }
                let p = shape.positions
                func gap(_ a: Int, _ b: Int) -> Double { abs(p[a] - p[b]) }
                let canHold = gap(0, 4) <= 7.01 && gap(1, 4) <= 4.01 && gap(0, 1) <= 5.01
                    && (1...3).allSatisfy { gap($0, $0 + 1) <= 2.01 && gap($0, $0 + 1) >= 0.49 }
                let low = (p.min() ?? 0).rounded(.down) - 3
                // A tall keyboard (an iPad upright) and a short one (sideways): the slant differs.
                for (w, h, rest) in [(37.0, 130.0, 46.0), (30.0, 96.0, 36.0)] {
                    let pic = HandPicture(hand: shape.hand, positions: p, lowestWhite: low, whiteWidth: w, keyHeight: h, rest: rest,
                                          resting: shape.resting)
                    if canHold {
                        held += 1
                        XCTAssertEqual(pic.strain, [], "\(song.id) \(shape.hand) \(p) at \(Int(w))x\(Int(h))")
                    } else {
                        wide += 1
                        if !pic.strain.isEmpty { wideStrained += 1 }
                    }
                }
            }
        }
        XCTAssertGreaterThan(held, 1500, "most of the songs' positions are ones a hand can hold")
        // 13 December 2026: 2220 drawings of positions a hand can hold, 718 of wider ones, 22 of those past what a
        // hand can do held still (both keyboard sizes); 142 of 836 before fingers that play nothing stopped steering
        // the hand and before a hand position had to leave room for the fingers between (`HandShape.minStep`).
        // 10 December: 1884, 742 and 176.
        XCTAssertLessThan(wideStrained, 30, "positions past a hand's reach: \(wideStrained) of \(wide)")
    }

    /// The pose search's quick cost is the full fit's cost exactly, for hands near and far from their best pose.
    func testTheSearchCostIsTheFitCost() {
        let shapes: [(Hand, [Int])] = [(.right, [60, 62, 64, 65, 67]), (.right, [65, 62, 64, 67, 69]), (.left, [60, 55, 52, 50, 48]),
                                       (.left, [55, 59, 57, 53, 52]), (.right, [60, 64, 67, 72, 76]), (.right, [61, 63, 66, 68, 70])]
        var checked = 0
        for (hand, keys) in shapes {
            let positions = keys.map { HandShape.centre(of: $0) }
            let xs = positions.map { ($0 - lowestWhite) * w }
            let mm = w / HandPicture.Anatomy.keyMM * HandPicture.Anatomy.size
            let d: Double = hand == .right ? 1 : -1
            let tips = xs.map { HandPicture.Point($0, -60 + 10 * d) }
            for thumbUnder in [false, true] {
                let body = HandPicture.Body(d: d, mm: mm, tips: tips, thumbUnder: thumbUnder, thumbDepth: -40 ... -10)
                let centre = body.solve()
                for dx in [-20.0, 0, 15] { for dy in [-25.0, 0, 30] { for turn in [-0.4, 0, 0.2] { for spread in [0.85, 1, 1.2] {
                    let p = HandPicture.Pose(x: centre.x + dx, y: centre.y + dy, turn: centre.turn + turn, spread: spread)
                    XCTAssertEqual(body.searchCost(p), body.fit(p, fine: false).cost, "\(hand) \(keys) \(p)")
                    checked += 1
                } } } }
            }
        }
        XCTAssertEqual(checked, 6 * 2 * 81)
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

    /// A hand that plays only white keys stays on their wide part, in front of the black keys; one that also plays a
    /// black key moves in toward the fallboard, its white-key fingers with it.
    func testAHandMovesInOnlyWhenItPlaysABlackKey() {
        let white = picture(.right, [60, 62, 64, 65, 67]), black = picture(.right, [60, 62, 64, 66, 67])
        for i in 1...4 {
            XCTAssertGreaterThan(white.tips[i].y, h * 0.62, "finger \(i + 1) plays in front of the black keys")
        }
        XCTAssertLessThan(black.tips[1].y, white.tips[1].y - h * 0.05, "the index finger on D moves in with the F sharp")
        XCTAssertLessThan(black.tips[1].y, h * 0.62, "between the black keys")
        // A finger that plays nothing does not count: the same hand with finger 4 resting on F sharp's place stays out.
        let resting = HandPicture(hand: .right, positions: [60, 62, 64, 66, 67].map { HandShape.centre(of: $0) }, lowestWhite: lowestWhite,
                                  whiteWidth: w, keyHeight: h, rest: rest, resting: [4])
        XCTAssertGreaterThan(resting.tips[1].y, h * 0.62)
    }

    /// Fingers that play nothing never strain the hand. At places the hand can hold they stay there exactly (a five-
    /// finger position's idle fingers still show their keys); at places it cannot (here 4 and 5 asked to rest far out
    /// past a wide thumb-to-index stretch), they relax within the hand's limits and the hand is placed by the playing
    /// fingers only.
    func testRestingFingersNeverStrainTheHand() {
        let places = [60, 62, 64, 65, 67].map { HandShape.centre(of: $0) }
        let easy = HandPicture(hand: .right, positions: places, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest,
                               resting: [4, 5])
        XCTAssertEqual(easy.strain, [])
        for i in 3...4 { XCTAssertEqual(easy.tips[i].x, (places[i] - lowestWhite) * w, accuracy: 1e-6, "finger \(i + 1) at its place") }

        let far = [60, 64, 65, 74, 77].map { HandShape.centre(of: $0) }
        let playingOnly = HandPicture(hand: .right, positions: far, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest,
                                      resting: [3, 4, 5])
        XCTAssertEqual(playingOnly.strain, [], "no strain from idle fingers")
        let strained = HandPicture(hand: .right, positions: far, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest)
        XCTAssertFalse(strained.strain.isEmpty, "the same places all played would be past a hand's reach")
        let tips = playingOnly.tips.map(\.x)
        XCTAssertEqual(tips, tips.sorted(), "the fingers still in order")
        XCTAssertEqual(tips[0], (far[0] - lowestWhite) * w, accuracy: 1e-6, "the thumb on its key")
        XCTAssertEqual(tips[1], (far[1] - lowestWhite) * w, accuracy: 1e-6, "the index finger on its key")
    }

    /// When the playing fingers alone ask more than a hand can do held still, the idle fingers' places steer the hand
    /// too, so they are not squeezed between the playing ones. Clair de Lune's left hand, bar 1: thumb on A, 2 on
    /// F sharp and 5 on F, a semitone apart, 3 and 4 idle between them. (13 December 2026: before this, the hand
    /// turned to bring 2 and 5 together and drew 2, 3, 4 and 5 in a column on one key.)
    func testIdleFingersAreNotSqueezedWhenThePlayingOnesStrain() {
        let shape = [69, 66, 66, 65, 65].map { HandShape.centre(of: $0) }
        let places = [shape[0], shape[1], shape[1] + (shape[4] - shape[1]) / 3, shape[1] + (shape[4] - shape[1]) * 2 / 3, shape[4]]
        let pic = HandPicture(hand: .left, positions: places, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest, resting: [3, 4])
        XCTAssertEqual(pic.strain, [])
        for i in 2...3 {
            XCTAssertEqual(pic.tips[i].x, (places[i] - lowestWhite) * w, accuracy: 1e-6, "finger \(i + 1) at its place")
        }
        let tips = pic.tips.map(\.x)
        XCTAssertEqual(tips, tips.sorted(by: >), "left hand: the fingers in order from the thumb down")
    }

    /// The owner (13 December): the left thumb did not look like a real thumb. A thumb bends at its joint: the first
    /// segment leaves the palm angled out, away from the fingers, and the tip turns back in. And the left hand is the
    /// right hand mirrored, thumb included.
    func testTheThumbBendsAtItsJointAndTheLeftOneIsTheRightOneMirrored() {
        let w = 37.0, h = 130.0, rest = 46.0
        let lowestWhite = HandShape.centre(of: 48) - 0.5
        let axis = HandShape.centre(of: 62)
        for midis in [[60, 62, 64, 65, 67], [60, 64, 67, 69, 72], [62, 66, 69, 71, 74]] {
            let places = midis.map { HandShape.centre(of: $0) }
            let right = HandPicture(hand: .right, positions: places, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest)
            let left = HandPicture(hand: .left, positions: places.map { 2 * axis - $0 }, lowestWhite: lowestWhite, whiteWidth: w, keyHeight: h, rest: rest)
            let mirror = 2 * (axis - lowestWhite) * w
            for (hand, pic, d) in [("right", right, 1.0), ("left", left, -1.0)] {
                let first = pic.thumbJoint - pic.knuckles[0], second = pic.tips[0] - pic.thumbJoint
                // Positive: the tip segment turns toward the fingers from the first segment's line.
                let bend = atan2(first.cross(second), first.dot(second)) * 180 / .pi * d
                XCTAssertGreaterThan(bend, 15, "\(hand) hand \(midis): the thumb bends \(Int(bend)) degrees at its joint")
                XCTAssertLessThan(bend, 60, "\(hand) hand \(midis): the thumb bends \(Int(bend)) degrees at its joint")
            }
            func points(_ shapes: [HandPicture.Shape]) -> [HandPicture.Point] {
                shapes.flatMap { $0.compactMap { segment -> HandPicture.Point? in
                    switch segment {
                    case .move(let p), .line(let p), .quad(let p, _), .cubic(let p, _, _): return p
                    case .close: return nil
                    }
                } }
            }
            XCTAssertEqual(right.thumbJoint.x, mirror - left.thumbJoint.x, accuracy: 0.01, "\(midis): the thumbs' joints mirrored")
            XCTAssertEqual(right.thumbJoint.y, left.thumbJoint.y, accuracy: 0.01, "\(midis): the thumbs' joints mirrored")
            for (a, b) in zip(points(right.thumb + [right.nails[0]]), points(left.thumb + [left.nails[0]])) {
                XCTAssertEqual(a.x, mirror - b.x, accuracy: 0.01, "\(midis): the left thumb is the right one mirrored")
                XCTAssertEqual(a.y, b.y, accuracy: 0.01, "\(midis): the left thumb is the right one mirrored")
            }
        }
    }

    func testEveryShapeIsClosedAndFinite() {
        let pic = picture(.left, [60, 55, 52, 50, 48])
        XCTAssertEqual(pic.skin.count, 5, "the palm and four fingers")
        XCTAssertEqual(pic.thumb.count, 1, "the thumb as one outline, bent at its joint")
        XCTAssertEqual(pic.nails.count, 5)
        // Each starts its own outline, so the app can draw several as one path (`Path(joined:)`).
        for shape in pic.skin + pic.thumb + pic.nails + pic.creases {
            guard case .move = shape.first else { return XCTFail("a shape that does not start with a move") }
        }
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
