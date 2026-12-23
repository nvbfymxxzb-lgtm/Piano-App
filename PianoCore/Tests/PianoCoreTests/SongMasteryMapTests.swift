import XCTest
import PianoCore

final class SongMasteryMapTests: XCTestCase {
    private static let library = ContentPack.loadBundled().songs
    private let song = library.first { $0.id == "ode-to-joy" }!
    private var saved = SongProgress(songId: "ode-to-joy")

    private func play(_ bars: ClosedRange<Int> = 0...3, hand: HandSelection = .both, mode: PracticeMode = .rhythm,
                      speed: Int = 100, result: AttemptResult = .pass, errors: Int = 0, names: Bool = false,
                      hint: Bool = false, day: Int = 0) {
        let context = RunContext(firstMeasure: bars.lowerBound, lastMeasure: bars.upperBound, hand: hand, mode: mode,
                                 tempoPercent: speed, helpLevel: "some", noteNamesShown: names)
        let report = AttemptReport(mode: mode, evaluations: [], scoredCount: 10, matchedCount: 10 - errors,
            missedCount: errors, extraCount: 0, wrongCount: 0, onTimeCount: 10 - errors, excludedCount: 0,
            assisted: hint, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
        saved.record(report, context: context, now: Date(timeIntervalSince1970: 1_800_000_000 + Double(day) * 86400),
                     phrases: song.phrases)
    }

    private var map: SongMasteryMap { SongMasteryMap(song: song, progress: saved) }
    private var first: SongMasteryMap.Phrase { map.phrases[0] }

    func testEmptyMapOpensRealLearningStepsAndAdvancesTempo() {
        XCTAssertEqual(map.phrases.map(\.bars), ["Bars 1–4", "Bars 5–8", "Bars 9–12", "Bars 13–16"])
        XCTAssertEqual(first.status, .unplayed)
        XCTAssertEqual(first.step.id, "p0.both.wait")
        play(mode: .wait)
        XCTAssertEqual(first.status, .developing)
        XCTAssertNil(first.record?.bestCleanTempo)
        XCTAssertEqual(first.step.id, "p0.both.60")
        play(speed: 60)
        XCTAssertEqual(first.step.id, "p0.both.80")
        play(speed: 80)
        XCTAssertEqual(first.step.tempoPercent, 100)
        XCTAssertEqual(first.step.mode, .rhythm)
        play()
        XCTAssertEqual(map.mastered, 1)
    }

    func testHandsAndRangesStaySeparate() {
        play(hand: .left)
        play(2...5)
        XCTAssertTrue(map.phrases.allSatisfy { $0.status == .unplayed })
        let left = SongMasteryMap(song: song, progress: saved, hand: .left)
        XCTAssertEqual(left.mastered, 1)
        XCTAssertEqual(left.phrases[0].step.hand, .left)
        XCTAssertEqual(left.phrases[1].step.id, "p1.lh")
        XCTAssertEqual(SongMasteryMap(song: song, progress: saved, hand: .right).mastered, 0)
    }

    func testHintsNamesAndForgivingPassCannotSetIndependentBest() {
        play(speed: 60)
        play(speed: 80, hint: true)
        XCTAssertEqual(first.record?.bestWithHelp, 80)
        play(names: true)
        play(speed: 110, errors: 1)
        XCTAssertEqual(first.record?.bestWithHelp, 100)
        XCTAssertEqual(first.record?.bestCleanTempo, 60)
        XCTAssertEqual(first.status, .developing)
    }

    func testFailedLaterCheckPreservesBestButCallsForARepair() {
        play()
        play(day: 1)
        XCTAssertEqual(first.record?.lastCheckClean, true)
        play(result: .fail, errors: 4, day: 2)
        XCTAssertEqual(first.record?.lastCheckClean, false)
        XCTAssertEqual(first.record?.lastCheckTempo, 100)
        XCTAssertEqual(first.status, .needsWork)
        XCTAssertEqual(first.record?.bestCleanTempo, 100)
        XCTAssertEqual(first.step.tempoPercent, 80)
        play(speed: 80, day: 2)
        XCTAssertEqual(first.status, .developing)
        XCTAssertEqual(first.record?.lastCheckClean, false)
        play(day: 2)
        XCTAssertEqual(first.status, .mastered)
    }

    func testBroadFailureAndUngradedRunsDoNotColourUnrelatedPhrases() {
        play(0...15, result: .fail, errors: 3)
        play(result: .inconclusive)
        play(result: .interrupted)
        XCTAssertTrue(map.phrases.allSatisfy { $0.status == .unplayed })
        play(0...15)
        XCTAssertEqual(map.mastered, 4)
        play(4...7, result: .fail, errors: 2)
        XCTAssertEqual(map.needsWork, 1)
        XCTAssertEqual(map.mastered, 3)
        play(0...15, day: 1)
        XCTAssertEqual(map.mastered, 4)
        XCTAssertNil(first.record?.lastCheckClean)
    }

    func testOlderProgressHasNoInventedTempo() throws {
        let old = #"{"songId":"ode-to-joy","completedSteps":["p0.both.80","p1.rh","listen"]}"#
        saved = try JSONDecoder().decode(SongProgress.self, from: Data(old.utf8))
        XCTAssertEqual(first.status, .developing)
        XCTAssertNil(first.record)
        XCTAssertEqual(map.phrases[1].status, .unplayed)
        play(speed: 80)
        let data = try JSONEncoder().encode(saved)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var runs = try XCTUnwrap(json["recentRuns"] as? [[String: Any]])
        runs[0]["assisted"] = nil
        json["recentRuns"] = runs
        saved = try JSONDecoder().decode(SongProgress.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(first.record?.bestCleanTempo, 80)
    }

    func testFactsSurviveRollingHistoryAndReload() throws {
        play()
        play(day: 1)
        play(4...7, speed: 80, names: true)
        play(8...11, result: .fail)
        for _ in 0...SongProgress.historyLength { play(12...15, mode: .wait) }
        saved = try JSONDecoder().decode(SongProgress.self, from: JSONEncoder().encode(saved))
        XCTAssertEqual(saved.recentRuns.count, SongProgress.historyLength)
        XCTAssertEqual(map.phrases.map(\.status), [.mastered, .developing, .needsWork, .developing])
        XCTAssertEqual(first.record?.lastCheckClean, true)
        XCTAssertEqual(map.phrases[1].record?.bestWithHelp, 80)
        play(result: .fail)
        XCTAssertEqual(first.status, .needsWork)
    }

    func testEveryOfferedStepContainsPlayableNotesForItsHand() {
        for song in Self.library {
            let progress = SongProgress(songId: song.id)
            for hand in SongMasteryMap(song: song, progress: progress).hands {
                let map = SongMasteryMap(song: song, progress: progress, hand: hand)
                for phrase in map.phrases {
                    let range = song.phrases[phrase.id]
                    XCTAssertEqual(phrase.step.firstMeasure...phrase.step.lastMeasure, range)
                    XCTAssertEqual(phrase.step.hand, hand)
                    XCTAssertTrue(song.score.notes.contains {
                        $0.isAttack && range.contains($0.measureIndex) && (hand == .both || $0.hand.rawValue == hand.rawValue)
                    }, song.id)
                }
            }
        }
    }
}
