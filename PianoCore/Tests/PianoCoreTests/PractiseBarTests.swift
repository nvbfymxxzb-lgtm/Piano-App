import XCTest
@testable import MusicModel
@testable import PracticeEngine

/// Enhancement 1: "Practise bar N" from the result opens the worst bar in Wait for me.
final class PractiseBarTests: XCTestCase {
    private func report(_ mode: PracticeMode, trouble: [Int]) -> AttemptReport {
        AttemptReport(mode: mode, evaluations: [], scoredCount: 8, matchedCount: 6, missedCount: 2, extraCount: 0, wrongCount: 0,
                      onTimeCount: 6, excludedCount: 0, assisted: false, result: .fail, troubleMeasures: trouble, meanOnsetErrorUs: nil)
    }

    func testOffersTheWorstBarOfTheRun() {
        XCTAssertEqual(PractiseBar.target(report(.rhythm, trouble: [3, 1]), loop: 0...7), 3)
        XCTAssertEqual(PractiseBar.target(report(.wait, trouble: [2]), loop: 0...3), 2)
    }

    func testNothingToOfferWithoutATroubleBar() {
        XCTAssertNil(PractiseBar.target(report(.wait, trouble: []), loop: 0...3))
    }

    func testNotOfferedWhenTheRunWasAlreadyThatBarInWaitForMe() {
        XCTAssertNil(PractiseBar.target(report(.wait, trouble: [2]), loop: 2...2))
        XCTAssertEqual(PractiseBar.target(report(.rhythm, trouble: [2]), loop: 2...2), 2, "In time on that bar: Wait for me is still new")
    }

    func testARealWaitRunNamesTheBarWithTheMistake() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4:q A4 B4 C5")
        let t = s.timeline(passage: s.wholePassage)
        var w = WaitModeSession(timeline: t, hand: .right)
        for (i, p) in [60, 62, 64, 65, 67, 70, 69, 71, 72].enumerated() { _ = w.handle(.noteOn(p, at: Int64(i), seq: Int64(i + 1))) }
        XCTAssertEqual(PractiseBar.target(w.report(), loop: 0...1), 1, "the B flat is in the second bar")
    }
}
