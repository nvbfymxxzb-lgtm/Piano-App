import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The drawn hand of the Hand guide (Full): each finger on the key the score's finger numbers give.
final class HandShapeTests: XCTestCase {
    func note(_ midi: Int, finger: Int?, at beat: Int, hand: Hand = .right) -> ExpectedAttack {
        ExpectedAttack(id: "n\(midi)-\(beat)-\(hand.rawValue)@0", noteId: "n\(midi)-\(beat)", matchKey: "0:\(midi):\(beat)", midi: midi, hand: hand,
                       occurrenceIndex: 0, measureIndex: 0, position: .zero, onsetInMeasure: .zero,
                       timeUs: Int64(beat) * 500_000, durationUs: 500_000, unscored: false, finger: finger)
    }

    /// The key each finger sits on, thumb first; nil where a finger sits between keys.
    func keysUnder(_ shape: HandShape) -> [Int?] {
        shape.positions.map { p in
            (0...127).first { abs(HandShape.centre(of: $0) - p) < 0.01 }
        }
    }

    func testFiveFingerPositionSitsOnNeighbouringKeys() throws {
        // C D E F G with 1 2 3 4 5: the closed hand, every finger from the music.
        let notes = [60, 62, 64, 65, 67].enumerated().map { note($1, finger: $0 + 1, at: $0) }
        let shape = try XCTUnwrap(HandGuide.Prepared(attacks: notes).shapes(atUs: 0).first)
        XCTAssertEqual(keysUnder(shape), [60, 62, 64, 65, 67])
        XCTAssertEqual(shape.keys, [60, 62, 64, 65, 67])
    }

    func testOneNoteFillsTheRestOnNeighbouringWhiteKeys() throws {
        // Only "3 on E4": the other fingers sit on the white keys either side.
        let shape = try XCTUnwrap(HandGuide.Prepared(attacks: [note(64, finger: 3, at: 0)]).shapes(atUs: 0).first)
        XCTAssertEqual(keysUnder(shape), [60, 62, 64, 65, 67])
        XCTAssertEqual(shape.keys, [nil, nil, 64, nil, nil])
        XCTAssertTrue(shape.isFromMusic(3)); XCTAssertFalse(shape.isFromMusic(1))
    }

    func testAnOctaveSpreadsTheHand() throws {
        // C4 with the thumb and C5 with the little finger: the hand opens across the octave.
        let notes = [note(60, finger: 1, at: 0), note(72, finger: 5, at: 1)]
        let shape = try XCTUnwrap(HandGuide.Prepared(attacks: notes).shapes(atUs: 0).first)
        XCTAssertEqual(shape.positions.first, HandShape.centre(of: 60))
        XCTAssertEqual(shape.positions.last, HandShape.centre(of: 72))
        let gaps = zip(shape.positions, shape.positions.dropFirst()).map { $1 - $0 }
        XCTAssertTrue(gaps.allSatisfy { $0 >= 1 }, "spread: \(gaps)")
        XCTAssertEqual(gaps.reduce(0, +), 7, "thumb to little finger spans the octave")
        let closed = try XCTUnwrap(HandGuide.Prepared(attacks: [note(60, finger: 1, at: 0)]).shapes(atUs: 0).first)
        XCTAssertGreaterThan(shape.positions[4] - shape.positions[0], closed.positions[4] - closed.positions[0] + 2)
    }

    func testLeftHandThumbIsHighest() throws {
        // Left hand: 5 on C3, 1 on G3.
        let notes = [note(48, finger: 5, at: 0, hand: .left), note(55, finger: 1, at: 1, hand: .left)]
        let shape = try XCTUnwrap(HandGuide.Prepared(attacks: notes).shapes(atUs: 0).first)
        XCTAssertEqual(shape.hand, .left)
        XCTAssertEqual(keysUnder(shape), [55, 53, 52, 50, 48])
    }

    func testBlackKeyFingerSitsOnTheBlackKey() throws {
        let shape = try XCTUnwrap(HandGuide.Prepared(attacks: [note(66, finger: 2, at: 0)]).shapes(atUs: 0).first)
        XCTAssertEqual(keysUnder(shape)[1], 66)
        XCTAssertEqual(keysUnder(shape)[0], 65, "the thumb on the white key below")
        XCTAssertEqual(keysUnder(shape)[2], 67, "the next finger on the white key above")
    }

    func testThumbUnderFollowsTheNotesNow() throws {
        // C major scale 1 2 3 1 2 3 4 5: at F (thumb after passing under) the hand is F G A B C, not the earlier E D.
        let fingers = [1, 2, 3, 1, 2, 3, 4, 5]
        let notes = zip([60, 62, 64, 65, 67, 69, 71, 72], fingers).enumerated().map { note($1.0, finger: $1.1, at: $0) }
        let prepared = HandGuide.Prepared(attacks: notes)
        let atF = try XCTUnwrap(prepared.shapes(atUs: 3 * 500_000).first)
        XCTAssertEqual(keysUnder(atF), [65, 67, 69, 71, 72])
        let atStart = try XCTUnwrap(prepared.shapes(atUs: 0).first)
        XCTAssertEqual(Array(keysUnder(atStart).prefix(3)), [60, 62, 64])
        // Fingers never cross: positions always rise from thumb to little finger.
        for beat in 0..<8 {
            let p = try XCTUnwrap(prepared.shapes(atUs: Int64(beat) * 500_000).first).positions
            XCTAssertEqual(p, p.sorted(), "beat \(beat)")
        }
    }

    func testNoFingeringNoHand() {
        XCTAssertTrue(HandGuide.Prepared(attacks: [note(60, finger: nil, at: 0)]).shapes(atUs: 0).isEmpty)
    }

    func testEverySongGivesOrderedHandsQuickly() throws {
        let pack = ContentPack.loadBundled()
        let start = Date()
        var drawn = 0
        for song in pack.songs {
            let score = song.score
            let timeline = score.timeline(passage: score.wholePassage)
            let attacks = timeline.attacks(for: .both)
            let prepared = HandGuide.Prepared(attacks: attacks)
            for a in attacks.prefix(400) {
                for shape in prepared.shapes(atUs: a.timeUs) {
                    drawn += 1
                    let q = shape.hand == .right ? shape.positions : shape.positions.map { -$0 }
                    XCTAssertEqual(q, q.sorted(), "\(song.id) \(shape.hand) at \(a.timeUs)")
                    XCTAssertEqual(Set(q).count, 5, "\(song.id): two fingers on one place \(shape.positions) \(shape.keys)")
                    for (f, key) in shape.keys.enumerated() {
                        if let key { XCTAssertEqual(shape.positions[f], HandShape.centre(of: key), "\(song.id) finger \(f + 1)") }
                    }
                }
            }
        }
        XCTAssertGreaterThan(drawn, 1000)
        XCTAssertLessThan(Date().timeIntervalSince(start), 30, "building every song's hands")
    }
}

final class HandShapeChordTests: XCTestCase {
    func note(_ midi: Int, finger: Int?, at beat: Int, hand: Hand) -> ExpectedAttack {
        ExpectedAttack(id: "n\(midi)-\(beat)-\(hand.rawValue)@0", noteId: "n\(midi)-\(beat)", matchKey: "0:\(midi):\(beat)", midi: midi, hand: hand,
                       occurrenceIndex: 0, measureIndex: 0, position: .zero, onsetInMeasure: .zero,
                       timeUs: Int64(beat) * 500_000, durationUs: 500_000, unscored: false, finger: finger)
    }

    func testAnUnfingeredChordMovesTheHandWithSuggestedFingers() throws {
        // Gymnopédie-like left hand: G2 with finger 1, then the chord B3 D4 F#4 with no fingering.
        let notes = [note(43, finger: 1, at: 0, hand: .left),
                     note(59, finger: nil, at: 1, hand: .left), note(62, finger: nil, at: 1, hand: .left), note(66, finger: nil, at: 1, hand: .left)]
        let prepared = HandGuide.Prepared(attacks: notes)
        let onChord = try XCTUnwrap(prepared.shapes(atUs: 500_000).first)
        XCTAssertEqual(onChord.keys[0], 66, "left thumb on the top note")
        XCTAssertEqual(onChord.keys[4], 59, "little finger on the bottom note")
        XCTAssertFalse(onChord.isFromMusic(1), "a suggestion, not the score's number")
        let onBass = try XCTUnwrap(prepared.shapes(atUs: 0).first)
        XCTAssertEqual(onBass.keys[0], 43)
        XCTAssertTrue(onBass.isFromMusic(1))
    }

    func testSuggestedChordFingers() {
        XCTAssertEqual(HandShape.suggestedChordFingers([60, 64, 67], hand: .right), [1, 3, 5])
        XCTAssertEqual(HandShape.suggestedChordFingers([60, 64, 67], hand: .left), [5, 3, 1])
        XCTAssertEqual(HandShape.suggestedChordFingers([60, 72], hand: .right), [1, 5])
        XCTAssertEqual(HandShape.suggestedChordFingers([60, 62], hand: .left), [2, 1])
        XCTAssertNil(HandShape.suggestedChordFingers([60], hand: .right))
    }
}
