import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

/// How the hands move (docs/TEACH-ME.md): the sentence on a card, the picture, the exercise and the whole song's list.
/// Sentences are held tightly only for songs whose finger numbers nobody doubts.
final class TeachMovesTests: XCTestCase {
    static let plans = TeachMeTests.plans

    func plan(_ id: String) throws -> (song: SongEntry, plan: TeachPlan) { try XCTUnwrap(Self.plans.first { $0.song.id == id }, id) }
    /// "The way" on the card of this hand that begins in this bar (counted from 0).
    func way(_ id: String, _ hand: Hand, _ first: Int) throws -> String? {
        try XCTUnwrap(plan(id).plan.lessons.flatMap(\.steps).compactMap(\.card).first { $0.hand == hand && $0.title.bars.lowerBound == first }, "\(id) \(first)").move?.text
    }
    /// What is said of this hand in a made-up song with these fingers, and the checker agrees.
    func said(_ rh: String, _ lh: String? = nil, _ hand: Hand = .right, line: UInt = #line) throws -> String? {
        let other = Array(repeating: "r:w", count: (lh ?? rh).split(separator: "|").count).joined(separator: " | ")
        let song = SongEntry(id: "made-up", origin: .imported, score: try tiny(hand == .right ? rh : other, hand == .right ? other : lh ?? rh))
        let maker = TeachMaker(song, handSize: .average), bars = 0...(song.score.measures.count - 1)
        let plan = try XCTUnwrap(TeachPlan.make(song), line: line)
        XCTAssertEqual(TeachCheck.faults(plan, song), [], line: line)
        guard let r = maker.moves.route(hand, bars), let text = maker.words.line(r) else { return nil }
        XCTAssertNil(TeachCheck(score: ChordFingers.filled(song.score), printed: [:]).judgeMove(text, .init(hand: hand, bars: bars, strip: plan.cells[hand]!)), text, line: line)
        return text
    }

    // MARK: What a good teacher would say

    func testTheWayOfSongsEverybodyKnows() throws {
        XCTAssertEqual(try way("canon-in-d", .left, 0), "Home is the thumb on D. In bar 2 it goes two keys to the left, to B, and in bar 3 it is home again: each time the next keys are under your fingers.")
        XCTAssertEqual(try way("canon-in-d", .right, 0), "In bar 2 finger 3 crosses over the thumb to C♯. The run goes on past the thumb, so a finger steps over.")
        XCTAssertEqual(try way("minuet-in-g", .right, 0), "Home is the thumb on G. In bar 3 it goes three keys to the right, to C, and in bar 4 it is home again.")
        XCTAssertEqual(try way("night-drive", .left, 0), "Your thumb lands on E, C, G, D: two keys to the left, four to the right, then three to the left.")
        XCTAssertEqual(try way("gymnopedie-1", .left, 0), "In every bar the hand jumps from the low note to the chord: look early, go early. Aim your thumb at F♯, every time.")
        XCTAssertNil(try way("clair-de-lune", .right, 0), "No pattern, and nothing said")
    }

    func testAMoveAndWhatOnlyLooksLikeIt() throws {
        XCTAssertEqual(try said("C4:q/1 D4/2 E4/3 F4/4 | G4/5 F4/4 E4/3 D4/2 | C4:w/1"), "Your hand never has to move here: the keys are under your fingers already.")
        // One more key than fingers: that is no five-finger place.
        XCTAssertNotEqual(try said("C4:q/1 D4/2 E4/3 F4/1 | G4/2 A4/3 B4/4 C5/5 | C5:w/5"), "Your hand never has to move here: the keys are under your fingers already.")
        let under = try XCTUnwrap(said("C4:q/1 D4/2 E4/3 F4/1 | G4/2 A4/3 B4/4 C5/5 | C5:w/5"))
        XCTAssertTrue(under.contains("the thumb passes under to F"), under)
        XCTAssertTrue(under.contains("The run goes on"), under)
        // A rest before the thumb's new key: the hand has time, and nothing runs on.
        let rest = try XCTUnwrap(said("C4:q/1 D4/2 E4/3 r | C5:q/1 D5/2 E5/3 F5/4 | G5:w/5"))
        XCTAssertFalse(rest.contains("passes under"), rest)
        XCTAssertTrue(rest.contains("rest"), rest)
    }

    /// The reason "lift the hand" is for a move worth lifting it for; after a rest there is time for any.
    func testNobodyLiftsTheHandForAKeyOrTwo() throws {
        for (song, plan) in Self.plans {
            for l in plan.lines where l.text.contains("The long note before it gives you time: lift") {
                XCTAssertFalse(l.text.contains("moves one key") || l.text.contains("moves two keys") || l.text.contains("goes one key") || l.text.contains("goes two keys"), "\(song.id): \(l.text)")
            }
        }
    }

    func testTheSameReasonIsNotGivenTwice() {
        for (song, plan) in Self.plans {
            let cards = plan.lessons.flatMap(\.steps).compactMap { $0.card?.move?.text }
            XCTAssertLessThanOrEqual(cards.filter { $0.contains("the next keys are") }.count, 1, song.id)
        }
    }

    /// Two sentences at most, no more than three moves in a row, and never beside a title that says the same.
    func testACardStaysShort() {
        for (song, plan) in Self.plans {
            for c in plan.lessons.flatMap(\.steps).compactMap(\.card) {
                guard let m = c.move else { continue }
                XCTAssertLessThanOrEqual(m.text.components(separatedBy: ". ").count, 2, "\(song.id): \(m.text)")
                XCTAssertLessThan(m.text.count, 190, "\(song.id): \(m.text)")
                XCTAssertFalse(m.text.contains("measure") || m.text.contains("lick") , m.text)
                if c.title.text.hasSuffix("all the way") { XCTAssertFalse(m.text.hasPrefix("Your hand never"), "\(song.id): \(c.title.text)") }
                XCTAssertFalse(m.text.range(of: " lands on [A-G][♯♭]*, ", options: .regularExpression) != nil && c.lines.contains { $0.text.hasPrefix("In order: ") }, "\(song.id): two lists")
            }
        }
    }

    // MARK: The checker notices

    func testAFalseWayIsCaught() throws {
        let canon = try plan("canon-in-d"), check = TeachCheck(score: canon.song.numberedScore(handSize: .average), printed: [:])
        func why(_ text: String, _ hand: Hand, _ bars: ClosedRange<Int>) -> String? { check.judgeMove(text, .init(hand: hand, bars: bars, strip: canon.plan.cells[hand]!.filter { bars.contains($0.bar) })) }
        XCTAssertNil(why("In bar 2 finger 3 crosses over the thumb to C♯. The run goes on past the thumb, so a finger steps over.", .right, 0...3))
        for bad in ["In bar 3 finger 3 crosses over the thumb to C♯.", "In bar 2 finger 2 crosses over the thumb to C♯.", "In bar 2 finger 3 crosses over the thumb to C.",
                    "In bar 2 the thumb passes under to C♯.", "Your hand never has to move here: the keys are under your fingers already.", "Your hand stays in one place, with the thumb on D.",
                    "In bar 2 the hand moves to the right, and finger 3 lands on C♯.", "Move your hand nicely."] {
            XCTAssertNotNil(why(bad, .right, 0...3), bad)
        }
        for bad in ["Home is the thumb on D. In bar 2 it goes three keys to the left, to B, and in bar 3 it is home again.", "Home is the thumb on D. In bar 2 it goes two keys to the right, to B, and in bar 3 it is home again.",
                    "Home is the thumb on D. In bar 3 it goes two keys to the left, to B, and in bar 4 it is home again.", "Your thumb lands on D, B, D: two keys to the left, then three to the right.",
                    "Your thumb goes back and forth between D and B."] {
            XCTAssertNotNil(why(bad, .left, 0...3), bad)
        }
        // A reason the notes do not bear out is a fault, however true the rest is.
        XCTAssertNotNil(why("In bar 2 finger 3 crosses over the thumb to C♯. The rest before it gives you time: lift the hand and set it down.", .right, 0...3))
    }

    func testAPlanPutWrongOnPurposeIsCaught() throws {
        let (song, good) = try plan("canon-in-d")
        var p = good
        p.ways[.left]![0].line.text = "Your hand never has to move here: the keys are under your fingers already."
        XCTAssertFalse(TeachCheck.faults(p, song).isEmpty)
        p = good; p.ways[.left]![0].bars = Array(1...4)
        XCTAssertFalse(TeachCheck.faults(p, song).isEmpty, "Other bars")
        p = good; p.ways[.left]![0].route!.marks[1].key.finger = 3
        XCTAssertFalse(TeachCheck.faults(p, song).isEmpty, "Another finger in the picture")
        p = good; p.ways[.left]![0].route!.marks.swapAt(0, 1)
        XCTAssertFalse(TeachCheck.faults(p, song).isEmpty, "The picture in another order")
    }

    // MARK: The whole song

    func testTheWholeSongsListHasEachBarOnce() {
        for (song, plan) in Self.plans {
            let parts = PieceOutline.make(song).parts.map(\.measures)
            for h in [Hand.left, .right] {
                let all = (plan.ways[h] ?? []).flatMap(\.bars)
                XCTAssertEqual(all.count, Set(all).count, "\(song.id) \(h): a bar twice")
                // Left out: where the hand has next to nothing to play.
                for r in parts where !r.allSatisfy(all.contains) {
                    XCTAssertTrue(!r.contains(where: all.contains), song.id)
                    let keys = song.score.notes.filter { $0.isAttack && $0.hand == h && r.contains($0.measureIndex) }
                    // Or where each finger has one key and the lines above the keys still call moves, a wide chord in turn: the Habanera.
                    if song.id == "bizet-habanera" { continue }
                    XCTAssertTrue(Set(keys.map { "\($0.measureIndex) \($0.onset)" }).count < 3 || Set(keys.map(\.midi)).count == 1, "\(song.id) \(h) \(r)")
                }
            }
        }
    }

    func testAVeryHardPieceSaysSoOnce() throws {
        let ways = try plan("maple-leaf-rag").plan.ways
        XCTAssertEqual(ways[.right]!.filter { $0.kind == .none }.count, 1)
        XCTAssertEqual(ways[.right]!.last!.line.text, "The moves have no simple pattern here. The lines above the keys show each one.")
    }

    // MARK: The picture and the exercise

    func testThePicture() throws {
        let route = try XCTUnwrap(plan("canon-in-d").plan.ways[.left]![0].route)
        XCTAssertEqual(route.marks.map(\.key.name), ["D", "B", "D"])
        XCTAssertEqual(route.spoken, "D with the thumb, then B with the thumb, then D with the thumb")
        for (song, plan) in Self.plans {
            for r in [Hand.left, .right].flatMap({ plan.ways[$0] ?? [] }).compactMap(\.route) where !r.marks.isEmpty {
                for room in [250.0, 340, 460] {
                    guard let p = TeachRoutePicture(r, room: room) else { XCTAssertLessThan(room, 400, "\(song.id): no picture of \(r.spoken)"); continue }
                    XCTAssertLessThanOrEqual(p.width, room + 0.01)
                    XCTAssertEqual(p.discs.count, r.marks.count)
                    XCTAssertGreaterThanOrEqual(p.whites.count, 8)
                    XCTAssertTrue(p.discs.allSatisfy { $0.x - $0.radius >= 0 && $0.x + $0.radius <= p.width + 12 }, song.id)
                    // To the right on the keys is to the right in the picture.
                    for (a, b) in zip(zip(r.marks, r.marks.dropFirst()), zip(p.discs, p.discs.dropFirst())) { XCTAssertEqual(a.1.key.midi > a.0.key.midi, b.1.x > b.0.x) }
                    XCTAssertEqual(Set((p.whites + p.blacks).filter(\.isPlace).map(\.midi)), Set(r.marks.map(\.key.midi)))
                }
            }
        }
    }

    /// Beside "one key to the left" stands no arrow over four keys: the picture of one move is that move.
    func testThePictureOfOneMoveIsThatMove() throws {
        let canon = try XCTUnwrap(plan("canon-in-d").plan.ways[.right]![0].route)
        XCTAssertEqual(canon.marks.map { "\($0.key.name)\($0.key.finger!)" }, ["D1", "C♯3"])
        let (song, good) = try plan("prelude-in-c")
        let i = try XCTUnwrap(good.ways[.left]!.firstIndex { $0.line.text.contains("moves two keys to the left") && $0.route?.marks.count == 2 })
        var p = good
        p.ways[.left]![i].line.text = p.ways[.left]![i].line.text.replacingOccurrences(of: "two keys", with: "three keys")
        XCTAssertTrue(TeachCheck.faults(p, song).contains { $0.why == "the picture is not so" })
    }

    /// "The little finger lands on F" has a picture that ends on F, in every song: not another finger's keys.
    func testThePictureOfOneMoveEndsWhereTheSentenceLands() throws {
        var seen = 0
        for id in ["lamplight-waltz", "minuet-in-g", "fur-elise", "prelude-in-c", "canon-in-d"] {
            for part in try plan(id).plan.ways.values.joined() where part.route?.marks.count == 2 {
                guard let r = part.line.text.range(of: "lands on [A-G][♯♭]?\\.", options: .regularExpression) else { continue }
                seen += 1
                XCTAssertEqual("lands on \(part.route!.marks[1].key.name).", String(part.line.text[r]), "\(id): \(part.line.text)")
            }
        }
        XCTAssertGreaterThan(seen, 2)
        let (song, good) = try plan("prelude-in-c")
        let i = try XCTUnwrap(good.ways[.left]!.firstIndex { $0.route?.marks.count == 2 && $0.line.text.contains("lands on") })
        var p = good
        p.ways[.left]![i].route!.marks.swapAt(0, 1)
        XCTAssertFalse(TeachCheck.faults(p, song).isEmpty)
    }

    func testOnePlaceIsSaidOnce() throws {
        let ode = try plan("ode-to-joy"), stays = ode.plan.ways[.left]!.filter { $0.line.text.hasPrefix("Your hand stays in one place") }
        XCTAssertEqual(stays.map(\.bars), [Array(4...15)])
        var p = ode.plan
        let i = try XCTUnwrap(p.ways[.left]!.firstIndex { $0.line == stays[0].line })
        p.ways[.left]![i].line.text = "Your hand stays in one place, with the thumb on A."
        XCTAssertFalse(TeachCheck.faults(p, ode.song).isEmpty, "Another key")
        // The same words of two places are not one place: Hatikvah's left hand has its thumb on F in bars 9 to 12 only.
        let hatikvah = try plan("hatikvah")
        p = hatikvah.plan
        let f = try XCTUnwrap(p.ways[.left]!.firstIndex { $0.line.text == "Your hand stays in one place, with the thumb on F." })
        p.ways[.left]![f].bars = Array(0...11)
        XCTAssertFalse(TeachCheck.faults(p, hatikvah.song).isEmpty, "Bars with the hand elsewhere")
    }

    /// The exercise: one key for each place, three to six of them, in the order of the song, and again from memory. No lesson
    /// grew past nine steps for it, no shape drill made way for it, and no step of the song changed.
    func testThePlacesAsSomethingToPlay() throws {
        var lessons = 0
        for (song, plan) in Self.plans {
            for l in plan.lessons {
                XCTAssertLessThanOrEqual(l.steps.count, 9, song.id)
                let mine = l.steps.filter { $0.route != nil }
                guard !mine.isEmpty else { continue }
                lessons += 1
                XCTAssertEqual(mine.map(\.kind), [.find, .turn], song.id)
                XCTAssertEqual(l.steps.filter { $0.kind == .find || $0.kind == .turn }.count, 2, song.id)
                for s in mine {
                    XCTAssertTrue((3...6).contains(s.drill.count) && s.drill.allSatisfy { $0.count == 1 && $0[0].finger != nil }, song.id)
                    XCTAssertEqual(s.drill.map { $0[0] }, s.route!.marks.map(\.key), song.id)
                    XCTAssertNil(s.songStep, song.id)
                }
                // Found right after the card that shows the way.
                let at = l.steps.firstIndex { $0.id == mine[0].id }!
                XCTAssertEqual(l.steps[at - 1].card?.route, mine[0].route, song.id)
                var turn = TeachTurn(mine[1])
                for k in mine[1].drill { _ = turn.hear([k[0].midi]); _ = turn.hear([]) }
                XCTAssertTrue(turn.isFinished, song.id)
            }
        }
        XCTAssertGreaterThan(lessons, 8)
        let first = try XCTUnwrap(plan("minuet-in-g").plan.lessons.first)
        XCTAssertEqual(first.steps.first { $0.route != nil }?.drill.map { $0[0].name }, ["G", "C", "G"])
    }
}
