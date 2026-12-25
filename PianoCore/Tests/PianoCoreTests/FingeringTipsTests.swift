import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hint box's fingering line (FingeringTips): automated tips from the suggested fingers.
final class FingeringTipsTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func tips(_ id: String) throws -> (Score, [Int: String]) {
        let song = try XCTUnwrap(pack.songs.first { $0.id == id })
        return (song.score, FingeringTips.make(score: song.score))
    }

    func testOdeToJoyNamesTheOneMoveAndTheChordFingers() throws {
        let (score, tips) = try tips("ode-to-joy")
        // The leap down to G and the way back up are the only moves.
        let move = tips.values.filter { $0.contains(": move ") }.sorted()
        XCTAssertEqual(move, ["Right hand: move 3 white keys to the left, thumb (1) on G.",
                              "Right hand: move 3 white keys to the right, thumb (1) on C."])
        XCTAssertEqual(tips[score.measures[0].index], "Left hand chord C E G: fingers 5 3 1 (root position).")
        XCTAssertEqual(tips[score.measures[1].index], "Left hand chord B D G: fingers 5 3 1 (first inversion).")
        // A chord already shown is not repeated.
        XCTAssertNil(tips[score.measures[2].index])
    }

    func testMoveTipsCarryTheirNoteAndTheCueSentence() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        let all = FingeringTips.all(score: song.score)
        let moves = all.values.flatMap { $0 }.filter { $0.moveNoteId != nil }
        XCTAssertEqual(moves.count, 2)
        let ids = Set(song.score.notes.map(\.id))
        for m in moves {
            XCTAssertTrue(ids.contains(m.moveNoteId!), "the move names a score note")
            XCTAssertEqual(m.hand, .right)
            // The strip and the practice screen's hand cue share one sentence.
            guard case let .hand(line) = m.picture else { return XCTFail("a move is drawn as a hand cue") }
            XCTAssertEqual(m.text, line.sentence)
            XCTAssertEqual(line.place.noteId, m.moveNoteId)
        }
        // Every measure's list starts with the single tip.
        let single = FingeringTips.make(score: song.score)
        for (m, list) in all { XCTAssertEqual(list.first?.text, single[m]) }
    }

    /// The hint strip draws each tip: finger discs, and an arrow the way the hand moves.
    func testEveryTipHasAPictureThatSaysTheSame() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        let all = FingeringTips.all(score: song.score).values.flatMap { $0 }
        let moves = all.compactMap { tip -> HandPlace? in
            if case let .hand(line) = tip.picture { return line.place }
            return nil
        }.sorted { $0.timeUs < $1.timeUs }
        XCTAssertEqual(moves.map(\.thumbName), ["G", "C"])
        XCTAssertEqual(moves[0].change, .move(whiteKeys: 3, direction: -1), "the leap down to G: the hand moves down (left)")
        XCTAssertEqual(moves[1].change, .move(whiteKeys: 3, direction: 1), "and back up")
        XCTAssertTrue(all.contains { $0.picture == .chord(notes: ["C", "E", "G"], fingers: [5, 3, 1]) })
        for song in pack.songs {
            for tip in FingeringTips.all(score: song.score).values.flatMap({ $0 }) {
                let picture = try XCTUnwrap(tip.picture, "\(song.id): \(tip.text)")
                switch picture {
                case let .hand(line):
                    XCTAssertEqual(tip.text, line.sentence)
                    XCTAssertEqual(line.now?.isChange, true)
                    XCTAssertNil(line.then)
                    XCTAssertNotEqual(line.place.change, .start, "the start of the piece is not a tip")
                case let .chord(notes, fingers):
                    XCTAssertEqual(notes.count, fingers.count)
                    XCTAssertTrue(tip.text.contains("chord \(notes.joined(separator: " ")): fingers \(fingers.map(String.init).joined(separator: " "))"))
                }
            }
        }
    }

    func testThumbPassesAreNamed() {
        let all = pack.songs.flatMap { FingeringTips.make(score: $0.score).values }
        XCTAssertTrue(all.contains { $0.contains("pass the thumb (1) under to") })
        XCTAssertTrue(all.contains { $0.contains(" over the thumb to ") })
    }

    func testTriadShapes() {
        XCTAssertEqual(FingeringTips.triadShape([60, 64, 67]), "root position")
        XCTAssertEqual(FingeringTips.triadShape([64, 67, 72]), "first inversion")
        XCTAssertEqual(FingeringTips.triadShape([55, 60, 64]), "second inversion")
        XCTAssertNil(FingeringTips.triadShape([60, 62, 64]))
    }

    func testEverySongGetsTipsQuicklyAndTheHintBoxCarriesThem() {
        let start = Date()
        var withTips = 0
        for song in pack.songs {
            let hints = HarmonyHints.make(score: song.score, chordNames: song.chordNames)
            let tips = FingeringTips.make(score: song.score)
            for (m, tip) in tips { XCTAssertEqual(hints[m]?.fingering, tip, "\(song.id) m\(m)") }
            if !tips.isEmpty { withTips += 1 }
        }
        XCTAssertGreaterThanOrEqual(withTips, pack.songs.count - 2, "nearly every song has a fingering tip")
        XCTAssertLessThan(Date().timeIntervalSince(start), 20)
    }

    func testPrintTips() throws {
        for id in ["ode-to-joy", "fur-elise", "greensleeves", "prelude-in-c"] {
            let (score, tips) = try tips(id)
            for m in score.measures.prefix(12) { if let t = tips[m.index] { print("TIP \(id) m\(m.number): \(t)") } }
        }
    }
}
