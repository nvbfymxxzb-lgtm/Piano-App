import XCTest
import Foundation
@testable import Curriculum
import MusicModel
import PracticeEngine
import ScoreImport
import TheoryKit

/// Lessons p2.6 to p2.8, how to decide between staying, opening, moving and passing the thumb
/// (docs/technique/MOVING-LESSONS.md): drafts, checked by the app's own code only.
///
/// Every answer is worked out here twice, from the notes alone (the four questions) and from the finger numbers alone (what
/// the song's hand does). When a song's notes or numbers change and an answer no longer fits, it fails here.
final class MovingLessonTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()
    private let ids = ["p2.6", "p2.7", "p2.8"]
    private func lesson(_ id: String) throws -> Lesson { try XCTUnwrap(Self.pack.lesson(id)) }
    private func song(_ id: String) -> SongEntry? { Self.pack.songs.first { $0.id == id } }

    private struct Drill { let block: LessonBlock; let song: SongEntry; let hand: HandSelection }
    private func drills(_ id: String) throws -> [Drill] {
        try lesson(id).blocks.filter { $0.type == .phrase && $0.notation != nil }.map { Drill(block: $0, song: try XCTUnwrap($0.inlineSong), hand: try XCTUnwrap($0.hand)) }
    }
    private struct Question { let lesson: String; let exercise: Exercise; let music: QuestionMusic? }
    private func questions() throws -> [Question] {
        try ids.flatMap { id in try lesson(id).blocks.compactMap { b in b.exercise.map { Question(lesson: id, exercise: $0, music: QuestionMusic(b, song: song)) } } }
    }

    // MARK: The lessons

    func testTheyStandAtTheEndOfTheScalesAndNothingElseMoved() throws {
        XCTAssertEqual(Self.pack.validate().map { "\($0)" }, [])
        let unit = try XCTUnwrap(Self.pack.units.first { $0.id == "P2" })
        XCTAssertEqual(unit.lessons.map(\.id), ["p2.1", "p2.2", "p2.4", "p2.3", "p2.5"] + ids)
        for id in ids {
            let l = try lesson(id)
            XCTAssertTrue((8...10).contains(l.minutes))
            XCTAssertEqual(l.reviewState, .draft)
            XCTAssertTrue(l.blocks.first?.text?.contains("not reviewed by a piano teacher") == true)
            XCTAssertTrue(LessonScoring.selfChecks(l).isEmpty)
            XCTAssertEqual(l.blocks.filter { $0.text?.contains("Stop right away for pain") == true }.count, 1, id)
            XCTAssertEqual(l.blocks.filter { $0.text?.contains("It cannot see your hands") == true }.count, 1, id)
            for t in l.blocks.compactMap(\.text) { XCTAssertFalse(t.lowercased().contains("measure"), t) }
        }
        // No earlier question got another name: new ones are numbered after all the others.
        let old = Self.pack.lessons.filter { !ids.contains($0.id) }.flatMap(\.blocks).compactMap { $0.exercise?.id }.compactMap { Int($0.dropFirst(2)) }
        XCTAssertLessThan(try XCTUnwrap(old.max()), try XCTUnwrap(questions().compactMap { Int($0.exercise.id.dropFirst(2)) }.min()))
    }

    func testEveryExercisePlayedAsWritten() throws {
        XCTAssertEqual(try ids.map { try drills($0).count }, [3, 3, 0])
        var names: Set<String> = []
        for (id, d) in try ids.flatMap({ id in try drills(id).map { (id, $0) } }) {
            let s = d.song.score, name = "\(id) \(d.song.title)"
            XCTAssertTrue(names.insert(d.song.id).inserted, name)
            XCTAssertEqual(d.block.phraseMode, .wait, name)
            XCTAssertEqual(d.block.measures, [0, s.measures.count - 1], name)
            XCTAssertTrue(s.warnings.isEmpty && s.unscoredMeasures.isEmpty, name)
            XCTAssertTrue(s.measures.allSatisfy { $0.length == Rational(1) }, name)
            XCTAssertFalse(d.song.title.contains(" hand"), name)
            for size in HandSize.allCases {
                for row in FingerNumbersCheck(piece: d.song, size: size).rows(selection: d.hand) {
                    XCTAssertFalse(row.differs || row.isGap, name)
                    XCTAssertEqual(row.music, row.attack.finger, "\(name), bar \(row.bar)")
                }
            }
            let t = s.timeline(passage: s.wholePassage), struck = t.attacks(for: d.hand)
            XCTAssertEqual(struck.count, t.attacks.count, name)
            var events: [PerformanceEvent] = []
            for a in struck {
                events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
                events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, timeUs: a.timeUs + Int64(Double(a.durationUs) * 0.97)))
            }
            events.sort { $0.timeUs < $1.timeUs }
            for n in events.indices { events[n].seq = Int64(n) }
            var session = WaitModeSession(timeline: t, hand: d.hand)
            for e in events { _ = session.handle(e) }
            XCTAssertTrue(session.report().isErrorFree, name)
            let m = TechniqueMetrics.measure(timeline: t, report: session.report(), events: events, intent: d.song.intent)
            XCTAssertNil(TechniqueMetrics.cue(for: m, intent: d.song.intent, bothHands: false)?.message, name)
        }
        // The line of a question is not an exercise, and shares no name with one.
        for l in Self.pack.lessons { for b in l.blocks where b.type == .exercise { if let own = b.inlineSong { XCTAssertTrue(names.insert(own.id).inserted, own.title) } } }
        for l in Self.pack.lessons where !ids.contains(l.id) { for own in l.blocks.compactMap(\.inlineSong) { XCTAssertFalse(names.contains(own.id), own.title) } }
    }

    /// The same eight keys there and back, once with rests and once without.
    func testTheTwoExercisesHaveTheSameKeys() throws {
        let d = try drills("p2.6"), gap = notes(d[1].song.score, .right), run = notes(d[2].song.score, .right)
        XCTAssertEqual(gap.map(\.midi), run.map(\.midi))
        XCTAssertEqual(Set(gap.map(\.midi)).count, 8)
        XCTAssertEqual(moveFromFingers(Array(gap.prefix(8)), right: true), .move)
        XCTAssertEqual(moveFromFingers(Array(run.prefix(8)), right: true), .pass)
        XCTAssertEqual(moveFromNotes(Array(gap.prefix(8))), .move)
        XCTAssertEqual(moveFromNotes(Array(run.prefix(8))), .pass)
        // Exercise 1: bars 1 and 2 stay, bar 3 opens.
        let one = notes(d[0].song.score, .right)
        XCTAssertEqual(moveFromFingers(one.filter { $0.bar < 2 }, right: true), .stay)
        XCTAssertEqual(moveFromFingers(one.filter { $0.bar >= 2 }, right: true), .open)
        XCTAssertEqual(moveFromNotes(one.filter { $0.bar < 2 }), .stay)
        XCTAssertEqual(moveFromNotes(one.filter { $0.bar >= 2 }), .open)
    }

    // MARK: The answers

    private enum Move: Int { case stay, open, move, pass }
    private struct Note { var bar: Int; var at: Double; var beats: Double; var midi: Int; var white: Int; var finger: Int }
    /// How many white keys stand before this one; a black key counts as the white one below it.
    private func white(_ midi: Int) -> Int { midi / 12 * 7 + [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6][midi % 12] }
    private func notes(_ s: Score, _ hand: Hand) -> [Note] {
        var starts: [Int: Double] = [:], at = 0.0
        for m in s.measures { starts[m.index] = at; at += m.length.doubleValue * 4 }
        return s.notes.filter { $0.hand == hand && $0.isAttack }
            .map { Note(bar: $0.measureIndex, at: (starts[$0.measureIndex] ?? 0) + $0.onset.doubleValue * 4, beats: $0.duration.doubleValue * 4, midi: $0.midi, white: white($0.midi), finger: $0.finger ?? 0) }
            .sorted { ($0.at, $0.midi) < ($1.at, $1.midi) }
    }
    /// A rest, or a note of two beats and more, between these two.
    private func gap(_ a: Note, _ b: Note) -> Bool { b.at > a.at + a.beats + 0.01 || a.beats >= 2 }

    /// The four questions, from the notes alone.
    private func moveFromNotes(_ n: [Note]) -> Move {
        let keys = n.map(\.white), span = (keys.max() ?? 0) - (keys.min() ?? 0) + 1
        if span <= 5 { return .stay }
        if span <= 7 { return .open }
        // Where the hand has to leave the five keys it began on: a gap there, or a jump of more than a hand.
        if zip(n, n.dropFirst()).contains(where: { gap($0, $1) || abs($0.white - $1.white) >= 7 }) { return .move }
        return .pass
    }

    /// What the finger numbers do, from the numbers alone.
    private func moveFromFingers(_ n: [Note], right: Bool) -> Move {
        XCTAssertTrue(n.allSatisfy { (1...5).contains($0.finger) })
        /// Where the thumb would be with the fingers one key apart.
        func thumb(_ x: Note) -> Int { right ? x.white - (x.finger - 1) : x.white + (x.finger - 1) }
        if Set(n.map(thumb)).count == 1 { return .stay }
        for (a, b) in zip(n, n.dropFirst()) where a.midi != b.midi {
            let outward = (b.midi > a.midi) == right
            // Going away from the thumb with a lower finger (or toward it with a higher one): the thumb, or a new place.
            if outward != (b.finger > a.finger) { return gap(a, b) || abs(a.white - b.white) >= 5 ? .move : .pass }
        }
        // One finger for each key and the keys in the fingers' order: one place, opened.
        let fingers = Dictionary(grouping: n, by: \.midi).mapValues { Set($0.map(\.finger)) }
        if fingers.values.allSatisfy({ $0.count == 1 }), Set(fingers.values.flatMap { $0 }).count == fingers.count,
           (n.map(\.white).max() ?? 0) - (n.map(\.white).min() ?? 0) <= 6 { return .open }
        return .move
    }

    func testEveryAnswerFitsTheNotesAndTheFingerNumbersOfTheSong() throws {
        let which = try questions().filter { $0.exercise.options?.contains("Move the whole hand") == true }
        XCTAssertEqual(which.map(\.lesson), Array(repeating: "p2.6", count: 4) + Array(repeating: "p2.8", count: 5))
        var seen: [Int] = []
        for q in which {
            let music = try XCTUnwrap(q.music), answer = try XCTUnwrap(q.exercise.answer.flatMap(Move.init(rawValue:)))
            XCTAssertEqual(q.exercise.options, ["Stay: every key is under a finger", "Open the hand a little", "Move the whole hand", "Pass the thumb under"])
            for size in HandSize.allCases {
                let n = notes(music.excerpt(handSize: size), music.hand), name = "\(music.song.title): \(q.exercise.prompt)"
                XCTAssertEqual(moveFromNotes(n), answer, name)
                XCTAssertEqual(moveFromFingers(n, right: music.hand == .right), answer, name)
            }
            seen.append(answer.rawValue)
        }
        // Not the same order twice, nor the order of the list.
        XCTAssertEqual(seen, [3, 0, 2, 1, 2, 0, 3, 1, 2])
    }

    /// What the sentences say about each line: how many keys, from which to which, which finger takes the key after the move.
    func testTheWordsAreTrueOfTheNotes() throws {
        func music(_ id: String, _ n: Int) throws -> [Note] {
            let all = try questions().filter { $0.lesson == id }
            let m = try XCTUnwrap(all[n - 1].music); return notes(m.excerpt(handSize: .average), m.hand)
        }
        func span(_ n: [Note]) -> Int { (n.map(\.white).max() ?? 0) - (n.map(\.white).min() ?? 0) + 1 }
        func name(_ n: Note) -> String { "\(MIDINote.name(n.midi)) \(n.finger)" }
        let cases: [(String, Int, Int, String, String)] = [   // lesson, question, white keys, first note, last note
            ("p2.6", 1, 8, "D4 1", "D5 5"), ("p2.6", 2, 5, "C4 1", "C4 1"), ("p2.6", 3, 8, "E4 3", "C5 5"), ("p2.6", 4, 6, "G4 1", "G4 1"),
            ("p2.7", 1, 9, "G4 1", "A5 5"),
            ("p2.8", 1, 8, "D5 3", "E4 3"), ("p2.8", 2, 4, "E4 3", "D4 2"), ("p2.8", 3, 8, "D4 1", "A4 3"), ("p2.8", 4, 6, "F4 1", "D5 5"), ("p2.8", 5, 11, "F3 5", "D3 1"),
        ]
        for (id, q, keys, first, last) in cases {
            let n = try music(id, q)
            XCTAssertEqual(span(n), keys, "\(id) \(q)"); XCTAssertEqual(name(n[0]), first, "\(id) \(q)"); XCTAssertEqual(name(n[n.count - 1]), last, "\(id) \(q)")
        }
        XCTAssertTrue(try music("p2.6", 1).map(name).contains("G4 1"))
        XCTAssertTrue(try music("p2.6", 3).map(name).contains("A4 3"))
        XCTAssertEqual(try music("p2.6", 4).prefix(4).map(\.finger), [1, 2, 4, 5])
        // Letters on the Stairs: the last note of bar 2 is long, a rest opens bar 3, and then finger 3 has G.
        let letters = try music("p2.8", 1), last = try XCTUnwrap(letters.last { $0.bar == 0 }), next = try XCTUnwrap(letters.first { $0.bar == 1 })
        XCTAssertEqual(last.beats, 2); XCTAssertGreaterThan(next.at, last.at + last.beats); XCTAssertEqual(name(next), "G4 3")
        XCTAssertEqual(Set(try music("p2.8", 2).map { $0.midi }), [62, 64, 65, 67])
        let hatikvah = try music("p2.8", 3)
        XCTAssertEqual(hatikvah.prefix(4).map(name), ["D4 1", "E4 2", "F4 3", "G4 1"]); XCTAssertTrue(hatikvah.map(name).contains("D5 5"))
        XCTAssertEqual(Set(try music("p2.8", 4).map(\.finger)), [1, 2, 4, 5])
        let left = try music("p2.8", 5)
        XCTAssertEqual(name(try XCTUnwrap(left.last { $0.bar == 0 })), "C4 1"); XCTAssertEqual(name(try XCTUnwrap(left.first { $0.bar == 1 })), "G2 5")
    }

    /// "Count five keys back, and count the last key as one; a black key, then the next white one": the thumb in every run
    /// of these lessons stands there.
    func testCountingBackFindsTheThumb() throws {
        func thumbKey(_ run: [Note]) throws -> Int {
            let keys = run.map(\.midi), back = keys.count - 5
            return [1, 3, 6, 8, 10].contains(keys[back] % 12) ? keys[back + 1] : keys[back]
        }
        func passes(_ run: [Note]) -> [Int] { zip(run, run.dropFirst()).filter { $1.finger == 1 && $0.finger > 1 }.map { $1.midi } }
        func climb(_ n: [Note]) -> [Note] {
            var out = [n[0]]; for x in n.dropFirst() { if x.midi > out[out.count - 1].midi { out.append(x) } else { break } }; return out
        }
        let all = try questions().filter { $0.lesson == "p2.7" }
        var runs = [climb(notes(try drills("p2.7")[0].song.score, .right)), climb(notes(try drills("p2.7")[1].song.score, .right)),
                    climb(notes(try drills("p2.6")[2].song.score, .right))]
        for q in all { if let m = q.music { runs.append(climb(notes(m.excerpt(handSize: .average), m.hand))) } }
        runs.append(climb(notes(try XCTUnwrap(questions().first { $0.lesson == "p2.6" }?.music).excerpt(handSize: .average), .right)))
        XCTAssertEqual(runs.map(\.count), [9, 8, 8, 9, 7, 8])
        XCTAssertEqual(try runs.map(thumbKey), [67, 72, 65, 74, 67, 67])
        for run in runs { XCTAssertEqual(passes(run), [try thumbKey(run)]) }
        // Question 1: finger 4 on C. Question 2: the run D to C, F♯ under finger 3, the thumb on G, finger 4 on C.
        XCTAssertEqual(all[0].exercise.options?[try XCTUnwrap(all[0].exercise.answer)], "Finger \(try XCTUnwrap(runs[3].last { $0.midi < 74 }).finger)")
        XCTAssertEqual(all[1].exercise.options?[try XCTUnwrap(all[1].exercise.answer)], "G")
        XCTAssertEqual(all[1].music?.song.id, "minuet-in-g-complete")
        XCTAssertEqual(runs[4].map(\.finger), [1, 2, 3, 1, 2, 3, 4]); XCTAssertEqual(runs[4].map(\.midi), [62, 64, 66, 67, 69, 71, 72])
        // The left hand to the right: as many keys still to come as the finger that crosses, there and in the eight keys of a scale.
        let left = climb(notes(try drills("p2.7")[2].song.score, .left)), at = try XCTUnwrap(left.firstIndex { $0.finger == 1 })
        XCTAssertEqual(left.count, 9); XCTAssertEqual(left[at].midi % 12, 7); XCTAssertEqual(left.count - at - 1, left[at + 1].finger); XCTAssertEqual(left[at + 1].finger, 4)
    }

    // MARK: The picture of a question

    func testThePictureGivesNothingAwayBeforeTheAnswer() throws {
        let all = try questions()
        XCTAssertEqual(all.filter { $0.music != nil }.count, 11)
        for q in all {
            guard let m = q.music else { XCTAssertEqual(q.lesson, "p2.7"); continue }
            for size in HandSize.allCases {
                let before = m.xml(numbered: false, handSize: size), after = m.xml(numbered: true, handSize: size)
                XCTAssertFalse(before.contains("<fingering>") || m.spoken(numbered: false, handSize: size).contains("finger"))
                let own = m.excerpt(handSize: size).notes, drawn = try ScoreImporter.importXML(Data(after.utf8)).score.notes
                XCTAssertEqual(drawn.map { "\($0.measureIndex) \($0.onset) \($0.midi) \($0.finger ?? 0)" }.sorted(), own.map { "\($0.measureIndex) \($0.onset) \($0.midi) \($0.finger ?? 0)" }.sorted())
                // The numbers are the ones the song's own page shows for these bars.
                if !m.isOriginal {
                    let page = m.song.numberedScore(handSize: size).notes.filter { (m.first...m.last).contains($0.measureIndex) && $0.hand == m.hand }
                    XCTAssertEqual(page.map { [$0.midi, $0.finger ?? 0] }, own.map { [$0.midi, $0.finger ?? 0] })
                    // The bars the words name are the bars that are drawn.
                    let a = m.song.score.measures[m.first].number, b = m.song.score.measures[m.last].number
                    XCTAssertTrue(q.exercise.prompt.contains("bars \(a) and \(b)"), q.exercise.prompt)
                    XCTAssertTrue(q.exercise.prompt.hasPrefix(m.song.title + ", "), q.exercise.prompt)
                }
            }
        }
        let first = try XCTUnwrap(all[1].music)
        XCTAssertEqual(first.spoken(numbered: false, handSize: .average), "Right hand. Bar 1: C4, quarter note; D4, quarter note; E4, quarter note; G4, quarter note. Bar 2: F4, quarter note; D4, quarter note; C4, half note.")
        XCTAssertTrue(first.spoken(numbered: true, handSize: .average).hasPrefix("Right hand. Bar 1: C4 finger 1, quarter note;"))
        XCTAssertTrue(try XCTUnwrap(all[2].music).spoken(numbered: false, handSize: .average).contains("Bar 2: rest; A4, quarter note;"))
    }

    /// The bars to play after a question are the bars it asked about.
    func testTheBarsToPlayAreTheBarsOfTheQuestion() throws {
        let blocks = try lesson("p2.8").blocks
        var asked: LessonBlock?, played = 0
        for b in blocks {
            if b.type == .exercise { asked = b }
            if b.type == .phrase { played += 1; XCTAssertEqual(b.songId, asked?.songId); XCTAssertEqual(b.measures, asked?.measures); XCTAssertEqual(b.hand, asked?.hand) }
        }
        XCTAssertEqual(played, 4)
    }

    /// The wording can be read in docs/technique/MOVING-LESSONS.md: every sentence of the app stands there.
    func testThePageOfTheWordingSaysTheSame() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../docs/technique/MOVING-LESSONS.md").standardized
        let page = try String(contentsOf: file, encoding: .utf8)
        func plain(_ s: String) -> String { s.filter { !"*“”\"’'>".contains($0) }.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        for id in ids {
            let l = try lesson(id), section = plain(try XCTUnwrap(page.components(separatedBy: "\n### ").first { $0.hasPrefix(id) }))
            XCTAssertTrue(section.contains(plain(l.title)) && section.contains(plain(l.summary)), id)
            for t in l.blocks.compactMap(\.text) { XCTAssertTrue(section.contains(plain(t)), "\(id): \(t)") }
            for e in l.blocks.compactMap(\.exercise) {
                XCTAssertTrue(section.contains(plain(e.prompt)) && section.contains(plain(e.explanation ?? "")), e.prompt)
                for o in e.options ?? [] { XCTAssertTrue(section.contains(plain(o)), o) }
            }
            for b in l.blocks { if let n = b.notation { for line in [n.rh, n.lh] where line.contains("/") { XCTAssertTrue(section.contains(plain(line)), n.title) } } }
        }
    }
}
