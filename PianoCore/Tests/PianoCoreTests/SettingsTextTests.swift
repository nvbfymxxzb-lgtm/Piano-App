import XCTest
@testable import Curriculum
@testable import PracticeEngine

/// Settings shows one sentence under each picker's name; the full explanation is behind its ⓘ (UX plan 6.2).
final class SettingsTextTests: XCTestCase {
    private func check(_ cases: [(short: String, full: String)], _ name: String) {
        for (short, full) in cases {
            XCTAssertTrue(short.hasSuffix("."), "\(name): \(short)")
            // One sentence: no full stop, question or exclamation mark before the end.
            XCTAssertFalse(short.dropLast().contains { ".?!".contains($0) }, "\(name) is more than one sentence: \(short)")
            XCTAssertLessThanOrEqual(short.count, 90, "\(name) is too long for one line: \(short)")
            XCTAssertLessThanOrEqual(short.count, full.count, "\(name): the short text is longer than the full one")
        }
        XCTAssertEqual(Set(cases.map(\.short)).count, cases.count, "\(name): two choices read the same")
    }

    func testEachChoiceHasOneSentence() {
        check(HelpLevel.allCases.map { ($0.shortExplanation, $0.explanation) }, "Help while finding notes")
        check(MusicSize.allCases.map { ($0.shortExplanation, $0.explanation) }, "Music size")
        check(HandGuideLevel.allCases.map { ($0.shortExplanation, $0.explanation) }, "Hand guide")
        check(HandSize.allCases.map { ($0.shortExplanation, $0.explanation) }, "Hand size")
    }
}
