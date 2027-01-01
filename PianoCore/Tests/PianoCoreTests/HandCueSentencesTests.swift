import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hand-position hints in full sentences (Settings, "Hand hints: Full sentences"), on real songs, and that the
/// short style reads the same answer. Automated from the draft finger numbers, not a teacher's check.
final class HandCueSentencesTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func captions(_ id: String, hand: HandSelection = .both) throws -> (HandCaptions, [ExpectedAttack], Score) {
        let song = try XCTUnwrap(pack.songs.first { $0.id == id })
        return captions(song, hand)
    }

    func captions(_ song: SongEntry, _ hand: HandSelection = .both) -> (HandCaptions, [ExpectedAttack], Score) {
        let timeline = song.score.timeline(passage: song.score.wholePassage), attacks = timeline.attacks(for: hand)
        var names: [String: String] = [:]
        for n in song.score.notes { names[n.id] = n.pitch.name }
        let guide = HandGuide.Prepared(attacks: attacks)
        let places = HandPlaces(attacks: attacks, names: names, guide: guide, level: song.hintLevel, preferFlats: song.score.prefersFlats)
        return (HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: song.hintLevel, preferFlats: song.score.prefersFlats,
                             barStartsUs: timeline.measureStartsUs), attacks, song.score)
    }

    /// Every different "Then …" of a piece, as shown on the note before.
    func thens(_ id: String, hand: HandSelection = .both) throws -> Set<String> {
        let (c, attacks, _) = try captions(id, hand: hand)
        let times = Array(Set(attacks.map(\.timeUs))).sorted()
        return Set(zip(times, times.dropFirst()).flatMap { c.lines(atUs: $0, nextAtUs: $1) }.filter { $0.then != nil }.map(\.sentence))
    }

    func testMinuetInGStartMovesAndCrossings() throws {
        let (c, _, _) = try captions("minuet-in-g")
        XCTAssertEqual(c.startLines.map(\.sentence), ["Left hand: thumb (1) on D, little finger (5) on G.",
                                                      "Right hand: thumb (1) on G, little finger (5) on D."])
        let then = try thens("minuet-in-g")
        for line in ["Left hand: stay. Then 1 white key to the left, finger 3 on A.", "Right hand: stay. Then to the right, finger 4 on E.",
                     "Right hand: stay. Then 3 white keys to the left, thumb (1) on G.", "Right hand: stay. Then cross finger 2 over the thumb to F♯."] {
            XCTAssertTrue(then.contains(line), line + "\n" + then.sorted().joined(separator: "\n"))
        }
        // The changes themselves, bar by bar: `HandPlacesTests`.
        let now = c.changes.map(\.sentence)
        XCTAssertTrue(now.contains("Right hand: cross finger 2 over the thumb to F♯."))
        XCTAssertTrue(now.contains("Right hand: pass the thumb (1) under to G."))
        XCTAssertTrue(now.contains("Left hand: move 4 white keys to the left, finger 5 on G."))
    }

    func testOdeToJoyChordHandAndTheRightHandsMove() throws {
        let (c, _, _) = try captions("ode-to-joy")
        // The left hand plays chords only (suggested fingers): its span is the C chord's, thumb on G.
        XCTAssertEqual(c.startLines.map(\.sentence), ["Left hand: thumb (1) on G, little finger (5) on C.",
                                                      "Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E."])
        XCTAssertTrue(try thens("ode-to-joy").contains("Right hand: stay. Then 3 white keys to the left, thumb (1) on G."))
    }

    func testFurEliseOctaveSpanAndTheMoveDown() throws {
        let (c, _, _) = try captions("fur-elise")
        XCTAssertEqual(c.startLines.first?.sentence, "Left hand: thumb (1) on A, little finger (5) on the A below.")
        XCTAssertEqual(c.changes.first { $0.hand == .right }?.sentence, "Right hand: move to the left, thumb (1) on C.")
    }

    func testTheEntertainerThumbUnderAndBassMoves() throws {
        let now = try captions("the-entertainer").0.changes.map(\.sentence)
        XCTAssertTrue(now.contains("Right hand: pass the thumb (1) under to E."), now.joined(separator: "\n"))
        XCTAssertTrue(now.contains("Left hand: move an octave to the left, thumb (1) on G."), now.joined(separator: "\n"))
        XCTAssertTrue(try thens("the-entertainer").contains("Right hand: stay. Then pass the thumb (1) under to E."))
    }

    /// A warm-up (the song page's "Warm up in A minor" for Für Elise): the scale's thumb passing under, then the chords.
    func testWarmUpScaleThumbUnder() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "fur-elise" })
        let (c, _, _) = captions(WarmUp.entry(for: song))
        // The scale starts A B C with 1 2 3: the span named to the first finger beyond the thumb.
        XCTAssertEqual(c.startLines.last?.sentence, "Right hand: thumb (1) on A, finger 3 on C.")
        let right = c.changes.filter { $0.hand == .right }.map(\.sentence)
        XCTAssertTrue(right.contains("Right hand: pass the thumb (1) under to D."), right.joined(separator: "\n"))
    }

    /// While playing: the hand that stays says so briefly, with what comes next behind "Then", and then what to do.
    func testLinesWhilePlaying() throws {
        let (c, attacks, _) = try captions("ode-to-joy", hand: .right)
        let move = try XCTUnwrap(c.changes.first), k = try XCTUnwrap(attacks.firstIndex { $0.id == move.place.attackId })
        func line(_ i: Int) throws -> HandCueLine { try XCTUnwrap(c.lines(atUs: attacks[i].timeUs, nextAtUs: attacks[i + 1].timeUs).first) }
        // Its parts, as the screen draws them: the hand in its colour, what is said now, and what comes behind "Then".
        XCTAssertEqual(try line(k - 2).lead, "Right hand:")
        XCTAssertEqual(try line(k - 2).rest, "stay.")
        XCTAssertTrue(try line(k - 2).isQuiet)
        XCTAssertFalse(try line(k - 1).isQuiet)
        XCTAssertNil(try line(k - 2).thenRest)
        XCTAssertEqual(try line(k - 1).rest, "stay.")
        XCTAssertEqual(try line(k - 1).thenRest, "3 white keys to the left, thumb (1) on G.")
        XCTAssertEqual(try line(k - 1).sentence, "Right hand: stay. Then 3 white keys to the left, thumb (1) on G.")
        XCTAssertEqual(try line(k - 1).comingKey?.midi, 55)
        XCTAssertEqual(try line(k).sentence, "Right hand: move 3 white keys to the left, thumb (1) on G.")
    }

    /// The short symbols say the same as the sentence, at every line of these pieces (`CaptionTests` goes through the rest).
    func testSymbolsAndSentenceReadOneAnswer() throws {
        for id in ["ode-to-joy", "fur-elise-complete", "maple-leaf-rag"] {
            let (c, _, _) = try captions(id)
            for line in c.changes + c.startLines + c.endLines { XCTAssertTrue(CaptionCheck.symbolsAgree(line), line.sentence) }
        }
    }

    /// A black key: white keys and octaves only are counted, so the line says which way the hand goes, and no number.
    /// It said "move 13 keys to the right", counting the black ones too: nobody at the piano counts so.
    func testBlackKeyMoveGivesNoCount() {
        func note(_ i: Int, _ midi: Int, _ finger: Int) -> ExpectedAttack {
            ExpectedAttack(id: "n\(i)@0", noteId: "n\(i)", matchKey: "n\(i)", midi: midi, hand: .right, occurrenceIndex: 0,
                           measureIndex: 0, position: .zero, onsetInMeasure: .zero, timeUs: Int64(i) * 500_000,
                           durationUs: 400_000, unscored: false, finger: finger)
        }
        // C D E (1 2 3), F with the thumb passing under, G A (2 3); then the thumb on F♯ an octave up.
        let line = [note(0, 60, 1), note(1, 62, 2), note(2, 64, 3), note(3, 65, 1), note(4, 67, 2), note(5, 69, 3), note(6, 78, 1)]
        let guide = HandGuide.Prepared(attacks: line), places = HandPlaces(attacks: line, guide: guide)
        XCTAssertEqual(places.right[2].keysMoved, 13)
        XCTAssertEqual(HandCaptions(attacks: line, places: places, guide: guide).changes.last?.sentence, "Right hand: move to the right, thumb (1) on F♯.")
    }

    /// The setting: full sentences by default, kept when saved, and settings saved before it existed get the default.
    func testSettingDefaultsToFullSentencesAndIsSaved() throws {
        XCTAssertEqual(AppSettings().handHints, .sentences)
        var s = AppSettings()
        s.handHints = .short
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back.handHints, .short)
        let old = try JSONDecoder().decode(AppSettings.self, from: Data("{\"handGuide\":\"full\"}".utf8))
        XCTAssertEqual(old.handHints, .sentences)
        XCTAssertEqual(HandHintStyle.allCases.map(\.title), ["Full sentences", "Short"])
    }

    /// Every song, every line, both hands: one sentence each (two with "Then"), ending in a full stop, no word cut, and
    /// short enough for the line the practice screen gives it: upright on the 11-inch iPad, 820 points less the margins
    /// and the pedal box, about 650 points, which holds about 65 characters of the hint's type (`HandCueRow`,
    /// docs/FINGERING.md). Where the player puts the hand down, the finger that begins is a second sentence: without its key
    /// it still fits the same line drawn no smaller than the screen allows (0.7).
    func testEverySongsSentencesFitTheLine() {
        var longest = "", different = Set<String>(), start = 0
        for song in pack.songs {
            let (c, attacks, _) = captions(song)
            let times = Array(Set(attacks.map(\.timeUs))).sorted()
            for (i, time) in times.enumerated() {
                for line in c.lines(atUs: time, nextAtUs: i + 1 < times.count ? times[i + 1] : nil) where !line.isEmpty {
                    different.insert(line.startRest == nil ? line.sentence : "\(line.lead) \(line.rest)")
                    if let short = line.startRestShort { start = max(start, "\(line.lead) \(line.rest) \(short)".count) }
                }
            }
        }
        for s in different {
            XCTAssertTrue(s.hasSuffix("."), s)
            XCTAssertFalse(s.contains("  "), s)
            XCTAssertTrue(s.hasPrefix("Right hand: ") || s.hasPrefix("Left hand: "), s)
            XCTAssertFalse(s.contains("Next"), s)
            if s.count > longest.count { longest = s }
        }
        XCTAssertGreaterThan(different.count, 300)
        XCTAssertLessThanOrEqual(longest.count, 65, longest)
        XCTAssertTrue((66...90).contains(start), "\(start)")
    }
}
