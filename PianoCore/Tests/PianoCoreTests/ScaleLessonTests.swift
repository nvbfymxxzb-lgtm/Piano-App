import XCTest
import Foundation
@testable import Curriculum
import MusicModel
import PracticeEngine
import TheoryKit

/// Unit P9, "Scales, the next step" (docs/technique/SCALE-LESSONS.md): drafts, checked by the app's own code only.
final class ScaleLessonTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()
    private let ids = ["p9.1", "p9.2", "p9.3", "p9.4", "p9.5"]

    private struct Drill { let lesson: String; let block: LessonBlock; let song: SongEntry; let hand: HandSelection }
    private func drills(_ id: String) throws -> [Drill] {
        try XCTUnwrap(Self.pack.lesson(id)).blocks.filter { $0.type == .phrase }.map { Drill(lesson: id, block: $0, song: try XCTUnwrap($0.inlineSong), hand: try XCTUnwrap($0.hand)) }
    }
    private func texts(_ id: String) throws -> [String] { try XCTUnwrap(Self.pack.lesson(id)).blocks.filter { $0.type == .text }.compactMap(\.text) }
    private func line(_ s: SongEntry, _ h: Hand) -> [ScoreNote] { s.score.notes.filter { $0.hand == h }.sorted { ($0.measureIndex, $0.onset.doubleValue) < ($1.measureIndex, $1.onset.doubleValue) } }

    func testTheUnitComesLastAndNothingElseMoved() throws {
        XCTAssertEqual(Self.pack.validate().map { "\($0)" }, [])
        let units = Self.pack.units(in: .pianoTechnique), unit = try XCTUnwrap(units.first { $0.id == "P9" })
        XCTAssertEqual(unit.lessons.map(\.id), ids)
        XCTAssertEqual(unit.lessons.map(\.minutes), [8, 10, 10, 10, 10])
        XCTAssertTrue(units.filter { $0.id != "P9" }.allSatisfy { $0.order < unit.order })
        XCTAssertEqual(try ids.map { try drills($0).count }, [3, 4, 3, 4, 4])
        for l in unit.lessons {
            XCTAssertEqual(l.reviewState, .draft)
            XCTAssertTrue(l.blocks.first?.text?.contains("not reviewed by a piano teacher") == true)
            XCTAssertEqual(LessonScoring.requiredTasks(l), l.blocks.indices.filter { l.blocks[$0].type == .phrase })
            XCTAssertTrue(LessonScoring.selfChecks(l).isEmpty)
            XCTAssertEqual(l.blocks.filter { $0.text?.contains("Stop right away for pain") == true }.count, 1, l.id)
            for b in l.blocks { if let id = b.songId { XCTAssertNotNil(Self.pack.songs.first { $0.id == id }, id) } }
        }
        // Lesson p2.1 has only new words: answers are saved by place.
        let old = try XCTUnwrap(Self.pack.lesson("p2.1")).blocks
        XCTAssertEqual(old.map(\.type), [.text, .scale, .text, .text, .exercise, .scale, .exercise, .text, .exercise])
        XCTAssertTrue(old[7].text?.hasSuffix("leave it for now and play warm-up 5, C major in opposite directions.") == true)
        XCTAssertEqual(WarmUpRung.all.first { $0.number == 5 }?.title, "C major in opposite directions")
        XCTAssertEqual(WarmUpRung.all.first { $0.number == 11 }?.title, "Two octaves in opposite directions")
    }

    func testEveryExerciseAtItsSpeedPlayedAsWritten() throws {
        let tempos = [[60, 60, 60], [60, 60, 60, 60], [60, 60, 72], [60, 60, 60, 60], [80, 72, 72, 72]]
        let hands: [[HandSelection]] = [[.both, .both, .both], [.right, .right, .left, .left], [.both, .both, .both], [.left, .both, .right, .left], [.right, .left, .right, .left]]
        let inTime = [[false, false, true], [false, true, false, true], [false, false, true], [false, true, false, false], [true, true, true, true]]
        for (i, id) in ids.enumerated() {
            for (j, d) in try drills(id).enumerated() {
                let s = d.song.score, name = "\(id) \(d.song.title)"
                XCTAssertEqual(d.song.level, i < 2 ? 3 : 4, name)
                XCTAssertEqual(d.song.intent, MusicalIntent(touch: .legato, dynamics: .even), name)
                XCTAssertEqual(d.hand, hands[i][j], name)
                XCTAssertEqual(d.block.phraseMode, inTime[i][j] ? .rhythm : .wait, name)
                XCTAssertEqual(s.baseTempo, tempos[i][j], name)
                XCTAssertTrue(s.warnings.isEmpty && s.unscoredMeasures.isEmpty, name)
                XCTAssertTrue(s.measures.allSatisfy { $0.length == Rational(1) }, name)
                XCTAssertEqual(d.block.measures, [0, s.measures.count - 1], name)
                for size in HandSize.allCases {
                    for row in FingerNumbersCheck(piece: d.song, size: size).rows(selection: d.hand) {
                        XCTAssertFalse(row.differs || row.isGap, name)
                        XCTAssertEqual(row.music, row.attack.finger, "\(name), bar \(row.bar)")
                    }
                }
                for speed in [100, 65] {
                    let t = s.timeline(passage: s.wholePassage, tempoPercent: speed), struck = t.attacks(for: d.hand)
                    XCTAssertEqual(struck.count, t.attacks.count, name)
                    var events: [PerformanceEvent] = []
                    for a in struck {
                        var up = a.timeUs + Int64(Double(a.durationUs) * 1.02)
                        if let again = struck.first(where: { $0.midi == a.midi && $0.timeUs > a.timeUs }) { up = min(up, again.timeUs - 20_000) }
                        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
                        events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, timeUs: up))
                    }
                    events.sort { $0.timeUs < $1.timeUs }
                    for n in events.indices { events[n].seq = Int64(n) }
                    var waits = WaitModeSession(timeline: t, hand: d.hand)
                    for e in events { _ = waits.handle(e) }
                    let beat = RhythmEvaluator.evaluate(timeline: t, hand: d.hand, events: events)
                    XCTAssertTrue(waits.report().isErrorFree, name)
                    XCTAssertTrue(beat.isErrorFree && beat.allOnTime, name)
                    // Played joined and even, there is nothing to advise against.
                    for r in [waits.report(), beat] {
                        let m = TechniqueMetrics.measure(timeline: t, report: r, events: events, intent: d.song.intent)
                        XCTAssertNil(TechniqueMetrics.cue(for: m, intent: d.song.intent, bothHands: d.hand == HandSelection.both)?.message, name)
                    }
                }
            }
        }
    }

    /// Every finger is the scale table's; on the key's own note the thumb or the little finger, and in the left hand
    /// finger 4 where the second octave goes on.
    func testTheFingersAreTheScaleTables() throws {
        let keys = [["C", "G", "C"], ["C", "C", "C", "C"], ["C", "G", "C"], ["A", "A", "D", "D"], ["C", "C", "C", "C"]]
        for (i, id) in ids.enumerated() {
            for (j, d) in try drills(id).enumerated() {
                let tonic = try XCTUnwrap(NoteName(keys[i][j])), minor = i == 3, away = i == 0
                let up = Theory.scalePitches(tonic, minor ? .harmonicMinor : .major, from: 60, octaves: 1).map { $0.midi % 12 }
                for h in [Hand.right, .left] {
                    let table = try XCTUnwrap(Theory.scaleFingering(tonic: tonic, type: minor ? .naturalMinor : .major, hand: h))
                    for n in d.song.score.notes where n.hand == h {
                        let name = "\(id) \(d.song.title), \(n.pitch)", degree = try XCTUnwrap(up.firstIndex(of: n.midi % 12), name), f = try XCTUnwrap(n.finger, name)
                        if degree == 0 { XCTAssertTrue([1, 5].contains(f), name) }
                        else if degree == 1, h == .left, !away { XCTAssertEqual(f, 4, name) }
                        else { XCTAssertEqual(f, table[degree], name) }
                    }
                }
            }
        }
    }

    /// What the words say about the notes: where the hands begin, where the third fingers meet, and what a percentage comes to.
    func testTheWordsAreTrueOfTheNotes() throws {
        func first(_ id: String, _ n: Int, _ h: Hand) throws -> (midi: Int, finger: Int) { let f = try XCTUnwrap(line(try drills(id)[n - 1].song, h).first); return (f.midi, f.finger ?? 0) }
        for (id, n, h, midi, finger) in [("p9.1", 1, Hand.right, 60, 1), ("p9.1", 1, .left, 48, 1), ("p9.1", 2, .right, 67, 1), ("p9.1", 2, .left, 55, 1),
                                         ("p9.2", 1, .right, 67, 2), ("p9.2", 2, .right, 60, 1), ("p9.2", 3, .left, 57, 3), ("p9.2", 4, .left, 48, 5),
                                         ("p9.3", 1, .right, 69, 3), ("p9.3", 1, .left, 57, 3), ("p9.3", 2, .right, 67, 1), ("p9.3", 2, .left, 55, 5), ("p9.3", 3, .right, 60, 1), ("p9.3", 3, .left, 48, 5),
                                         ("p9.4", 1, .left, 57, 5), ("p9.4", 2, .right, 69, 1), ("p9.4", 3, .right, 62, 1), ("p9.4", 4, .left, 50, 5),
                                         ("p9.5", 1, .right, 60, 1), ("p9.5", 2, .left, 48, 5), ("p9.5", 3, .right, 60, 1), ("p9.5", 4, .left, 48, 5)] {
            let f = try first(id, n, h)
            XCTAssertEqual(f.midi, midi, "\(id) \(n)"); XCTAssertEqual(f.finger, finger, "\(id) \(n)")
        }
        // Both third fingers together, and on no other keys: E and A in C, B and E in G, C and F in A minor.
        for (id, n, keys) in [("p9.3", 1, Set([4, 9])), ("p9.3", 2, [11, 4]), ("p9.3", 3, [4, 9]), ("p9.4", 2, [0, 5])] {
            let s = try drills(id)[n - 1].song, r = line(s, .right), l = line(s, .left)
            XCTAssertEqual(r.count, l.count)
            let both = zip(r, l).filter { $0.finger == 3 && $1.finger == 3 }
            XCTAssertEqual(Set(both.map { $0.0.midi % 12 }), keys, "\(id) \(n)")
            XCTAssertTrue(both.allSatisfy { $0.midi - $1.midi == 12 })
        }
        // "115% (about 69 beats a minute)": the speeds the learner is told, and the speed control's own steps of five.
        let said = try NSRegularExpression(pattern: #"([0-9]+)% (?:first )?\((?:about )?([0-9]+)"#)
        var count = 0
        for id in ids {
            let all = try drills(id)
            for t in try texts(id) {
                for m in said.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
                    let percent = try XCTUnwrap(Int(t[Range(m.range(at: 1), in: t)!])), bpm = try XCTUnwrap(Double(t[Range(m.range(at: 2), in: t)!]))
                    // Its own number in front ("1. …"), or the exercise it names.
                    let n = try XCTUnwrap(t.range(of: "xercises? [0-9]", options: .regularExpression).flatMap { Int(t[$0].suffix(1)) } ?? Int(t.prefix(1)), t)
                    XCTAssertEqual(Double(all[n - 1].song.score.baseTempo * percent) / 100, bpm, accuracy: 1.5, t)
                    XCTAssertEqual(percent % 5, 0); XCTAssertTrue((40...120).contains(percent)); count += 1
                }
            }
        }
        XCTAssertEqual(count, 6)
    }

    /// The owner reads the lessons in docs/technique/SCALE-LESSONS.md, part 1: every sentence of the app stands there.
    func testThePageTheOwnerReadsSaysTheSame() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../docs/technique/SCALE-LESSONS.md").standardized
        let part = try XCTUnwrap(String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n## 2. ").first)
        func plain(_ s: String) -> String { s.filter { !"*“”\"’'>".contains($0) }.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        for id in ids {
            let l = try XCTUnwrap(Self.pack.lesson(id)), section = plain(try XCTUnwrap(part.components(separatedBy: "\n### ").first { $0.hasPrefix(id) }))
            XCTAssertTrue(section.contains(l.title) && section.contains(plain(l.summary)), id)
            for t in try texts(id).dropFirst() {
                let own = plain(t.components(separatedBy: "Stop right away for pain").first ?? t)
                XCTAssertTrue(own.isEmpty || section.contains(own), "\(id): \(t)")
            }
            for d in try drills(id) {
                XCTAssertTrue(section.contains(plain(d.song.title)), d.song.title)
                // The app says the hand after the name: "Play Nine keys and a rest, right hand".
                XCTAssertFalse(d.song.title.contains(" hand"), d.song.title)
                for h in [d.block.notation?.rh, d.block.notation?.lh] { if let h, h.contains("/") { XCTAssertTrue(section.contains(plain(h)), d.song.title) } }
            }
        }
    }

    /// Results are saved by an exercise's name, so no two in any lesson may share one.
    func testNoTwoExercisesShareAName() throws {
        let own = Self.pack.lessons.flatMap { l in l.blocks.compactMap(\.inlineSong).map { (l.id, $0.id) } }
        for (id, group) in Dictionary(grouping: own, by: \.1) where group.contains(where: { ids.contains($0.0) }) { XCTAssertEqual(group.count, 1, "\(id) \(group.map(\.0))") }
    }

    /// The first scales begin where the warm-ups begin them, and with the same fingers.
    func testTheLessonsAndTheWarmUpsAgree() throws {
        let c = WarmUpKey(NoteName(.c), .major)
        for (number, id, n) in [(5, "p9.1", 1), (12, "p9.3", 3)] as [(WarmUpRung.Number, String, Int)] {
            let warm = try XCTUnwrap(WarmUpRung.all.first { $0.number == number }?.entry(in: c)), own = try drills(id)[n - 1].song
            for h in [Hand.right, .left] { XCTAssertEqual(line(warm, h).map { [$0.midi, $0.finger ?? 0] }, line(own, h).map { [$0.midi, $0.finger ?? 0] }, "\(number)") }
        }
        XCTAssertEqual(try drills("p9.3")[2].song.score.baseTempo, WarmUpRung.all.first { $0.number == 12 }?.bpm)
    }
}
