import XCTest
import PianoCore

final class RhythmExerciseTests: XCTestCase {
    func testExercisesBuildFromBeatsToSubdivisionsRestsAndTies() {
        let exercises = RhythmExercise.all
        XCTAssertEqual(exercises.map(\.id), ["steady", "eighths", "rests", "ties"])
        let expected: [[Int64]] = [
            [0, 2, 4, 6, 8, 10, 12, 14],
            [0, 2, 3, 4, 6, 8, 9, 10, 12, 13, 14],
            [0, 4, 6, 10, 12, 13],
            [0, 2, 3, 6, 8, 9, 12, 14]
        ]
        for (exercise, eighths) in zip(exercises, expected) {
            let score = exercise.song.score
            XCTAssertEqual(score.measures.count, 2, exercise.id)
            for tempo in [75, 100] {
                let timeline = score.timeline(passage: score.passage(measures: 0, 1), tempoPercent: tempo)
                let attacks = RhythmOnly.timeline(timeline, hand: .right).attacks
                let eighthUs: Int64 = tempo == 75 ? 500_000 : 375_000
                let expectedUs = eighths.map { $0 * eighthUs }
                XCTAssertEqual(attacks.map(\.timeUs), expectedUs, exercise.id)
                var session = RhythmOnlySession(timeline: timeline, hand: .right, tolerances: Tolerances())
                session.keyDown(pitch: 60, velocity: 64, timeUs: -2 * eighthUs)
                for time in expectedUs { session.keyDown(pitch: 71, velocity: 64, timeUs: time) }
                let result = session.finish()
                XCTAssertTrue(result.isErrorFree && result.allOnTime, exercise.id)
            }
        }
    }
}
