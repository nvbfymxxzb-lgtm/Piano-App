import XCTest
@testable import Curriculum
@testable import MusicModel

/// Original pop, rock-ballad and film pieces written for this app (tools/original_modern.py).
/// They copy no existing song. These checks are automated: no teacher has seen the pieces.
final class ModernSongsTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    struct Piece {
        let id: String, level: Int, genre: String
        let bars: Int
        /// How long the way in is, before the verse.
        let wayIn: Int
        /// Bars that come back note for note, both hands: (first bar, first bar the next time, how many), from 0.
        let same: (Int, Int, Int)
        /// Bars whose tune comes back over a fuller left hand: the same tops at the same moments.
        let tune: (Int, Int, Int)
        let pedal: Bool
    }

    /// The pieces that are in the app: the same as READY in tools/original_modern.py. The others are written and saved.
    let ready: Set = ["letters-on-the-stairs", "ashes-in-the-orchard", "every-window-singing", "ten-thousand-torches",
                      "snow-on-the-observatory", "corner-shop-sunshine"]

    var pieces: [Piece] { written.filter { ready.contains($0.id) } }

    let written = [
        Piece(id: "letters-on-the-stairs", level: 2, genre: "a pop ballad", bars: 42, wayIn: 2, same: (2, 18, 8), tune: (10, 30, 8), pedal: true),
        Piece(id: "every-window-singing", level: 3, genre: "a slow rock ballad", bars: 44, wayIn: 4, same: (4, 20, 8), tune: (12, 32, 8), pedal: true),
        Piece(id: "ten-thousand-torches", level: 3, genre: "an arena anthem", bars: 48, wayIn: 4, same: (12, 24, 8), tune: (12, 36, 8), pedal: false),
        Piece(id: "ashes-in-the-orchard", level: 4, genre: "a dark, heavy ballad", bars: 42, wayIn: 2, same: (2, 38, 1), tune: (2, 18, 8), pedal: false),
        Piece(id: "snow-on-the-observatory", level: 3, genre: "film music", bars: 46, wayIn: 2, same: (2, 18, 8), tune: (10, 30, 8), pedal: true),
        Piece(id: "corner-shop-sunshine", level: 3, genre: "upbeat pop", bars: 48, wayIn: 4, same: (12, 24, 8), tune: (12, 36, 8), pedal: false),
    ]

    /// Music the owner likes. None of these may appear: the pieces are in the style of a genre.
    let bandNames = ["Metallica", "Queen", "Nirvana", "Dream Theater", "Led Zeppelin", "Beatles"]

    func song(_ id: String) throws -> SongEntry {
        try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id)
    }

    /// Every note of one bar as text, so a difference can be read.
    func notes(_ song: SongEntry, bar: Int) -> [String] {
        song.score.notes.filter { $0.measureIndex == bar }
            .map { "\($0.hand) \($0.onset) \($0.midi) \($0.duration) \($0.finger.map(String.init) ?? "-")" }.sorted()
    }

    /// The right hand's top note at each moment of one bar.
    func tune(_ song: SongEntry, bar: Int) -> [String] {
        let right = song.score.notes.filter { $0.measureIndex == bar && $0.hand == .right }
        return Dictionary(grouping: right, by: \.onset).sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.map(\.midi).max()!)" }
    }

    func testThePiecesAreOriginalsInTheStyleOfAGenre() throws {
        let ours = Set(pieces.map(\.id))
        XCTAssertTrue(Self.pack.problems.filter { ours.contains($0.file) }.isEmpty, "\(Self.pack.problems)")
        XCTAssertEqual(ours, ready)
        XCTAssertEqual(Set(Self.pack.songs.map(\.id)).intersection(written.map(\.id)), ready, "only the pieces that are switched on are in the app")
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertEqual(song.level, piece.level, piece.id)
            XCTAssertEqual(song.style, .pop, piece.id)
            XCTAssertEqual(song.score.composer, "Original", piece.id)
            XCTAssertTrue(song.about.contains("An original piece in the style of \(piece.genre)"), song.about)
            XCTAssertTrue(song.about.contains("does not copy an existing song"), piece.id)
            XCTAssertTrue(song.rights.contains("Original composition"), piece.id)
            XCTAssertTrue(song.rights.contains("no existing song"), piece.id)
            let record = try XCTUnwrap(song.provenance, piece.id)
            XCTAssertNil(record.referenceEdition, piece.id)
            XCTAssertNil(record.signedOffBy, piece.id)
            XCTAssertFalse(record.isChecked, piece.id)
            XCTAssertEqual(record.pendingChecks, SongProvenance.checkNames, piece.id)
            XCTAssertTrue(record.melodySource.contains("Original composition"), piece.id)
            XCTAssertTrue(record.melodySource.contains("in the style of \(piece.genre)"), piece.id)
            XCTAssertEqual(song.reviewState, .draft, piece.id)
            XCTAssertEqual(song.intent.melody, .right, piece.id)
            let page = [song.title, song.about, song.rights, record.melodySource, record.arrangementChanges.joined(separator: " ")].joined(separator: "\n")
            for band in bandNames {
                XCTAssertNil(page.range(of: band, options: [.caseInsensitive]), "\(piece.id) names \(band)")
            }
            XCTAssertNil(page.range(of: "measure", options: [.caseInsensitive]), "\(piece.id): the app's word is bar")
        }
    }

    func testEachIsAWholePieceWhoseVerseAndChorusComeBack() throws {
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertEqual(song.score.measures.count, piece.bars, piece.id)
            XCTAssertTrue((32...48).contains(piece.bars), piece.id)
            let (a, b, n) = piece.same
            for i in 0..<n { XCTAssertEqual(notes(song, bar: a + i), notes(song, bar: b + i), "\(piece.id) bars \(a + i + 1) and \(b + i + 1)") }
            let (c, d, m) = piece.tune
            for i in 0..<m { XCTAssertEqual(tune(song, bar: c + i), tune(song, bar: d + i), "\(piece.id) the tune in bars \(c + i + 1) and \(d + i + 1)") }
            // The phrases follow the sections: they cover the piece in order, none over four bars, and one starts wherever a section does.
            XCTAssertEqual(song.phrases.flatMap(Array.init), Array(0..<piece.bars), piece.id)
            XCTAssertTrue(song.phrases.allSatisfy { $0.count <= 4 }, piece.id)
            for start in [0, piece.wayIn, a, b, c, d, piece.bars - 4] {
                XCTAssertTrue(song.phrases.contains { $0.lowerBound == start }, "\(piece.id): a phrase starts at bar \(start + 1)")
            }
        }
    }

    func testTheyLieUnderTheHands() throws {
        for piece in pieces {
            let song = try song(piece.id)
            XCTAssertTrue((-2...2).contains(song.score.measures[0].keyFifths), piece.id)
            for hand in [Hand.left, .right] {
                let struck = Dictionary(grouping: song.score.notes.filter { $0.hand == hand }) { ScorePosition(measureIndex: $0.measureIndex, onset: $0.onset) }
                for (at, chord) in struck {
                    XCTAssertLessThanOrEqual(chord.map(\.midi).max()! - chord.map(\.midi).min()!, 12, "\(piece.id) \(hand) bar \(at.measureIndex + 1)")
                }
            }
            for bar in 0..<piece.bars {
                let here = song.score.notes.filter { $0.measureIndex == bar }
                for right in here where right.hand == .right {
                    for left in here where left.hand == .left && left.onset < right.onset + right.duration && right.onset < left.onset + left.duration {
                        XCTAssertGreaterThan(right.midi, left.midi, "\(piece.id) bar \(bar + 1): the hands meet")
                    }
                }
            }
            // Every single note has a finger; the app works out the chords' fingers itself.
            for hand in [Hand.left, .right] {
                let struck = Dictionary(grouping: song.score.notes.filter { $0.hand == hand && $0.isAttack }) { ScorePosition(measureIndex: $0.measureIndex, onset: $0.onset) }
                for (at, chord) in struck where chord.count == 1 {
                    XCTAssertNotNil(chord[0].finger, "\(piece.id) \(hand) bar \(at.measureIndex + 1)")
                }
            }
        }
    }

    func testTheyWorkAsPracticeSteps() throws {
        for piece in pieces {
            let song = try song(piece.id)
            for id in ["listen", "p0.rh", "p0.lh", "p0.both.wait", "whole.100"] {
                XCTAssertTrue(song.steps.contains { $0.id == id }, "\(piece.id) \(id)")
            }
            XCTAssertTrue(song.steps.contains { $0.kind == .mix }, piece.id)
            XCTAssertFalse(song.difficulty.topReasons.isEmpty, piece.id)
            XCTAssertEqual(song.difficulty.estimatedLevel, piece.level, accuracy: 1, piece.id)
        }
    }

    func testThePedalChangesWithTheChords() throws {
        for piece in pieces {
            let song = try song(piece.id)
            guard piece.pedal else { XCTAssertTrue(song.chordChanges.isEmpty, piece.id); continue }
            let downbeats = song.chordChanges.filter { $0.onset == .zero }.map(\.measureIndex)
            XCTAssertEqual(downbeats, Array(0..<piece.bars), piece.id)
            // A new note starts wherever the pedal changes. (In the ballad's bars 10 and 26 only the tune moves, from the
            // suspended fourth to the third, over a held left hand.)
            for change in song.chordChanges {
                XCTAssertTrue(song.score.notes.contains { $0.measureIndex == change.measureIndex && $0.onset == change.onset && $0.isAttack },
                              "\(piece.id) bar \(change.measureIndex + 1)")
            }
        }
    }

    /// The names the app prints, bar by bar ("-" for none), as read against the chords each bar was written on. A bar with a
    /// suspended chord prints the chord it settles on. The heavy ballad and the film piece print none: too few of their
    /// bars hold a plain chord.
    func testTheChordNamesAreTheChordsTheBarsWereWrittenOn() throws {
        let verse = "C F C F Am G/B F G", chorus = "F C/E Dm7 Am F C/E Dm7 G"
        let six = "G D/F# C/E G/D C G/B - -", wide = "G D Em7 C G D C -"
        let hook = "D A Bm G D A G A", hop = "Bb C Am Dm7 Bb C F F"
        let expected = [
            "letters-on-the-stairs": "F - \(verse) \(chorus) \(verse) Am7 - F - \(chorus) C F F C",
            "every-window-singing": "G D/F# C/E D \(six) \(wide) \(six) - - - - \(wide) G D/F# C/E G",
            "ten-thousand-torches": "D D D G D D G D Bm A G A \(hook) Bm A G A \(hook) Em - G A \(hook) D G G D",
            "ashes-in-the-orchard": "", "snow-on-the-observatory": "",
            "corner-shop-sunshine": "F Dm Bb C F Dm Bb C F Dm Bb C \(hop) F Dm Bb C \(hop) - - - - \(hop) Bb C F F",
        ]
        for piece in pieces {
            let song = try song(piece.id)
            var names = Array(repeating: "-", count: piece.bars)
            for (position, chord) in song.chordNames {
                XCTAssertEqual(names[position.measureIndex], "-", "\(piece.id) bar \(position.measureIndex + 1) has one name")
                names[position.measureIndex] = chord.symbol.replacingOccurrences(of: "\u{266F}", with: "#").replacingOccurrences(of: "\u{266D}", with: "b")
            }
            let want = try XCTUnwrap(expected[piece.id]).split(separator: " ").map(String.init)
            if want.isEmpty { XCTAssertTrue(song.chordNames.isEmpty, piece.id) } else { XCTAssertEqual(names, want, piece.id) }
        }
    }
}
