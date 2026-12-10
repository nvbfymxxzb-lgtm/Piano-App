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
        XCTAssertEqual(try place("p2.3").line, "Lesson 4 of 5 in Scales and fingering")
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
