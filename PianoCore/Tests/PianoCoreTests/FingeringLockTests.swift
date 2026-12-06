import Foundation
import XCTest
@testable import MusicModel
@testable import Curriculum

/// The guide's consistency rule: a finger number the student has practised does not change by accident.
/// `Fixtures/fingering-lock.txt` holds every song's suggested fingers. Rebuilding the songs with a changed generator fails
/// this test until the lock is updated on purpose:
///   UPDATE_FINGERING_LOCK=1 swift test --filter FingeringLockTests
/// and the change is described in docs/FINGERING.md or docs/TEACHER-AUDIT.md.
final class FingeringLockTests: XCTestCase {
    static var lockURL: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/fingering-lock.txt")
    }

    /// One line per song: "id: midi/finger midi/finger …" in score order.
    static func current() -> String {
        var lines: [String] = []
        for song in ContentPack.loadBundled().songs.sorted(by: { $0.id < $1.id }) {
            let order = Dictionary(uniqueKeysWithValues: song.score.measures.enumerated().map { ($1.index, $0) })
            let fingered = song.score.notes.filter { $0.finger != nil }.sorted {
                (order[$0.measureIndex] ?? 0, $0.onset, $0.staff, $0.voice, $0.midi) < (order[$1.measureIndex] ?? 0, $1.onset, $1.staff, $1.voice, $1.midi)
            }
            lines.append("\(song.id): " + fingered.map { "\($0.midi)/\($0.finger!)" }.joined(separator: " "))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    func testFingersMatchTheLock() throws {
        let now = Self.current()
        if ProcessInfo.processInfo.environment["UPDATE_FINGERING_LOCK"] == "1" {
            try now.write(to: Self.lockURL, atomically: true, encoding: .utf8)
            return
        }
        let locked = try String(contentsOf: Self.lockURL, encoding: .utf8)
        let old = Dictionary(uniqueKeysWithValues: locked.split(separator: "\n").map { line -> (String, String) in
            let parts = line.split(separator: ":", maxSplits: 1)
            return (String(parts[0]), String(parts.count > 1 ? parts[1] : ""))
        })
        for line in now.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            let id = String(parts[0]), fingers = String(parts.count > 1 ? parts[1] : "")
            guard let before = old[id] else { continue }   // a new song: nothing practised yet
            if before != fingers {
                let a = before.split(separator: " "), b = fingers.split(separator: " ")
                let first = (0..<min(a.count, b.count)).first { a[$0] != b[$0] } ?? min(a.count, b.count)
                XCTFail("\(id): suggested fingers changed from note \(first + 1) (\(a.count) → \(b.count) fingered notes). Update the lock on purpose.")
            }
        }
    }
}
