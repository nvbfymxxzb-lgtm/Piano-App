import XCTest
import Foundation
@testable import Curriculum
import MusicModel
import PracticeEngine
import ScoreImport

final class TechniqueLessonTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()
    private let ids = ["p7.1", "p7.2", "p7.3", "p7.4", "p7.5", "p7.6"]

    func testNewUnitAndEarlierPatterns() throws {
        let units = Self.pack.units(in: .pianoTechnique)
        let unit = try XCTUnwrap(units.first { $0.id == "P7" })
        XCTAssertEqual(unit.lessons.map(\.id), ids)
        XCTAssertTrue(units.filter { $0.id == "P5" }.allSatisfy { $0.order < unit.order })
        for l in unit.lessons {
            XCTAssertEqual(l.minutes, l.id == "p7.6" ? 10 : 8)
            XCTAssertEqual(l.reviewState, .draft)
            XCTAssertTrue(l.blocks.first?.text?.contains("not reviewed by a piano teacher") == true)
            XCTAssertTrue(l.sources?.first?.contains("Original music") == true)
            XCTAssertEqual(LessonScoring.requiredTasks(l), l.blocks.indices.filter { l.blocks[$0].type == .phrase })
            XCTAssertEqual(LessonScoring.requiredTasks(l).count, 3)
            XCTAssertTrue(LessonScoring.selfChecks(l).isEmpty)
        }
        for id in ["p5.4", "p5.5"] {
            let old = try XCTUnwrap(Self.pack.lesson(id)).blocks.compactMap(\.inlineSong)
            XCTAssertFalse(old.isEmpty)
            for song in old {
                XCTAssertEqual(song.level, 1)
                XCTAssertEqual(song.intent.touch, .legato)
                XCTAssertEqual(song.intent.dynamics, .even)
            }
        }
    }

    func testAllEighteenExercisesAtTheirWrittenSpeeds() throws {
        let tempos = [[60, 60, 66], [56, 56, 66], [60, 60, 56], [60, 92, 80], [60, 60, 66], [58, 58, 63]]
        let hands: [[HandSelection]] = [[.both, .both, .both], [.both, .both, .both],
                                        [.left, .left, .both], [.right, .right, .left],
                                        [.right, .left, .right], [.right, .left, .right]]
        var songs = Set<String>()
        for (i, id) in ids.enumerated() {
            let blocks = try XCTUnwrap(Self.pack.lesson(id)).blocks.filter { $0.type == .phrase }
            XCTAssertEqual(blocks.count, 3)
            for (j, b) in blocks.enumerated() {
                let song = try XCTUnwrap(b.inlineSong)
                let s = song.score, hand = hands[i][j], waits = i < 3 ? j == 0 : i > 3 && j < 2
                XCTAssertTrue(songs.insert(song.id).inserted)
                XCTAssertEqual(song.level, i == 2 || i == 5 ? 4 : 3)
                XCTAssertEqual(song.intent, i == 4 ? MusicalIntent(touch: .mixed) : .unknown)
                XCTAssertEqual(b.hand, hand)
                XCTAssertEqual(b.phraseMode, waits ? .wait : .rhythm)
                XCTAssertEqual(b.tempoPercent ?? 100, 100)
                XCTAssertEqual(s.baseTempo, tempos[i][j])
                XCTAssertEqual(s.measures.count, i == 3 ? 2 : 4)
                XCTAssertEqual(b.measures, [0, s.measures.count - 1])
                let waltz = i == 1 && j == 2, threeFour = waltz || i == 4 && j < 2
                XCTAssertEqual(b.notation?.keyFifths, waltz ? 1 : 0)
                XCTAssertTrue(s.measures.allSatisfy { $0.length == (threeFour ? Rational(3, 4) : Rational(1)) })
                XCTAssertTrue(s.warnings.isEmpty && s.unscoredMeasures.isEmpty, song.title)
                let t = s.timeline(passage: s.wholePassage)
                XCTAssertEqual(t.attacks.count, t.attacks(for: hand).count)
                XCTAssertFalse(t.attacks.isEmpty)
                for size in HandSize.allCases {
                    let check = FingerNumbersCheck(piece: song, size: size)
                    for row in check.rows(selection: hand) {
                        XCTAssertFalse(row.differs || row.isGap, song.title)
                        XCTAssertEqual(row.music, row.attack.finger, "\(song.title), bar \(row.bar)")
                    }
                }
                let events = play(t, hand: hand)
                if waits {
                    var session = WaitModeSession(timeline: t, hand: hand)
                    for event in events { _ = session.handle(event) }
                    XCTAssertTrue(session.report().isErrorFree, song.title)
                } else {
                    let result = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)
                    XCTAssertTrue(result.isErrorFree && result.allOnTime, song.title)
                }
            }
        }
        XCTAssertEqual(songs.count, 18)
    }

    /// Each pair has its own curve, over exactly its two notes, and no other exercise has one.
    func testTheCurvesCoverThePairs() throws {   // P8's long curves: PhraseLessonTests
        let pairs = [["E4 D4", "F4 E4", "G4 F4", "D4 C4"], ["G3 F3", "F3 E3", "E3 D3", "D3 C3"],
                     ["E4 D4", "F4 E4", "G4 F4", "E4 D4", "C4 E4", "F4 E4", "D4 C4"]]
        for lesson in Self.pack.lessons where !lesson.id.hasPrefix("p8.") {
            for (j, song) in lesson.blocks.compactMap(\.inlineSong).enumerated() {
                let wanted = lesson.id == "p7.5" ? pairs[j] : []
                XCTAssertEqual(curves(song.score.notes), wanted, song.title)
                // As the practice screen draws it, read back from the page's own music.
                for size in HandSize.allCases {
                    let xml = song.notation(chordNames: false, fingering: true, handSize: size)
                    XCTAssertEqual(curves(try ScoreImporter.importXML(Data(xml.utf8)).score.notes), wanted, song.title)
                    XCTAssertEqual(xml.components(separatedBy: "<slur ").count - 1, 2 * wanted.count)
                }
            }
        }
    }

    /// The dots of p7.2 are on the hand each exercise wants short, in bars 1 to 3; no other exercise has one.
    func testTheDotsMarkTheShortNotes() throws {
        for lesson in Self.pack.lessons {
            for (j, song) in lesson.blocks.compactMap(\.inlineSong).enumerated() {
                let short: Hand? = lesson.id == "p7.2" ? [.left, .right, .left][j] : nil
                for n in song.score.notes { XCTAssertEqual(n.staccato == true, n.hand == short && n.measureIndex < 3, song.title) }
            }
        }
    }

    /// Every exercise of the unit, played as its lesson teaches: long notes held, dotted ones short, joined lines joined,
    /// pairs let go early. Whatever the mode and the speed, the app has no advice against it.
    func testNoAdviceAgainstWhatTheLessonsTeach() throws {
        for id in ids {
            for b in try XCTUnwrap(Self.pack.lesson(id)).blocks where b.type == .phrase {
                let song = try XCTUnwrap(b.inlineSong), hand = try XCTUnwrap(b.hand)
                for (tempo, tinyGaps) in [(100, false), (65, false), (100, true)] {
                    let t = song.score.timeline(passage: song.score.wholePassage, tempoPercent: tempo)
                    let struck = t.attacks(for: hand)
                    var events: [PerformanceEvent] = []
                    for a in struck {
                        let share = a.staccato == true ? 0.35 : a.slur == .end ? 0.5 : tinyGaps && a.slur == nil ? 0.9 : 1.02
                        var up = a.timeUs + Int64(Double(a.durationUs) * share)
                        // The same key again: it has to come up first.
                        if let again = struck.first(where: { $0.midi == a.midi && $0.timeUs > a.timeUs }) { up = min(up, again.timeUs - 20_000) }
                        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: a.slur == .end ? 45 : 70, timeUs: a.timeUs))
                        events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, timeUs: up))
                    }
                    events.sort { $0.timeUs < $1.timeUs }
                    for i in events.indices { events[i].seq = Int64(i) }
                    var session = WaitModeSession(timeline: t, hand: hand)
                    for e in events { _ = session.handle(e) }
                    for report in [session.report(), RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)] {
                        let how = "\(id) \(song.title), \(report.mode), \(tempo)%\(tinyGaps ? ", tiny gaps" : "")"
                        XCTAssertEqual(report.result, .pass, how)
                        let technique = TechniqueMetrics.measure(timeline: t, report: report, events: events, intent: song.intent)
                        XCTAssertNil(TechniqueMetrics.cue(for: technique, intent: song.intent, bothHands: hand == .both)?.message, how)
                    }
                }
            }
        }
    }

    /// Played as the lesson asks, each pair joined and its second note let go early, a pass brings no advice against it.
    func testShortSecondNotesAreNotCorrected() throws {
        for b in try XCTUnwrap(Self.pack.lesson("p7.5")).blocks.filter({ $0.type == .phrase }) {
            let song = try XCTUnwrap(b.inlineSong), hand = try XCTUnwrap(b.hand)
            let t = song.score.timeline(passage: song.score.wholePassage)
            // How much of its length each pair's first and second note is held.
            func run(first: Double, second: Double, intent: MusicalIntent? = nil) -> (report: AttemptReport, technique: TechniqueReport) {
                var events: [PerformanceEvent] = []
                for a in t.attacks(for: hand) {
                    let held = Double(a.durationUs) * (a.slur == .end ? second : first)
                    events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
                    events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, timeUs: a.timeUs + Int64(held)))
                }
                events.sort { $0.timeUs < $1.timeUs }
                for i in events.indices { events[i].seq = Int64(i) }
                var session = WaitModeSession(timeline: t, hand: hand)
                if b.phraseMode == .wait { for e in events { _ = session.handle(e) } }
                let report = b.phraseMode == .wait ? session.report() : RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)
                return (report, TechniqueMetrics.measure(timeline: t, report: report, events: events, intent: intent ?? song.intent))
            }
            let right = run(first: 1.02, second: 0.5)
            XCTAssertEqual(right.report.result, .pass, song.title)
            XCTAssertEqual(right.technique.legatoShare, 1, song.title)
            XCTAssertNil(TechniqueMetrics.cue(for: right.technique, intent: song.intent, bothHands: false), song.title)
            XCTAssertEqual(right.technique.heldFullShare, 1, song.title)
            // Without the mark (an imported song's slurs, say) the short ends count as before.
            for intent in [MusicalIntent.unknown, MusicalIntent(touch: .legato)] {
                let before = run(first: 1.02, second: 0.5, intent: intent).technique
                XCTAssertEqual(before.heldFullShare, 0.5, song.title)
                XCTAssertEqual(TechniqueMetrics.cue(for: before, intent: intent, bothHands: false)?.kind, .joinNotes, song.title)
            }
            // A gap inside the pairs is still noticed.
            XCTAssertEqual(run(first: 0.8, second: 0.5).technique.legatoShare, 0, song.title)
        }
    }

    private func curves(_ notes: [ScoreNote]) -> [String] {
        var out: [String] = [], open: [String] = []
        for n in notes.sorted(by: { ($0.measureIndex, $0.onset) < ($1.measureIndex, $1.onset) }) where n.slur != nil {
            open.append(MIDINote.name(n.midi))
            if n.slur == .end { out.append(open.joined(separator: " ")); open = [] }
        }
        return out + (open.isEmpty ? [] : ["open"])
    }

    /// The small hand's 5 3 2 1 plays the same keys as the printed 5 4 2 1, so the app cannot refuse it: no finger is graded.
    func testTheArpeggiosFollowTheLessonOnBrokenChords() throws {
        let songs = try XCTUnwrap(Self.pack.lesson("p7.6")).blocks.compactMap(\.inlineSong)
        XCTAssertEqual(songs.map { $0.score.notes.compactMap(\.finger) },
                       [[1, 2, 3, 1, 2, 3, 5, 3, 2, 1, 3, 2, 1], [5, 4, 2, 1, 4, 2, 1, 2, 4, 1, 2, 4, 5], [1, 2, 3, 1, 2, 3, 5, 3, 2, 1, 3, 2, 1]])
    }

    func testOldAnswersSurviveSavingAndReopeningNewWork() throws {
        let old = try XCTUnwrap(Self.pack.lesson("p6.2"))
        let index = try XCTUnwrap(LessonScoring.requiredTasks(old).first)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let answer = TaskResult(score: 0.5, assisted: true, answeredAt: date)
        var p = AppProgress()
        p.saveLesson(old, results: [index: answer], checklistsDone: [], now: date)
        let before = try XCTUnwrap(p.lessons[old.id])
        for id in ids {
            let lesson = try XCTUnwrap(Self.pack.lesson(id))
            let answers = Dictionary(uniqueKeysWithValues: LessonScoring.requiredTasks(lesson).map { ($0, answer) })
            XCTAssertTrue(p.saveLesson(lesson, results: answers, checklistsDone: [], now: date).outcome.isComplete)
        }
        let restored = try JSONDecoder().decode(AppProgress.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(restored.lessons[old.id], before)
        XCTAssertEqual(restored.lessons[old.id]?.taskResults[String(index)], answer)
        for id in ids { XCTAssertEqual(restored.lessons[id]?.taskResults.count, 3) }
    }
}
