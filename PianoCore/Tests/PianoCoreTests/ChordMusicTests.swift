import XCTest
@testable import Curriculum
import MusicModel
import TheoryKit
import PracticeEngine
import Difficulty

/// The music made from chords (docs/PLAY-FROM-CHORDS.md): every root, kind of chord, way of playing and beat count.
/// All the progressions here are made up.
final class ChordMusicTests: XCTestCase {
    static let roots = ["C", "C#", "Db", "D", "D#", "Eb", "E", "F", "F#", "Gb", "G", "G#", "Ab", "A", "A#", "Bb", "B"]

    static func sheet(_ chords: String, beats: ChordSheet.Beats = .four, speed: Int = 80) -> ChordSheet {
        ChordSheet(name: "Test", parts: [.init(id: "1", name: "Verse", boxes: ChordText.read(chords, beats: beats, typed: true).parts[0].boxes)], beats: beats, speed: speed)
    }

    /// Every kind on every root, with its own third, its fifth and a note outside it as the bass, in every way of playing
    /// and every beat count: only the chord's notes, the typed bass first and lowest, a finger on every note, chords a
    /// smaller hand can hold, and hands that never meet.
    func testEveryChordEveryWay() throws {
        var checked = 0
        for beats in ChordSheet.Beats.allCases {
            for way in ChordWay.allCases {
                // One song for each kind holds all its roots, two to a bar on the second half of them.
                for kind in TypedChord.Kind.allCases {
                    var chords: [TypedChord] = []
                    for (i, r) in Self.roots.enumerated() {
                        let root = NoteName(r)!
                        chords.append(TypedChord(root, kind))
                        if i % 3 == 0 { chords.append(TypedChord(root, kind, bass: TypedChord(root, kind).tones[1])) }
                        if i % 3 == 1 { chords.append(TypedChord(root, kind, bass: TypedChord(root, kind).tones.last!)) }
                        if i % 3 == 2 { chords.append(TypedChord(root, kind, bass: TypedChord.plain(root.up(letters: 5, semitones: [8, 9, 10][i % 9 / 3])))) }
                    }
                    let boxes = chords.enumerated().map { ChordSheet.Box($0.element.ascii, length: $0.offset % 5 < 3 ? 4 : 2) }
                    let sheet = ChordSheet(name: "T", parts: [.init(id: "1", name: "Verse", boxes: boxes)], beats: beats)
                    XCTAssertNil(sheet.problem)
                    let notes = try XCTUnwrap(ChordMusic.make(sheet, way: way))
                    if way == .rollingLeft { XCTAssertEqual(notes, ChordMusic.make(sheet, way: way)) }
                    let score = try notes.score(title: "T")     // throws when a bar does not add up
                    XCTAssertEqual(score.measures.count, sheet.barCount)
                    checked += try check(score, sheet: sheet, label: "\(kind) \(way) \(beats.rawValue)")
                }
            }
        }
        XCTAssertGreaterThan(checked, 9000)
    }

    /// Returns how many chords it looked at. The words of a failure are only put together when there is one: tens of
    /// thousands of notes go through here.
    private func check(_ score: Score, sheet: ChordSheet, label: String) throws -> Int {
        let key = sheet.key, part = sheet.parts[0]
        let bars = ChordSheet.pack(part.boxes, beats: sheet.beats)
        let byBar = Dictionary(grouping: ChordFingers.filled(score, size: .smaller).notes, by: \.measureIndex)
        var seen = 0
        for (m, slots) in bars.enumerated() {
            for slot in slots {
                guard let chord = part.boxes[slot.box].reading.chord.map(key.spelled) else { continue }
                seen += 1
                func expect(_ ok: Bool, _ why: @autoclosure () -> String) { if !ok { XCTFail("\(label) \(chord.symbol): \(why())") } }
                let from = Rational(slot.start, 8), to = Rational(slot.start + slot.length, 8)
                let here = (byBar[m] ?? []).filter { $0.onset >= from && $0.onset < to }
                let left = here.filter { $0.hand == .left }, right = here.filter { $0.hand == .right }
                guard !left.isEmpty, !right.isEmpty else { expect(false, "a hand has nothing to play"); continue }
                // Only its own notes, and all that end inside it.
                let bass = chord.lowest.pitchClass, own = chord.pitchClasses.union([bass])
                for n in here {
                    expect(own.contains(n.midi % 12), "\(n.pitch) is not in it")
                    expect(abs(n.pitch.alter) <= 1, "\(n.pitch) is hard to read")
                    expect(n.onset + n.duration <= to, "\(n.pitch) lasts into the next chord")
                    expect(n.finger != nil, "\(n.pitch) has no finger")
                }
                // The typed bass on the first beat, and nothing below it.
                let first = left.filter { $0.onset == from }.map(\.midi).min() ?? 0
                expect(first % 12 == bass && (36...47).contains(first), "the bass is \(first)")
                expect(first == here.map(\.midi).min(), "something is below the bass")
                // Clear that low: nothing within five semitones of the bass, and two notes struck together are an octave.
                for n in left where n.midi != first { expect(n.midi - first >= 5, "\(n.pitch) is too close to the bass") }
                for (_, together) in Dictionary(grouping: left, by: \.onset) where together.count > 1 {
                    expect(together.map(\.midi).max()! - together.map(\.midi).min()! == 12, "not an octave")
                }
                // The hands never cross or share a key.
                let hand = Set(right.map(\.midi))
                expect(left.map(\.midi).max()! < hand.min()!, "the hands meet")
                // The right hand: three notes at most, near middle C, with the note that makes the chord what it is.
                expect(hand.count <= 3 && (55...67).contains(hand.min()!), "the right hand has \(hand.sorted())")
                if let third = chord.kind.tones.first(where: { [1, 2, 3].contains($0.letters) }) {
                    let pc = (chord.root.pitchClass + third.semitones) % 12
                    expect(pc == bass || hand.contains { $0 % 12 == pc }, "its third is missing")
                }
                // Everything one hand has here is within a smaller hand's reach with the fingers it has.
                for notes in [left, right] {
                    let keys = Dictionary(notes.map { ($0.midi, $0.finger ?? 0) }, uniquingKeysWith: { a, _ in a }).sorted { $0.key < $1.key }
                    for (i, a) in keys.enumerated() { for b in keys[(i + 1)...] {
                        expect(FingeringRules.withinReach(finger: a.value, midi: a.key, finger: b.value, midi: b.key, hand: notes[0].hand, size: .smaller),
                               "out of reach: \(keys)")
                    } }
                }
            }
        }
        return seen
    }

    func testPrintedNamesAreTheTypedOnes() throws {
        let sheet = Self.sheet("Cadd9 G/B Asus2 F#m7b5 E7sus4 N.C. C5 C6")
        let song = try XCTUnwrap(sheet.preview(.broken))
        XCTAssertEqual(song.origin, .chords)
        let names = song.printedNames.sorted { $0.key.measureIndex < $1.key.measureIndex }.map(\.value)
        XCTAssertEqual(names.map { $0.rootStep.letter + $0.text }, ["Cadd9", "G", "Asus2", "Fm7♭5", "E7sus4", "CN.C.", "C5", "C6"])
        XCTAssertEqual(names[1].bassStep, .b)
        // Whatever the hints say, and with the fingers off as well.
        for xml in [song.displayXML, song.notation(chordNames: false, fingering: true), song.notation(chordNames: false, fingering: false)] {
            XCTAssertEqual(xml.components(separatedBy: "<harmony ").count - 1, 8)
            XCTAssertTrue(xml.contains("<degree-value>9</degree-value>"))
            XCTAssertTrue(xml.contains(">none</kind>"))
        }
        // The hints get only the lines they have words for: not one with Cadd9 in it.
        XCTAssertEqual(song.chordNames.count, 0)
        let told = try XCTUnwrap(Self.sheet("C G/B Am F C Gsus4 G C").preview(.held))
        XCTAssertEqual(told.chordNames.map(\.chord.symbol), ["C", "G/B", "Am", "F"])
        let hints = HarmonyHints.make(score: told.score, chordNames: told.chordNames, level: told.level)
        XCTAssertEqual(hints[1]?.title, "G major")
        XCTAssertNil(hints[6]?.pattern)
    }

    /// A suspended fourth takes 1 4 5 in every key and way, so that only the 4 moves to 3 when it settles.
    func testSuspendedFourthFingers() throws {
        for root in Self.roots { for way in [ChordWay.held, .steady, .rollingRight] {
            let c = TypedChord(NoteName(root)!, .sus4)
            let made = try XCTUnwrap(ChordMusic.make(Self.sheet("\(c.ascii) \(root) \(c.ascii) \(root)"), way: way))
            let score = try XCTUnwrap(made.entry(id: "x", title: "")).numberedScore(handSize: .average)
            for bar in [0, 2] {
                let notes = score.notes.filter { $0.measureIndex == bar && $0.hand == .right }
                let keys = Set(notes.map(\.midi)).sorted()
                guard keys[1] - keys[0] == 5, keys[2] - keys[0] == 7 else { continue }
                XCTAssertEqual(keys.map { k in notes.first { $0.midi == k }?.finger }, [1, 4, 5], "\(root) \(way)")
            }
        } }
    }

    /// Cadd9 between G and D: D E G with the thumb on D, where it already is.
    func testAddedNinthKeepsTheHandStill() throws {
        for way in [ChordWay.held, .steady, .rollingRight] {
            let score = try XCTUnwrap(Self.sheet("G D/F# Cadd9 D G").preview(way)).numberedScore(handSize: .average)
            func right(_ bar: Int) -> [Int: Int?] { Dictionary(score.notes.filter { $0.measureIndex == bar && $0.hand == .right }.map { ($0.midi, $0.finger) }, uniquingKeysWith: { a, _ in a }) }
            XCTAssertEqual(right(2), [62: 1, 64: 2, 67: 4], "\(way)")
            for bar in [0, 1, 3] { XCTAssertEqual(right(bar)[62], 1, "\(way) \(bar)") }
        }
        XCTAssertEqual(ChordMusic.usualFingers([61, 63, 66]), [1, 2, 4])
        XCTAssertNil(ChordMusic.usualFingers([62, 66, 69]))
    }

    /// The music prints a hand's numbers when its keys change and at each new bar. The notes keep theirs.
    func testNumbersArePrintedOnce() throws {
        // Numbers in the first bar, each hand: a rolled chord changes its note each time, a struck one does not.
        for (way, right, left) in [(ChordWay.steady, 3, 1), (.driving, 3, 1), (.held, 3, 1), (.rollingRight, 8, 2)] {
            let song = try XCTUnwrap(Self.sheet("G G D").preview(way))
            let xml = song.notation(chordNames: true, fingering: true)
            let full = song.numberedScore(handSize: .average)
            XCTAssertTrue(full.notes.allSatisfy { $0.finger != nil })
            let printed = SongEntry.numbersOnce(full).notes.filter { $0.finger != nil }
            for bar in 0...1 { XCTAssertEqual([Hand.right, .left].map { h in printed.filter { $0.measureIndex == bar && $0.hand == h }.count }, [right, left], "\(way) \(bar)") }
            XCTAssertEqual(xml.components(separatedBy: "<fingering>").count - 1, printed.count, "\(way)")
            XCTAssertFalse(song.notation(chordNames: true, fingering: false).contains("<fingering>"))
        }
    }

    /// Half a bar does not reach the broken chord's octave: a sixth up goes to the thumb, not the index finger.
    func testShortBrokenChord() throws {
        let score = try XCTUnwrap(Self.sheet("| G/B C | G/B | C").preview(.broken)).score
        func left(_ bar: Int, before: Rational = Rational(1, 1)) -> [Int?] { score.notes.filter { $0.measureIndex == bar && $0.hand == .left && $0.onset < before }.map(\.finger) }
        XCTAssertEqual(left(0, before: Rational(1, 2)), [5, 1])
        XCTAssertEqual(left(1), [5, 2, 1, 2])
    }

    func testOneShapeForAChordInAPart() throws {
        let song = try XCTUnwrap(Self.sheet("Am F C G Am Dm F G Am").preview(.steady))
        func shape(_ bar: Int) -> [Int] { song.score.notes.filter { $0.measureIndex == bar && $0.hand == .right && $0.onset == .zero }.map(\.midi).sorted() }
        XCTAssertEqual(shape(0), shape(4))
        XCTAssertEqual(shape(1), shape(6))
        XCTAssertEqual(shape(3), shape(7))
        // Near enough that no finger travels more than a fourth from one chord to the next.
        for b in 0..<8 { for (x, y) in zip(shape(b), shape(b + 1)) { XCTAssertLessThanOrEqual(abs(x - y), 5) } }
    }

    func testLastBarIsHeldAndRestsAreRests() throws {
        for beats in ChordSheet.Beats.allCases {
            for way in ChordWay.allCases {
                let song = try XCTUnwrap(Self.sheet("C NC G C", beats: beats).preview(way))
                let last = song.score.notes.filter { $0.measureIndex == 3 }
                XCTAssertTrue(last.allSatisfy { $0.onset == .zero && $0.duration == beats.length }, "\(way) \(beats)")
                XCTAssertTrue(song.score.notes.filter { $0.measureIndex == 1 }.isEmpty)
            }
        }
    }

    /// The ways as the page lists them: each no easier than the one before, on average over many songs, by the app's own
    /// measure, and never two levels easier in any one of them.
    func testWaysGetHarderInOrder() throws {
        let songs = ["C G Am F", "Em C G D/F#", "A5 D5 E5 A5 G5 D5", "C C/B Am7 Am7/G Fmaj7 G7sus4 G7 C", "Eb Bb Cm Ab", "B F# G#m E",
                     "Dm Bb F C", "F#m D A E", "Gadd9 Em7 Cadd9 Dsus4 D", "Bm G D A"]
        for beats in ChordSheet.Beats.allCases {
            var sums = [Double](repeating: 0, count: 7), n = 0.0
            for (i, chords) in songs.enumerated() {
                let speed = beats == .six ? [46, 60][i % 2] : beats == .three ? [80, 110][i % 2] : [70, 92, 120][i % 3]
                let sheet = Self.sheet(chords + " " + chords, beats: beats, speed: speed)
                var top = 0
                for (w, way) in ChordWay.inOrder(beats).enumerated() {
                    let d = DifficultyAnalyzer.analyze(try XCTUnwrap(ChordMusic.make(sheet, way: way)).score(title: ""), wholeBeats: true)
                    sums[w] += d.score
                    XCTAssertGreaterThanOrEqual(d.estimatedLevel, top - 1, "\(chords) \(beats) \(way)")
                    top = max(top, d.estimatedLevel)
                }
                n += 1
            }
            print(beats.rawValue, zip(ChordWay.inOrder(beats), sums).map { "\($0) \(($1 / n * 10).rounded() / 10)" })
            XCTAssertEqual(sums, sums.sorted(), "\(beats)")
        }
    }

    /// Any bars, however they are cut, add up in every way of playing.
    func testAnyLengthsAddUp() throws {
        var rng = SeededGenerator(seed: 7)
        for _ in 0..<60 {
            let boxes = (0..<12).map { _ in ChordSheet.Box(rng.pick(["C", "F#m7", "Bb/D", "E5", "N.C.", "Gsus4", "Ddim7"]), length: rng.pick([1, 2, 3, 4, 8])) }
            for beats in ChordSheet.Beats.allCases {
                for bar in ChordSheet.pack(boxes, beats: beats) {
                    XCTAssertEqual(bar.reduce(0) { $0 + $1.length }, beats == .four ? 8 : 6)
                    XCTAssertEqual(bar.map(\.start), bar.indices.map { i in bar[..<i].reduce(0) { $0 + $1.length } })
                }
                XCTAssertEqual(Set(ChordSheet.pack(boxes, beats: beats).joined().map(\.box)), Set(boxes.indices))
                let sheet = ChordSheet(parts: [.init(id: "1", name: "A", boxes: boxes)], beats: beats)
                guard sheet.problem == nil else { continue }
                let way = rng.pick(ChordWay.allCases)
                XCTAssertNoThrow(try XCTUnwrap(ChordMusic.make(sheet, way: way)).score(title: ""))
            }
        }
    }

    // MARK: Key, moving and level

    func testKeys() {
        func key(_ s: String) -> String { Self.sheet(s).key.name }
        XCTAssertEqual(key("C G Am F"), "C major")
        XCTAssertEqual(key("G D Em C"), "G major")
        XCTAssertEqual(key("Am F C G Am"), "A minor")
        XCTAssertEqual(key("Em D C B7"), "E minor")
        XCTAssertEqual(key("A G D A"), "A major")
        XCTAssertEqual(key("Bb Eb F Bb"), "B♭ major")
        XCTAssertEqual(key("C# F# G# C#"), "D♭ major")
        XCTAssertEqual(key("F# B C# F#"), "F♯ major")
        XCTAssertEqual(key("Gb Cb Db Gb"), "G♭ major")
        XCTAssertEqual(key("E5 G5 A5 E5"), "E minor")
        XCTAssertEqual(key("Dm Gm A7 Dm"), "D minor")
        XCTAssertEqual(ChordSheet().key.name, "C major")
    }

    /// A minor key and the major one it shares its chords with: the song and its parts start at home, wherever they end.
    func testMinorKeys() {
        func key(_ parts: String...) -> String {
            ChordSheet(parts: parts.enumerated().map { i, s in .init(id: "\(i)", name: "P", boxes: s.split(separator: " ").map { .init(String($0)) }) },
                       order: parts.indices.map(String.init)).key.name
        }
        for (chords, name) in [("Em C G D", "E minor"), ("Am F C G", "A minor"), ("Bm G D A", "B minor"), ("Dm Bb F C", "D minor"),
                               ("Cm Ab Eb Bb", "C minor"), ("F#m D A E", "F♯ minor"), ("Am G F G", "A minor"), ("Em D C D", "E minor"),
                               ("Am Dm Em Am", "A minor"), ("Em G D A", "E minor"), ("Am C D F", "A minor"), ("Am C G D", "A minor")] {
            XCTAssertEqual(key(chords), name, chords)
            XCTAssertEqual(key("\(chords) \(chords)", chords), name, chords)
        }
        // Verses at home in the minor, a chorus that leans on the major.
        XCTAssertEqual(key("Em C G D Em C G D", "C G D Em C G D D", "Em C G D Em C G D"), "E minor")
        XCTAssertEqual(key("Em C G D/F# Em C G D", "C D G Em C D G G", "Am7 C D D"), "E minor")
        // The major ones are still major.
        XCTAssertEqual(key("G D Em C G D Em C", "C G D Em C G D G"), "G major")
        XCTAssertEqual(key("C G Am F", "F G C Am F G C C"), "C major")
        XCTAssertEqual(key("D A Bm G", "G A D Bm G A D D"), "D major")
        XCTAssertEqual(key("C Am F G", "Am F C G C"), "C major")
    }

    /// The names follow the key's own signature: A♯ typed in F major is its B♭.
    func testNamesFollowTheKey() {
        func written(_ s: String) -> [String] { let sheet = Self.sheet(s); return sheet.parts[0].boxes.compactMap { $0.reading.chord.map { sheet.key.spelled($0).symbol } } }
        XCTAssertEqual(written("F A# C F"), ["F", "B♭", "C", "F"])
        XCTAssertEqual(written("Gm F#dim D7/F# Gm"), ["Gm", "F♯dim", "D7/F♯", "Gm"])
        XCTAssertEqual(written("D Gb Bb D"), ["D", "F♯", "B♭", "D"])
        XCTAssertEqual(written("C D# C/E C"), ["C", "E♭", "C/E", "C"])
    }

    func testMovingAndBack() {
        var sheet = Self.sheet("C G/B Am7 Fadd9 Zz C")
        let before = sheet
        sheet.move(by: 2)
        XCTAssertEqual(sheet.parts[0].boxes.map(\.shown), ["D", "A/C♯", "Bm7", "Gadd9", "Zz", "D"])
        XCTAssertEqual(sheet.moved, 2)
        sheet.move(by: -2)
        XCTAssertEqual(sheet, before)
        sheet.move(by: 3)
        XCTAssertEqual(sheet.parts[0].boxes[0].shown, "E♭")
        sheet.move(by: 40)
        XCTAssertEqual(sheet.moved, 6)
        // Up and down through every key and back is the same music.
        for beats in [ChordSheet.Beats.four] {
            let start = Self.sheet("Am F C G/B Dm7", beats: beats)
            for by in -6...6 {
                var s = start; s.move(by: by)
                XCTAssertEqual(s.key.tonic.pitchClass, (start.key.tonic.pitchClass + by + 12) % 12)
                XCTAssertLessThanOrEqual(abs(s.key.fifths), 6)
                s.move(by: -by)
                XCTAssertEqual(s, start)
            }
        }
        var capo = Self.sheet("G D"); capo.capo = 2
        XCTAssertEqual(capo.fromRecording, -2)
        capo.move(by: 2)
        XCTAssertEqual(capo.fromRecording, 0)
    }

    func testLevelAndEasierKey() throws {
        let sheet = Self.sheet("B F# G#m E B F# G#m E", speed: 92)
        let levels = sheet.levels()
        XCTAssertEqual(levels.map(\.way), ChordWay.inOrder(.four))
        XCTAssertEqual(ChordSheet.fitting(levels, learner: 1), .held)
        XCTAssertGreaterThanOrEqual(levels.first { $0.way == ChordSheet.fitting(levels, learner: 6) }!.level, 4)
        let by = try XCTUnwrap(sheet.easierMove(.rollingLeft))
        var moved = sheet; moved.move(by: by)
        XCTAssertLessThan(try XCTUnwrap(moved.level(.rollingLeft)), try XCTUnwrap(sheet.level(.rollingLeft)))
        XCTAssertNil(Self.sheet("C F G C").easierMove(.held))
    }

    func testExampleIsReady() throws {
        XCTAssertNil(ChordSheet.example.problem)
        XCTAssertEqual(ChordSheet.example.key.name, "G major")
        XCTAssertEqual(ChordSheet.example.levels().count, 7)
        XCTAssertEqual(ChordSheet.example.firstBars(.broken)?.score.measures.count, 4)
        // The page's other parts of a name: 6/8 taps are dotted quarters.
        XCTAssertEqual(try ChordMusic.make(Self.sheet("C", beats: .six, speed: 50), way: .held)?.score(title: "").baseTempo, 75)
    }

    /// Three eighths to a beam in 6/8, as printed music has them; the drawing alone left six loose flags.
    func testEighthsShareABeamByThreesInSixEight() throws {
        var sheet = ChordSheet.example
        sheet.beats = .six
        let song = try XCTUnwrap(sheet.preview(.rollingRight))
        let xml = song.notation(chordNames: true, fingering: true)
        let begin = xml.components(separatedBy: ">begin</beam>").count - 1, end = xml.components(separatedBy: ">end</beam>").count - 1
        XCTAssertGreaterThan(begin, song.score.measures.count)
        XCTAssertEqual(begin, end)
        XCTAssertEqual(xml.components(separatedBy: ">continue</beam>").count - 1, begin)
    }
}
