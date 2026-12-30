import XCTest
@testable import Curriculum
@testable import MusicModel
import PracticeEngine

/// Four original jazzy and bluesy pieces with whole chords and little hand movement (tools/original_jazz_chords.py). The
/// owner first said an earlier version did not sound well harmonized, so these hold what was changed: chords that are whole,
/// long tune notes inside them, and hands that stay near home. Automated only: no teacher has seen the pieces.
final class JazzyPiecesTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    struct Piece {
        let id: String, level: Int, genre: String, bars: Int
        /// The least share of the piece, in percent, with a whole major or minor triad sounding (or more notes on top of one).
        let fullChord: Int
        /// The most hand moves the app may count.
        let rightMoves: Int, leftMoves: Int
        /// The chord each bar was written on. Two in one bar are half a bar each.
        let chords: String
    }

    let pieces = [
        Piece(id: "last-stool-at-the-counter", level: 4, genre: "a late-night blues", bars: 12, fullChord: 97, rightMoves: 0, leftMoves: 4,
              chords: "C7|C7|C7|C7|F7|Fm7|C7|C7|G7|F7|C7|F C"),
        Piece(id: "the-umbrella-did-it", level: 4, genre: "a cool minor-key groove", bars: 16, fullChord: 82, rightMoves: 1, leftMoves: 3,
              chords: "Dm|Dm|Dm|Dm|Gm|A|Dm|Dm|Gm|Dm|Eb|A|Dm|Dm|A|Dm"),
        Piece(id: "sunday-shoes-on-the-step", level: 4, genre: "a soul blues", bars: 16, fullChord: 92, rightMoves: 0, leftMoves: 5,
              chords: "G C|G|C|C|G C|G7|C|D7|G C|G|C|Cm|G|D7|G C|G"),
        Piece(id: "three-keys-to-the-beach", level: 3, genre: "a bossa nova", bars: 16, fullChord: 100, rightMoves: 0, leftMoves: 6,
              chords: "Dm7|G7|Cmaj7|Am7|Dm7|G7|Cmaj7|A7|Dm7|G7|Cmaj7|A7|Dm7|G7|Cmaj7|Cmaj7"),
    ]

    func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id) }

    /// The keys of a chord name, as pitch classes.
    func keys(_ name: String) -> Set<Int> {
        let roots = ["C": 0, "D": 2, "Eb": 3, "F": 5, "G": 7, "A": 9]
        let kinds = ["": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11]]
        let root = name.hasPrefix("Eb") ? "Eb" : String(name.prefix(1))
        return Set(kinds[String(name.dropFirst(root.count))]!.map { (roots[root]! + $0) % 12 })
    }

    func chord(_ piece: Piece, bar: Int, onset: Rational, length: Rational) -> Set<Int> {
        let names = piece.chords.split(separator: "|")[bar].split(separator: " ").map(String.init)
        return keys(names.count == 2 && !(onset < length / Rational(2, 1)) ? names[1] : names[0])
    }

    func testTheyAreOriginalDraftsOfLevelThreeOrFour() throws {
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertEqual(song.level, piece.level, piece.id)
            XCTAssertEqual(song.difficulty.estimatedLevel, piece.level, piece.id)
            XCTAssertEqual(song.style, .jazz, piece.id)
            XCTAssertEqual(song.score.measures.count, piece.bars, piece.id)
            XCTAssertEqual(song.score.composer, "Original", piece.id)
            XCTAssertEqual(song.reviewState, .draft, piece.id)
            XCTAssertTrue(song.about.contains("in the style of \(piece.genre)"), song.about)
            XCTAssertTrue(song.about.contains("does not copy an existing song"), piece.id)
            XCTAssertTrue(song.rights.contains("Original composition"), piece.id)
            let record = try XCTUnwrap(song.provenance, piece.id)
            XCTAssertNil(record.signedOffBy, piece.id)
            XCTAssertFalse(record.isChecked, piece.id)
            let page = song.about + record.melodySource + record.arrangementChanges.joined()
            XCTAssertTrue(page.contains("not played on a real piano"), piece.id)
            XCTAssertNil(page.range(of: "measure", options: .caseInsensitive), "\(piece.id): the app's word is bar")
            XCTAssertEqual(song.phrases.map(\.count), Array(repeating: 4, count: piece.bars / 4), piece.id)
        }
    }

    /// The share of the time a whole triad sounds.
    func testAWholeChordSounds() throws {
        for piece in pieces {
            let song = try song(piece.id), notes = song.score.notes
            var full = 0.0, total = 0.0
            for bar in 0..<piece.bars {
                let here = notes.filter { $0.measureIndex == bar }
                let length = song.score.measures[bar].length
                let cuts = Set(here.flatMap { [$0.onset, $0.onset + $0.duration] } + [.zero, length]).sorted()
                for (from, to) in zip(cuts, cuts.dropFirst()) {
                    let sounding = Set(here.filter { !(from < $0.onset) && from < $0.onset + $0.duration }.map { $0.midi % 12 })
                    let time = (to - from).doubleValue
                    total += time
                    if (0..<12).contains(where: { r in [[0, 4, 7], [0, 3, 7]].contains { $0.allSatisfy { sounding.contains((r + $0) % 12) } } }) { full += time }
                }
            }
            XCTAssertGreaterThanOrEqual(100 * full / total, Double(piece.fullChord), piece.id)
        }
    }

    /// Every left-hand chord is a chord the bar was written on. A tune note outside it is one eighth long, off the beat, and
    /// steps at once to a note of the chord it goes to.
    func testTheTuneBelongsToTheChords() throws {
        for piece in pieces {
            let song = try song(piece.id)
            func home(_ n: ScoreNote) -> Set<Int> {
                chord(piece, bar: n.measureIndex, onset: n.onset, length: song.score.measures[n.measureIndex].length)
            }
            let struck = song.score.notes.filter(\.isAttack)
            for hand in [Hand.left, .right] {
                let moments = Dictionary(grouping: struck.filter { $0.hand == hand }) { ScorePosition(measureIndex: $0.measureIndex, onset: $0.onset) }
                    .sorted { ($0.key.measureIndex, $0.key.onset) < ($1.key.measureIndex, $1.key.onset) }.map(\.value)
                for (i, moment) in moments.enumerated() {
                    for note in moment where !home(note).contains(note.midi % 12) {
                        let place = "\(piece.id) \(hand) bar \(note.measureIndex + 1) \(note.pitch.name)"
                        XCTAssertEqual(moment.count, 1, place)
                        XCTAssertEqual(note.duration, Rational(1, 8), place)
                        XCTAssertNotEqual((note.onset / song.score.measures[note.measureIndex].time.beatLength).d, 1, "\(place) is on the beat")
                        let next = try XCTUnwrap(i + 1 < moments.count ? moments[i + 1] : nil, place)
                        XCTAssertTrue(next.contains { abs($0.midi - note.midi) <= 2 && home($0).contains($0.midi % 12) }, "\(place) steps to no chord note")
                    }
                }
            }
        }
    }

    /// The app's own count of hand moves, with the finger numbers written in the source, and a number on every note.
    func testTheHandsStayNearHome() throws {
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertTrue(song.score.notes.allSatisfy { $0.finger != nil }, piece.id)
            let tips = FingeringTips.all(score: song.score, level: song.hintLevel).values.flatMap { $0 }.map(\.text)
            for (hand, most) in [("Right", piece.rightMoves), ("Left", piece.leftMoves)] {
                let moves = tips.filter { $0.hasPrefix("\(hand) hand: ") && !$0.contains("chord") }
                XCTAssertLessThanOrEqual(moves.count, most, "\(piece.id): \(moves)")
            }
        }
    }

    /// Eight tune notes in a row, by the steps between them in any key: none is in another of the four or in any other song.
    /// It cannot show that a tune is unlike songs the app does not have.
    func testTheyShareNoTuneWithAnotherSong() throws {
        func runs(_ song: SongEntry) -> Set<[Int]> {
            let right = song.score.notes.filter { $0.hand == .right && $0.isAttack && !$0.isGrace }
            let tops = Dictionary(grouping: right) { ScorePosition(measureIndex: $0.measureIndex, onset: $0.onset) }
                .sorted { ($0.key.measureIndex, $0.key.onset) < ($1.key.measureIndex, $1.key.onset) }.map { $0.value.map(\.midi).max()! }
            let steps = zip(tops, tops.dropFirst()).map { $1 - $0 }
            return steps.count < 7 ? [] : Set((0...(steps.count - 7)).map { Array(steps[$0..<($0 + 7)]) })
        }
        let all = Self.pack.songs.map { ($0.id, runs($0)) }
        for piece in pieces {
            let mine = runs(try song(piece.id))
            XCTAssertFalse(mine.isEmpty, piece.id)
            for (id, theirs) in all where id != piece.id {
                XCTAssertTrue(mine.isDisjoint(with: theirs), "\(piece.id) and \(id): \(mine.intersection(theirs))")
            }
        }
    }
}
