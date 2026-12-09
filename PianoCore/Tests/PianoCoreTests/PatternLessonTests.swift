import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

/// Left-hand pattern lessons (P5.4 and P5.5): a lesson's phrase block can carry its own few measures to play.
final class PatternLessonTests: XCTestCase {
    private let pack = ContentPack.loadBundled()

    private func patterns(_ id: String) throws -> [LessonBlock] {
        try XCTUnwrap(pack.lesson(id)).blocks.filter { $0.type == .phrase && $0.notation != nil }
    }

    func testEveryPatternIsPlayableMusic() throws {
        let all = try patterns("p5.4") + patterns("p5.5")
        XCTAssertEqual(all.count, 10)
        var ids: Set<String> = []
        for block in all {
            let song = try XCTUnwrap(block.inlineSong, block.notation?.title ?? "")
            ids.insert(song.id)
            let s = song.score
            XCTAssertTrue(s.warnings.isEmpty, "\(song.title): \(s.warnings)")
            XCTAssertEqual(block.measures, [0, s.measures.count - 1], song.title)
            XCTAssertNotNil(block.phraseMode)
            let left = s.notes.filter { $0.hand == .left }
            XCTAssertFalse(left.isEmpty)
            XCTAssertLessThanOrEqual(left.map(\.midi).max()!, 60, "\(song.title): the left hand stays at or below middle C")
            // Every single left-hand note has a finger; chords get theirs from the chord rule.
            let byOnset = Dictionary(grouping: left) { "\($0.measureIndex)@\($0.onset)" }
            for (_, notes) in byOnset where notes.count == 1 { XCTAssertNotNil(notes[0].finger, "\(song.title) \(notes[0].pitch)") }
            if block.hand == .left { XCTAssertTrue(s.notes.allSatisfy { $0.hand == .left }, "\(song.title): the right hand rests") }
        }
        XCTAssertEqual(ids.count, Set(all.compactMap { $0.notation?.title }).count, "Each pattern has its own id")
    }

    func testPatternsCountAsLessonTasks() throws {
        for id in ["p5.4", "p5.5"] {
            let lesson = try XCTUnwrap(pack.lesson(id))
            let tasks = LessonScoring.requiredTasks(lesson)
            XCTAssertTrue(lesson.blocks.indices.filter { lesson.blocks[$0].notation != nil }.allSatisfy(tasks.contains), id)
        }
    }

    func testBlocksThatPlayASongAreUnchanged() throws {
        let block = try XCTUnwrap(pack.lessons.flatMap(\.blocks).first { $0.type == .phrase && $0.songId != nil })
        XCTAssertNil(block.notation)
        XCTAssertNil(block.inlineSong)
    }

    func testBadNotationIsReported() throws {
        var lesson = try XCTUnwrap(pack.lesson("p5.4"))
        let i = try XCTUnwrap(lesson.blocks.firstIndex { $0.notation != nil })
        lesson.blocks[i].notation?.lh = "C3:q | D3:w"
        var units = pack.units
        let u = try XCTUnwrap(units.firstIndex { $0.lessons.contains { $0.id == "p5.4" } })
        let l = try XCTUnwrap(units[u].lessons.firstIndex { $0.id == "p5.4" })
        units[u].lessons[l] = lesson
        var broken = pack
        broken.units = units
        XCTAssertTrue(broken.validate().contains { $0.message.contains("phrase notation") }, "\(broken.validate())")
    }
}
