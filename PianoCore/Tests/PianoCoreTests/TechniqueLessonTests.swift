import XCTest
import Foundation
@testable import Curriculum
import MusicModel
import PracticeEngine

final class TechniqueLessonTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()
    private let ids = ["p7.1", "p7.2", "p7.3", "p7.4"]

    func testNewUnitAndEarlierPatterns() throws {
        let units = Self.pack.units(in: .pianoTechnique)
        let unit = try XCTUnwrap(units.first { $0.id == "P7" })
        XCTAssertEqual(unit.lessons.map(\.id), ids)
        XCTAssertTrue(units.filter { $0.id == "P5" }.allSatisfy { $0.order < unit.order })
        for l in unit.lessons {
            XCTAssertEqual(l.minutes, 8)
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

    func testAllTwelveExercisesAtTheirWrittenSpeeds() throws {
        let tempos = [[60, 60, 66], [56, 56, 66], [60, 60, 56], [60, 92, 80]]
        let hands: [[HandSelection]] = [[.both, .both, .both], [.both, .both, .both],
                                        [.left, .left, .both], [.right, .right, .left]]
        var songs = Set<String>()
        for (i, id) in ids.enumerated() {
            let blocks = try XCTUnwrap(Self.pack.lesson(id)).blocks.filter { $0.type == .phrase }
            XCTAssertEqual(blocks.count, 3)
            for (j, b) in blocks.enumerated() {
                let song = try XCTUnwrap(b.inlineSong)
                let s = song.score, hand = hands[i][j], waits = i < 3 && j == 0
                XCTAssertTrue(songs.insert(song.id).inserted)
                XCTAssertEqual(song.level, i == 2 ? 4 : 3)
                XCTAssertEqual(song.intent, .unknown)
                XCTAssertEqual(b.hand, hand)
                XCTAssertEqual(b.phraseMode, waits ? .wait : .rhythm)
                XCTAssertEqual(b.tempoPercent ?? 100, 100)
                XCTAssertEqual(s.baseTempo, tempos[i][j])
                XCTAssertEqual(s.measures.count, i == 3 ? 2 : 4)
                XCTAssertEqual(b.measures, [0, s.measures.count - 1])
                let waltz = i == 1 && j == 2
                XCTAssertEqual(b.notation?.keyFifths, waltz ? 1 : 0)
                XCTAssertTrue(s.measures.allSatisfy { $0.length == (waltz ? Rational(3, 4) : Rational(1)) })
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
        XCTAssertEqual(songs.count, 12)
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
