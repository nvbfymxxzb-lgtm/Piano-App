import XCTest
@testable import PracticeEngine

/// The result card says the headline once (UX plan 5.1).
final class ResultCardTextTests: XCTestCase {
    func testRepeatedHeadlineIsLeftOff() {
        XCTAssertEqual(ResultCardText.line(headline: "Passed, with 1 slip",
                                           message: "Passed, with 1 slip. Move on, or play it once more for no mistakes."),
                       "Move on, or play it once more for no mistakes.")
        XCTAssertEqual(ResultCardText.line(headline: "No mistakes", message: "No mistakes. Move on to the next step."),
                       "Move on to the next step.")
        XCTAssertEqual(ResultCardText.line(headline: "No mistakes", message: "no mistakes.  Play it once more to make sure it was not luck."),
                       "Play it once more to make sure it was not luck.")
    }

    func testOtherAdviceIsKeptWhole() {
        XCTAssertEqual(ResultCardText.line(headline: "Not yet", message: "Not quite. Try again."), "Not quite. Try again.")
        XCTAssertEqual(ResultCardText.line(headline: "Passed, with 2 slips",
                                           message: "Passed twice, with slips. Once more at this speed."),
                       "Passed twice, with slips. Once more at this speed.")
        XCTAssertEqual(ResultCardText.line(headline: "No mistakes", message: "No mistakes at all, well done"),
                       "No mistakes at all, well done")
        XCTAssertEqual(ResultCardText.line(headline: "", message: "Try again."), "Try again.")
    }

    func testOnlyTheHeadlineLeavesNothing() {
        XCTAssertEqual(ResultCardText.line(headline: "No mistakes", message: "No mistakes."), "")
        XCTAssertEqual(ResultCardText.line(headline: "No mistakes", message: ""), "")
    }

    /// Every message the coach gives after a pass, under the headline the screen shows for it.
    func testCoachMessagesAfterAPassDropTheRepeat() {
        for (headline, message) in [
            ("Passed, with 3 slips", "Passed, with 3 slips. Once more, aiming for no mistakes."),
            ("No mistakes", "No mistakes. Play it once more to make sure it was not luck."),
        ] {
            let line = ResultCardText.line(headline: headline, message: message)
            XCTAssertFalse(line.lowercased().hasPrefix(headline.lowercased()), line)
            XCTAssertFalse(line.isEmpty)
        }
    }
}
