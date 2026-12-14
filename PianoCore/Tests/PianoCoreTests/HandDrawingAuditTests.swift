import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Every hand shape every song draws (Hand guide, Drawn hands), checked for what the eye catches: fingers stacked on
/// one key or crossed, a fingertip off the key it plays, and idle fingers spaced unevenly between the playing ones.
/// 13 December 2026, against main before the uploaded model's ideas: 69 stacked shapes, 82 past a hand's reach; now 0
/// and 13 hand positions (the same 13 since the two hands keep clear of each other, some now drawn both with and
/// without the other hand beside them). Whether the two hands overlap is checked in `HandOverlapAuditTests`.
final class HandDrawingAuditTests: XCTestCase {
    let w = 37.0, h = 130.0, rest = 46.0
    let lowest = HandShape.centre(of: 21) - 0.5

    private func key(at x: Double, _ y: Double) -> Int? {
        guard y >= 0, y <= h else { return nil }
        let wp = x / w + lowest, white = Int(wp.rounded(.down))
        if y <= h * 0.62 {
            let b = wp.rounded()
            if abs(wp - b) <= 0.31 {
                let below = HandGuide.midiOfWhite(Int(b) - 1)
                if [1, 3, 6, 8, 10].contains((below + 1) % 12) { return below + 1 }
            }
        }
        return HandGuide.midiOfWhite(white)
    }

    func testNoSongDrawsStackedCrossedOrOffKeyFingers() {
        var shapes = 0
        // Counted by hand position: one position can be drawn with and without the other hand beside it (`room`).
        var strainedPositions = Set<String>()
        for song in ContentPack.loadBundled().songs {
            let prepared = HandGuide.Prepared(attacks: song.score.timeline(passage: song.score.wholePassage).attacks)
            for s in Set(prepared.allShapes) {
                shapes += 1
                let p = HandPicture(hand: s.hand, positions: s.positions, lowestWhite: lowest, whiteWidth: w, keyHeight: h, rest: rest,
                                    resting: s.resting, room: s.room)
                if !p.strain.isEmpty { strainedPositions.insert("\(s.hand) \(s.positions) \(s.resting.sorted())") }
                let sign = s.hand == .right ? 1.0 : -1.0
                let gaps = (1...4).map { (p.tips[$0].x - p.tips[$0 - 1].x) * sign }
                let what = "\(song.id) \(s.hand) keys \(s.keys) resting \(s.resting.sorted()) gaps \(gaps.map { Int($0) })"
                XCTAssertTrue(gaps.allSatisfy { $0 > 0 }, "crossed: \(what)")
                XCTAssertTrue(gaps[1...].allSatisfy { $0 >= 0.5 * w }, "stacked (fingers 2 to 5 under half a key apart): \(what)")
                for i in 0..<5 {
                    if let k = s.keys[i] { XCTAssertEqual(key(at: p.tips[i].x, p.tips[i].y + 3), k, "finger \(i + 1) off its key: \(what)") }
                }
                let playing = (1...5).filter { !s.resting.contains($0) }
                for (a, b) in zip(playing, playing.dropFirst()) where b - a > 2 {
                    let run = (a..<b).map { gaps[$0 - 1] }
                    XCTAssertGreaterThanOrEqual(run.min() ?? 0, 0.6 * (run.max() ?? 0), "idle fingers unevenly spaced: \(what)")
                }
            }
        }
        let strained = strainedPositions.count
        print("Hand shapes drawn: \(shapes), positions past a hand's reach: \(strained)")
        XCTAssertGreaterThan(shapes, 2500)
        XCTAssertLessThan(strained, 20, "positions past a hand's reach: \(strained), in \(shapes) shapes")
    }
}
