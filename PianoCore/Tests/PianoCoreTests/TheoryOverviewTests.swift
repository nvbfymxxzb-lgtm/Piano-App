import XCTest
@testable import Curriculum

/// UX plan 7.5: each unit on the Theory page is a card saying "3 lessons · 1 finished", with the next lesson marked.
final class TheoryOverviewTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    func testTheCardLineInPlainWords() {
        XCTAssertEqual(UnitOverview(count: 3, finished: 1).line, "3 lessons · 1 finished")
        XCTAssertEqual(UnitOverview(count: 3, finished: 0).line, "3 lessons · not started")
        XCTAssertEqual(UnitOverview(count: 3, finished: 3).line, "3 lessons · all finished")
        XCTAssertEqual(UnitOverview(count: 1, finished: 0).line, "1 lesson · not started")
        XCTAssertEqual(UnitOverview(count: 1, finished: 1).line, "1 lesson · finished")
        XCTAssertEqual(UnitOverview(count: 0, finished: 0).line, "0 lessons")
    }

    func testTheBarFillsWithFinishedLessonsAndStaysInRange() {
        XCTAssertEqual(UnitOverview(count: 4, finished: 1).fraction, 0.25, accuracy: 1e-9)
        XCTAssertEqual(UnitOverview(count: 0, finished: 0).fraction, 0)
        XCTAssertEqual(UnitOverview(count: 2, finished: 5).finished, 2)
        XCTAssertEqual(UnitOverview(count: 2, finished: -1).finished, 0)
    }

    func testTheOverviewCountsOnlyThisUnitsFinishedLessons() throws {
        let pack = Self.pack
        let unit = try XCTUnwrap(pack.units(in: .pianoTechnique).first)
        let done: Set<String> = [unit.lessons[0].id, "m4.2"]
        let overview = pack.overview(of: unit) { done.contains($0) }
        XCTAssertEqual(overview.count, unit.lessons.count)
        XCTAssertEqual(overview.finished, 1)
    }

    /// "Next" follows the page's order: the first unfinished lesson of the first unit with one, in the chosen track.
    func testNextIsTheFirstUnfinishedLessonInThePagesOrder() throws {
        let pack = Self.pack
        for track in [Track.pianoTechnique, .musicTheory] {
            let ordered = pack.units(in: track).flatMap(\.lessons)
            XCTAssertFalse(ordered.isEmpty)
            XCTAssertEqual(pack.nextLesson(in: track) { _ in false }?.id, ordered[0].id)
            // Finish the first two: the third is next, even if a later one is finished too.
            let done = Set([ordered[0].id, ordered[1].id, ordered.last!.id])
            XCTAssertEqual(pack.nextLesson(in: track) { done.contains($0) }?.id, ordered[2].id)
            // Every lesson finished: nothing is marked.
            XCTAssertNil(pack.nextLesson(in: track) { _ in true })
        }
    }

    func testNextStaysInItsTrack() throws {
        let pack = Self.pack
        let piano = Set(pack.units(in: .pianoTechnique).flatMap(\.lessons).map(\.id))
        let next = try XCTUnwrap(pack.nextLesson(in: .musicTheory) { piano.contains($0) })
        XCTAssertFalse(piano.contains(next.id))
        XCTAssertEqual(pack.place(of: next)?.track, .musicTheory)
    }
}
