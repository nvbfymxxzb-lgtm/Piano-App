import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Unit P6 (hand positions, moving the hand, chord patterns) teaches from real bars of the songs. Each claim the lessons
/// make about a bar is checked here against the song and the app's own hand guide, so a change to a song's notes or
/// finger numbers fails here instead of leaving a lesson that says something the music no longer does.
final class HandPositionLessonTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func attacks(_ id: String) throws -> [ExpectedAttack] {
        let song = try XCTUnwrap(pack.songs.first { $0.id == id }, id)
        return song.score.timeline(passage: song.score.wholePassage).attacks
    }

    /// The moves (shifts) in measures `range` of one hand, as (measure, finger, note).
    func moves(_ id: String, _ hand: Hand, _ range: ClosedRange<Int>) throws -> [String] {
        let all = try attacks(id)
        let shifts = HandGuide.shiftIds(all)
        return all.filter { $0.hand == hand && range.contains($0.measureIndex) && shifts.contains($0.id) }
            .map { "m\($0.measureIndex) \($0.finger ?? 0)→\(MIDINote.name($0.midi))" }
    }

    /// Each chord (two or more notes at once) the left hand plays in `range`, low to high, with the app's fingers.
    func leftChords(_ id: String, _ range: ClosedRange<Int>) throws -> [String] {
        let left = try attacks(id).filter { $0.hand == .left && range.contains($0.measureIndex) }
        var out: [String] = []
        for (_, group) in Dictionary(grouping: left, by: \.timeUs).sorted(by: { $0.key < $1.key }) {
            let midis = Array(Set(group.map(\.midi))).sorted()
            guard midis.count >= 2 else { continue }
            let fingers = HandShape.suggestedChordFingers(midis, hand: .left)?.map(String.init).joined() ?? "?"
            out.append(midis.map { MIDINote.name($0) }.joined(separator: " ") + " " + fingers)
        }
        return out
    }

    func testTheUnitLoadsAndComesRightAfterSettingUp() throws {
        XCTAssertTrue(pack.problems.isEmpty, "\(pack.problems)")
        let units = pack.units(in: .pianoTechnique).map(\.id)
        XCTAssertEqual(Array(units.prefix(3)), ["P0", "P1", "P6"])
        for id in ["p6.1", "p6.2", "p6.3"] {
            let lesson = try XCTUnwrap(pack.lesson(id))
            XCTAssertTrue(lesson.skillIds.contains("p.handPositions"), id)
            XCTAssertTrue(LessonScoring.requiredTasks(lesson).contains { lesson.blocks[$0].type == .phrase }, "\(id) has bars to play")
            for block in lesson.blocks where block.type == .phrase {
                let song = try XCTUnwrap(pack.songs.first { $0.id == block.songId }, "\(id): \(block.songId ?? "")")
                let m = try XCTUnwrap(block.measures)
                XCTAssertTrue(m[0] <= m[1] && song.score.measures.indices.contains(m[1]), "\(id): \(song.id) \(m)")
            }
        }
    }

    /// p6.1: First Spark's first four bars stay in C position (C to G) in the right hand, with no move.
    func testFirstSparkStaysInCPosition() throws {
        let right = try attacks("first-spark").filter { $0.hand == .right && (0...3).contains($0.measureIndex) }
        XCTAssertTrue(right.allSatisfy { (60...67).contains($0.midi) })
        XCTAssertEqual(try moves("first-spark", .right, 0...15), [], "the right hand never moves in the whole song")
        XCTAssertEqual(try leftChords("first-spark", 0...0), ["C3 G3 51"], "a fifth with fingers 5 and 1")
        XCTAssertEqual(try moves("when-the-saints", .right, 0...15), [])
    }

    /// p6.2: Ode to Joy moves down so the thumb plays G in bar 12, and back with finger 3 on E in bar 13; Amazing
    /// Grace's finger 2 takes the G at the start of bar 5, after a whole bar of D.
    func testTheMovesTheLessonNames() throws {
        XCTAssertEqual(try moves("ode-to-joy", .right, 10...12), ["m11 1→G3", "m12 3→E4"])
        XCTAssertEqual(try moves("ode-to-joy", .right, 0...15), ["m11 1→G3", "m12 3→E4"], "the only two moves")
        XCTAssertEqual(try moves("amazing-grace", .right, 4...5), ["m5 2→G4"])
        let before = try attacks("amazing-grace").filter { $0.hand == .right && $0.measureIndex == 4 }
        XCTAssertEqual(Set(before.map(\.midi)), [62], "bar 4 is all D")
    }

    /// p6.3: the fifths of Amazing Grace and the three chord shapes of When the Saints, with the fingers the lesson gives.
    func testTheChordShapesAndFingers() throws {
        XCTAssertEqual(try leftChords("amazing-grace", 2...4), ["G2 D3 51", "C3 G3 51", "G2 D3 51"])
        XCTAssertEqual(try leftChords("when-the-saints", 6...9), ["C3 E3 G3 531", "B2 D3 G3 531", "B2 D3 G3 531", "C3 E3 G3 531"])
        XCTAssertEqual(try leftChords("when-the-saints", 10...13), ["C3 E3 G3 531", "C3 F3 A3 521", "C3 F3 A3 521", "C3 E3 G3 531"])
        let ode = try leftChords("ode-to-joy", 0...1)
        XCTAssertEqual(ode, ["C3 E3 G3 531", "B2 D3 G3 531"])
    }
}
