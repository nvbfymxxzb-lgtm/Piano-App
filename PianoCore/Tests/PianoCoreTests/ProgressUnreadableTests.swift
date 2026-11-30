import XCTest
import Foundation
@testable import PracticeEngine
@testable import Curriculum

final class ProgressUnreadableTests: XCTestCase {
    func testAnUnreadableFileIsKeptUnderANewNameEachTime() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("piano-unreadable-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("progress.json")
        let damaged = Data("not json".utf8)
        try damaged.write(to: url)

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let first = ProgressStore.load(from: url, now: now)
        let second = ProgressStore.load(from: url, now: now)

        XCTAssertEqual(first.progress, AppProgress())
        XCTAssertEqual(second.progress, AppProgress())
        let keptFirst = try XCTUnwrap(first.setAside)
        let keptSecond = try XCTUnwrap(second.setAside)
        XCTAssertNotEqual(keptFirst, keptSecond)
        XCTAssertTrue(keptFirst.lastPathComponent.hasPrefix("progress.json.unreadable-"))
        XCTAssertTrue(keptSecond.lastPathComponent.hasPrefix("progress.json.unreadable-"))
        XCTAssertEqual(try Data(contentsOf: keptFirst), damaged)
        XCTAssertEqual(try Data(contentsOf: keptSecond), damaged, "the second copy does not overwrite the first")
        XCTAssertEqual(try Data(contentsOf: url), damaged, "the original file remains")
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.appendingPathExtension("unreadable").path))

        let missing = folder.appendingPathComponent("missing.json")
        let absent = ProgressStore.load(from: missing, now: now)
        XCTAssertNil(absent.setAside)
        XCTAssertEqual(absent.progress, AppProgress())

        var saved = AppProgress()
        saved.songs["ode-to-joy"] = SongProgress(songId: "ode-to-joy")
        let good = folder.appendingPathComponent("good-progress.json")
        try ProgressStore.save(saved, to: good)
        let loaded = ProgressStore.load(from: good, now: now)
        XCTAssertEqual(loaded.progress, saved)
        XCTAssertNil(loaded.setAside)
    }
}
