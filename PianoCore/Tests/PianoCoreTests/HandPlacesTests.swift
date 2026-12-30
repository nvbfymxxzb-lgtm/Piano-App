import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hand-position hints (`HandPlaces`, `HandCaptions`): where each hand starts and every move, thumb-under and
/// crossing, in the words the practice screen shows. Automated from the draft finger numbers, not a teacher's check.
final class HandPlacesTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    struct Song {
        let score: Score
        let attacks: [ExpectedAttack]
        let places: HandPlaces
        let captions: HandCaptions
        /// "bar N: sentence" for every change of place said as one, both hands, in time order.
        let changes: [String]
    }

    func song(_ id: String, hand: HandSelection = .both) throws -> Song {
        let song = try XCTUnwrap(pack.songs.first { $0.id == id })
        let timeline = song.score.timeline(passage: song.score.wholePassage), attacks = timeline.attacks(for: hand)
        var names: [String: String] = [:]
        for n in song.score.notes { names[n.id] = n.pitch.name }
        // At the song's level, as the practice screen works them out (`HandPlaces.Rules`).
        let guide = HandGuide.Prepared(attacks: attacks)
        let places = HandPlaces(attacks: attacks, names: names, guide: guide, level: song.hintLevel)
        let captions = HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: song.hintLevel, barStartsUs: timeline.measureStartsUs)
        let bar = Dictionary(attacks.map { ($0.id, $0.measureIndex) }, uniquingKeysWith: { a, _ in a })
        let changes = captions.changes.sorted { $0.place.timeUs < $1.place.timeUs }.map {
            "bar \(song.score.measures[bar[$0.place.attackId]!].number): \($0.sentence)"
        }
        return Song(score: song.score, attacks: attacks, places: places, captions: captions, changes: changes)
    }

    func testOdeToJoyStartsBothHandsAndMovesTheRightHandDownAndBack() throws {
        let s = try song("ode-to-joy")
        // The owner's own example: the left hand's thumb on G, little finger on C (the C chord, fingers 5 3 1).
        XCTAssertEqual(s.captions.startLines.map(\.sentence), ["Left hand: thumb (1) on G, little finger (5) on C.",
                                                             "Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E."])
        XCTAssertEqual(s.changes, ["bar 12: Right hand: move 3 white keys to the left, thumb (1) on G.",
                                   "bar 13: Right hand: move 3 white keys to the right, finger 3 on E."])
    }

    func testChangingFingersOnARepeatedKeyDoesNotAnnounceAMove() throws {
        let score = try tiny("C4:h C4", "C3:h C3")
        let timeline = score.timeline(passage: score.wholePassage)
        for hand in [HandSelection.left, .right] {
            var attacks = timeline.attacks(for: hand)
            XCTAssertEqual(attacks.count, 2)
            for fingers in [[1, 5], [5, 1]] {
                for (index, finger) in fingers.enumerated() { attacks[index].finger = finger }
                let guide = HandGuide.Prepared(attacks: attacks)
                let places = HandPlaces(attacks: attacks, guide: guide, level: 1)
                let captions = HandCaptions(attacks: attacks, places: places, guide: guide, level: 1)
                let change = try XCTUnwrap(places.all.last)
                XCTAssertEqual(change.timeUs, attacks[1].timeUs, "The drawn hand changes position")
                XCTAssertTrue(change.isRepeat)
                XCTAssertFalse(change.announced)
                for (a, next) in [(attacks[0], attacks[1].timeUs), (attacks[1], nil)] {
                    let line = try XCTUnwrap(captions.lines(atUs: a.timeUs, nextAtUs: next).last)
                    XCTAssertEqual(line.now?.verb, .position)
                    XCTAssertEqual(line.now?.named.contains { $0.finger == a.finger && $0.midi == a.midi }, true, line.sentence)
                    XCTAssertNil(line.then)
                }
            }
        }
    }

    func testDrawnSubstitutionDoesNotAnnounceAThumbCrossingAgainstTheScore() throws {
        // Use separate written and drawn fingerings to exercise the same discrepancy that can follow
        // after the hand guide substitutes a finger on a stretch.
        let score = try tiny("C4:h D4")
        var written = score.timeline(passage: score.wholePassage).attacks(for: .right)
        written[0].finger = 3
        written[1].finger = 2
        var drawn = written
        drawn[1].finger = 1
        let guide = HandGuide.Prepared(attacks: drawn)
        let places = HandPlaces(attacks: written, guide: guide, level: 1)
        let second = try XCTUnwrap(places.right.last)
        XCTAssertEqual(second.timeUs, written[1].timeUs)
        XCTAssertFalse(second.announced)
        let captions = HandCaptions(attacks: written, places: places, guide: guide, level: 1)
        // By the score, finger 2 plays the D: said as where the fingers are, and with that finger.
        XCTAssertEqual(captions.lines(atUs: written[1].timeUs, nextAtUs: nil).map(\.now), [HandSay(verb: .position, named: [.init(finger: 2, midi: 62, name: "D")])])
    }

    func testMinuetInGNamesMovesThumbUnderAndCrossing() throws {
        let s = try song("minuet-in-g")
        XCTAssertEqual(s.captions.startLines.map(\.sentence), ["Left hand: thumb (1) on D, little finger (5) on G.",
                                                             "Right hand: thumb (1) on G, little finger (5) on D."])
        // 14 December 2026: the places are the drawn hands' (the owner: words and picture in sync). The left hand, after
        // the opening chord (suggested 5 3 1, thumb on D), plays A, B, C with 3, 2, 1: it moves to F–C, thumb on C, as
        // the drawn hand now shows. Before, the words kept "thumb on D" through bar 3 while the thumb played C.
        XCTAssertEqual(Array(s.changes.prefix(4)), [
            "bar 1: Left hand: move 1 white key to the left, finger 3 on A.",
            "bar 3: Right hand: move to the right, finger 4 on E.",
            "bar 4: Right hand: move 3 white keys to the left, thumb (1) on G.",
            "bar 7: Right hand: cross finger 2 over the thumb to F♯.",
        ])
        // Where the hand does not jump, the words say how the fingers go instead of "move".
        XCTAssertTrue(s.changes.contains("bar 7: Right hand: pass the thumb (1) under to G."))
        // The left hand's shift at the end of the first half: the little finger goes from D to G.
        XCTAssertTrue(s.changes.contains("bar 16: Left hand: move 4 white keys to the left, finger 5 on G."))
    }

    func testFurEliseLeftHandStretchIsOnePlaceNotAMove() throws {
        let s = try song("fur-elise")
        // A–E–A, fingers 5 2 1: one stretched place, named with its octave, not a move on every note.
        let left = s.places.places(.left)
        XCTAssertEqual(left.first?.change, .start)
        XCTAssertEqual(s.captions.startLines.first?.sentence, "Left hand: thumb (1) on A, little finger (5) on the A below.")
        XCTAssertFalse(s.changes.contains { $0.hasPrefix("bar 2: Left hand") }, s.changes.joined(separator: "\n"))
        // The right hand comes down from the opening E–D♯ to C for the arpeggio: its fingers go 5, 4 or 3 keys, so only the way.
        XCTAssertEqual(s.changes.first { $0.contains("Right hand") }, "bar 2: Right hand: move to the left, thumb (1) on C.")
    }

    func testTheEntertainerThumbUnderAndTheLeftHandsBassMoves() throws {
        let s = try song("the-entertainer")
        XCTAssertTrue(s.changes.contains("bar 5: Right hand: pass the thumb (1) under to E."))
        // The left hand's octave jump down in bar 4. In bar 6 a chord, then the octave F–F: a jump, no thumb passing under.
        XCTAssertTrue(s.changes.contains("bar 4: Left hand: move an octave to the left, thumb (1) on G."), s.changes.joined(separator: "\n"))
        XCTAssertTrue(s.changes.contains("bar 6: Left hand: move to the left, thumb (1) on F."), s.changes.joined(separator: "\n"))
        XCTAssertFalse(s.changes.contains { $0.hasPrefix("bar 6: Left hand: pass") })
    }

    func testOneHandOnlyGivesOneLine() throws {
        let s = try song("minuet-in-g", hand: .left)
        XCTAssertEqual(s.captions.startLines.map(\.sentence), ["Left hand: thumb (1) on D, little finger (5) on G."])
        XCTAssertTrue(s.places.places(.right).isEmpty)
        XCTAssertTrue(s.changes.allSatisfy { $0.contains("Left hand") })
    }

    /// While playing: on the hand's note before a change, "stay. Then …"; on its own note what to do; after it, "stay".
    func testLinesShowThenThenNowThenStay() throws {
        let s = try song("ode-to-joy", hand: .right)
        let move = try XCTUnwrap(s.places.places(.right).first { $0.change != .start })
        let times = s.attacks.map(\.timeUs)
        let k = try XCTUnwrap(times.firstIndex(of: move.timeUs))
        func say(_ i: Int) -> [String] { s.captions.lines(atUs: times[i], nextAtUs: times[i + 1]).map(\.sentence) }
        XCTAssertEqual(say(k - 2), ["Right hand: stay, thumb (1) on C."])
        XCTAssertEqual(say(k - 1), ["Right hand: stay. Then move 3 white keys to the left."])
        XCTAssertEqual(say(k), ["Right hand: move 3 white keys to the left, thumb (1) on G."])
        // One note on G, and straight back: the way back is its own change, then the hand stays.
        XCTAssertEqual(say(k + 1), ["Right hand: move 3 white keys to the right, finger 3 on E."])
        XCTAssertEqual(say(k + 2), ["Right hand: stay, finger 3 on E."])
        // "Then" only for the passage's very next notes: with the left hand's notes between, not yet.
        let both = try song("ode-to-joy")
        for line in both.captions.lines(atUs: times[k - 3], nextAtUs: times[k - 2]) { XCTAssertNil(line.then) }
        // Before the first note, and on it: the position in full, and the finger that begins.
        XCTAssertEqual(s.captions.startLines.map(\.sentence), ["Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E."])
        XCTAssertEqual(say(0), ["Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E."])
    }

    func testBothHandsGetALineEachLeftFirst() throws {
        let s = try song("minuet-in-g")
        XCTAssertEqual(s.captions.lines(atUs: 0, nextAtUs: s.attacks.first { $0.timeUs > 0 }?.timeUs).map(\.hand), [.left, .right])
    }

    /// A beginner is told every real move (the owner: "now shift your left hand 2 spots to the right, first finger on E"),
    /// however small. The made-up line is the owner's; Auld Lang Syne's third F, this test's example before, is no
    /// move: finger 2 stays on F and only the thumb closes in (`CaptionTests`).
    func testABeginnerIsToldATwoWhiteKeyMove() {
        let line = [note(0, 60, 1), note(1, 62, 2), note(2, 64, 3), note(3, 60, 1), note(4, 64, 1), note(5, 65, 2), note(6, 67, 3)]
        let guide = HandGuide.Prepared(attacks: line), places = HandPlaces(attacks: line, guide: guide, level: 1)
        let right = places.places(.right)
        XCTAssertEqual(right.map(\.change), [.start, .move(whiteKeys: 2, direction: 1)])
        XCTAssertEqual(right.last?.announced, true)
        let captions = HandCaptions(attacks: line, places: places, guide: guide, level: 1)
        XCTAssertEqual(captions.changes.map(\.sentence), ["Right hand: move 2 white keys to the right, thumb (1) on E."])
        XCTAssertEqual(captions.lines(atUs: line[3].timeUs, nextAtUs: line[4].timeUs).map(\.sentence), ["Right hand: stay. Then move 2 white keys to the right."])
    }

    func testDistanceWords() {
        func words(_ whiteKeys: Int?, _ direction: Int) -> String { HandCueLine.words(HandSay(verb: .move(whiteKeys: whiteKeys, direction: direction)), hand: .right) }
        XCTAssertEqual(words(2, 1), "move 2 white keys to the right.")
        XCTAssertEqual(words(1, -1), "move 1 white key to the left.")
        XCTAssertEqual(words(7, -1), "move an octave to the left.")
        XCTAssertEqual(words(8, 1), "move far to the right.")
        XCTAssertEqual(words(14, -1), "move far to the left.")
        XCTAssertEqual(words(nil, 1), "move to the right.")
    }

    private func note(_ i: Int, _ midi: Int, _ finger: Int) -> ExpectedAttack {
        ExpectedAttack(id: "n\(i)@0", noteId: "n\(i)", matchKey: "n\(i)", midi: midi, hand: .right, occurrenceIndex: 0,
                       measureIndex: 0, position: .zero, onsetInMeasure: .zero, timeUs: Int64(i) * 500_000,
                       durationUs: 500_000, unscored: false, finger: finger)
    }

    /// A made-up line: right hand C–D–E (1 2 3), then a jump to G with the thumb, then F♯ with the thumb.
    func testBlackKeyThumbGivesNoCountAndThumbUnderIsNotAMove() {
        // C D E (1 2 3), F with the thumb passing under, then G A (2 3); then a jump: thumb on F♯ an octave up.
        let line = [note(0, 60, 1), note(1, 62, 2), note(2, 64, 3), note(3, 65, 1), note(4, 67, 2), note(5, 69, 3), note(6, 78, 1)]
        let guide = HandGuide.Prepared(attacks: line), all = HandPlaces(attacks: line, guide: guide), places = all.places(.right)
        XCTAssertEqual(places.map(\.change), [.start, .thumbUnder(after: 3), .move(whiteKeys: nil, direction: 1)])
        XCTAssertEqual(places.map(\.thumbName), ["C", "F", "F♯"])
        let captions = HandCaptions(attacks: line, places: all, guide: guide)
        XCTAssertEqual(captions.lines(atUs: line[2].timeUs, nextAtUs: line[3].timeUs).map(\.sentence), ["Right hand: stay. Then pass the thumb (1) under."])
        XCTAssertEqual(captions.changes.map(\.sentence), ["Right hand: pass the thumb (1) under to F.", "Right hand: move to the right, thumb (1) on F♯."])
    }

    /// Every song: a start for each hand that has finger numbers, every move changes the thumb's key, and working them
    /// out is quick. (The sentences' length: `HandCueSentencesTests`.)
    func testEverySongReadsWell() {
        let start = Date()
        var moves = 0
        for song in pack.songs {
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            let places = HandPlaces(attacks: attacks)
            for hand in [Hand.right, .left] {
                let list = places.places(hand)
                if attacks.contains(where: { $0.hand == hand && $0.finger != nil }) {
                    XCTAssertEqual(list.first?.change, .start, "\(song.id) \(hand)")
                }
                XCTAssertEqual(list.filter { $0.change == .start }.count, list.isEmpty ? 0 : 1)
                for (a, b) in zip(list, list.dropFirst()) {
                    XCTAssertLessThan(a.timeUs, b.timeUs)
                    if case .move = b.change {
                        moves += 1
                        XCTAssertNotEqual(a.thumbMidi, b.thumbMidi, "\(song.id): a move moves the thumb")
                    }
                }
                for p in list {
                    XCTAssertLessThanOrEqual(p.lowMidi, p.thumbMidi)
                    XCTAssertGreaterThanOrEqual(p.highMidi, p.thumbMidi)
                }
            }
        }
        XCTAssertGreaterThan(moves, 100)
        XCTAssertLessThan(Date().timeIntervalSince(start), 20)
    }
}
