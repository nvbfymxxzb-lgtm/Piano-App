import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hand-position hints (`HandPlaces`): where each hand starts and every move, thumb-under and crossing, in the
/// words the practice screen shows. Automated from the draft finger numbers, not a teacher's check.
final class HandPlacesTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    struct Song {
        let score: Score
        let attacks: [ExpectedAttack]
        let places: HandPlaces
        /// "bar N: sentence" for every change after the start, both hands, in time order.
        let changes: [String]
    }

    func song(_ id: String, hand: HandSelection = .both) throws -> Song {
        let song = try XCTUnwrap(pack.songs.first { $0.id == id })
        let attacks = song.score.timeline(passage: song.score.wholePassage).attacks(for: hand)
        var names: [String: String] = [:]
        for n in song.score.notes { names[n.id] = n.pitch.name }
        // At the song's level, as the practice screen works them out (`HandPlaces.Rules`).
        let places = HandPlaces(attacks: attacks, names: names, level: song.level)
        let bar = Dictionary(attacks.map { ($0.id, $0.measureIndex) }, uniquingKeysWith: { a, _ in a })
        // The changes said as one: a place change that is not news (`HandPlace.announced`) only updates the position.
        let changes = places.all.filter { $0.change != .start && $0.announced }.map { p in
            "bar \(song.score.measures[bar[p.attackId]!].number): \(HandCueLine(place: p, kind: .now).text)"
        }
        return Song(score: song.score, attacks: attacks, places: places, changes: changes)
    }

    func testOdeToJoyStartsBothHandsAndMovesTheRightHandDownAndBack() throws {
        let s = try song("ode-to-joy")
        // The owner's own example: the left hand's thumb on G, little finger on C (the C chord, fingers 5 3 1).
        XCTAssertEqual(s.places.startLines.map(\.text), ["Left hand: thumb (1) on G, 5 on C",
                                                         "Right hand: thumb (1) on C, 5 on G"])
        XCTAssertEqual(s.changes, ["bar 12: Move right hand 3 white keys to the left: thumb (1) on G",
                                   "bar 13: Move right hand 3 white keys to the right: thumb (1) on C, 5 on G"])
    }

    func testChangingFingersOnARepeatedKeyDoesNotAnnounceAMove() throws {
        let score = try tiny("C4:h C4", "C3:h C3")
        let timeline = score.timeline(passage: score.wholePassage)
        for hand in [HandSelection.left, .right] {
            var attacks = timeline.attacks(for: hand)
            XCTAssertEqual(attacks.count, 2)
            for fingers in [[1, 5], [5, 1]] {
                for (index, finger) in fingers.enumerated() { attacks[index].finger = finger }
                let places = HandPlaces(attacks: attacks, level: 1)
                let change = try XCTUnwrap(places.all.last)
                XCTAssertEqual(change.timeUs, attacks[1].timeUs, "The drawn hand changes position")
                XCTAssertFalse(change.isCrossing)
                XCTAssertFalse(change.announced)
                XCTAssertEqual(places.lines(due: [attacks[0]]).last?.kind, .position)
                XCTAssertEqual(places.lines(due: [attacks[1]]).last?.kind, .position)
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
        XCTAssertFalse(second.isCrossing)
        XCTAssertFalse(second.announced)
        XCTAssertEqual(places.lines(due: [written[1]]).last?.kind, .position)
    }

    func testMinuetInGNamesMovesThumbUnderAndCrossing() throws {
        let s = try song("minuet-in-g")
        XCTAssertEqual(s.places.startLines.map(\.text), ["Left hand: thumb (1) on D, 5 on G",
                                                         "Right hand: thumb (1) on G, 5 on D"])
        // 14 December 2026: the places are the drawn hands' (the owner: words and picture in sync). The left hand, after
        // the opening chord (suggested 5 3 1, thumb on D), plays A, B, C with 3, 2, 1: it moves to F–C, thumb on C, as
        // the drawn hand now shows. Before, the words kept "thumb on D" through bar 3 while the thumb played C.
        XCTAssertEqual(Array(s.changes.prefix(4)), [
            "bar 1: Move left hand 1 white key to the left: thumb (1) on C, 3 on A",
            "bar 3: Move right hand 3 white keys to the right: thumb (1) on C, 5 on G",
            "bar 4: Move right hand 3 white keys to the left: thumb (1) on G, 5 on D",
            "bar 7: Move left hand 1 white key to the right: thumb (1) on D, 4 on G",
        ])
        // Where the hand does not jump, the words say how the fingers go instead of "move".
        XCTAssertTrue(s.changes.contains("bar 7: Right hand: 2 crosses over the thumb to F♯"))
        XCTAssertTrue(s.changes.contains("bar 7: Right hand: thumb (1) passes under to G"))
        // The left hand's shifts at the end of the first half, counted in white keys.
        XCTAssertTrue(s.changes.contains("bar 16: Move left hand 4 white keys to the left: thumb (1) on D, 5 on G"))
    }

    func testFurEliseLeftHandStretchIsOnePlaceNotAMove() throws {
        let s = try song("fur-elise")
        // A–E–A, fingers 5 2 1: one stretched place, named with its octave, not a move on every note.
        let left = s.places.places(.left)
        XCTAssertEqual(left.first?.change, .start)
        XCTAssertEqual(left.first?.positionText, "Left hand: thumb (1) on A, 5 on the A below")
        XCTAssertFalse(s.changes.contains { $0.hasPrefix("bar 2: Move left") }, s.changes.joined(separator: "\n"))
        // The right hand comes down from the opening E–D♯ to C for the arpeggio.
        XCTAssertEqual(s.changes.first { $0.contains("right hand") }, "bar 2: Move right hand 5 white keys to the left: thumb (1) on C, 5 on B")
    }

    func testTheEntertainerThumbUnderAndTheLeftHandsBassMoves() throws {
        let s = try song("the-entertainer")
        XCTAssertTrue(s.changes.contains("bar 5: Right hand: thumb (1) passes under to E"))
        // The stride left hand, as the drawn hand jumps (14 December 2026: the places are the drawn hands'): down an
        // octave to the bass G, the thumb over D; the left hand's thumb passing under in the bass run of bar 6.
        XCTAssertTrue(s.changes.contains("bar 7: Move left hand an octave to the left: thumb (1) on D, 5 on G"), s.changes.joined(separator: "\n"))
        XCTAssertTrue(s.changes.contains("bar 6: Left hand: thumb (1) passes under to F"))
    }

    func testOneHandOnlyGivesOneLine() throws {
        let s = try song("minuet-in-g", hand: .left)
        XCTAssertEqual(s.places.startLines.map(\.text), ["Left hand: thumb (1) on D, 5 on G"])
        XCTAssertTrue(s.places.places(.right).isEmpty)
        XCTAssertTrue(s.changes.allSatisfy { $0.contains("left hand") || $0.contains("Left hand") })
    }

    /// While playing: the next change shows on the hand's note before it, marked "Next"; on its own note it says what
    /// to do; after it, where the hand now is.
    func testLinesShowNextThenNowThenPosition() throws {
        let s = try song("ode-to-joy", hand: .right)
        let move = try XCTUnwrap(s.places.places(.right).first { $0.change != .start })
        let notes = s.attacks.filter { $0.hand == .right }.sorted { $0.timeUs < $1.timeUs }
        let k = try XCTUnwrap(notes.firstIndex { $0.id == move.attackId })
        func text(_ i: Int) -> [String] { s.places.lines(due: [notes[i]]).map(\.text) }
        XCTAssertEqual(text(k - 2), ["Right hand: thumb (1) on C, 5 on G"])
        XCTAssertEqual(text(k - 1), ["Next: move right hand 3 white keys to the left: thumb (1) on G"])
        XCTAssertEqual(s.places.lines(due: [notes[k - 1]]).map(\.kind), [.next])
        XCTAssertEqual(text(k), ["Move right hand 3 white keys to the left: thumb (1) on G"])
        // One note on G, and straight back: the way back is its own change, then the hand stays.
        XCTAssertEqual(text(k + 1), ["Move right hand 3 white keys to the right: thumb (1) on C, 5 on G"])
        XCTAssertEqual(text(k + 2), ["Right hand: thumb (1) on C, 5 on G"])
        // With the hint timing's lookahead: "Next" only when the change is the passage's very next note.
        XCTAssertEqual(s.places.lines(due: [notes[k - 1]], nextAtUs: notes[k].timeUs).map(\.kind), [.next])
        XCTAssertEqual(s.places.lines(due: [notes[k - 1]], nextAtUs: notes[k].timeUs - 1).map(\.kind), [.position])
        // Before the first note: the start.
        XCTAssertEqual(s.places.lines(due: []).map(\.text), ["Right hand: thumb (1) on C, 5 on G"])
        XCTAssertEqual(s.places.lines(due: [notes[0]]).map(\.text), ["Right hand: thumb (1) on C, 5 on G"])
    }

    func testBothHandsGetALineEachLeftFirst() throws {
        let s = try song("minuet-in-g")
        let first = s.attacks.filter { $0.timeUs == 0 }
        XCTAssertEqual(s.places.lines(due: first).map(\.hand), [.left, .right])
    }

    /// A beginner is told every real move (the owner: "now shift your left hand 2 spots to the right, first finger on
    /// E"): Auld Lang Syne, level 2, bar 2, the right hand's thumb from C to E.
    func testABeginnerIsToldATwoWhiteKeyMove() throws {
        let s = try song("auld-lang-syne")
        let right = s.places.places(.right)
        let k = try XCTUnwrap(right.firstIndex { if case .move(2, 1) = $0.change { return $0.thumbName == "E" } else { return false } })
        XCTAssertGreaterThan(k, 0)
        XCTAssertEqual(right[k - 1].thumbName, "C")
        XCTAssertTrue(right[k].announced)
        XCTAssertTrue(HandCueLine(place: right[k], kind: .next).text.hasPrefix("Next: move right hand 2 white keys to the right: thumb (1) on E"))
        XCTAssertEqual(HandCueLine(place: right[k], kind: .next).sentence, "Next: move right hand 2 white keys to the right, thumb (1) on E.")
        let notes = s.attacks.filter { $0.hand == .right }.sorted { $0.timeUs < $1.timeUs }
        let i = try XCTUnwrap(notes.firstIndex { $0.id == right[k].attackId })
        XCTAssertEqual(s.places.lines(due: [notes[i - 1]], nextAtUs: notes[i].timeUs).first { $0.hand == .right }?.kind, .next)
    }

    func testDistanceWords() {
        XCTAssertEqual(HandPlace.distanceText(whiteKeys: 2, direction: 1), "2 white keys to the right")
        XCTAssertEqual(HandPlace.distanceText(whiteKeys: 1, direction: -1), "1 white key to the left")
        XCTAssertEqual(HandPlace.distanceText(whiteKeys: 7, direction: -1), "an octave to the left")
        XCTAssertEqual(HandPlace.distanceText(whiteKeys: 14, direction: 1), "2 octaves to the right")
        XCTAssertEqual(HandPlace.distanceText(whiteKeys: nil, direction: 1), "to the right")
    }

    /// A made-up line: right hand C–D–E (1 2 3), then a jump to G with the thumb, then F♯ with the thumb.
    func testBlackKeyThumbGivesNoCountAndThumbUnderIsNotAMove() {
        func note(_ i: Int, _ midi: Int, _ finger: Int) -> ExpectedAttack {
            ExpectedAttack(id: "n\(i)@0", noteId: "n\(i)", matchKey: "n\(i)", midi: midi, hand: .right, occurrenceIndex: 0,
                           measureIndex: 0, position: .zero, onsetInMeasure: .zero, timeUs: Int64(i) * 500_000,
                           durationUs: 400_000, unscored: false, finger: finger)
        }
        // C D E (1 2 3), F with the thumb passing under, then G A (2 3); then a jump: thumb on F♯ an octave up.
        let line = [note(0, 60, 1), note(1, 62, 2), note(2, 64, 3), note(3, 65, 1), note(4, 67, 2), note(5, 69, 3), note(6, 78, 1)]
        let places = HandPlaces(attacks: line).places(.right)
        XCTAssertEqual(places.map(\.change), [.start, .thumbUnder(after: 3), .move(whiteKeys: nil, direction: 1)])
        XCTAssertEqual(places.map(\.thumbName), ["C", "F", "F♯"])
        XCTAssertEqual(HandCueLine(place: places[1], kind: .next).text, "Next: right hand: thumb (1) passes under to F")
        XCTAssertEqual(HandCueLine(place: places[2], kind: .now).text, "Move right hand to the right: thumb (1) on F♯")
    }

    /// Every song: a start for each hand that has finger numbers, every move changes the thumb's key, the sentences
    /// stay short (the drawn cue is shorter still), and working them out is quick.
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
                    for kind in [HandCueLine.Kind.position, .now, .next] {
                        XCTAssertLessThanOrEqual(HandCueLine(place: p, kind: kind).text.count, 90, "\(song.id)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(moves, 100)
        XCTAssertLessThan(Date().timeIntervalSince(start), 20)
    }
}
