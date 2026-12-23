import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Audit finding 13: an update must never lose the learner's progress. Made-up progress throughout, never the owner's.
final class SafeProgressTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_797_984_000)   // 23 December 2026

    /// Something in every part of the file, as the app wrote it on 23 December 2026.
    private func full() -> AppProgress {
        var p = AppProgress()
        var ode = SongProgress(songId: "ode-to-joy")
        ode.completedSteps = ["listen", "p0.rh", "p0.lh"]
        ode.bestFullTempoPercent = 80
        ode.lastPracticed = now
        ode.userRating = 3
        ode.attempts = 9; ode.gradedRuns = 7; ode.passedRuns = 5; ode.errorFreeRuns = 2; ode.interruptedRuns = 2
        ode.legacyRunsWithoutErrorFreeData = 1; ode.retentionChecks = 2; ode.retentionPasses = 1
        let context = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .right, mode: .rhythm, tempoPercent: 80, helpLevel: "full", noteNamesShown: true)
        let run = RunRecord(date: now, context: context, passed: true, errorFree: true, mistakes: 0, phase: .retention, assisted: false)
        ode.recentRuns = [run]
        PhraseRecord.apply(RunRecord(date: now, context: RunContext(firstMeasure: 0, lastMeasure: 3, hand: .left, mode: .rhythm, tempoPercent: 100, helpLevel: "none"),
                                     passed: true, errorFree: true, mistakes: 0, phase: .retention, assisted: false), phrases: [0...3], to: &ode.phraseArchive)
        ode.reviewBox = 2; ode.nextReview = now.addingTimeInterval(86_400); ode.troubleHistory = [[1, 2], []]
        p.songs[ode.songId] = ode
        p.songs["amazing-grace"] = SongProgress(songId: "amazing-grace")
        var lesson = LessonProgress()
        lesson.completed = true; lesson.bestScore = 0.9; lesson.lastOpened = now; lesson.firstViewed = now; lesson.completedAt = now
        lesson.taskResults = ["1": TaskResult(score: 0.9, assisted: true, answeredAt: now)]
        lesson.checklistsDone = [2]; lesson.creditedThrough = now
        p.lessons["p1.1"] = lesson
        p.lessons["m1.1"] = LessonProgress()
        p.record(skills: ["p.legato", "m.triads"], success: true, now: now)
        p.practiceSeconds = 600
        p.practiceLog = PracticeLog()
        p.recordPracticeTime(seconds: 60, gradedRun: true, now: now)
        p.placement = PlacementProfile(canDo: ["read.landmarks"], adjustment: 1, savedAt: now)
        p.recordSession(SessionRecord(date: now, minutes: 10, goalSongId: "ode-to-joy", done: [.focus], reflection: .easy, checkPassed: true,
                                      lastPassage: LearningStep(id: "p0.rh", kind: .phrase, title: "Phrase 1: right hand", detail: "", firstMeasure: 0, lastMeasure: 3,
                                                                hand: .right, mode: .wait, tempoPercent: 100), focusPassed: true))
        p.recordFeedback(GradeFeedback(date: now, songId: "ode-to-joy", traceFile: "x.jsonl", result: .fail, note: "seemed wrong"))
        p.markEasierStepDone(songId: "fur-elise", stepId: "easy.melody")
        p.markSightReadingDone(day: "2026-12-23")
        p.ear.begin(day: "2026-12-23"); p.ear.answer(correct: true)
        p.chordChanges.options.bpm = 75
        p.hardPartsDone["the-entertainer"] = ["chord|L|x#hold"]
        p.markHardPartsOffered(songId: "the-entertainer")
        var sample = AppProgress.TechniqueSample(date: now, songId: "ode-to-joy", report: TechniqueReport(outliers: []))
        sample.timingSpreadMs = 21; sample.velocitySpread = 8; sample.legatoShare = 0.7; sample.handBalance = 5
        p.techniqueHistory = [sample]
        p.settings.calibrationOffsetMs = 42; p.settings.keyTouchNote = "Medium"
        p.settings.handSize = .smaller; p.settings.handGuide = .full; p.settings.helpLevel = .little
        return p
    }

    private static let fixtureURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/progress-2026-12-23.json")

    /// The file is never remade to suit new code: if this fails, the new code would lose real progress. A later format
    /// gets its own file beside this one (written once with WRITE_PROGRESS_FIXTURE=1 when none is there).
    func testAProgressFileFromDecember2026StillOpensWhole() throws {
        if ProcessInfo.processInfo.environment["WRITE_PROGRESS_FIXTURE"] == "1", !FileManager.default.fileExists(atPath: Self.fixtureURL.path) {
            try ProgressStore.encodeBackup(full()).write(to: Self.fixtureURL)
        }
        let data = try Data(contentsOf: Self.fixtureURL)
        let read = try ProgressStore.readBackup(data)
        XCTAssertEqual(read.lost, [])
        XCTAssertEqual(read.progress.songs["ode-to-joy"]?.completedSteps, ["listen", "p0.rh", "p0.lh"])
        XCTAssertEqual(read.progress.settings.calibrationOffsetMs, 42)
        // Every value of the file is still there after the app saves it again; new parts may be added beside them.
        let old = try JSONSerialization.jsonObject(with: data)
        let new = try JSONSerialization.jsonObject(with: ProgressStore.encodeBackup(read.progress))
        check(old, isStillIn: new, at: "")
    }

    private func check(_ old: Any, isStillIn new: Any?, at path: String) {
        if let old = old as? [String: Any] {
            let new = new as? [String: Any]
            for (key, value) in old { check(value, isStillIn: new?[key], at: path + "/" + key) }
        } else if let old = old as? [Any] {
            guard let new = new as? [Any], new.count == old.count else { XCTFail("\(path) lost entries"); return }
            // Sets are written in any order.
            if let a = old as? [String], let b = new as? [String] { XCTAssertEqual(a.sorted(), b.sorted(), path); return }
            for i in old.indices { check(old[i], isStillIn: new[i], at: "\(path)/\(i)") }
        } else {
            XCTAssertEqual(old as? NSObject, new as? NSObject, path)
        }
    }

    /// The saved file with one value replaced by something of the wrong kind.
    private func damaged(_ path: [String], with bad: Any = "damaged") throws -> Data {
        func put(_ node: Any, _ path: ArraySlice<String>) -> Any {
            guard let key = path.first else { return bad }
            if var list = node as? [Any] { list[Int(key)!] = put(list[Int(key)!], path.dropFirst()); return list }
            var map = node as! [String: Any]
            map[key] = put(map[key]!, path.dropFirst())
            return map
        }
        let whole = try JSONSerialization.jsonObject(with: ProgressStore.encodeBackup(full()))
        return try JSONSerialization.data(withJSONObject: put(whole, path[...]))
    }

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("safe-progress-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testOneDamagedEntryLosesOnlyItself() throws {
        let cases: [(path: [String], lost: String, remove: (inout AppProgress) -> Void)] = [
            (["songs", "ode-to-joy", "attempts"], "songs/ode-to-joy", { $0.songs["ode-to-joy"] = nil }),
            (["lessons", "p1.1", "taskResults"], "lessons/p1.1", { $0.lessons["p1.1"] = nil }),
            (["skills", "p.legato"], "skills/p.legato", { $0.skills["p.legato"] = nil }),
            (["songs"], "songs", { $0.songs = [:] }),
            (["settings", "strictChords"], "settings", { $0.settings = AppSettings() }),
            (["practiceSeconds"], "practiceSeconds", { $0.practiceSeconds = 0 }),
            (["techniqueHistory", "0"], "techniqueHistory", { $0.techniqueHistory = [] }),
            (["sessions"], "sessions", { $0.sessions = [] }),
            (["placement"], "placement", { $0.placement = nil }),
            (["ear"], "ear", { $0.ear = EarProgress() }),
        ]
        for c in cases {
            let url = try folder().appendingPathComponent("progress.json")
            let data = try damaged(c.path)
            try data.write(to: url)
            let loaded = ProgressStore.load(from: url, now: now)
            var expected = full()
            c.remove(&expected)
            XCTAssertEqual(loaded.progress, expected, c.lost)
            XCTAssertEqual(loaded.lost, [c.lost])
            XCTAssertFalse(loaded.fromLastGood)
            XCTAssertEqual(try Data(contentsOf: XCTUnwrap(loaded.setAside)), data, "the file is kept as it was")
            XCTAssertNotNil(loaded.message)
        }
    }

    func testAFileThatCannotBeReadAtAllGoesBackToTheLastGoodCopy() throws {
        let url = try folder().appendingPathComponent("progress.json")
        try ProgressStore.save(full(), to: url)
        let good = ProgressStore.load(from: url, now: now)
        XCTAssertEqual(good.progress, full())
        XCTAssertNil(good.message)
        XCTAssertNil(good.setAside)

        try Data("{\"songs\":".utf8).write(to: url)
        let back = ProgressStore.load(from: url, now: now)
        XCTAssertEqual(back.progress, full())
        XCTAssertTrue(back.fromLastGood)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(back.setAside)), Data("{\"songs\":".utf8))
        XCTAssertTrue(try XCTUnwrap(back.message).contains("last good copy"))
    }

    /// A partly damaged file must not replace the last good copy.
    func testTheLastGoodCopyIsOnlyEverAWholeOne() throws {
        let url = try folder().appendingPathComponent("progress.json")
        try ProgressStore.save(full(), to: url)
        _ = ProgressStore.load(from: url, now: now)
        let good = try Data(contentsOf: ProgressStore.lastGoodURL(beside: url))
        try damaged(["songs", "ode-to-joy", "attempts"]).write(to: url)
        _ = ProgressStore.load(from: url, now: now)
        XCTAssertEqual(try Data(contentsOf: ProgressStore.lastGoodURL(beside: url)), good)
    }

    func testABackupSaysWhatInItWasDamaged() throws {
        let read = try ProgressStore.readBackup(damaged(["lessons", "m1.1"]))
        XCTAssertEqual(read.lost, ["lessons/m1.1"])
        XCTAssertEqual(read.progress.songs.count, 2)
    }

    func testWhatWasLostIsSaidInPlainWords() {
        XCTAssertEqual(ProgressStore.lostText(["songs/a"]), "1 song")
        XCTAssertEqual(ProgressStore.lostText(["songs/a", "songs/b", "lessons/c", "ear", "sessions"]), "2 songs, 1 lesson and some practice history")
        XCTAssertEqual(ProgressStore.lostText(["skills", "settings"]), "All skills and the settings")
        XCTAssertEqual(ProgressStore.LoadResult(progress: AppProgress(), setAside: URL(fileURLWithPath: "/x"), lost: ["songs/a"]).message,
                       "1 song in your progress file could not be read. Everything else is here, and a copy of the file was kept.")
        XCTAssertNil(ProgressStore.LoadResult(progress: AppProgress()).message)
    }

    // MARK: The steps lock

    private static let lockURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/steps-lock.txt")

    /// Each song's steps: "id: step=first-last/hand …". Progress keeps only a step's id, so if an id comes to mean other
    /// bars, a tick says the learner passed something they never played.
    private static func currentSteps() -> [String: [String: String]] {
        Dictionary(uniqueKeysWithValues: ContentPack.loadBundled().songs.map { song in
            (song.id, Dictionary(uniqueKeysWithValues: song.steps.map { ($0.id, "\($0.firstMeasure)-\($0.lastMeasure)/\($0.hand.rawValue)") }))
        })
    }

    func testStepsKeepTheirIdsAndBars() throws {
        let now = Self.currentSteps()
        if ProcessInfo.processInfo.environment["UPDATE_STEPS_LOCK"] == "1" {
            let text = now.keys.sorted().map { id in "\(id): " + now[id]!.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ") }
            try (text.joined(separator: "\n") + "\n").write(to: Self.lockURL, atomically: true, encoding: .utf8)
            return
        }
        let lines = try String(contentsOf: Self.lockURL, encoding: .utf8).split(separator: "\n")
        XCTAssertGreaterThan(lines.count, 50)
        for line in lines {
            let parts = line.split(separator: ":", maxSplits: 1)
            let id = String(parts[0])
            guard let steps = now[id] else { XCTFail("\(id): the song is gone, and its saved progress with it. Update the lock on purpose."); continue }
            for entry in parts[1].split(separator: " ") {
                let pair = entry.split(separator: "=", maxSplits: 1).map(String.init)
                XCTAssertEqual(steps[pair[0]], pair[1], "\(id) step \(pair[0]): saved ticks would now mean other bars. Update the lock on purpose.")
            }
        }
    }
}
