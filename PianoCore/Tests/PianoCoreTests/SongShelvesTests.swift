import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Difficulty
@testable import Curriculum

/// UX plan 8.3: the Songs page's shelves. The learner's level, the good next pieces, where a shelf opens, and saying a
/// review once.
final class SongShelvesTests: XCTestCase {
    let pack = ContentPack.loadBundled()
    lazy var songs = ContentPack.ranked(pack.songs)
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func finish(_ song: SongEntry, in progress: inout AppProgress, daysAgo: Double = 3) {
        var p = SongProgress(songId: song.id)
        p.completedSteps = Set(song.steps.map(\.id))
        p.lastPracticed = now.addingTimeInterval(-daysAgo * 86_400)
        progress.songs[song.id] = p
    }

    func start(_ song: SongEntry, steps: Int = 2, in progress: inout AppProgress, daysAgo: Double = 1) {
        var p = SongProgress(songId: song.id)
        p.completedSteps = Set(song.steps.prefix(steps).map(\.id))
        p.lastPracticed = now.addingTimeInterval(-daysAgo * 86_400)
        progress.songs[song.id] = p
    }

    func placed(at level: Int) -> AppProgress {
        var progress = AppProgress()
        progress.placement = PlacementProfile(adjustment: level - 1, savedAt: now)
        XCTAssertEqual(progress.placement?.startLevel, level)
        return progress
    }

    func imported(level: Int) -> SongEntry {
        let from = songs.first { $0.level == level }!
        return SongEntry(id: "imported-\(level)", origin: .imported, level: level, score: from.score)
    }

    func picks(_ progress: AppProgress, songs: [SongEntry]? = nil, excluding: String? = nil) -> [SongEntry] {
        let all = songs ?? self.songs
        return (SongShelves.suggestions(songs: all, progress: progress, excluding: excluding)?.songIds ?? [])
            .map { id in all.first { $0.id == id }! }
    }

    func choose(_ progress: AppProgress) -> (TodayChoice?, TodayLesson?) {
        let choice = TodayChoice.make(songs: songs, progress: progress, lesson: { self.pack.lesson($0) }, now: now)
        return (choice, TodayLesson.make(choice: choice, songs: songs, progress: progress, now: now))
    }

    // MARK: Your level

    func testFirstDayIsLevelOne() {
        XCTAssertEqual(SongShelves.level(songs: songs, progress: AppProgress()), 1)
        XCTAssertEqual(SongShelves.level(songs: [], progress: AppProgress()), 1)
    }

    /// The owner's case (30 December 2026: "my level is not level 6"): four songs of level 3 finished, and the complete
    /// Für Elise begun, many of its steps done and never played whole.
    func testAHardSongBegunIsNotTheLevel() throws {
        var progress = AppProgress()
        for song in songs.filter({ $0.level == 3 }).prefix(4) { finish(song, in: &progress) }
        let hard = try XCTUnwrap(songs.first { $0.id == "fur-elise-complete" })
        XCTAssertEqual(hard.level, 6)
        var p = SongProgress(songId: hard.id)
        p.completedSteps = Set(hard.steps.filter { ![.wholeSlow, .wholeFull, .perform].contains($0.kind) }.map(\.id))
        XCTAssertGreaterThan(p.completedSteps.count, 20)
        progress.songs[hard.id] = p
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 3)
        XCTAssertLessThanOrEqual(SightReading.level(progress: progress, songs: songs), 2)
        XCTAssertFalse(picks(progress).isEmpty)
        XCTAssertFalse(picks(progress).contains { $0.level == 6 }, "\(picks(progress).map(\.id))")
        let next = try XCTUnwrap(songs.first { $0.level == 4 }), plan = HardParts.plan(for: next)
        XCTAssertTrue(HardParts.offerBeforeStarting(next, plan: plan, progress: progress, songs: songs))
    }

    /// Only what passed for the whole song, both hands, with the beat, at 70% or faster.
    func testWhatCountsAsAWholeSong() throws {
        func level(_ song: SongEntry, _ steps: Set<String>, review: Bool = false, in all: [SongEntry]? = nil) -> Int {
            var progress = AppProgress(), p = SongProgress(songId: song.id)
            p.completedSteps = steps
            if review { p.recordFullRun(passed: true, now: now) }
            progress.songs[song.id] = p
            return SongShelves.level(songs: all ?? songs, progress: progress)
        }
        for song in [3, 4, 5, 6].compactMap({ n in songs.first { $0.level == n && $0.phrases.count > 2 } }) {
            for id in ["whole.70", "whole.100", "perform"] { XCTAssertEqual(level(song, [id]), song.level, "\(song.id) \(id)") }
            XCTAssertEqual(level(song, [], review: true), song.level, "a full-speed run without a step")
            for s in song.steps where s.firstMeasure > 0 || s.lastMeasure < song.score.measures.count - 1 {
                // A phrase with both hands and the beat says level 2, whatever the song; one hand or no beat says nothing.
                XCTAssertEqual(level(song, [s.id]), s.hand == .both && s.mode == .rhythm ? 2 : 1, "\(song.id) \(s.id)")
            }
            XCTAssertEqual(level(song, ["listen"]), 1)
        }
        // Where one step plays all of a short song, it counts by its speed; one hand of a song does not.
        let short = try XCTUnwrap(songs.first { s in s.steps.contains { $0.id == "j1" && $0.firstMeasure == 0 && $0.lastMeasure == s.score.measures.count - 1 } })
        let mine = SongEntry(id: "imported-short", origin: .imported, level: 4, score: short.score)
        XCTAssertEqual(level(mine, ["j1"], in: songs + [mine]), 4); XCTAssertEqual(level(mine, ["mix"], in: songs + [mine]), 2)
        var one = short.score
        one.notes = one.notes.filter { $0.hand == .right }
        let right = SongEntry(id: "imported-right", origin: .imported, level: 4, score: one)
        XCTAssertEqual(level(right, Set(right.steps.map(\.id)), in: songs + [right]), 1)
    }

    /// The saved starting point is the least it can be; a harder song played whole says more.
    func testTheSavedStartingPointIsTheLeast() {
        var progress = placed(at: 3)
        start(songs.last!, steps: 8, in: &progress)
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 3)
        finish(songs.first { $0.level == 1 }!, in: &progress)
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 3)
        finish(songs.first { $0.level == 4 }!, in: &progress)
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 4)
    }

    /// Playing more never makes the level lower.
    func testTheLevelNeverGoesDown() {
        var progress = AppProgress(), last = 1
        for song in songs.filter({ [6, 1, 2, 4].contains($0.level) }).shuffledTheSameWay().prefix(24) {
            for step in song.steps {
                var p = progress.songs[song.id] ?? SongProgress(songId: song.id)
                p.completedSteps.insert(step.id); progress.songs[song.id] = p
                let level = SongShelves.level(songs: songs, progress: progress)
                XCTAssertGreaterThanOrEqual(level, last, "\(song.id) \(step.id)")
                last = level
            }
        }
        XCTAssertEqual(last, 6)
    }

    /// Every song of a level finished moves on to the next, but not to the last: that takes a whole song there. The
    /// next pieces go up all the same.
    func testLevelFiveFinishedIsNotLevelSix() {
        for saved in [false, true] {
            var progress = saved ? placed(at: 5) : AppProgress()
            for song in songs where song.level == 5 { finish(song, in: &progress) }
            XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 5)
            let next = picks(progress)
            XCTAssertEqual(next.first { $0.style == .classical }?.level, 6)
            XCTAssertEqual(SongShelves.suggestions(songs: songs, progress: progress)?.line, "New to you, near your level, one of each kind")
        }
    }

    func testListeningToAHardPieceDoesNotRaiseTheLevel() {
        var progress = AppProgress()
        let hard = songs.last!
        XCTAssertEqual(hard.steps.first?.kind, .listen)
        start(hard, steps: 1, in: &progress)
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 1)
    }

    func testEverythingAtALevelFinishedMovesUpOne() {
        for saved in [false, true] {
            var progress = saved ? placed(at: 2) : AppProgress()
            for song in songs where song.level == 2 { finish(song, in: &progress) }
            XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 3)
            XCTAssertEqual(Set(picks(progress).compactMap(\.style)), Set(SongStyle.allCases))
            XCTAssertTrue(picks(progress).allSatisfy { $0.level == 3 })
        }
    }

    func testTopLevelFinishedStaysThereAndSuggestsTheNearestLeft() {
        var progress = AppProgress()
        for song in songs where song.level == 6 { finish(song, in: &progress) }
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 6)
        let next = picks(progress)
        XCTAssertFalse(next.isEmpty)
        for pick in next {
            let kind = songs.filter { $0.style == pick.style && $0.level < 6 }
            XCTAssertEqual(pick.level, kind.map(\.level).max())
        }
        XCTAssertEqual(SongShelves.suggestions(songs: songs, progress: progress)?.line, "New to you, near your level, one of each kind")
    }

    func testEverySongFinishedSuggestsNothing() {
        var progress = AppProgress()
        for song in songs { finish(song, in: &progress) }
        XCTAssertEqual(SongShelves.level(songs: songs, progress: progress), 6)
        XCTAssertNil(SongShelves.suggestions(songs: songs, progress: progress))
        XCTAssertEqual(SongShelves.finished(songs: songs, progress: progress).count, songs.count)
    }

    // MARK: Good next pieces

    func testFirstDayOffersTheLevelOneSongs() throws {
        let first = try XCTUnwrap(SongShelves.suggestions(songs: songs, progress: AppProgress(), excluding: songs[0].id))
        XCTAssertEqual(first.title, "Good first pieces")
        XCTAssertEqual(first.line, "All four at level 1")
        XCTAssertEqual(first.songIds, songs.filter { $0.level == 1 }.map(\.id))
    }

    func testFirstDayWithAHigherStartingPointOffersOneOfEachKindThere() throws {
        let first = try XCTUnwrap(SongShelves.suggestions(songs: songs, progress: placed(at: 3)))
        XCTAssertEqual(first.title, "Good first pieces")
        XCTAssertEqual(first.line, "New to you, at your level, one of each kind")
        XCTAssertTrue(picks(placed(at: 3)).allSatisfy { $0.level == 3 })
    }

    func testNextPiecesAreTheEasiestNewOneOfEachKindAtTheLevel() {
        var progress = placed(at: 2)
        start(songs.first { $0.level == 1 }!, in: &progress)
        let easiest = songs.first { $0.level == 2 && $0.style == .classical }!
        XCTAssertEqual(picks(progress).first?.id, easiest.id)
        XCTAssertEqual(picks(progress).map(\.style), SongShelves.kinds.map(Optional.some))
        // Today's song, and a started one, give way to the next easiest.
        let second = songs.filter { $0.level == 2 && $0.style == .classical }[1]
        XCTAssertEqual(picks(progress, excluding: easiest.id).first?.id, second.id)
        start(easiest, steps: 1, in: &progress)
        XCTAssertEqual(picks(progress).first?.id, second.id)
    }

    func testAKindWithNoSongsAtTheLevelGivesTheNearest() throws {
        // No jazz at level 1 or 5, and no folk above level 3.
        XCTAssertFalse(songs.contains { $0.style == .jazz && [1, 5].contains($0.level) })
        XCTAssertFalse(songs.contains { $0.style == .folk && $0.level > 3 })
        let five = picks(placed(at: 5))
        XCTAssertEqual(five.first { $0.style == .classical }?.level, 5)
        XCTAssertEqual(five.first { $0.style == .jazz }?.level, 4, "levels 4 and 6 are as near; the easier one wins")
        XCTAssertEqual(five.first { $0.style == .folk }?.level, 3)
        XCTAssertEqual(five.first { $0.style == .pop }?.level, 4, "pop and film has levels 2 to 4")
        XCTAssertEqual(SongShelves.suggestions(songs: songs, progress: placed(at: 5))?.line, "New to you, near your level, one of each kind")
    }

    func testImportedSongsAreNeverSuggestedButCountTowardsTheLevel() {
        let mine = imported(level: 4)
        let library = ContentPack.ranked(pack.songs + [mine])
        XCTAssertFalse(picks(placed(at: 4), songs: library).contains { $0.origin == .imported })
        var progress = AppProgress()
        finish(mine, in: &progress)
        XCTAssertEqual(SongShelves.level(songs: library, progress: progress), 4)
        // A library of nothing but imports suggests nothing.
        XCTAssertNil(SongShelves.suggestions(songs: [mine], progress: AppProgress()))
    }

    // MARK: Shelves

    func testEverySongIsOnExactlyOneShelf() {
        let library = ContentPack.ranked(pack.songs + [imported(level: 2), imported(level: 5)])
        let shelves = SongShelves.shelves(songs: library, level: 1)
        XCTAssertEqual(shelves.map(\.title), ["Classical", "Pop & film", "Rock & blues", "Ragtime & jazz", "Folk & hymns", "Your own songs"])
        XCTAssertEqual(shelves.flatMap(\.songs).map(\.id).sorted(), library.map(\.id).sorted())
        for shelf in shelves { XCTAssertEqual(shelf.songs.map(\.level), shelf.songs.map(\.level).sorted()) }
        XCTAssertEqual(SongShelves.shelves(songs: songs, level: 1).count, 5, "no empty Imported shelf")
    }

    func testAShelfOpensAtTheLearnersLevel() {
        for level in 1...6 {
            for shelf in SongShelves.shelves(songs: songs, level: level) {
                let index = shelf.songs.firstIndex { $0.id == shelf.openAt }!
                XCTAssertTrue(shelf.startsLevel(at: index))
                let levels = shelf.songs.map(\.level)
                XCTAssertEqual(levels[index], levels.first { $0 >= level } ?? levels.max())
            }
        }
    }

    // MARK: On the music stand

    func testUnderwayIsTheMostRecentFirstWithoutTodaysOrFinishedSongs() {
        var progress = AppProgress()
        start(songs[0], in: &progress, daysAgo: 5)
        start(songs[1], in: &progress, daysAgo: 1)
        start(songs[2], in: &progress, daysAgo: 2)
        finish(songs[3], in: &progress)
        XCTAssertEqual(SongShelves.underway(songs: songs, progress: progress).map(\.id), [songs[1].id, songs[2].id, songs[0].id])
        XCTAssertEqual(SongShelves.underway(songs: songs, progress: progress, excluding: songs[1].id).map(\.id), [songs[2].id, songs[0].id])
        XCTAssertEqual(SongShelves.finished(songs: songs, progress: progress).map(\.id), [songs[3].id])
    }

    // MARK: With today's lesson

    func markDue(_ song: SongEntry, in progress: inout AppProgress, daysAgo: Double) {
        finish(song, in: &progress, daysAgo: daysAgo)
        progress.songs[song.id]!.recordFullRun(passed: true, now: now.addingTimeInterval(-daysAgo * 86_400))
    }

    func testAReviewTheLessonIncludesIsNotSaidAgain() throws {
        var progress = AppProgress()
        markDue(songs[0], in: &progress, daysAgo: 5)
        start(songs[1], steps: 3, in: &progress)
        var (choice, lesson) = choose(progress)
        XCTAssertEqual(choice?.kind, .review)
        XCTAssertEqual(lesson?.plan.items.first?.songId, songs[0].id)
        XCTAssertEqual(SongShelves.reviews(choice: choice, lesson: lesson), [])
        // Without a lesson the card itself is the review.
        XCTAssertEqual(SongShelves.reviews(choice: choice, lesson: nil), [])
        // A second one due is not in the lesson, so it gets its line.
        markDue(songs[2], in: &progress, daysAgo: 4)
        (choice, lesson) = choose(progress)
        XCTAssertEqual(SongShelves.reviews(choice: choice, lesson: lesson), [songs[2].id])
        // Today's lesson is about the started song; the button carries on with it.
        let carry = try XCTUnwrap(SongShelves.carryOn(choice: choice, lesson: lesson))
        XCTAssertEqual(carry.songId, songs[1].id)
        XCTAssertEqual(carry.step, songs[1].steps[3])
    }

    func testEveryDueReviewIsNamedOrCountedOnTheLineAlsoToday() {
        for count in 0...6 {
            let due = (0..<count).map { "song\($0)" }
            XCTAssertEqual(SongShelves.AlsoToday(due: due, showAll: true).named, due)
            XCTAssertNil(SongShelves.AlsoToday(due: due, showAll: true).more)
            let also = SongShelves.AlsoToday(due: due)
            XCTAssertEqual(also.named, count <= 3 ? due : ["song0", "song1"])
            XCTAssertEqual(also.more, count <= 3 ? nil : "\(count - 2) more reviews")
        }
    }

    func testADueReviewOfTheLessonsOwnSongKeepsItsLine() {
        // Everything finished, one due: the lesson is about that same song and has no review of it.
        var progress = AppProgress()
        for song in songs { finish(song, in: &progress) }
        markDue(songs[4], in: &progress, daysAgo: 5)
        let (choice, lesson) = choose(progress)
        XCTAssertEqual(lesson?.id, songs[4].id)
        XCTAssertEqual(SongShelves.reviews(choice: choice, lesson: lesson), [songs[4].id])
        XCTAssertNil(SongShelves.carryOn(choice: choice, lesson: lesson))
    }

    func testASongHasOneDoorOnThePage() throws {
        var progress = AppProgress()
        start(songs[1], steps: 3, in: &progress)
        let (choice, lesson) = choose(progress), song = songs[1].id
        let carry = try XCTUnwrap(SongShelves.carryOn(choice: choice, lesson: lesson))
        XCTAssertEqual(carry.songId, song)
        // Today's song keeps its button, and so does a song that the music stand does not show.
        XCTAssertEqual(SongShelves.carryOn(choice: choice, lesson: lesson, today: song, stand: [song]), carry)
        XCTAssertEqual(SongShelves.carryOn(choice: choice, lesson: lesson, today: songs[0].id, stand: [songs[2].id]), carry)
        // Another song, with its own play button on the stand: no second one.
        XCTAssertNil(SongShelves.carryOn(choice: choice, lesson: lesson, today: songs[0].id, stand: [songs[2].id, song]))
        // Only this button opens a saved passage.
        var saved = try XCTUnwrap(choice)
        saved.continuation = SessionPlan.Item(kind: .focus, songId: song, step: songs[1].steps[2], minutes: 5, title: "", detail: "", unassisted: false)
        XCTAssertNotNil(SongShelves.carryOn(choice: saved, lesson: lesson, today: songs[0].id, stand: [song])?.continuation)
    }

    func testCarryOnWaitsUntilTheSongIsStarted() {
        var progress = AppProgress()
        var (choice, lesson) = choose(progress)
        XCTAssertNotNil(lesson)
        XCTAssertNil(SongShelves.carryOn(choice: choice, lesson: lesson))
        start(songs[0], steps: 2, in: &progress)
        (choice, lesson) = choose(progress)
        XCTAssertEqual(SongShelves.carryOn(choice: choice, lesson: lesson)?.label, "Just carry on: \(SongShelves.spoken(songs[0].steps[2]))")
        XCTAssertNil(SongShelves.carryOn(choice: choice, lesson: nil))
        // Started by a lesson, which never ticks Listen: the button is there, and Listen is not what comes next.
        progress.songs[songs[0].id]?.completedSteps.remove(songs[0].steps[0].id)
        (choice, lesson) = choose(progress)
        XCTAssertEqual(songs[0].steps[0].kind, .listen)
        XCTAssertEqual(SongShelves.carryOn(choice: choice, lesson: lesson)?.step, songs[0].steps[2])
    }

    func testCarryOnResumesTheSavedPassage() throws {
        var progress = AppProgress()
        let song = songs[0], phrase = song.steps.first { $0.kind == .phrase }!
        start(song, steps: 3, in: &progress)
        let played = AttemptSpec(songId: song.id, firstMeasure: phrase.firstMeasure, lastMeasure: phrase.lastMeasure,
                                 hand: phrase.hand, mode: phrase.mode, tempoPercent: phrase.tempoPercent, helpLevel: "little")
        progress.recordSession(SessionRecord(date: now.addingTimeInterval(-86_400), minutes: 5, goalSongId: song.id, done: [.focus],
                                             reflection: .easy, checkPassed: nil, lastPassage: SessionRecord.passage(played: played),
                                             focusPassed: true))
        let (choice, lesson) = choose(progress)
        XCTAssertEqual(choice?.kind, .continuePractice)
        let carry = try XCTUnwrap(SongShelves.carryOn(choice: choice, lesson: lesson))
        XCTAssertEqual(carry.continuation, choice?.continuation)
        XCTAssertEqual(carry.label, "Just carry on: the same bars, without help")
    }

    func testTheStartHereLessonIsOfferedWhenTheCardHoldsASong() throws {
        var progress = AppProgress()
        progress.placement = PlacementProfile(savedAt: now)
        let (choice, lesson) = choose(progress)
        XCTAssertEqual(choice?.kind, .startHere)
        let start = try XCTUnwrap(SongShelves.startHere(choice: choice, lesson: lesson))
        XCTAssertEqual(start.lessonId, choice?.lessonId)
        XCTAssertEqual(start.title, pack.lesson(start.lessonId)?.title)
        XCTAssertNil(SongShelves.startHere(choice: choice, lesson: nil), "the card itself is the lesson")
    }
}

private extension Array {
    /// Mixed, and the same each time.
    func shuffledTheSameWay() -> [Element] { indices.sorted { ($0 * 37 % 101, $0) < ($1 * 37 % 101, $1) }.map { self[$0] } }
}
