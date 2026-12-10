import XCTest
import PianoCore   // deliberately not @testable: the lesson heading uses only what the iPad app sees

/// The lesson page's heading (UX plan 6.3) reaches `ContentPack.place(of:)` the way the app does.
final class LessonPlacePublicTests: XCTestCase {
    func testTheAppCanReadALessonsPlace() throws {
        let pack = ContentPack.loadBundled()
        let lesson = try XCTUnwrap(pack.lesson("b1.1"))
        let place = try XCTUnwrap(pack.place(of: lesson))
        _ = (place.track, place.track.tabTitle, place.unitTitle, place.number, place.count, place.line)
        XCTAssertEqual(place.line, "Lesson 1 of 3 in Reading and rhythm basics")
    }
}
