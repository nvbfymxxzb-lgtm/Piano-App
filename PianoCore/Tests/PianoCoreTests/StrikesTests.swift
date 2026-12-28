import XCTest
import MusicModel
import PracticeEngine
import Curriculum

/// What presses keys by itself presses a key written in both hands once (`strikes`): played so, every song is without a mistake.
final class StrikesTests: XCTestCase {
    func testEverySongPlayedByItsStrikesHasNoMistake() {
        var shared = 0
        for s in ContentPack.loadBundled().songs {
            let t = s.score.timeline(passage: s.score.wholePassage)
            let notes = t.attacks(for: .both), strikes = notes.strikes
            shared += notes.count - strikes.count
            XCTAssertEqual(Set(strikes.map { [Int($0.timeUs), $0.midi] }), Set(notes.map { [Int($0.timeUs), $0.midi] }), s.id)
            XCTAssertEqual(Set(strikes.map { [Int($0.timeUs), $0.midi] }).count, strikes.count, s.id)
            let events = strikes.enumerated().map { PerformanceEvent(seq: Int64($0.offset), type: .noteOn, pitch: $0.element.midi, velocity: 70, timeUs: $0.element.timeUs) }
            XCTAssertEqual(RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events).mistakeCount, 0, s.id)
            var wait = WaitModeSession(timeline: t, hand: .both)
            for e in events { _ = wait.handle(e) }
            XCTAssertEqual(wait.report().mistakeCount, 0, s.id)
        }
        XCTAssertGreaterThan(shared, 0)
    }
}
