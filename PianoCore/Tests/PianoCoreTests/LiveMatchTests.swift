import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The pitch index gives exactly what the old scan over every note gave (pre-audit S3), on a long real piece.
final class LiveMatchTests: XCTestCase {
    func testSameAnswersAsScanningEveryNote() {
        let score = ContentPack.loadBundled().songs.first { $0.id == "the-entertainer" }!.score
        let t = score.timeline(passage: score.wholePassage)
        let window: Int64 = 200_000
        for hand in HandSelection.allCases {
            let live = LiveMatch(timeline: t, hand: hand)
            let mine = t.attacks(for: hand), aside = t.otherHandAttacks(for: hand) + t.droppedAttacks
            var used: Set<String> = []
            var generator = SystemRandomNumberGenerator()
            for k in 0..<1_500 {
                // Mostly near real notes, some far off, on pitches that are and are not in the piece.
                let a = t.attacks[Int.random(in: 0..<t.attacks.count, using: &generator)]
                let pitch = k % 7 == 0 ? a.midi + 1 : a.midi
                let time = a.timeUs + Int64.random(in: -260_000...260_000, using: &generator)
                let old = mine.filter { $0.midi == pitch && !used.contains($0.id) && abs($0.timeUs - time) <= window }
                    .min { abs($0.timeUs - time) < abs($1.timeUs - time) }
                let new = live.nearest(pitch: pitch, timeUs: time, windowUs: window, excluding: used)
                XCTAssertEqual(new.map { abs($0.timeUs - time) }, old.map { abs($0.timeUs - time) })
                XCTAssertEqual(live.isSetAside(pitch: pitch, timeUs: time, windowUs: window),
                               aside.contains { $0.midi == pitch && abs($0.timeUs - time) <= window })
                if let new, k % 2 == 0 { used.insert(new.id) }
            }
        }
    }

    func testEdgesOfTheWindowCount() {
        let s = try! tiny("C4:q D4 E4 F4", "C3:w")
        let t = s.timeline(passage: s.wholePassage)
        let live = LiveMatch(timeline: t, hand: .right)
        let d = t.attacks(for: .right)[1]
        XCTAssertEqual(live.nearest(pitch: d.midi, timeUs: d.timeUs + 200_000, windowUs: 200_000, excluding: [])?.id, d.id)
        XCTAssertNil(live.nearest(pitch: d.midi, timeUs: d.timeUs + 200_001, windowUs: 200_000, excluding: []))
        XCTAssertNil(live.nearest(pitch: d.midi, timeUs: d.timeUs, windowUs: 200_000, excluding: [d.id]))
        XCTAssertTrue(live.isSetAside(pitch: 48, timeUs: 150_000, windowUs: 200_000), "the left hand's C, practising the right")
        XCTAssertFalse(live.isSetAside(pitch: 50, timeUs: 0, windowUs: 200_000))
    }

    func testOneCandidateForSharedKeyAndAnotherForNextStrike() throws {
        let s = try tiny("C4:q C4 D4 E4", "C4:q C3 D3 E3")
        let t = s.timeline(passage: s.wholePassage)
        let live = LiveMatch(timeline: t, hand: .both)
        let first = try XCTUnwrap(t.attacks.first { $0.midi == 60 })
        let next = try XCTUnwrap(t.attacks.first { $0.midi == 60 && $0.timeUs > first.timeUs })
        XCTAssertEqual(live.nearest(pitch: 60, timeUs: 0, windowUs: 0, excluding: [])?.id, first.id)
        XCTAssertNil(live.nearest(pitch: 60, timeUs: 0, windowUs: 0, excluding: [first.id]))
        XCTAssertFalse(live.isSetAside(pitch: 60, timeUs: 0, windowUs: 0))
        XCTAssertEqual(live.nearest(pitch: 60, timeUs: 0, windowUs: next.timeUs, excluding: [first.id])?.id, next.id)
    }

    func testUnscoredBarIsSetAsideWithoutHidingLaterScoredKey() throws {
        var s = try tiny("C4:w | C4:w")
        s.unscoredMeasures = [0]
        let t = s.timeline(passage: s.wholePassage)
        let next = try XCTUnwrap(t.attacks.first { !$0.unscored })
        for hand in [HandSelection.right, .both] {
            let live = LiveMatch(timeline: t, hand: hand)
            XCTAssertNil(live.nearest(pitch: 60, timeUs: 0, windowUs: 200_000, excluding: []))
            XCTAssertTrue(live.isSetAside(pitch: 60, timeUs: 0, windowUs: 200_000))
            XCTAssertFalse(live.isSetAside(pitch: 61, timeUs: 0, windowUs: 200_000))
            XCTAssertFalse(live.isSetAside(pitch: 60, timeUs: next.timeUs, windowUs: 200_000))
            XCTAssertEqual(live.nearest(pitch: 60, timeUs: next.timeUs, windowUs: 200_000, excluding: [])?.id, next.id)
        }
    }
}
