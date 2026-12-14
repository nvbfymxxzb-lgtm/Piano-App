import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hand-position hints in full sentences (Settings, "Hand hints: Full sentences"), on real songs, and that the
/// short style is unchanged. Automated from the draft finger numbers, not a teacher's check.
final class HandCueSentencesTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func places(_ id: String, hand: HandSelection = .both) throws -> (HandPlaces, [ExpectedAttack], Score) {
        let song = try XCTUnwrap(pack.songs.first { $0.id == id })
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks(for: hand)
        var names: [String: String] = [:]
        for n in song.score.notes { names[n.id] = n.pitch.name }
        return (HandPlaces(attacks: attacks, names: names, level: song.level), attacks, song.score)
    }

    /// "bar N: sentence" for every change after the start, as said on its own note (`now`) or the note before (`next`).
    func changes(_ id: String, _ kind: HandCueLine.Kind, hand: HandSelection = .both) throws -> [String] {
        let (p, attacks, score) = try places(id, hand: hand)
        let bar = Dictionary(attacks.map { ($0.id, $0.measureIndex) }, uniquingKeysWith: { a, _ in a })
        // The changes said as one: a place change that is not news (`HandPlace.announced`) only updates the position.
        return p.all.filter { $0.change != .start && $0.announced }.map {
            "bar \(score.measures[bar[$0.attackId]!].number): \(HandCueLine(place: $0, kind: kind).sentence)"
        }
    }

    func testMinuetInGStartMovesAndCrossings() throws {
        let (p, _, _) = try places("minuet-in-g")
        XCTAssertEqual(p.startLines.map(\.sentence), ["Left hand: thumb (1) on D, little finger (5) on G.",
                                                      "Right hand: thumb (1) on G, little finger (5) on D."])
        // 14 December 2026: the places are the drawn hands' (HandPlacesTests, the Minuet): the left hand's move to
        // thumb on C in bar 1 is said now, as the drawn hand shows it.
        XCTAssertEqual(Array(try changes("minuet-in-g", .next).prefix(4)), [
            "bar 1: Next: move left hand 1 white key to the left, thumb (1) on C.",
            "bar 3: Next: move right hand 3 white keys to the right, thumb (1) on C.",
            "bar 4: Next: move right hand 3 white keys to the left, thumb (1) on G.",
            "bar 7: Next: move left hand 1 white key to the right, thumb (1) on D.",
        ])
        let now = try changes("minuet-in-g", .now)
        XCTAssertEqual(Array(now.prefix(4)), [
            "bar 1: Left hand: move 1 white key to the left, thumb (1) on C.",
            "bar 3: Right hand: move 3 white keys to the right, thumb (1) on C.",
            "bar 4: Right hand: move 3 white keys to the left, thumb (1) on G.",
            "bar 7: Left hand: move 1 white key to the right, thumb (1) on D.",
        ])
        XCTAssertTrue(now.contains("bar 7: Right hand: cross finger 2 over the thumb to F♯."))
        XCTAssertTrue(now.contains("bar 7: Right hand: pass the thumb (1) under to G."))
        XCTAssertTrue(try changes("minuet-in-g", .next).contains("bar 7: Next: cross right-hand finger 2 over the thumb to F♯."))
        XCTAssertTrue(try changes("minuet-in-g", .now).contains("bar 16: Left hand: move 4 white keys to the left, thumb (1) on D."))
    }

    func testOdeToJoyChordHandAndTheRightHandsMove() throws {
        let (p, _, _) = try places("ode-to-joy")
        // The left hand plays chords only (suggested fingers): its span is the C chord's, thumb on G.
        XCTAssertEqual(p.startLines.map(\.sentence), ["Left hand: thumb (1) on G, little finger (5) on C.",
                                                      "Right hand: thumb (1) on C, little finger (5) on G."])
        XCTAssertEqual(try changes("ode-to-joy", .next), [
            "bar 12: Next: move right hand 3 white keys to the left, thumb (1) on G.",
            "bar 13: Next: move right hand 3 white keys to the right, thumb (1) on C.",
        ])
    }

    func testFurEliseOctaveSpanAndTheMoveDown() throws {
        let (p, _, _) = try places("fur-elise")
        XCTAssertEqual(p.startLines.first?.sentence, "Left hand: thumb (1) on A, little finger (5) on the A below.")
        XCTAssertEqual(try changes("fur-elise", .now).first { $0.contains("Right hand") },
                       "bar 2: Right hand: move 5 white keys to the left, thumb (1) on C.")
    }

    func testTheEntertainerThumbUnderAndBassMoves() throws {
        let now = try changes("the-entertainer", .now)
        XCTAssertTrue(now.contains("bar 5: Right hand: pass the thumb (1) under to E."), now.joined(separator: "\n"))
        // The stride left hand as the drawn hand jumps (14 December 2026): down an octave, thumb over D.
        XCTAssertTrue(now.contains("bar 7: Left hand: move an octave to the left, thumb (1) on D."), now.joined(separator: "\n"))
        let next = try changes("the-entertainer", .next)
        XCTAssertTrue(next.contains("bar 7: Next: move left hand an octave to the left, thumb (1) on D."))
    }

    /// A warm-up (the song page's "Warm up in A minor" for Für Elise): the scale's thumb passing under, then the chords.
    func testWarmUpScaleThumbUnder() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "fur-elise" })
        let warm = WarmUp.entry(for: song).score
        let attacks = warm.timeline(passage: warm.wholePassage).attacks
        var names: [String: String] = [:]
        for n in warm.notes { names[n.id] = n.pitch.name }
        let p = HandPlaces(attacks: attacks, names: names)
        let right = p.places(.right).map { HandCueLine(place: $0, kind: .now).sentence }
        // The scale starts A B C with 1 2 3: the span named to the first finger beyond the thumb.
        XCTAssertEqual(right.first, "Right hand: thumb (1) on A, finger 3 on C.")
        XCTAssertTrue(right.contains("Right hand: pass the thumb (1) under to D."), right.joined(separator: "\n"))
    }

    /// While playing: the hand that stays says so briefly, the one about to move says "Next:", then what to do.
    func testLinesWhilePlaying() throws {
        let (p, attacks, _) = try places("ode-to-joy", hand: .right)
        let move = try XCTUnwrap(p.places(.right).first { $0.change != .start })
        let notes = attacks.sorted { $0.timeUs < $1.timeUs }
        let k = try XCTUnwrap(notes.firstIndex { $0.id == move.attackId })
        func say(_ i: Int) -> [String] { p.lines(due: [notes[i]], nextAtUs: notes[i + 1].timeUs).map(\.sentence) }
        XCTAssertEqual(p.lines(due: []).map(\.sentence), ["Right hand: thumb (1) on C, little finger (5) on G."])
        XCTAssertEqual(say(k - 2), ["Right hand: stay, thumb (1) on C."])
        XCTAssertEqual(say(k - 1), ["Next: move right hand 3 white keys to the left, thumb (1) on G."])
        XCTAssertEqual(say(k), ["Right hand: move 3 white keys to the left, thumb (1) on G."])
        XCTAssertEqual(say(k + 2), ["Right hand: stay, thumb (1) on C."])
        // After going back, where the hand is, in full.
        XCTAssertEqual(p.positions(atUs: notes[k + 2].timeUs).map(\.sentence), ["Right hand: thumb (1) on C, little finger (5) on G."])
        // The short words are as before: a staying line reads as the position.
        XCTAssertEqual(p.lines(due: [notes[k - 2]]).map(\.text), ["Right hand: thumb (1) on C, 5 on G"])
    }

    /// A black key under the thumb: every key counted, never a wrong count of white keys.
    func testBlackKeyMoveCountsEveryKey() {
        func note(_ i: Int, _ midi: Int, _ finger: Int) -> ExpectedAttack {
            ExpectedAttack(id: "n\(i)@0", noteId: "n\(i)", matchKey: "n\(i)", midi: midi, hand: .right, occurrenceIndex: 0,
                           measureIndex: 0, position: .zero, onsetInMeasure: .zero, timeUs: Int64(i) * 500_000,
                           durationUs: 400_000, unscored: false, finger: finger)
        }
        // C D E (1 2 3), F with the thumb passing under, G A (2 3); then the thumb on F♯ an octave up.
        let line = [note(0, 60, 1), note(1, 62, 2), note(2, 64, 3), note(3, 65, 1), note(4, 67, 2), note(5, 69, 3), note(6, 78, 1)]
        let places = HandPlaces(attacks: line).places(.right)
        XCTAssertEqual(places[2].keysMoved, 13)
        XCTAssertEqual(HandCueLine(place: places[2], kind: .now).sentence, "Right hand: move 13 keys to the right, thumb (1) on F♯.")
        XCTAssertEqual(HandCueLine.moveWords(whiteKeys: nil, keys: 3, direction: -1), " 3 keys to the left")
        XCTAssertEqual(HandCueLine.moveWords(whiteKeys: nil, keys: 12, direction: 1), " an octave to the right")
        XCTAssertEqual(HandCueLine.moveWords(whiteKeys: 7, keys: 12, direction: 1), " an octave to the right")
        XCTAssertEqual(HandCueLine.moveWords(whiteKeys: 1, keys: 2, direction: 1), " 1 white key to the right")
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

    /// Every song, every hint, both hands: one sentence each, ending in a full stop, no word cut, and short enough for
    /// the line the practice screen gives it: upright on the 11-inch iPad, 820 points less the margins and the pedal
    /// box, about 650 points, which holds about 65 characters of the hint's type (`HandCueRow`, docs/FINGERING.md).
    func testEverySongsSentencesFitTheLine() {
        var longest = ""
        for song in pack.songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            var names: [String: String] = [:]
            for n in song.score.notes { names[n.id] = n.pitch.name }
            let places = HandPlaces(attacks: attacks, names: names)
            for p in places.left + places.right {
                for line in [HandCueLine(place: p, kind: .position), HandCueLine(place: p, kind: .position, staying: true),
                             HandCueLine(place: p, kind: .now), HandCueLine(place: p, kind: .next)] {
                    let s = line.sentence
                    XCTAssertTrue(s.hasSuffix("."), s)
                    XCTAssertFalse(s.contains("  "), s)
                    XCTAssertTrue(s.hasPrefix(p.hand == .right ? "Right hand: " : "Left hand: ") || s.hasPrefix("Next: "), s)
                    if s.count > longest.count { longest = s }
                }
            }
        }
        XCTAssertLessThanOrEqual(longest.count, 65, longest)
    }
}
