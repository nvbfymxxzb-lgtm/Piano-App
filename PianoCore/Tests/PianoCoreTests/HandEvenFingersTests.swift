import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Fingers that play nothing at a moment are never drawn bunched up (the owner, 14 December 2026: in Minuet in G the
/// left hand, holding B with finger 2, had fingers 5, 4 and 3 squeezed together over about two keys, leaving C4
/// uncovered, though its position had not changed: finger 5 was still drawn on G from the chord before). At every
/// moment notes start, in every song and every song's warm-up, fingers that play nothing, drawn between two fingers on
/// keys, have more than a semitone each (at least 1.25 semitones a finger step), unless both those keys sound then,
/// both fingers are the music's own, or the two keys are one chord's (the music itself puts them that close): what
/// must not happen is a finger left on a key from another moment squeezing the hand.
final class HandEvenFingersTests: XCTestCase {
    static func bunched(_ song: SongEntry, name: String) -> (moments: Int, found: [String]) {
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
        let prepared = HandGuide.Prepared(attacks: attacks)
        var found: [String] = [], moments = 0
        // Pairs of keys each hand strikes together somewhere in the piece: a chord's own fingers (written, or the
        // chord-finger rules' suggestion, shown in the music too) may be close; that is the chord, not a leftover.
        var together: Set<[Int]> = []
        for (_, group) in Dictionary(grouping: attacks, by: { "\($0.hand)\($0.timeUs)" }) {
            let hand = group[0].hand == .right ? 1 : 0
            for a in group { for b in group where a.midi < b.midi { together.insert([hand, a.midi, b.midi]) } }
        }
        for t in Set(attacks.map(\.timeUs)).sorted() {
            let sounding = attacks.filter { $0.timeUs <= t && t < $0.timeUs + max($0.durationUs, 1) }
            for shape in prepared.shapes(atUs: t) {
                moments += 1
                let sign: Double = shape.hand == .right ? 1 : -1
                let q = shape.positions.map { $0 * sign }
                let now = Set(sounding.filter { $0.hand == shape.hand }.map(\.midi))
                let playing = (0..<5).map { shape.keys[$0].map { now.contains($0) } ?? false }
                // Each idle finger (no key) between two fingers with keys: spread evenly between them.
                for f in 1..<4 where shape.keys[f] == nil {
                    guard let low = (0..<f).last(where: { shape.keys[$0] != nil }),
                          let high = (f + 1..<5).first(where: { shape.keys[$0] != nil }) else { continue }
                    // In semitones per finger step: 3 on F sharp and 5 on A leave 1.5 (4 over G), a hand's ordinary
                    // shape; 5 on G and 3 on A leave 1, finger 4 squeezed over G sharp.
                    let spacing = Double(abs(shape.keys[high]! - shape.keys[low]!)) / Double(high - low)
                    // Fingers the music writes that close (Greensleeves: 2 on B, then 4 on C, finger 3 tucked) are
                    // the arrangement's; only the app's own suggestions must not squeeze the hand.
                    let pair = [shape.hand == .right ? 1 : 0, min(shape.keys[low]!, shape.keys[high]!), max(shape.keys[low]!, shape.keys[high]!)]
                    if spacing < 1.25, !(playing[low] && playing[high]), !(shape.isFromMusic(low + 1) && shape.isFromMusic(high + 1)),
                       !together.contains(pair) {
                        let bar = (attacks.first { $0.timeUs == t }?.measureIndex ?? 0) + 1
                        found.append("\(name) bar \(bar) \(shape.hand): finger \(f + 1) squeezed to \(String(format: "%.2f", spacing)) semitones a step between \(low + 1) and \(high + 1); "
                                     + "keys \(shape.keys.map { $0.map { MIDINote.name($0) } ?? "·" })")
                    }
                }
            }
        }
        return (moments, found)
    }

    func testIdleFingersAreNeverBunched() {
        var moments = 0, all: [String] = []
        for song in ContentPack.loadBundled().songs {
            for (piece, name) in [(song, song.id), (WarmUp.entry(for: song), "warm-up of \(song.id)")] {
                let r = Self.bunched(piece, name: name)
                moments += r.moments
                all += r.found
            }
        }
        print("Idle fingers bunched: \(all.count) of \(moments) hand moments")
        for f in all.prefix(30) { print("BUNCHED \(f)") }
        XCTAssertGreaterThan(moments, 15_000)
        XCTAssertEqual(all.count, 0, "\(all.prefix(5))")
    }

    /// The owner's moment: Minuet in G, bar 2, the left hand holding B with finger 2. Its fingers lie one to a key,
    /// F G A B C, as the music's fingers put them (3 on A, 2 on B, 1 on C).
    func testTheMinuetsLeftHandIsOneFingerToAKey() throws {
        let song = try XCTUnwrap(ContentPack.loadBundled().songs.first { $0.id == "minuet-in-g" })
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
        let prepared = HandGuide.Prepared(attacks: attacks)
        let b = try XCTUnwrap(attacks.first { $0.hand == .left && $0.measureIndex == 1 && $0.midi == 59 })
        let left = try XCTUnwrap(prepared.shapes(atUs: b.timeUs).first { $0.hand == .left })
        XCTAssertEqual(left.keys[1], 59, "finger 2 on B")
        XCTAssertEqual(left.positions.map { HandGuide.midiOfWhite(Int($0.rounded(.down))) }, [60, 59, 57, 55, 53], "C B A G F")
    }
}
