import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import ScoreImport
@testable import Curriculum

/// What the practice plan's page says and the music it shows (24 December 2026).
final class PlanWordsTests: XCTestCase {
    private static let pack = ContentPack.loadBundled()
    private func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.pack.songs.first { $0.id == id }) }

    private func report(_ result: AttemptResult) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 8, matchedCount: 8, missedCount: 0, extraCount: 0, wrongCount: 0,
                      onTimeCount: 8, excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    private func spec(_ item: SessionPlan.Item) -> AttemptSpec {
        AttemptSpec(songId: item.songId ?? "", firstMeasure: item.step?.firstMeasure ?? 0, lastMeasure: item.step?.lastMeasure ?? 0,
                    hand: item.step?.hand ?? .both, mode: item.step?.mode ?? .wait, tempoPercent: item.step?.tempoPercent ?? 100, helpLevel: "none")
    }

    func testAFirstPlanSaysWhatEachStepIs() throws {
        let goal = try song("first-spark")
        let plan = SessionPlan.make(length: .ten, goal: goal, songs: Self.pack.songs, progress: AppProgress())
        let words = GuidedLesson(plan: plan).steps.map { PlanWords($0, song: goal) }
        XCTAssertEqual(words.map(\.stage), ["Warm up", "Focus", "Check"])
        XCTAssertEqual(words.map(\.heading), ["C major", "Bars 1–4", "The same bars, without help"])
        XCTAssertEqual(words.map(\.line), ["The scale, then C, F and G chords", "Right hand, at your own pace", "Hand guide and note names hidden"])
    }

    func testAReviewNamesItsSongAndTheWholePieceIsSaidInWords() throws {
        let saints = try song("when-the-saints")
        let whole = try XCTUnwrap(saints.steps.first { $0.kind == .wholeFull })
        let item = SessionPlan.Item(kind: .review, songId: saints.id, step: whole, minutes: 2, title: "Review", detail: "", unassisted: true)
        XCTAssertEqual(PlanWords(item, song: saints).heading, saints.title)
        XCTAssertEqual(PlanWords(item, song: saints).line, "The whole piece, both hands, in time at full speed")
        var one = whole
        one.firstMeasure = 4; one.lastMeasure = 4; one.hand = .left; one.tempoPercent = 80
        XCTAssertEqual(PlanWords.passage(one, in: saints.score), "Bar \(saints.score.measures[4].number), left hand")
    }

    func testTheLineUnderTheButtonAndTheMinutesLeft() throws {
        let goal = try song("ode-to-joy")
        for length in SessionPlan.Length.allCases {
            var lesson = GuidedLesson(plan: .make(length: length, goal: goal, songs: Self.pack.songs, progress: AppProgress()))
            XCTAssertEqual(PlanWords.minutesLeft(in: lesson), length.rawValue, "the steps add up to the time chosen")
            let warm = try XCTUnwrap(lesson.next)
            XCTAssertEqual(PlanWords.upNext(warm, in: lesson), "First, a 1-minute warm-up")
            // Not passed yet: the warm-up still counts as done, the focus stays next until it is passed or moved on from.
            lesson.record(warm, report: report(.fail), spec: spec(warm))
            let focus = try XCTUnwrap(lesson.next)
            XCTAssertEqual(PlanWords.upNext(focus, in: lesson), "Step 2: focus on these bars")
            XCTAssertEqual(PlanWords.minutesLeft(in: lesson), length.rawValue - 1)
            lesson.record(focus, report: report(.interrupted), spec: spec(focus))
            XCTAssertEqual(lesson.next, focus, "a run that was not graded changes nothing")
            XCTAssertEqual(PlanWords.minutesLeft(in: lesson), length.rawValue - 1)
            lesson.skip(focus)
            let check = try XCTUnwrap(lesson.next)
            XCTAssertEqual(PlanWords.upNext(check, in: lesson), "Step 3: the check, without help")
            XCTAssertEqual(PlanWords.minutesLeft(in: lesson), check.minutes)
            lesson.record(check, report: report(.pass), spec: spec(check))
            XCTAssertEqual(PlanWords.minutesLeft(in: lesson), 0)
        }
    }

    func testAShortPassageShowsWholeAndALongOneSaysSo() throws {
        let ode = try song("ode-to-joy")
        let two = LearningStep(id: "x", kind: .trouble, title: "", detail: "", firstMeasure: 9, lastMeasure: 10, hand: .both, mode: .rhythm, tempoPercent: 70)
        let short = try XCTUnwrap(PlanMusic(two, in: ode.score, width: 730, height: 256, zooms: 0.9...1.5))
        XCTAssertEqual([short.bars, short.ofBars], [2, 2])
        XCTAssertNil(short.cutLine)
        XCTAssertGreaterThan(short.zoom, 1.1)
        let score = try ScoreImporter.importXML(Data(short.xml.utf8)).score
        XCTAssertEqual(score.measures.map(\.number), [9, 10].map { ode.score.measures[$0].number }, "the bars keep their own numbers")
        XCTAssertEqual(score.notes.count, ode.score.notes.filter { (9...10).contains($0.measureIndex) }.count)

        let whole = try XCTUnwrap(ode.steps.first { $0.kind == .wholeFull })
        let long = try XCTUnwrap(PlanMusic(whole, in: ode.score, width: 730, height: 256, zooms: 0.9...1.5))
        XCTAssertLessThan(long.bars, long.ofBars)
        XCTAssertEqual(long.cutLine, "The first \(long.bars) bars of \(ode.score.measures.count)")
    }

    /// Any step of any song has something to show in the narrowest panel, at a size inside the limits.
    func testEverySongsStepsHaveMusicToShow() throws {
        for song in Self.pack.songs {
            for step in song.steps where step.kind != .listen {
                let music = try XCTUnwrap(PlanMusic(step, in: song.score, width: 330, height: 190, zooms: 0.6...1), "\(song.id) \(step.id)")
                XCTAssertTrue(music.bars >= 1 && music.bars <= music.ofBars && (0.6...1).contains(music.zoom), "\(song.id) \(step.id)")
            }
        }
        let score = try song("ode-to-joy").score
        let wrong = LearningStep(id: "x", kind: .trouble, title: "", detail: "", firstMeasure: 900, lastMeasure: 901, hand: .both, mode: .wait, tempoPercent: 100)
        XCTAssertNil(PlanMusic(wrong, in: score, width: 700, height: 250, zooms: 0.9...1.5))
    }
}
