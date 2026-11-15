import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Review T10: a transparent, saved, reversible starting point.
final class T10PlacementTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    func profile(_ ids: String...) -> PlacementProfile { PlacementProfile(canDo: Set(ids)) }
    func rec(_ p: PlacementProfile, started: Set<String> = []) -> PlacementProfile.Recommendation {
        p.recommendation(songs: pack.songs, started: { started.contains($0) })
    }
    func assertExists(_ r: PlacementProfile.Recommendation, file: StaticString = #filePath, line: UInt = #line) {
        switch r.action {
        case .lesson(let id): XCTAssertNotNil(pack.lesson(id), "lesson \(id)", file: file, line: line)
        case .song(let id): XCTAssertNotNil(pack.songs.first { $0.id == id }, "song \(id)", file: file, line: line)
        }
        XCTAssertFalse(r.reason.isEmpty, file: file, line: line)
    }

    func testNoExperienceStartsWithReading() {
        let p = profile()
        XCTAssertEqual(p.startLevel, 1)
        let r = rec(p)
        XCTAssertEqual(r.action, .lesson(PlacementProfile.readingLesson))
        assertExists(r)
    }

    func testGoodReaderWithWeakChordsStartsWithTriads() {
        let p = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "hands.held")
        XCTAssertEqual(p.weakestArea, .chords)
        XCTAssertEqual(p.startLevel, 1, "the weakest area sets the level")
        XCTAssertEqual(rec(p).action, .lesson("p3.1"))
        assertExists(rec(p))
    }

    func testChordPlayerWithWeakReadingStartsWithReading() {
        let p = profile("chords.triads", "chords.inversions", "hands.held", "hands.independent", "rhythm.basic")
        XCTAssertEqual(p.weakestArea, .reading)
        XCTAssertEqual(rec(p).action, .lesson(PlacementProfile.readingLesson))
    }

    func testPedalOnlyDoesNotRaiseTheLevel() {
        // The old placement put this learner at level 4.
        let p = profile("pedal.use")
        XCTAssertEqual(p.startLevel, 1)
        XCTAssertEqual(rec(p).action, rec(profile()).action)
    }

    func testReturningPlayerStartsWithASongAtLevelThree() throws {
        let all = PlacementProfile.statements.map { $0.id }
        let p = PlacementProfile(canDo: Set(all))
        XCTAssertNil(p.weakestArea)
        XCTAssertEqual(p.startLevel, 3, "a self-report never places above level 3")
        guard case .song(let id) = rec(p).action else { return XCTFail("expected a song") }
        XCTAssertEqual(pack.songs.first { $0.id == id }?.level, 3)
        // Once that song is started, the next unstarted one is offered: a stable continuation.
        guard case .song(let next) = rec(p, started: [id]).action else { return XCTFail("expected a song") }
        XCTAssertNotEqual(next, id)
    }

    func testSecondStatementAloneCountsAsTheBasics() {
        XCTAssertEqual(profile("hands.independent").score(.coordination), 1)
        XCTAssertEqual(profile("hands.held", "hands.independent").score(.coordination), 2)
    }

    func testHandIndependenceNoLongerPointsAtThePracticeLesson() {
        // The old question sent "two hands with different rhythms" to p4.4, "How to practise".
        for area in PlacementArea.allCases {
            for score in 0...1 { XCTAssertNotEqual(PlacementProfile.bridgeLesson(for: area, score: score), "p4.4") }
        }
        let p = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "chords.triads", "chords.inversions", "hands.held")
        XCTAssertEqual(rec(p).action, .lesson("p3.4"), "a left hand that moves on its own: broken chords under a tune")
        // Hands together from nothing starts at the piano with an easy song, not a lesson.
        let q = profile("read.landmarks", "read.bothStaves", "rhythm.basic", "rhythm.dotted", "chords.triads", "chords.inversions")
        guard case .song(let id) = rec(q).action else { return XCTFail("expected a song") }
        XCTAssertEqual(pack.songs.first { $0.id == id }?.level, 1)
    }

    func testEasierAndHarderOverride() {
        var p = PlacementProfile(canDo: Set(PlacementProfile.statements.map { $0.id }))
        p.adjustment = -1
        XCTAssertEqual(p.startLevel, 2)
        p.adjustment = 5
        XCTAssertEqual(p.startLevel, 5, "clamped to the library")
        p.adjustment = -9
        XCTAssertEqual(p.startLevel, 1)
    }

    func testSavedProfileSurvivesARestartAndGrantsNoMastery() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(canDo: ["read.landmarks", "chords.triads"], adjustment: 1, savedAt: Date(timeIntervalSince1970: 1_000))
        let back = try ProgressStore.decodeBackup(try ProgressStore.encodeBackup(progress))
        XCTAssertEqual(back.placement, progress.placement)
        XCTAssertTrue(back.skills.isEmpty, "placement never marks skills as learned")
        XCTAssertTrue(back.lessons.isEmpty)
        // Older progress files have no placement and still load.
        let old = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1}"#.utf8))
        XCTAssertNil(old.placement)
        // A damaged placement does not lose the rest.
        let damaged = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"schemaVersion":1,"practiceSeconds":12,"placement":{"canDo":7}}"#.utf8))
        XCTAssertNil(damaged.placement)
        XCTAssertEqual(damaged.practiceSeconds, 12)
    }
}
