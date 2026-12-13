import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The two drawn hands are never drawn on top of each other (the owner, 13 December 2026: in Chopin's Prelude in E
/// minor the left and right hands overlapped, so it was not clear which hand plays which key). Every moment of every
/// song a note starts, both hands as `HandGuide.Prepared.shapes(atUs:)` gives them, drawn as the app draws them, their
/// filled outlines sampled every point over the keys and the strip below (`HandOverlap`).
///
/// Tolerance: none. Outside the exceptions below no point is covered by both hands, and no point of one hand is within
/// 1.5 points of the other. Before this check (main at 3bfcc5b): 777 of 10,376 moments overlapped, 12 more touched.
///
/// The exceptions are moments where the music itself puts the hands on the same keys, so real hands are one over the
/// other too: the notes the two hands play at that moment cross (Träumerei, Clair de Lune, as their editions write
/// them), share a key (Gymnopédie No. 1: both hands hold F sharp), lie under a white key apart, or lie so close that
/// the fingers each hand holds idle between them have no room (Clair de Lune's opening, the hands interlocked).
/// 13 December 2026: 34 such moments in 10 songs.
final class HandOverlapAuditTests: XCTestCase {
    func testTheTwoHandsAreNeverDrawnOnTopOfEachOther() {
        // The keyboard of the other hand audits (an iPad upright), and a short one (an iPad sideways).
        for (w, h, rest) in [(37.0, 130.0, 46.0), (30.0, 96.0, 36.0)] {
            let lowest = HandShape.centre(of: 21) - 0.5
            var moments = 0, together = 0
            var bySong: [String: Int] = [:]
            for song in ContentPack.loadBundled().songs {
                let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
                let prepared = HandGuide.Prepared(attacks: attacks)
                var outlines: [HandShape: [[HandPicture.Point]]] = [:]
                func outline(_ s: HandShape) -> [[HandPicture.Point]] {
                    if let o = outlines[s] { return o }
                    let p = HandPicture(hand: s.hand, positions: s.positions, lowestWhite: lowest, whiteWidth: w, keyHeight: h, rest: rest,
                                        resting: s.resting, room: s.room)
                    let o = HandOverlap.polygons(p)
                    outlines[s] = o
                    return o
                }
                var checked: [[HandShape]: HandOverlap.Result] = [:]
                for t in Set(attacks.map(\.timeUs)).sorted() {
                    let shapes = prepared.shapes(atUs: t)
                    guard shapes.count == 2 else { continue }
                    moments += 1
                    let result = checked[shapes] ?? HandOverlap.measure(outline(shapes[0]), outline(shapes[1]), bottom: h + rest)
                    checked[shapes] = result
                    guard result.touching > 0 else { continue }
                    let sounding = attacks.filter { $0.timeUs <= t && t < $0.timeUs + max($0.durationUs, 1) }
                    if Self.musicPutsTheHandsTogether(right: shapes[0], left: shapes[1], sounding: sounding) {
                        together += 1
                        bySong[song.id, default: 0] += 1
                        continue
                    }
                    let bar = (attacks.first { $0.timeUs == t }?.measureIndex ?? 0) + 1
                    XCTFail(String(format: "%@ bar %d at %.0fx%.0f: the hands overlap by %.0f pt² (%.0f pt² within 1.5 points); right %@, left %@",
                                   song.id, bar, w, h, result.overlap, result.touching, shapes[0].positions.description, shapes[1].positions.description))
                }
            }
            XCTAssertGreaterThan(moments, 10_000, "every moment with both hands is checked")
            print("Hands drawn on top of each other where the music puts them together at \(Int(w))x\(Int(h)): \(together) of \(moments) moments, "
                  + bySong.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
            XCTAssertLessThanOrEqual(together, 40, "moments where the music puts the hands on the same keys: \(bySong)")
        }
    }

    /// True when the notes the two hands play at this moment cross, share a key, lie under a white key apart
    /// (`HandShape.handGap`), or leave the idle fingers between them too little room (`HandShape.minStep` each, the
    /// thumbs tucked under).
    static func musicPutsTheHandsTogether(right: HandShape, left: HandShape, sounding: [ExpectedAttack]) -> Bool {
        let r = sounding.filter { $0.hand == .right }, l = sounding.filter { $0.hand == .left }
        guard let low = r.min(by: { $0.midi < $1.midi }), let high = l.max(by: { $0.midi < $1.midi }) else { return false }
        let apart = HandShape.centre(of: low.midi) - HandShape.centre(of: high.midi)
        if apart < HandShape.handGap - 0.01 { return true }
        // The fingers each hand holds idle between its nearest note and the other hand (index to the finger before it).
        func idle(_ s: HandShape, _ midi: Int) -> Int {
            guard let finger = s.keys.firstIndex(of: midi).map({ $0 + 1 }) else { return 0 }
            return max(finger - 2, 0)
        }
        let need = HandShape.handGap + HandShape.minStep * Double(idle(right, low.midi) + idle(left, high.midi))
        return apart < need - 0.01
    }
}
