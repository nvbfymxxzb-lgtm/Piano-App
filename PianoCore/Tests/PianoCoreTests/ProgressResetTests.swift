import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Settings → "Reset all progress" (audit finding 10, 16 December 2026): the settings stay, and the dialog says exactly
/// what is cleared.
final class ProgressResetTests: XCTestCase {
    /// Progress with something in every field.
    private func full() -> AppProgress {
        var p = AppProgress()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var song = SongProgress(songId: "ode-to-joy")
        song.completedSteps = ["listen", "p0.rh"]
        song.recordFullRun(passed: true, now: now)
        p.songs[song.songId] = song
        p.lessons["p1.1"] = LessonProgress()
        p.record(skills: ["p.legato"], success: true, now: now)
        p.practiceSeconds = 600
        p.recordPracticeTime(seconds: 60, gradedRun: true, now: now)
        p.placement = PlacementProfile()
        p.recordSession(SessionRecord(date: now, minutes: 10, goalSongId: "ode-to-joy", done: [.focus], reflection: .easy, checkPassed: nil))
        p.recordFeedback(GradeFeedback(date: now, songId: "ode-to-joy", traceFile: "x.jsonl", result: .fail, note: "seemed wrong"))
        p.markEasierStepDone(songId: "fur-elise", stepId: "easy.melody")
        p.markSightReadingDone(day: "2027-01-15"); p.reading.step = 3
        p.ear.begin(day: "2027-01-15")
        p.ear.answer(correct: true)
        p.chordChanges.options.bpm = 75
        let beat = RhythmExercise.all[0].song.score
        let taps = beat.timeline(passage: beat.passage(measures: 0, 1), tempoPercent: 100)
        var tapping = RhythmOnlySession(timeline: taps, hand: .right, tolerances: Tolerances())
        tapping.keyDown(pitch: 60, velocity: 64, timeUs: 0)
        p.rhythm.record("steady", bpm: 80, report: tapping.finish())
        p.hardPartsDone["the-entertainer"] = ["chord|L|x#hold"]
        p.markHardPartsOffered(songId: "the-entertainer")
        p.techniqueHistory = [AppProgress.TechniqueSample(date: now, songId: "ode-to-joy", report: TechniqueReport(outliers: []))]
        p.byHeart["ode-to-joy"] = ByHeartProgress()
        p.teachMe["ode-to-joy"] = TeachProgress()
        p.lead["ode-to-joy"] = LeadProgress()
        p.touch["touch.joined"] = TouchProgress(times: 1, day: "2026-12-28")
        p.wholeLesson.day = "2026-12-28"; p.wholeLesson.open(WarmUpRung.all[3])
        XCTAssertNotNil(p.finishChordSong("typed", sheet: .example, way: .held, now: now))
        p.chordSongs["half"] = ChordSong(sheet: ChordSheet(name: "Half made"), now: now)
        p.keep([KeptSpot(NotedSpot(date: now, app: "test", words: "made up"))])
        // Settings away from their defaults, the timing correction among them.
        p.settings.calibrationOffsetMs = 42
        p.settings.handSize = .smaller
        p.settings.handGuide = .full
        p.settings.helpLevel = .little
        return p
    }

    func testResetKeepsTheSettingsAndClearsEverythingElse() {
        var p = full()
        let settings = p.settings, typed = p.chordSongs, noted = p.notedSpots
        XCTAssertEqual(typed.count, 2)
        XCTAssertNotEqual(settings, AppSettings())
        XCTAssertFalse(p.rhythm.isEmpty)
        p.resetKeepingSettings()
        var expected = AppProgress()
        expected.settings = settings
        // Songs typed in by hand stay, without their ticks.
        expected.chordSongs = typed
        expected.notedSpots = noted
        XCTAssertEqual(noted.count, 1)
        XCTAssertEqual(p, expected)
        XCTAssertEqual(p.settings.calibrationOffsetMs, 42)
    }

    /// Every kind of progress `AppProgress` keeps is named in the dialog, so a new one cannot be cleared unsaid.
    func testTheDialogNamesEverythingThatIsCleared() {
        let named: [String: String] = [
            "songs": "every song's steps, runs and reviews", "lessons": "lesson answers", "skills": "skills",
            "practiceSeconds": "the practice log", "practiceLog": "the practice log", "techniqueHistory": "technique history",
            "placement": "your starting point", "sessions": "practice plans", "gradeFeedback": "the grades you flagged",
            "easierStepsDone": "easier-version ticks", "sightReadingDays": "sight-reading days", "reading": "sight-reading days", "hardPartsDone": "hard-parts",
            "hardPartsOffered": "hard-parts", "ear": "ear training", "chordChanges": "chord changes",
            "rhythm": "rhythm practice results", "byHeart": "what you know by heart", "teachMe": "your place in Teach me", "lead": "your place in Teach me and in the lessons",
            "touch": "touch lessons finished", "wholeLesson": "warm-ups and your place in today's lesson",
        ]
        let kept: Set<String> = ["schemaVersion", "settings", "chordSongs", "notedSpots"]
        for child in Mirror(reflecting: full()).children {
            guard let label = child.label, !kept.contains(label) else { continue }
            guard let words = named[label] else { XCTFail("\(label) is cleared by Reset but not named in ProgressResetText"); continue }
            XCTAssertTrue(ProgressResetText.message.contains(words), "\(label): \(words)")
        }
        XCTAssertTrue(ProgressResetText.message.contains("Your settings stay, the timing correction among them"))
        XCTAssertTrue(ProgressResetText.message.contains("so do songs you made from their chords, the things you noted, imported songs and saved recordings"))
    }
}

/// An imported song keeps the name it took from its file after the app restarts (audit finding 8, 16 December 2026).
final class ImportedSongNameTests: XCTestCase {
    private let untitled = """
        <?xml version="1.0" encoding="UTF-8"?>
        <score-partwise version="3.1"><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>
        <part id="P1"><measure number="1"><attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time>
        <clef><sign>G</sign><line>2</line></clef></attributes>
        <note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration><type>whole</type></note></measure></part></score-partwise>
        """

    private func store() -> (ImportedSongStore, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("imported-names-\(UUID().uuidString)")
        return (ImportedSongStore(folder: folder), folder)
    }

    func testAnUntitledScoreKeepsItsFilesNameAfterARestart() throws {
        let (store, folder) = store()
        defer { try? FileManager.default.removeItem(at: folder) }
        let added = try store.add(data: Data(untitled.utf8), filename: "My Own Piece.musicxml")
        XCTAssertEqual(added.title, "My Own Piece")
        let again = try XCTUnwrap(store.loadAll().first)
        XCTAssertEqual(again.id, added.id)
        XCTAssertEqual(again.title, "My Own Piece")
        XCTAssertEqual(again.about, "Imported from My Own Piece.musicxml.")
    }

    func testTwoUntitledImportsKeepTheirOwnNames() throws {
        let (store, folder) = store()
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try store.add(data: Data(untitled.utf8), filename: "First.xml")
        _ = try store.add(data: Data(untitled.utf8), filename: "Second.musicxml")
        XCTAssertEqual(Set(store.loadAll().map(\.title)), ["First", "Second"])
    }

    func testAnImportSavedBeforeTheNameWasKeptStillLoads() throws {
        let (store, folder) = store()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(untitled.utf8).write(to: folder.appendingPathComponent("import-old00001.musicxml"))
        let old = try XCTUnwrap(store.loadAll().first)
        XCTAssertEqual(old.title, "Imported song")
        XCTAssertEqual(old.about, "Imported score.")
    }

    func testDeletingRemovesTheNameToo() throws {
        let (store, folder) = store()
        defer { try? FileManager.default.removeItem(at: folder) }
        let added = try store.add(data: Data(untitled.utf8), filename: "Gone.musicxml")
        store.delete(id: added.id)
        XCTAssertTrue(store.loadAll().isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
    }

    func testAScoresOwnTitleStillWins() throws {
        let (store, folder) = store()
        defer { try? FileManager.default.removeItem(at: folder) }
        let titled = untitled.replacingOccurrences(of: "<part-list>", with: "<work><work-title>Evening Song</work-title></work><part-list>")
        _ = try store.add(data: Data(titled.utf8), filename: "file-name.musicxml")
        XCTAssertEqual(store.loadAll().first?.title, "Evening Song")
    }
}
