import XCTest
@testable import Curriculum

/// UX plan 6.3: the lesson page's heading says where the lesson sits ("Lesson 2 of 3 in Reading and rhythm basics"),
/// counted as the Theory page lists the lessons.
final class LessonPlaceTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    private func place(_ id: String) throws -> LessonPlace {
        let pack = Self.pack
        return try XCTUnwrap(pack.place(of: try XCTUnwrap(pack.lesson(id), id)), id)
    }

    func testTheHeadingLineNamesTheUnitAndThePlaceInIt() throws {
        let landmarks = try place("b1.1")
        XCTAssertEqual(landmarks.track, .pianoTechnique)
        XCTAssertEqual(landmarks.line, "Lesson 1 of 3 in Reading and rhythm basics")
        XCTAssertEqual(try place("b1.3").line, "Lesson 3 of 3 in Reading and rhythm basics")
        XCTAssertEqual(try place("m4.2").line, "Lesson 2 of 5 in Chords")
        XCTAssertEqual(try place("m4.2").track, .musicTheory)
    }

    /// The count follows the list, not the ids: Seventh chords (m4.4) comes after Chords in a minor key (m4.5).
    func testTheCountFollowsTheTheoryListNotTheIds() throws {
        XCTAssertEqual(try place("m4.5").number, 4)
        XCTAssertEqual(try place("m4.4").number, 5)
        XCTAssertEqual(try place("p2.3").line, "Lesson 4 of 8 in Scales and fingering")
    }

    /// "How to practise" stands first in "Setting up", as on the path. It keeps the id it had in "Touch, balance and pedal".
    func testHowToPractiseComesFirstInSettingUp() throws {
        XCTAssertEqual(try place("p4.4").line, "Lesson 1 of 3 in Setting up")
        XCTAssertEqual(Self.pack.units.first { $0.id == "P1" }?.lessons.map(\.id), ["p4.4", "p1.1", "p1.2"])
        XCTAssertEqual(Self.pack.units.first { $0.id == "P4" }?.lessons.map(\.id), ["p4.1", "p4.2", "p4.3", "p4.5"])
        XCTAssertEqual(try place("p4.1").line, "Lesson 1 of 4 in Touch, balance and pedal")
        XCTAssertEqual(Self.pack.prerequisitesWorthNaming(for: try XCTUnwrap(Self.pack.lesson("p4.4"))), [])
        XCTAssertEqual(Self.pack.lesson("p4.4")?.blocks.map(\.type), [.text, .checklist, .text], "answers are saved by the block's place")
    }

    /// Finished before it moved and before its list had a seventh point: it stays finished, and "Next" goes past it.
    func testALessonFinishedBeforeItMovedStaysFinished() throws {
        let old = #"{"lessons": {"p4.4": {"completed": true, "bestScore": 1, "checklistsDone": [1]}, "p4.1": {"completed": true, "bestScore": 1}}}"#
        var p = try JSONDecoder().decode(AppProgress.self, from: Data(old.utf8))
        let pack = Self.pack, lesson = try XCTUnwrap(pack.lesson("p4.4"))
        func next() -> String? { pack.nextLesson(in: .pianoTechnique) { p.lessons[$0]?.completed == true }?.id }
        XCTAssertEqual(p.lessons["p4.4"]?.completed, true)
        XCTAssertTrue(LessonScoring.evaluate(lesson, results: [:], checklistsDone: p.lessons["p4.4"]?.checklistsDone ?? []).isComplete)
        XCTAssertTrue(p.hasTried(.lesson("p4.4")))
        for id in ["b1.1", "b1.2", "b1.3"] { p.lessons[id] = p.lessons["p4.1"] }
        XCTAssertEqual(next(), "p1.1")
        p.lessons["p4.4"] = nil
        XCTAssertEqual(next(), "p4.4", "not finished: the mark can move to it")
    }

    func testEveryLessonHasAPlaceAndEachUnitCountsOneToItsSize() throws {
        let pack = Self.pack
        XCTAssertFalse(pack.units.isEmpty)
        for unit in pack.units {
            let places = try unit.lessons.map { try XCTUnwrap(pack.place(of: $0), $0.id) }
            XCTAssertEqual(places.map(\.number), Array(1...unit.lessons.count), unit.id)
            XCTAssertTrue(places.allSatisfy { $0.count == unit.lessons.count && $0.track == unit.track && $0.unitTitle == unit.title }, unit.id)
        }
    }

    func testALessonInNoUnitHasNoPlaceAndAOneLessonUnitSaysSo() throws {
        var pack = Self.pack
        var lone = try XCTUnwrap(pack.lesson("b1.1"))
        lone.id = "not-in-any-unit"
        XCTAssertNil(pack.place(of: lone))
        pack.units.append(Unit(id: "X", track: .musicTheory, order: 99, title: "Extra", summary: "", lessons: [lone]))
        XCTAssertEqual(pack.place(of: lone)?.line, "The one lesson in Extra")
    }

    func testTrackNamesMatchTheTheoryPagesSwitch() {
        XCTAssertEqual(Track.pianoTechnique.tabTitle, "At the piano")
        XCTAssertEqual(Track.musicTheory.tabTitle, "Music theory")
    }
}
