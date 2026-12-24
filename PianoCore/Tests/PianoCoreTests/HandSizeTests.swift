import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The smaller-hand setting: about 90% of each stretch in the span table (a hypothesis from the corrected fingering
/// guide, not checked at the keyboard).
final class HandSizeTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func testSpansAreScaledAndTheSmallestKept() throws {
        let average = try XCTUnwrap(FingeringRules.spans(1, 5))
        let smaller = try XCTUnwrap(FingeringRules.spans(1, 5, size: .smaller))
        XCTAssertEqual(average.maxPrac, 15)
        XCTAssertEqual(smaller.maxPrac, 13, "13.5 rounds down")
        XCTAssertEqual(smaller.maxComf, 12)
        XCTAssertEqual(smaller.minRel, average.minRel)
        let thumbUnder = try XCTUnwrap(FingeringRules.spans(1, 2, size: .smaller))
        XCTAssertEqual(thumbUnder.minPrac, -4, "the thumb reaches a little less far under the hand")
        let neighbours = try XCTUnwrap(FingeringRules.spans(3, 4, size: .smaller))
        XCTAssertEqual(neighbours.minPrac, 1)
        XCTAssertEqual(neighbours.maxRel, 2)
        // Every pair stays a usable range.
        for a in 1...4 { for b in (a + 1)...5 {
            let s = try XCTUnwrap(FingeringRules.spans(a, b, size: .smaller))
            XCTAssertLessThanOrEqual(s.minPrac, s.minComf); XCTAssertLessThanOrEqual(s.minComf, s.minRel)
            XCTAssertLessThanOrEqual(s.minRel, s.maxRel); XCTAssertLessThanOrEqual(s.maxRel, s.maxComf)
            XCTAssertLessThanOrEqual(s.maxComf, s.maxPrac)
        } }
    }

    func testCloseTriadsKeepTheirFingersAndAWideChordChanges() {
        for root in 48...71 {
            for chord in [[root, root + 4, root + 7], [root, root + 3, root + 8], [root, root + 5, root + 9]] {
                for hand in [Hand.right, .left] {
                    XCTAssertEqual(FingeringRules.chordFingers(chord, hand: hand, size: .smaller),
                                   FingeringRules.chordFingers(chord, hand: hand), "\(chord) \(hand)")
                }
            }
        }
        // A ninth: an average hand plays it with 1 and 5, a smaller hand cannot hold it.
        XCTAssertEqual(FingeringRules.chordFingers([60, 74], hand: .right), [1, 5])
        XCTAssertNil(FingeringRules.chordFingers([60, 74], hand: .right, size: .smaller))
        // An octave is still in reach.
        XCTAssertEqual(FingeringRules.chordFingers([60, 72], hand: .right, size: .smaller), [1, 5])
    }

    func testTheSettingIsSaved() throws {
        var settings = AppSettings()
        settings.handSize = .smaller
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded.handSize, .smaller)
        // Settings saved before it existed read as average.
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8)).handSize, .average)
    }

    func testEverySongWorksWithTheSmallerHand() {
        // In the songs, only wide two-note chords change: a tritone with 2 and 5 becomes 1 and 3 (2 to 5 is relaxed
        // up to 6 semitones for an average hand, 5 for a smaller one). Every chord still gets fingers: one too wide
        // for the smaller hand keeps the average hand's, and is rolled if it is too wide for that.
        var changed = 0, chords = 0, without = Set<String>()
        for song in pack.songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            // What the music, the keys and the hints show (`ChordFingers.suggested`).
            let averageNumbers = ChordFingers.suggested(for: song.score)
            let smallerNumbers = ChordFingers.suggested(for: song.score, size: .smaller)
            var changedMeasures = Set<Int>()
            for (_, group) in Dictionary(grouping: attacks, by: { "\($0.timeUs) \($0.hand)" })
            where group.count >= 2 && group.allSatisfy({ $0.finger == nil }) {
                let midis = Array(Set(group.map(\.midi))).sorted()
                guard midis.count >= 2, midis.count <= 5 else { continue }
                chords += 1
                let average = group.map { averageNumbers[$0.noteId] }
                let smaller = group.map { smallerNumbers[$0.noteId] }
                for a in group where smallerNumbers[a.noteId] == nil { without.insert("\(song.id) \(midis) \(a.midi)") }
                if average != smaller { changed += 1; changedMeasures.insert(group[0].measureIndex) }
            }
            // The tips match measure by measure, except next to a chord fingered differently for the smaller hand: the
            // drawn hand sits differently on it, and the hand-place tips follow the drawn hand (`HandPlaces`).
            let tips = FingeringTips.make(score: song.score, handSize: .smaller)
            let usual = FingeringTips.make(score: song.score)
            for measure in Set(tips.keys).symmetricDifference(usual.keys) {
                XCTAssertTrue((measure - 1...measure + 1).contains { changedMeasures.contains($0) },
                              "\(song.id) measure index \(measure): a tip with one hand size only, and no chord changed near it")
            }
            _ = HandGuide.Prepared(attacks: attacks, handSize: .smaller).shapes(atUs: 0)
        }
        // One chord no hand takes at once has a key with no number (`FingerNumbersAgreeTests.gaps`).
        XCTAssertEqual(without, ["clair-de-lune [27, 39, 46] 39"], "chord keys with no finger")
        XCTAssertGreaterThan(changed, 0)
        // Only wide chords change (the ragtime left hand's tenths, mostly): a small share of all chords.
        XCTAssertLessThan(changed * 10, chords, "\(changed) of \(chords) chords")
    }
}
