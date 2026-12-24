import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// While one key is held, the hand's other fingers can only be where that finger lets them. December 2026: the drafted
/// fingers of one voice took no notice of a key another voice held (Träumerei bar 3: 4 on the held C3 while 3 played G3).
/// `pianotool finger-numbers [song-id] -v` lists the pairs counted here.
final class HeldKeysTests: XCTestCase {
    /// How many pairs of keys each song has that one hand holds at once, as written, with numbers it cannot have there
    /// (`FingerNumbersCheck.heldPairs`, average hand): too wide, crossed, one finger on two keys. A song not named here
    /// has none. A count may fall, not grow. Most of what is left is a chord the app fingers by itself, or a bass key
    /// written longer than a hand can hold it, for the pedal (docs/TEACHER-AUDIT.md, question 9).
    static let known: [String: [Int]] = [
        "gymnopedie-1": [24, 0, 12],
        "traumerei": [32, 25, 28],
        "the-entertainer": [40, 46, 24],
        "gluckes-genug": [26, 47, 38],
        "solace": [184, 27, 34],
        "the-easy-winners": [12, 24, 24],
        "clair-de-lune": [165, 78, 71],
    ]

    func testNoSongGetsMoreFingersThatCannotBeHeldTogether() {
        for song in ContentPack.loadBundled().songs {
            let pairs = FingerNumbersCheck(piece: song).heldPairs()
            for (i, kind) in FingerNumbersCheck.HeldPair.Kind.allCases.enumerated() {
                let mine = pairs.filter { $0.kind == kind }, most = Self.known[song.id]?[i] ?? 0
                XCTAssertLessThanOrEqual(mine.count, most, "\(song.id), \(kind.rawValue): \(mine.map(\.text).joined(separator: "; "))")
            }
        }
    }

    /// The fingers written in the songs' lines alone, without the app's chord fingers: none crossed, and one finger on
    /// two keys nowhere but here. The low F is written on through a rolled chord a tenth wide, so only the pedal holds it.
    func testNoLineCrossesAKeyAnotherVoiceHolds() {
        let allowed: Set<String> = ["traumerei bar 2 left F2 5 + A♯2 5, one finger on two keys",
                                    "traumerei bar 18 left F2 5 + A♯2 5, one finger on two keys"]
        var found: Set<String> = []
        for song in ContentPack.loadBundled().songs {
            var written: [String: Int] = [:]
            for n in song.score.notes where n.isAttack { written[n.id] = n.finger }
            for pair in FingerNumbersCheck(piece: song).heldPairs(numbers: written) where pair.kind != .tooWide {
                found.insert("\(song.id) \(pair.text)")
            }
        }
        XCTAssertEqual(found.subtracting(allowed).sorted(), [])
    }

    /// Träumerei, bars 3, 19 and 23, left hand: C3 is held for two beats under B flat 3, A3 and G3. 5 on the C leaves
    /// 1 2 3 for the line, every key in reach.
    func testTraumereiHoldsTheCUnderTheLine() throws {
        let song = try XCTUnwrap(ContentPack.loadBundled().songs.first { $0.id == "traumerei" })
        let page = FingerNumbersCheck(piece: song).page
        for bar in ["3", "19", "23"] {
            let index = try XCTUnwrap(song.score.measures.first { $0.number == bar }).index
            let notes = song.score.notes.filter { $0.measureIndex == index && $0.hand == .left && $0.isAttack && $0.onset >= Rational(1, 4) && $0.onset < Rational(3, 4) }
                .sorted { ($0.onset, $0.midi) < ($1.onset, $1.midi) }
            XCTAssertEqual(notes.map(\.midi), [48, 58, 57, 55], "bar \(bar)")
            XCTAssertEqual(notes.map { page[$0.id] }, [5, 1, 2, 3], "bar \(bar)")
        }
    }
}
