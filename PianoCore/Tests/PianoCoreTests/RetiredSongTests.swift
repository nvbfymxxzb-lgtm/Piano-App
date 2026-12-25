import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The eight-bar "Rhapsody in Blue (love theme)" gave way to the highlights in December 2026, two versions under new ids,
/// so that old ticks never land on other notes. A saved file that names the old song must open whole, leave no empty card, and
/// keep the time already practised. Made-up progress, never the owner's.
final class RetiredSongTests: XCTestCase {
    private static let old = "gershwin-rhapsody-love-theme"
    private static let new = ["gershwin-rhapsody-highlights-easier", "gershwin-rhapsody-highlights-fuller"]
    private let pack = ContentPack.loadBundled()
    private let now = Date(timeIntervalSince1970: 1_797_984_000)   // 23 December 2026
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    /// The old song everywhere a song can be named: played, due for review, the last plan's goal, a flagged grade, touch
    /// history, hard parts and easier steps.
    private func saved(alsoOde: Bool) -> AppProgress {
        var p = AppProgress()
        let yesterday = now.addingTimeInterval(-86_400), lastWeek = now.addingTimeInterval(-5 * 86_400)
        var ids = [Self.old]
        if alsoOde { ids.append("ode-to-joy") }
        for id in ids {
            var s = SongProgress(songId: id)
            s.completedSteps = ["listen", "p0.rh", "p0.lh", "p0.both"]
            s.bestFullTempoPercent = 100
            s.lastPracticed = id == Self.old ? yesterday : lastWeek
            s.attempts = 6; s.gradedRuns = 6; s.passedRuns = 5; s.errorFreeRuns = 3; s.retentionChecks = 1; s.retentionPasses = 1
            let phrase = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .right, mode: .rhythm, tempoPercent: 100, helpLevel: "none")
            s.recentRuns = [RunRecord(date: lastWeek, context: phrase, passed: true, errorFree: true, mistakes: 0, phase: .acquisition, assisted: false),
                            RunRecord(date: s.lastPracticed!, context: phrase, passed: true, errorFree: true, mistakes: 0, phase: .retention, assisted: false)]
            s.reviewBox = 1
            s.nextReview = id == Self.old ? yesterday : now.addingTimeInterval(-60)
            p.songs[id] = s
            var touch = AppProgress.TechniqueSample(date: lastWeek, songId: id, report: TechniqueReport(outliers: []))
            touch.timingSpreadMs = 20
            p.techniqueHistory.append(touch)
        }
        p.recordPracticeTime(seconds: 900, gradedRun: true, now: yesterday)
        p.practiceSeconds = 900
        p.recordSession(SessionRecord(date: yesterday, minutes: 10, goalSongId: Self.old, done: [.review, .focus, .check], reflection: .hard, checkPassed: false,
                                      lastPassage: LearningStep(id: "p1.rh", kind: .phrase, title: "Phrase 2: right hand", detail: "", firstMeasure: 4, lastMeasure: 7,
                                                                hand: .right, mode: .rhythm, tempoPercent: 80), focusPassed: false))
        p.recordFeedback(GradeFeedback(date: yesterday, songId: Self.old, traceFile: "\(Self.old)__x.jsonl", result: .fail, note: ""))
        p.hardPartsDone[Self.old] = ["chord|L|C3 G2#hold"]
        p.markHardPartsOffered(songId: Self.old)
        p.markEasierStepDone(songId: Self.old, stepId: "easy.melody")
        return p
    }

    /// Saved to a file and opened again, as the app does at launch.
    private func opened(_ progress: AppProgress) throws -> AppProgress {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("retired-song-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("progress.json")
        try ProgressStore.save(progress, to: url)
        XCTAssertEqual(try ProgressStore.readBackup(Data(contentsOf: url)).lost, [])
        return ProgressStore.load(from: url).progress
    }

    func testTheOldSongIsGoneAndTheNewOnesStartFresh() throws {
        XCTAssertNil(pack.songs.first { $0.id == Self.old })
        let p = try opened(saved(alsoOde: false))
        for id in Self.new {
            let song = try XCTUnwrap(pack.songs.first { $0.id == id })
            XCTAssertFalse(SongShelves.isStarted(song, p), "old ticks must not land on the new song's notes")
            XCTAssertFalse(HardParts.plan(for: song).parts.contains { HardParts.isDone($0, done: p.hardPartsDone[id] ?? []) })
        }
    }

    func testNoCardNamesTheOldSongOrIsEmpty() throws {
        for alsoOde in [false, true] {
            let p = try opened(saved(alsoOde: alsoOde))
            XCTAssertEqual(p.songsDueForReview(now: now).first, Self.old, "the old song is the first review due")
            let known = Set(pack.songs.map(\.id))

            // Today: never the retired review or the retired plan, and always something to do.
            let choice = try XCTUnwrap(TodayChoice.make(songs: pack.songs, progress: p, lesson: pack.lesson, now: now))
            let named = [choice.songId, choice.planGoalSongId, choice.piece?.songId].compactMap { $0 } + choice.alsoDue
            XCTAssertFalse(named.isEmpty)
            XCTAssertTrue(named.allSatisfy(known.contains), "\(named)")
            XCTAssertEqual(choice.kind, alsoOde ? .review : .nextStep)
            if alsoOde { XCTAssertEqual(choice.songId, "ode-to-joy") }
            let lesson = try XCTUnwrap(TodayLesson.make(choice: choice, songs: pack.songs, progress: p, now: now))
            XCTAssertTrue(lesson.plan.items.compactMap(\.songId).allSatisfy(known.contains))
            XCTAssertTrue(SongShelves.reviews(choice: choice, lesson: lesson).allSatisfy(known.contains))

            // The practice plan, for any goal and with none.
            XCTAssertNil(SessionPlan.continuation(songs: pack.songs, progress: p))
            for goal in [nil] + pack.songs.filter({ Self.new.contains($0.id) }).map(Optional.some) {
                for length in [SessionPlan.Length.five, .ten, .twenty] {
                    let plan = SessionPlan.make(length: length, goal: goal, songs: pack.songs, progress: p, now: now)
                    XCTAssertTrue(plan.items.compactMap(\.songId).allSatisfy(known.contains))
                    XCTAssertTrue(plan.items.allSatisfy { !$0.title.isEmpty })
                }
            }

            // Recent pieces, finished pieces, suggestions, and the rows with steps and best results.
            let shelves = SongShelves.underway(songs: pack.songs, progress: p) + SongShelves.finished(songs: pack.songs, progress: p)
            XCTAssertEqual(shelves.map(\.id), alsoOde ? ["ode-to-joy"] : [])
            XCTAssertFalse(try XCTUnwrap(SongShelves.suggestions(songs: pack.songs, progress: p)).songIds.contains(Self.old))
            XCTAssertEqual(ProgressCharts.songSteps(songs: pack.songs, progress: p).map(\.id), alsoOde ? ["ode-to-joy"] : [])
            let practice = ProgressCharts.practiceCalendar(p, calendar: calendar, now: now)
            let coach = ProgressCoach(songs: pack.songs, progress: p, practice: practice,
                                      tiles: ProgressCharts.tiles(practice, calendar: calendar, now: now), now: now)
            XCTAssertFalse(String(describing: coach).contains(Self.old))
            XCTAssertFalse(String(describing: coach).contains("love theme"))
        }
    }

    func testTheTimeAlreadyPractisedStays() throws {
        let p = try opened(saved(alsoOde: false))
        XCTAssertEqual(p.practiceSeconds, 900)
        let practice = ProgressCharts.practiceCalendar(p, calendar: calendar, now: now)
        XCTAssertEqual(practice.days.compactMap(\.seconds).reduce(0, +), 900)
        XCTAssertEqual(practice.days.filter(\.practised).count, 2, "yesterday and five days ago")
        XCTAssertEqual(p.songs[Self.old]?.bestFullTempoPercent, 100, "the old results are kept, though nothing shows them")
        XCTAssertEqual(p.totalErrorFreeRuns, 3)
    }
}
