import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Each drawn hand covers the keys that hand is asked to play (the owner, 14 December 2026: in the A minor warm-up
/// before Für Elise the left hand was asked for keys while the drawn left hand was somewhere else). At every moment
/// notes start, in every song and every song's warm-up, each of those notes has a finger of its hand drawn on it:
/// `HandShape.keys` names it, as `HandGuide.Prepared.shapes(atUs:)` gives the hands then (the moment the app shows,
/// `DueNow`). 14 December 2026: on main 748 of 16,332 such moments missed a key (245 the warm-ups' left-hand bass
/// notes, which have no finger number; most others chords fingered only in part, or split between two hand positions).
final class HandOnAskedKeysTests: XCTestCase {
    struct Miss: CustomStringConvertible {
        var piece: String, bar: Int, hand: Hand, asked: [Int], drawn: [Int?]
        var description: String {
            "\(piece) bar \(bar) \(hand): asked \(asked.map { MIDINote.name($0) }) drawn \(drawn.map { $0.map { MIDINote.name($0) } ?? "·" })"
        }
    }

    static func misses(_ song: SongEntry, name: String) -> (moments: Int, misses: [Miss], unholdable: [String]) {
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
        let prepared = HandGuide.Prepared(attacks: attacks)
        var misses: [Miss] = [], moments = 0, unholdable: [String] = []
        for (t, group) in Dictionary(grouping: attacks, by: \.timeUs).sorted(by: { $0.key < $1.key }) {
            let shapes = prepared.shapes(atUs: t)
            for hand in [Hand.right, .left] {
                let asked = Array(Set(group.filter { $0.hand == hand }.map(\.midi))).sorted()
                // At most five keys at once: more than a hand can hold is not something to draw.
                guard !asked.isEmpty, asked.count <= 5 else { continue }
                // Keys one hand cannot hold at once with the music's finger numbers (an arrangement's draft:
                // Träumerei's F4 with finger 3 under F5 with finger 5), or with any fingers (Rondo alla Turca's
                // C sharp, E, A, C sharp, a chord a hand spreads or rolls): no drawn hand can cover them all.
                var given: [Int: Int] = [:]
                for a in group where a.hand == hand { if let f = a.finger { given[a.midi] = f } }
                if HandShape.chordFingers(asked, given: given, hand: hand) == nil { unholdable.append("\(name) bar \(group[0].measureIndex + 1) \(hand)"); continue }
                moments += 1
                let shape = shapes.first { $0.hand == hand }
                let drawn = shape?.keys ?? [nil, nil, nil, nil, nil]
                if !asked.allSatisfy({ drawn.contains($0) }) {
                    misses.append(Miss(piece: name, bar: group[0].measureIndex + 1, hand: hand, asked: asked, drawn: drawn))
                }
            }
        }
        return (moments, misses, unholdable)
    }

    func testEachDrawnHandIsOnTheKeysItIsAskedToPlay() {
        var moments = 0, all: [Miss] = [], unholdable: [String] = []
        for song in ContentPack.loadBundled().songs {
            for (piece, name) in [(song, song.id), (WarmUp.entry(for: song), "warm-up of \(song.id)")] {
                let found = Self.misses(piece, name: name)
                moments += found.moments
                all += found.misses
                unholdable += found.unholdable
            }
        }
        print("Hands on their asked keys: \(moments - all.count) of \(moments) moments; missed \(all.count); keys past one hand's hold: \(unholdable.count)")
        for m in all.prefix(40) { print("MISS \(m)") }
        XCTAssertGreaterThan(moments, 10_000)
        XCTAssertEqual(all.count, 0, "first: \(all.prefix(5))")
        // 14 December 2026: 88 (Clair de Lune 32, Solace 14, Träumerei 11, The Easy Winners 10, Morning Prayer 8,
        // Rondo alla Turca 7, Glückes genug 4, The Entertainer 2), listed for the teacher's check of the fingerings.
        XCTAssertLessThanOrEqual(unholdable.count, 90, "\(unholdable.prefix(10))")
    }
}
