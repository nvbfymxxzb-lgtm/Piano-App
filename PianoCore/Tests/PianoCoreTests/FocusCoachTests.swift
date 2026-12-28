import XCTest
import PianoCore

final class FocusCoachTests: XCTestCase {
    private static let songs = ContentPack.loadBundled().songs

    func testCoachingRequiresComparableAttempts() {
        var coach = FocusCoach()
        var spec = AttemptSpec(songId: "a", firstMeasure: 1, lastMeasure: 3, hand: .both,
                               mode: .rhythm, tempoPercent: 80, helpLevel: "little")
        func take(_ result: AttemptResult, assigned: Bool = true, pitch: Bool = false) -> FocusCoach.Action? {
            let report = AttemptReport(mode: spec.mode, evaluations: [], scoredCount: 10, matchedCount: 10,
                missedCount: 0, extraCount: 0, wrongCount: 0, onTimeCount: result == .pass ? 10 : 5,
                excludedCount: 0, assisted: false, result: result, troubleMeasures: [2], meanOnsetErrorUs: nil)
            return coach.record(report, spec: spec, assigned: assigned, repeatedPitch: pitch)
        }
        XCTAssertEqual(take(.fail), .retry)
        XCTAssertEqual(take(.fail), .rhythm)
        XCTAssertEqual(take(.fail), .slower(70))
        XCTAssertEqual(take(.pass, assigned: false), .restore)
        XCTAssertEqual(take(.fail, pitch: true), .pitch)
        XCTAssertNil(take(.interrupted))
        XCTAssertEqual(take(.pass), .proceed)
        spec.hand = .left
        XCTAssertEqual(take(.pass), .proceed)
        XCTAssertEqual(take(.pass), .faster(85))
        spec.mode = .wait
        XCTAssertEqual(take(.pass), .proceed)
        XCTAssertEqual(take(.pass), .lessHelp)
        XCTAssertEqual(take(.fail), .retry)
        XCTAssertEqual(take(.fail), .retry)
        XCTAssertEqual(take(.fail), .isolate(2))
    }

    func testMixedOrderUsesOneStablePhraseForPracticeAndCheck() throws {
        var song = Self.songs[0]
        song.steps = [LearningStep(id: "mix", kind: .mix, title: "Mix", detail: "", firstMeasure: 0,
                                   lastMeasure: 3, hand: .both, mode: .wait, tempoPercent: 100, segments: [0...1, 2...3])]
        let plan = SessionPlan.make(length: .five, goal: song, songs: [song], progress: AppProgress())
        for kind in [SessionPlan.Kind.focus, .check] {
            let step = try XCTUnwrap(plan.items.first { $0.kind == kind }?.step)
            XCTAssertEqual(step.kind, .trouble)
            XCTAssertEqual(step.firstMeasure, 0)
            XCTAssertEqual(step.lastMeasure, 1)
            XCTAssertNotEqual(step.id, "mix")
        }
    }
}
