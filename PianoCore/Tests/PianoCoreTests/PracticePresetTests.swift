import XCTest
import PianoCore

final class PracticePresetTests: XCTestCase {
    func testTemporaryHelpKeepsGradingAndPreferences() {
        var saved = AppSettings()
        saved.calibrationOffsetMs = 47
        saved.strictChords = false
        saved.showChordNames = false
        for preset in PracticePreset.allCases {
            let settings = preset.applying(to: saved)
            XCTAssertEqual(settings.calibrationOffsetMs, 47)
            XCTAssertFalse(settings.strictChords)
            if preset == .custom { XCTAssertEqual(settings, saved); continue }
            XCTAssertEqual(settings.showChordHints, preset == .teach)
            XCTAssertEqual(settings.showNoteNames, preset == .teach)
            XCTAssertEqual(settings.showChordNames, preset == .teach)
            XCTAssertEqual(settings.handGuide, preset == .teach ? .full : (preset == .guide ? .light : .off))
            XCTAssertEqual(settings.helpLevel, preset == .teach ? .lots : .little)
        }
        XCTAssertFalse(saved.showChordNames)
    }
}
