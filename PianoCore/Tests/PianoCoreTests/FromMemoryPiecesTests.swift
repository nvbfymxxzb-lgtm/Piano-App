import XCTest
@testable import MusicModel
@testable import Curriculum

/// Two starter pieces were written out from memory; the app also has the same music converted from a public-domain
/// edition (Mutopia). Their notes must stay the same as that edition's (audit finding 6, 16 December 2026: the Minuet's
/// bar 8 differed). This is an automated comparison between two of the app's own songs, not a musician's check.
final class FromMemoryPiecesTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    private func song(_ id: String) throws -> Score { try XCTUnwrap(Self.pack.songs.first { $0.id == id }).score }

    /// One hand's notes as (key, start from the first note, length), in time order.
    private func line(_ score: Score, _ hand: Hand) -> [(midi: Int, at: Rational, length: Rational)] {
        var starts: [Rational] = []
        var at = Rational.zero
        for m in score.measures { starts.append(at); at = at + m.length }
        let notes = score.notes.filter { $0.hand == hand && $0.isAttack }
        let begin = notes.map { starts[$0.measureIndex] + $0.onset }.min { $0 < $1 } ?? .zero
        return notes.map { (midi: $0.midi, at: starts[$0.measureIndex] + $0.onset - begin, length: $0.duration) }
            .sorted { ($0.at, $0.midi) < ($1.at, $1.midi) }
    }

    /// The from-memory piece's notes, one by one, against the edition's first notes. `looseEnding`: the last note may
    /// be longer or shorter, where an excerpt ends.
    private func assertSame(_ memory: String, _ edition: String, looseEnding: Bool, file: StaticString = #filePath, line number: UInt = #line) throws {
        let a = try song(memory), b = try song(edition)
        for hand in [Hand.right, .left] {
            let mine = line(a, hand), theirs = line(b, hand)
            XCTAssertGreaterThanOrEqual(theirs.count, mine.count, "\(memory) \(hand)", file: file, line: number)
            for (i, n) in mine.enumerated() where i < theirs.count {
                let e = theirs[i]
                let last = i == mine.count - 1
                XCTAssertEqual(n.midi, e.midi, "\(memory) \(hand) note \(i + 1)", file: file, line: number)
                XCTAssertEqual(n.at, e.at, "\(memory) \(hand) note \(i + 1)", file: file, line: number)
                if !(looseEnding && last) { XCTAssertEqual(n.length, e.length, "\(memory) \(hand) note \(i + 1)", file: file, line: number) }
            }
        }
    }

    func testMinuetInGFirstHalfMatchesTheBachGesellschaftEdition() throws {
        try assertSame("minuet-in-g", "minuet-in-g-complete", looseEnding: false)
    }

    func testFurEliseThemeMatchesTheBreitkopfEdition() throws {
        try assertSame("fur-elise", "fur-elise-complete", looseEnding: true)
    }

    /// Every song says where it comes from (rule 3 in AGENTS.md): a rights note and a provenance record with its source.
    func testEverySongHasItsProvenance() {
        for s in Self.pack.songs {
            XCTAssertFalse(s.rights.isEmpty, s.id)
            XCTAssertNotNil(s.provenance, s.id)
            XCTAssertFalse(s.provenance?.melodySource.isEmpty ?? true, s.id)
        }
    }
}
