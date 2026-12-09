import XCTest
@testable import MusicModel
@testable import Curriculum

/// Notes one hand strikes together never share a finger, and their finger numbers follow pitch order
/// (right hand: higher note, higher finger; left hand: higher note, lower finger). The draft fingering works line by line,
/// so in pieces with several voices it could give two voices of one chord the same finger; those numbers are left off.
final class StruckTogetherFingerTests: XCTestCase {
    func testNotesStruckTogetherHaveDistinctOrderedFingers() {
        var problems: [String] = []
        for song in ContentPack.loadBundled().songs.sorted(by: { $0.id < $1.id }) {
            var groups: [String: [ScoreNote]] = [:]
            for note in song.score.notes where note.isAttack && note.finger != nil {
                groups["\(note.measureIndex):\(note.onset.n)/\(note.onset.d):\(note.staff)", default: []].append(note)
            }
            for (_, together) in groups where together.count > 1 {
                let sorted = together.sorted { $0.midi < $1.midi }
                var fingers = sorted.map { $0.finger! }
                if sorted[0].staff != 1 { fingers.reverse() }
                if zip(fingers, fingers.dropFirst()).contains(where: { $0 >= $1 }) {
                    problems.append("\(song.id) bar \(sorted[0].measureIndex): " + sorted.map { "\($0.midi)/\($0.finger!)" }.joined(separator: " "))
                }
            }
        }
        XCTAssertEqual(problems, [], "Clashing fingers on notes struck together")
    }
}
