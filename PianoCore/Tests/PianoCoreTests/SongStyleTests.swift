import XCTest
@testable import Curriculum

/// The song list's style filter: every bundled song has a style, and the ones asked for are where a learner looks.
final class SongStyleTests: XCTestCase {
    static let pack = ContentPack.loadBundled()

    func testEveryBundledSongHasAStyle() {
        let songs = Self.pack.songs.filter { $0.origin == .bundled }
        XCTAssertFalse(songs.isEmpty)
        XCTAssertEqual(songs.filter { $0.style == nil }.map(\.id), [])
        XCTAssertFalse(Self.pack.problems.contains { $0.message.contains("style") }, "\(Self.pack.problems)")
    }

    func testEachStyleHasSongs() {
        let counts = Dictionary(grouping: Self.pack.songs.compactMap(\.style), by: { $0 }).mapValues(\.count)
        for style in SongStyle.allCases { XCTAssertGreaterThan(counts[style] ?? 0, 0, style.title) }
    }

    func testRagtimeAndJazzHoldsTheRagsAndTheJazzOriginals() {
        let jazz = Set(Self.pack.songs.filter { $0.style == .jazz }.map(\.id))
        for id in ["the-entertainer", "maple-leaf-rag", "the-easy-winners", "solace", "penny-rag", "count-of-five", "october-steps"] {
            XCTAssertTrue(jazz.contains(id), id)
        }
        XCTAssertEqual(Self.pack.songs.first { $0.id == "ode-to-joy" }?.style, .classical)
        XCTAssertEqual(Self.pack.songs.first { $0.id == "amazing-grace" }?.style, .folk)
        XCTAssertEqual(Self.pack.songs.first { $0.id == "gravel-road" }?.style, .rock)
    }

    func testStyleNamesForTheFilter() {
        XCTAssertEqual(SongStyle.allCases.map(\.title), ["Classical", "Folk & hymns", "Ragtime & jazz", "Pop & film", "Rock & blues"])
    }

    func testALearnersOwnFileHasNoStyle() {
        let score = Self.pack.songs[0].score
        XCTAssertNil(SongEntry(id: "mine", origin: .imported, score: score).style)
    }
}
