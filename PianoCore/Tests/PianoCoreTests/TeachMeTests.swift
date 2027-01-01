import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum
import ScoreImport

/// "Teach me this song" (docs/TEACH-ME.md): every sentence is true of the notes, read by `TeachCheck`, which shares
/// nothing with the code that writes them. Automated, on drafts: no teacher has read the lessons.
final class TeachMeTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    static let plans: [(song: SongEntry, plan: TeachPlan)] = pack.songs.compactMap { s in TeachPlan.make(s).map { (s, $0) } }

    func song(_ id: String) throws -> SongEntry { try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id) }

    /// A made-up song, whose lessons must be true too.
    func made(_ rh: String, _ lh: String, time: String = "4/4", pickup: Bool = false, line: UInt = #line) throws -> (SongEntry, TeachPlan) {
        let song = SongEntry(id: "made-up", origin: .imported, score: try tiny(rh, lh, time: time, pickup: pickup))
        let plan = try XCTUnwrap(TeachPlan.make(song), line: line)
        XCTAssertEqual(TeachCheck.faults(plan, song), [], "\(rh) / \(lh)", line: line)
        return (song, plan)
    }
    /// What the first card for this hand says of the notes; "The way" has tests of its own (`TeachMovesTests`).
    func card(_ rh: String, _ lh: String, _ hand: Hand, line: UInt = #line) throws -> [String] {
        let plan = try made(rh, lh, line: line).1
        return try XCTUnwrap(plan.lessons.flatMap(\.steps).first { $0.card?.hand == hand || $0.card?.isHonest == true && $0.card?.hand == nil }?.card, line: line).allLines.filter { $0.kind != .move }.map(\.text)
    }
    static let tune = "E4:h G4 | D4:q F4 A4:h | C5:q G4 E4 D4 | C4:w"
    func left(_ lh: String, line: UInt = #line) throws -> [String] { try card(Self.tune, lh, .left, line: line) }
    func right(_ rh: String, line: UInt = #line) throws -> [String] { try card(rh, "C3:w | F3 | G3 | C3", .right, line: line) }

    // MARK: Every song

    func testEverySentenceOfEverySongIsTrue() {
        XCTAssertEqual(Self.plans.count, Self.pack.songs.count, "Every song has lessons")
        for (song, plan) in Self.plans { XCTAssertEqual(TeachCheck.faults(plan, song), [], song.id) }
    }

    func testSmallAndLargeHandsAreToldTheirOwnFingers() throws {
        for id in ["ode-to-joy", "gymnopedie-1", "auld-lang-syne", "burgmuller-arabesque"] {
            let s = try song(id)
            for size in HandSize.allCases { XCTAssertEqual(TeachCheck.faults(try XCTUnwrap(TeachPlan.make(s, handSize: size)), s, handSize: size), [], "\(id), \(size)") }
        }
    }

    func testEveryLessonIsShortAndEnds() {
        for (song, plan) in Self.plans {
            let ids = plan.lessons.flatMap(\.steps).map(\.id)
            XCTAssertEqual(Set(ids).count, ids.count, "\(song.id): no step twice")
            XCTAssertEqual(plan.lessons.map(\.number), Array(1...plan.lessons.count), song.id)
            XCTAssertLessThanOrEqual(plan.map.count, 5, song.id)
            for l in plan.lessons {
                XCTAssertTrue((1...10).contains(l.steps.count) || l.number == plan.lessons.count, "\(song.id) lesson \(l.number): \(l.steps.count) steps")
                XCTAssertFalse(l.summary.isEmpty, song.id)
                for c in l.steps.compactMap(\.card) { XCTAssertLessThanOrEqual(c.lines.count, 3, "\(song.id): “\(c.title.text)”") }
            }
            let last = plan.lessons.last?.steps.last?.songStep
            XCTAssertEqual(last, song.steps.last { $0.kind == .wholeSlow }?.id ?? last, song.id)
        }
    }

    /// A part has a lesson, or a line says which earlier bars it is.
    func testNoBarIsForgotten() {
        for (song, plan) in Self.plans {
            let taught = Set(plan.lessons.flatMap { $0.steps.filter { $0.songStep != nil }.flatMap { Array($0.bars) } })
            XCTAssertEqual(taught, Set(song.score.measures.indices), song.id)
        }
    }

    /// The words come from the notes: no "measure", no Roman numerals, nothing unfinished.
    func testTheWordsArePlain() {
        for (song, plan) in Self.plans {
            for text in plan.lines.map(\.text) + plan.lessons.map(\.summary) + plan.lessons.flatMap(\.steps).map(\.title) {
                XCTAssertNil(text.range(of: "measure|optional|nil|  |\\b(II|III|IV|VI|VII)\\b", options: [.regularExpression, .caseInsensitive]), "\(song.id): \(text)")
                XCTAssertLessThan(text.count, 190, "\(song.id): \(text)")
            }
        }
    }

    // MARK: The plan's own examples

    func testOdeToJoySaysWhatAGoodTeacherWould() throws {
        let plan = try XCTUnwrap(TeachPlan.make(song("ode-to-joy")))
        XCTAssertEqual(plan.map.first?.text, "Only two chords, C and G, back and forth.")
        let card = try XCTUnwrap(plan.lessons[0].steps[0].card)
        XCTAssertEqual(card.allLines.map(\.text), ["Two chords, back and forth", "One in each bar, but both in bar 4.", "Where the music says G/B, it is this G, with B at the bottom.",
                                                   "Your thumb stays on G. The other two fingers step one key to the left, and then back."])
        XCTAssertEqual(card.strip.map(\.label), ["C", "G", "C", "C", "G"])
    }

    func testNightDriveNamesItsFourPlaces() throws {
        let plan = try XCTUnwrap(TeachPlan.make(song("night-drive")))
        XCTAssertEqual(plan.map.first?.text, "Two keys, back and forth, in four places: A, F, C, G, three times round; then A, F, G and back to A.")
    }

    func testAPieceWithNoPatternSaysSo() throws {
        let plan = try XCTUnwrap(TeachPlan.make(song("clair-de-lune")))
        let honest = plan.lessons.flatMap(\.steps).compactMap(\.card).filter(\.isHonest)
        XCTAssertGreaterThan(honest.count, 3)
        XCTAssertTrue(honest.allSatisfy { $0.title.text == "Two bars at a time" && $0.lines.map(\.text) == ($0.hand == nil ? ["One hand, and then the other."] : []) })
        // Neither hand has one: a single card says so for both.
        XCTAssertTrue(honest.contains { $0.hand == nil })
    }

    /// What a teacher would point at and the first version did not (the coordinator's list, 25 December 2026).
    func testLikenessesAcrossTheWholeSongAreSaid() throws {
        func said(_ id: String, _ hand: Hand, _ first: Int) throws -> [String] {
            let plan = try XCTUnwrap(Self.plans.first { $0.song.id == id }).plan
            return try XCTUnwrap(plan.lessons.flatMap(\.steps).compactMap(\.card).first { $0.hand == hand && $0.title.bars.lowerBound == first }, "\(id) \(first)").allLines.filter { $0.kind != .move }.map(\.text)
        }
        XCTAssertEqual(try said("the-entertainer", .right, 0).first, "Bar 2 is bar 1 again, with only the lower note of each octave")
        XCTAssertEqual(try said("the-entertainer", .right, 4).first, "Bar 5: E and C, back and forth")
        XCTAssertEqual(try said("the-entertainer", .right, 16).prefix(2), ["Only bar 17 is new", "Bar 18 is bar 17 again, and bars 19 and 20 are bars 7 and 8."])
        XCTAssertEqual(try said("night-drive", .right, 0), ["Only notes of each bar's chord", "The chords: Am, F, C, G.", "Bar 4 is bar 2 again, one step higher."])
        XCTAssertEqual(try said("auld-lang-syne", .right, 9), ["Every bar here is like an earlier one", "Bar 9 is bar 5 again, and bar 12 is bar 4.", "Bar 10 is bar 2 again, but ends on D.", "Bar 11 is bar 5 again, but ends on C."])
        XCTAssertEqual(try said("minuet-in-g", .right, 12).prefix(2), ["Only bar 16 is new", "Bars 13–15 are one shape, each time one step lower."])
        XCTAssertEqual(try said("minuet-in-g", .left, 12).first, "Bars 15 and 16 end with a note and its octave below: D, then G")
        XCTAssertEqual(try said("hatikvah", .right, 12).last, "Bar 16 is bar 8 again.")
        XCTAssertEqual(try said("hatikvah", .left, 0), ["One note at a time", "In bars 2–4: two notes in each bar, low, then higher."])
        XCTAssertEqual(try said("clair-de-lune", .right, 0).first, "Bars 2–4 start alike, each bar one step lower")
        XCTAssertEqual(try said("clair-de-lune", .right, 48).first, "Bar 52 is bar 2 again, an octave higher")
        XCTAssertEqual(try said("fur-elise", .left, 5), ["You know all of this", "Bars 6–8 are bars 2–4 again."], "How long the last note lasts is nothing to learn")
    }

    // MARK: Each pattern, and what only looks like it

    func testChordsBackAndForth() throws {
        XCTAssertEqual(try left("[C3 E3 G3]:w | [B2 D3 G3] | [C3 E3 G3] | [B2 D3 G3]").prefix(2), ["Two chords, back and forth", "C, then G, one in each bar."])
        XCTAssertEqual(try left("[C3 E3 G3]:w | [B2 D3 G3] | [C3 E3 G3] | [C3 F3 A3]").prefix(2), ["Three chords, one in each bar", "In order: C, G, C, F."], "Not back and forth")
        XCTAssertEqual(try left("[C3 E3 G3]:w | [C3 F3 A3] | [B2 D3 G3] | [C3 E3 G3]").prefix(2), ["Three chords, one in each bar", "In order: C, F, G and back to C."])
        XCTAssertEqual(try left("[C3 E3 G3]:w | [C3 E3 G3] | [C3 E3 G3] | [C3 E3 G3]"), ["One chord all the way", "It is C in every bar."])
        XCTAssertFalse(try left("[C3 E3 G3]:w | [C3 E3 G3] | [C3 E3 G3] | [C3 E3 A3]").contains("One chord all the way"))
    }

    func testMovements() throws {
        XCTAssertEqual(try left("C3:q G3 C3 G3 | F3 C4 F3 C4 | G3 D4 G3 D4 | C3 G3 C3 G3").prefix(2), ["Two keys, back and forth", "Low key, high key, twice in every bar."])
        XCTAssertEqual(try left("C3:q G3 C3 G3 | F3 C4 F3 C4 | G3 D4 D4 G3 | C3 G3 C3 G3")[1], "Low key, high key, twice in bars 1, 2 and 4.", "Bar 3 goes another way")
        XCTAssertEqual(try left("C3:q E3 G3 E3 | F3 A3 C4 A3 | G3 B3 D4 B3 | C3 E3 G3 E3").first, "Low, middle, high, middle")
        XCTAssertEqual(try left("C3:q [E3 G3] [E3 G3] [E3 G3] | F3 [A3 C4] [A3 C4] [A3 C4] | G3 [B3 D4] [B3 D4] [B3 D4] | C3 [E3 G3] [E3 G3] [E3 G3]").first, "A low note, then the chord three times")
        XCTAssertEqual(try left("[C3 C2]:h [D3 D2] | [E3 E2] [F3 F2] | [G3 G2] [A3 A2] | [B3 B2]:h [C3 C2]"), ["Octaves all the way"], "No finger numbers, so no fingers named")
        XCTAssertNotEqual(try left("[C3 C2]:h [D3 D2] | [E3 E2] [F3 F2] | [G3 G2] [A3 B2] | [C3 C2]:w").first, "Octaves all the way")
    }

    /// "Bars 1 and 3: two keys, back and forth." was said while bars 2 and 4 went back and forth too, from the higher key;
    /// and "in 6 of its 8 bars" when it was seven.
    func testTheSameWordsAreSaidOfAllTheBarsTheyFit() throws {
        XCTAssertEqual(try left("C3:e G3 C3 G3 C3 G3 C3 G3 | F3 C3 F3 C3 F3 C3 F3 C3 | C3 G3 C3 G3 C3 G3 C3 G3 | F3 C3 F3 C3 F3 C3 F3 C3"),
                       ["Two bars, played twice", "Bars 3 and 4 are bars 1 and 2 again.", "Bar 1: C and G, back and forth."])
        let e = "E2:e B2 E2 B2 E2 B2 E2 B2", f = "F2:e C3 F2 C3 F2 C3 F2 C3", down = "B2:q E2 B2 E2", other = "E2:e G2 B2 G2 E2 G2 B2 G2"
        let tune = Array(repeating: "E4:q F4 G4 A4", count: 8).joined(separator: " | ")
        let plan = try made(tune, [e, f, f, f, down, f, f, other].joined(separator: " | ")).1
        XCTAssertTrue(plan.map.contains { $0.full == "Left hand: Two keys, back and forth in 7 of its 8 bars." }, "\(plan.map.map(\.full))")
    }

    /// Two hundred songs of eight bars drawn by lot (the same ones each time) from the usual ways of filling a bar, with a
    /// bar out of place here and there. A longer run of this found the wrong count of bars above, 715 times in 8,343 songs.
    func testSongsDrawnByLotAreTaughtTruly() throws {
        var x: UInt64 = 0x9E37_79B9_7F4A_7C15
        func lot(_ n: Int) -> Int { x ^= x << 13; x ^= x >> 7; x ^= x << 17; return Int(x % UInt64(n)) }
        // Each bar in steps above its lowest key: "0 4" two notes, "024" a chord.
        let ways = [("q", "0 4 0 4"), ("q", "4 0 4 0"), ("e", "0 4 0 4 0 4 0 4"), ("q", "0 2 4 2"), ("e", "0 2 4 2 0 2 4 2"), ("q", "0 24 24 24"),
                    ("w", "024"), ("h", "024 024"), ("q", "0 1 2 3"), ("q", "4 3 2 1"), ("h", "0 4"), ("w", "0")]
        func bar(_ root: Int, _ way: Int, _ octave: Int) -> String {
            ways[way].1.split(separator: " ").enumerated().map { i, struck in
                let keys = struck.map { c in let k = root + Int(String(c))!; return "\(["C", "D", "E", "F", "G", "A", "B"][k % 7])\(octave + k / 7)" }
                return (keys.count > 1 ? "[\(keys.joined(separator: " "))]" : keys[0]) + (i == 0 ? ":\(ways[way].0)" : "")
            }.joined(separator: " ")
        }
        for _ in 0..<200 {
            let roots = (0..<3).map { _ in lot(6) }, two = [lot(ways.count), lot(ways.count)]
            func hand(_ octave: Int) -> String {
                (0..<8).map { i in bar(roots[lot(5) == 0 ? lot(3) : i % 2], lot(6) == 0 ? lot(ways.count) : two[lot(3) == 0 ? 1 : 0], octave) }.joined(separator: " | ")
            }
            _ = try made(hand(4), hand(2))
        }
    }

    /// Drawn by lot, these named one place for two: C and G, then C and E.
    func testTwoGripsOnTheSameLowestKeyAreNotOnePlace() throws {
        let said = try made(twoHandPiece.rh, twoHandPiece.lh).1.map.map(\.text)
        XCTAssertFalse(said.contains { $0.contains("places") }, "\(said)")
    }

    /// Seen in a picture of the lessons' page: "Only two chords, C and G" stood there without its hand, as if said of the
    /// whole song. What the page shows (`full`) names the hand wherever the line speaks of one, and so does a card for both.
    func testALineAwayFromItsHandsCardNamesTheHand() throws {
        let ode = try XCTUnwrap(Self.plans.first { $0.0.id == "ode-to-joy" }).1
        XCTAssertEqual(ode.headline?.full, "Left hand: Only two chords, C and G, back and forth.")
        XCTAssertEqual(ode.map[1].full, "Right hand: Five keys side by side, C to G, one finger each; only bar 12 leaves them.")
        XCTAssertEqual(ode.map[2].full, "Bars 5–8 are bars 1–4 again, but bar 8 is new.")
        func names(_ text: String, _ hand: Hand) -> Bool { text.lowercased().contains(hand == .left ? "left" : "right") }
        // And the checker reads what the page shows: without its hand, or with the other one, it is a fault.
        let s = try song("ode-to-joy"), check = TeachCheck(score: s.numberedScore(handSize: .average), printed: s.printedNames), all = 0...15
        for l in ode.map.prefix(2) {
            XCTAssertNil(check.shown(l.full, all))
            XCTAssertEqual(check.shown(l.text, all), "not so", l.text)
        }
        XCTAssertEqual(check.shown("Right hand: Only two chords, C and G, back and forth.", all), "not so")
        XCTAssertNotNil(TeachCheck.unsaid(.left, "It ends on C this time, not G."))
        for (song, plan) in Self.plans {
            for l in plan.map { if let hand = l.hand { XCTAssertTrue(names(l.full, hand), "\(song.id): \(l.full)") } }
            XCTAssertEqual(Set(plan.map.map(\.full)).count, plan.map.count, "\(song.id): the same line twice")
            for step in plan.lessons.flatMap(\.steps) {
                if let card = step.card {
                    XCTAssertEqual(Set(card.lines.map(\.text)).count, card.lines.count, "\(song.id) \(step.id): the same line twice")
                    for l in card.allLines where card.hand == nil { if let hand = l.hand { XCTAssertTrue(names(l.text, hand), "\(song.id) \(step.id): \(l.text)") } }
                }
                if step.hand == .both, let l = step.line, let hand = l.hand { XCTAssertTrue(names(l.text, hand), "\(song.id) \(step.id): \(l.text)") }
            }
        }
    }

    func testTunes() throws {
        XCTAssertEqual(try right("E4:q F4 G4 F4 | E4 D4 C4 D4 | E4 G4 F4 D4 | C4:w").prefix(2), ["Five keys side by side", "They go from C to G."])
        XCTAssertEqual(try right("E4:q C5 G4 E4 | F4 D4 B4 D4 | E4:q C5 G4 E4 | C4 G4 C4:h").prefix(2), ["Two bars, then again with a new end", "Bars 3 and 4 are bars 1 and 2 again, but bar 4 is new."])
        XCTAssertEqual(try right("C4:q E4 D4 G4 | D4 F4 E4 A4 | E4 G4 F4 B4 | C5:w").prefix(2), ["One shape, three times", "Bars 1–3 are one shape, each time one step higher."])
        XCTAssertNotEqual(try right("C4:q E4 D4 G4 | D4 F4 E4 G4 | E4 A4 F4 B4 | C5:w").first, "One bar, then the same, one step higher")
        XCTAssertEqual(try right("C4:e D4 E4 F4 G4 A4 B4 C5 | G4:h E4 | A4:q C4 F4 E4 | C4:w").prefix(2), ["A walk up eight keys", "It starts in bar 1, from C up to C."])
        XCTAssertFalse(try right("C4:e D4 E4 G4 F4 A4 B4 C5 | G4:h E4 | A4:q C4 F4 E4 | C4:w")[0].hasPrefix("A walk up eight"))
    }

    /// Each tie to an earlier bar, and the bar that only nearly has it.
    func testEachLikenessAndItsNearMiss() throws {
        func bar(_ second: String, _ first: String = "C5:q A4 E4 G4") throws -> [String] { try right("\(first) | \(second) | F4:q. B4:e D4:h | C4:w") }
        XCTAssertTrue(try bar("C5:q A4 E4 G4").contains { $0.hasPrefix("Bar 2 is bar 1 again") })
        XCTAssertTrue(try bar("C4:q A3 E3 G3").contains { $0.hasPrefix("Bar 2 is bar 1 again, an octave lower") })
        XCTAssertTrue(try bar("D5:q B4 F4 A4").contains { $0.contains("one step higher") })
        XCTAssertTrue(try bar("C5:q A4 E4 D4").contains { $0.hasPrefix("Bar 2 is bar 1 again, but ends on D") })
        XCTAssertTrue(try bar("C5:q F4 E4 G4").contains { $0.hasPrefix("Bar 2 is bar 1 again, but with F in place of A") })
        XCTAssertTrue(try bar("C5:q A4 E4 G4", "[C5 C6]:q [A4 A5] [E4 E5] [G4 G5]").contains { $0.hasPrefix("Bar 2 is bar 1 again, with only the lower note of each octave") })
        XCTAssertTrue(try bar("[C5 C6]:q [A4 A5] [E4 E5] [G4 G5]").contains { $0.hasPrefix("Bar 2 is bar 1 again, now in octaves") })
        // At other moments, or with two notes changed, it is another bar.
        XCTAssertFalse(try bar("C5:h A4:q G4").contains { $0.contains("bar 1 again") })
        XCTAssertFalse(try bar("C5:q F4 E4 D4").contains { $0.contains("bar 1 again") })
        XCTAssertFalse(try bar("C#4:q A3 E3 G3").contains { $0.contains("octave lower") }, "C♯ is not C an octave lower")
        // A bar far back counts too.
        let far = "C5:q A4 E4 G4 | F4:q. B4:e D4:h | G4:e A4 F5 C4 D4:h | B4:q D4 C5 F4 | E4:h. A4:q | G4:q B4:h A4:q | C5:q A4 E4 G4 | D4:q G4 D5:h"
        let (_, plan) = try made(far, "C3:w | F3 | G3 | C3 | F3 | G3 | C3 | G3")
        XCTAssertTrue(plan.lines.contains { $0.hand == .right && $0.text.hasPrefix("Bar 7 is bar 1 again") }, "\(plan.lines.map(\.text))")
    }

    /// Saying that there is nothing is a claim, and the checker holds it to the notes.
    func testAFalseNothingIsCaught() throws {
        for (id, bars, hand) in [("the-entertainer", 0...3, Hand.right), ("the-entertainer", 4...7, .right), ("night-drive", 0...3, .right), ("minuet-in-g", 12...15, .right), ("minuet-in-g", 12...15, .left), ("clair-de-lune", 0...3, .right), ("fur-elise", 5...8, .left)] {
            let s = try song(id), check = TeachCheck(score: s.numberedScore(handSize: .average), printed: s.printedNames)
            XCTAssertNotNil(check.judge("No simple pattern here", TeachCheck.titles, .init(hand: hand, bars: bars)), "\(id) \(bars)")
            XCTAssertNotNil(check.judge("Two bars at a time", TeachCheck.titles, .init(hand: hand, bars: bars)), "\(id) \(bars)")
            XCTAssertNotNil(check.missed(hand, bars), "\(id) \(bars)")
        }
        let s = try song("the-entertainer"), check = TeachCheck(score: s.numberedScore(handSize: .average))
        XCTAssertNil(check.judge("Only bar 17 is new", TeachCheck.titles, .init(hand: .right, bars: 16...19)))
        XCTAssertNotNil(check.judge("Only bars 17 and 18 are new", TeachCheck.titles, .init(hand: .right, bars: 16...19)), "Bar 18 is bar 17 again")
    }

    func testNothingToSayIsSaid() throws {
        XCTAssertEqual(try left("C3:q A3:e F2 G3:h | B2:e D3 F3:q A2:h | E3:q. G2:e C4:h | F3:e D2:q A3:e B3:h").prefix(2), ["Two bars at a time", "One hand, and then the other."])
    }

    // MARK: Other songs

    func testOddSongsStillHaveTrueLessonsThatEnd() throws {
        let rest = "r:w | r:w | r:w | r:w"
        for (rh, lh) in [(Self.tune, rest), (Self.tune, "C3:w | r:w | r:w | G3:w"), (rest, "C3:q G3 C3 G3 | F3 C4 F3 C4 | G3 D4 G3 D4 | C3 G3 C3 G3"),
                         ("C4:w", "C3:w"), ("C4:w", "r:w"), (twoHandPiece.rh, twoHandPiece.lh)] {
            let (song, plan) = try made(rh, lh)
            XCTAssertNotNil(plan.lessons.last?.steps.last, "\(rh) / \(lh)")
            XCTAssertEqual(plan.lessons.flatMap(\.steps).compactMap(\.songStep).filter { id in !song.steps.contains { $0.id == id } }, [])
        }
        XCTAssertNil(TeachPlan.make(SongEntry(id: "silent", origin: .imported, score: try tiny(rest, rest))), "Nothing to teach: the button is not shown")
    }

    /// Imported files number their bars as they like. Every sentence names its bars, so each needs a number of its own.
    func testBarsWithoutTheirOwnNumbersAreNotTaught() throws {
        func numbered(_ n: [String]) throws -> SongEntry {
            var score = try tiny(Self.tune, "C3:q G3 C3 G3 | F3 C4 F3 C4 | G3 D4 G3 D4 | C3 G3 C3 G3")
            for i in n.indices { score.measures[i].number = n[i] }
            return SongEntry(id: "numbered", origin: .imported, score: score)
        }
        for n in [["1", "2", "2", "3"], ["", "1", "2", "3"], ["1", "2", "bar three", "4"]] { XCTAssertNil(TeachPlan.make(try numbered(n)), "\(n)") }
        for n in [["5", "6", "7", "8"], ["1", "2", "X1", "3"], ["1", "2", "2a", "3"]] {
            let song = try numbered(n)
            XCTAssertEqual(TeachCheck.faults(try XCTUnwrap(TeachPlan.make(song), "\(n)"), song), [], "\(n)")
        }
    }

    /// Made-up songs with notes drawn by lot, few enough to make patterns and near misses: whatever is said of them is true.
    func testSongsDrawnByLot() throws {
        var x: UInt64 = 20_261_225   // a fixed sequence, the same on every machine
        func draw(_ n: Int) -> Int { x ^= x << 13; x ^= x >> 7; x ^= x << 17; return Int(x % UInt64(n)) }
        /// Each bar as strikes: how many keys at once, and how long.
        let kinds: [[(keys: Int, length: String)]] = [
            [(1, "q"), (1, "q"), (1, "q"), (1, "q")], [(1, "h"), (1, "h")], [(1, "e"), (1, "e"), (1, "e"), (1, "e"), (1, "h")],
            [(2, "h"), (2, "h")], [(1, "q"), (2, "q"), (1, "q"), (2, "q")], [(1, "q"), (3, "h.")], [(3, "w")], [(1, "h."), (1, "q")]]
        func hand(_ octave: Int) -> String {
            let names = ["C", "D", "E", "F", "G", "A", "B", "F#", "Bb"]
            var few: [String] = []
            while few.count < 3 + draw(3) { let n = names[draw(9)] + "\(octave)"; if !few.contains(n) { few.append(n) } }
            let used = [kinds[draw(kinds.count)], kinds[draw(kinds.count)]]
            var bars: [String] = []
            for b in 0..<8 {
                if b >= 2, draw(3) == 0 { bars.append(bars[b - 2]); continue }
                bars.append(used[draw(5) / 4].map { strike -> String in
                    var keys: [String] = []
                    while keys.count < strike.keys { let k = few[draw(few.count)]; if !keys.contains(k) { keys.append(k) } }
                    return (keys.count > 1 ? "[" + keys.joined(separator: " ") + "]" : keys[0]) + ":" + strike.length
                }.joined(separator: " "))
            }
            return bars.joined(separator: " | ")
        }
        for _ in 0..<150 {
            let rh = hand(4), lh = hand(3), song = SongEntry(id: "drawn", origin: .imported, score: try tiny(rh, lh))
            let plan = try XCTUnwrap(TeachPlan.make(song))
            XCTAssertEqual(TeachCheck.faults(plan, song), [], "\(rh) / \(lh) \(plan.lines.map(\.text))")
        }
    }

    func testSongsFromChordsUseTheLearnersNames() throws {
        let text = "[Verse]\nEm C G D\nEm C G D\n\n[Chorus]\nC5 G D/F# Em\nC G D D\n"
        var sheet = ChordSheet(name: "Made up", beats: .four, speed: 80)
        sheet.add(ChordText.read(text, beats: .four), to: nil)
        for way in ChordWay.allCases {
            let song = try XCTUnwrap(sheet.preview(way), "\(way)")
            let plan = try XCTUnwrap(TeachPlan.make(song))
            XCTAssertEqual(TeachCheck.faults(plan, song), [], "\(way)")
            XCTAssertTrue(plan.map[0].text.hasSuffix("chords in all: Em, C, G, D, C5, D/F♯."), plan.map[0].text)
            XCTAssertTrue(plan.lessons[0].title.hasPrefix("Verse"), plan.lessons[0].title)
        }
    }

    // MARK: Progress

    func testALessonIsLearnedByTheSongsOwnSteps() throws {
        let s = try song("ode-to-joy"), plan = try XCTUnwrap(TeachPlan.make(s))
        var place = TeachPlace(plan: plan, progress: TeachProgress(), songSteps: [])
        XCTAssertEqual(place.next?.number, 1)
        XCTAssertFalse(place.hasBegun)
        place.open(plan.lessons[0], today: "2026-12-25")
        place.finish(plan.lessons[0].steps[0]); place.finish(plan.lessons[0].steps[1])
        XCTAssertEqual(place.progress.done, ["look.0-3.lh", "find.0-3.lh"])
        XCTAssertEqual(place.opensAt(plan.lessons[0]), 2)
        place.finish(plan.lessons[0].steps[2])
        XCTAssertEqual(place.progress.done.count, 2, "The song's own step is ticked by the song's rules, not here")
        XCTAssertEqual(place.opensAt(plan.lessons[0]), 2)
        place.songSteps = Set(plan.lessons[0].steps.compactMap(\.songStep))
        XCTAssertTrue(place.isDone(plan.lessons[0]), "Its own steps are all passed; the cards need no tick")
        XCTAssertEqual(place.next?.number, 2)
        place.songSteps = Set(s.steps.map(\.id))
        XCTAssertNil(place.next)
        XCTAssertEqual(place.lessonsDone, plan.lessons.count)
    }

    func testANewDayOffersTheLastLessonsPatternOnce() throws {
        let plan = try XCTUnwrap(TeachPlan.make(song("ode-to-joy"))), lesson = plan.lessons[0]
        var place = TeachPlace(plan: plan, progress: TeachProgress(), songSteps: [])
        XCTAssertNil(place.lookBack(today: "2026-12-26"), "Nothing learned yet")
        place.open(lesson, today: "2026-12-25")
        XCTAssertNil(place.lookBack(today: "2026-12-26"), "From memory was not reached")
        place.finish(try XCTUnwrap(lesson.steps.first { $0.kind == .turn }))
        XCTAssertNil(place.lookBack(today: "2026-12-25"), "The same day")
        XCTAssertEqual(place.lookBack(today: "2026-12-26")?.step.id, "turn.0-3.lh")
        place.open(plan.lessons[1], today: "2026-12-26")
        XCTAssertNil(place.lookBack(today: "2026-12-26"))
        XCTAssertNil(place.lookBack(today: "2026-12-27"), "Lesson 2 has nothing to remember")
    }

    func testProgressIsReadLeniently() throws {
        var p = TeachProgress(); p.done = ["look.0-3.lh", "find.0-3.lh"]; p.lesson = "x"; p.day = "2026-12-25"
        XCTAssertEqual(try JSONDecoder().decode(TeachProgress.self, from: JSONEncoder().encode(p)), p)
        XCTAssertEqual(try JSONDecoder().decode(TeachProgress.self, from: Data("{}".utf8)), TeachProgress())
        XCTAssertEqual(try JSONDecoder().decode(TeachProgress.self, from: Data(#"{"done":["a"],"later":{"x":1}}"#.utf8)).done, ["a"])
    }

    /// "Find" and "From memory" as tiny pieces: every chord plays, in order, and points at its box of the strip.
    func testTheTinyPiecesPlayWhatTheStripShows() throws {
        var drills = 0
        for (song, plan) in Self.plans {
            for step in plan.lessons.flatMap(\.steps) where !step.drill.isEmpty {
                drills += 1
                let entry = try XCTUnwrap(step.drillEntry(in: song))
                let strikes = Dictionary(grouping: entry.score.notes) { TeachStep.strike(measure: $0.measureIndex, onset: $0.onset) }
                XCTAssertEqual(strikes.keys.sorted(), Array(step.drill.indices), "\(song.id) \(step.id)")
                for (i, notes) in strikes {
                    XCTAssertEqual(Set(notes.map(\.midi)), Set(step.drill[i].map(\.midi)), "\(song.id) \(step.id)")
                    XCTAssertTrue(notes.allSatisfy { ($0.hand == .left) == (step.hand == .left) })
                }
                XCTAssertTrue(step.drillBox.allSatisfy(step.drillCells.indices.contains))
                XCTAssertFalse(song.steps.contains { $0.id == step.id }, "Its own id, never one of the song's")
            }
        }
        XCTAssertGreaterThan(drills, 150)
    }

    // MARK: The checker

    /// Each word of a sentence that says a fact, changed to a wrong one.
    func wrong(_ s: String) -> [String] {
        var out: [String] = []
        let swaps = ["up": "down", "down": "up", "left": "right", "right": "left", "low": "high", "high": "low", "twice": "four times", "higher": "lower", "lower": "higher", "first": "last", "one": "two", "two": "three", "three": "four", "four": "five", "five": "six"]
        let words = s.components(separatedBy: " ")
        for (i, w) in words.enumerated() {
            let core = w.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:")), tail = w.dropFirst(core.count)
            var new: String?
            if let n = Int(core) { new = "\(n + 1)" }
            else if core.contains("–"), let last = core.split(separator: "–").last.flatMap({ Int($0) }) { new = core.split(separator: "–")[0] + "–\(last + 1)" }
            else if let x = swaps[core] { new = x }
            else if core.count <= 2, let f = core.first, "ABCDEFG".contains(f), core != "A" || i > 0 { new = (f == "G" ? "A" : String(UnicodeScalar(f.unicodeScalars.first!.value + 1)!)) + core.dropFirst() }
            if let new { var v = words; v[i] = new + tail; out.append(v.joined(separator: " ")) }
        }
        return out
    }

    /// The checker is worth something only if it notices: every number, note, hand and direction changed in turn, in ten songs.
    func testAFalseSentenceIsCaught() throws {
        // Changed, and still true: bars 1 to 3 are alike there.
        let stillTrue = ["Bars 19 and 20 are bars 1 and 3 again.", "Bars 21 and 22 are bars 5 and 6 again, and bar 24 is bar 2.",
                         "Bars 19 and 20 are both bar 2 again.", "Bar 10 is bar 3 again, and bars 11 and 13 are bars 9 and 10."]
        var tried = 0
        for id in ["ode-to-joy", "night-drive", "auld-lang-syne", "gymnopedie-1", "minuet-in-g", "hatikvah", "fur-elise", "burgmuller-arabesque", "greensleeves", "prelude-in-c"] {
            let (song, plan) = try XCTUnwrap(Self.plans.first { $0.song.id == id })
            let check = TeachCheck(score: song.numberedScore(handSize: .average), printed: song.printedNames), whole = 0...(song.score.measures.count - 1)
            func expectCaught(_ l: TeachLine, _ caught: (String) -> Bool) {
                for w in wrong(l.text) where !stillTrue.contains(w) { tried += 1; XCTAssertTrue(caught(w), "\(id): “\(l.text)” became “\(w)”") }
            }
            for l in plan.map { expectCaught(l) { check.judge($0, TeachCheck.map + TeachCheck.lines, .init(hand: l.hand, bars: l.hand == nil ? whole : l.bars)) != nil } }
            for s in plan.lessons.flatMap(\.steps) {
                if let l = s.line { expectCaught(l) { check.judge($0, TeachCheck.lines, .init(hand: l.hand, bars: l.bars)) != nil } }
                guard let c = s.card else { continue }
                for l in c.allLines {
                    let about = TeachCheck.About(hand: l.hand, bars: l.bars, strip: c.strip, others: [c.title.text] + c.allLines.map(\.text).filter { $0 != l.text && $0 != c.title.text })
                    expectCaught(l) { l.kind == .move ? check.judgeMove($0, about) != nil : l.kind == .trick ? !check.trick($0, about) : check.judge($0, l.kind == .title ? TeachCheck.titles : TeachCheck.lines, about) != nil }
                }
            }
        }
        XCTAssertGreaterThan(tried, 500)
    }

    func testAPlanPutWrongOnPurposeIsCaught() throws {
        let s = try song("ode-to-joy"), good = try XCTUnwrap(TeachPlan.make(s))
        var plan = good
        plan.lessons[0].steps[0].card!.lines[0].text = "The coordinator likes this bar."
        XCTAssertEqual(TeachCheck.faults(plan, s).map(\.why), ["cannot be read"])
        plan = good; plan.lessons[0].steps[0].card!.strip.removeLast()
        XCTAssertFalse(TeachCheck.faults(plan, s).isEmpty, "The strip stops early")
        plan = good; plan.lessons[0].steps[0].card!.strip[1].label = "F"
        XCTAssertFalse(TeachCheck.faults(plan, s).isEmpty, "A box with the wrong name")
        plan = good; plan.lessons[0].steps[2].songStep = "p1.lh"
        XCTAssertFalse(TeachCheck.faults(plan, s).isEmpty, "Another step of the song")
        plan = good; plan.lessons[0].steps[1].drill[0][0].finger = 3
        XCTAssertFalse(TeachCheck.faults(plan, s).isEmpty, "Another finger")
        plan = good; plan.lessons[0].summary = "Right hand first: two chords, back and forth."
        XCTAssertFalse(TeachCheck.faults(plan, s).isEmpty, "The other hand first")
    }

    // MARK: Speed

    /// Worked out off the main thread and kept, but a page still waits for it.
    func testTheLongestPieceIsWorkedOutQuickly() throws {
        for id in ["the-entertainer", "clair-de-lune", "maple-leaf-rag"] {
            let s = try song(id), t = yardsticks { _ = TeachPlan.make(s) }
            print("teach me: \(id) \(t.count) yardsticks, \(t.seconds) s")
            XCTAssertLessThan(t.count, 60, "\(id): \(t.seconds) s")
        }
    }

    /// An odd file has 64 moments in a bar. The lessons and their check stay quick there too: the check once took a minute,
    /// trying every way to cut the bar in four, and the crash probe's 60 seconds only just let it through.
    func testABarWithVeryManyNotesIsCheckedQuickly() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("tools/crash-probes/odd-overfull-bars.musicxml")
        let read = try ScoreImporter.importFile(data: Data(contentsOf: file), filename: "odd.musicxml")
        let s = SongEntry(id: "odd", origin: .imported, score: read.score, displayXML: read.displayXML)
        let plan = try XCTUnwrap(TeachPlan.make(s))
        let making = yardsticks { _ = TeachPlan.make(s) }, checking = yardsticks { _ = TeachCheck.faults(plan, s) }
        print("teach me: 64 notes in a bar, \(making.count) yardsticks to make, \(checking.count) to check")
        XCTAssertLessThan(making.count, 3, "\(making.seconds) s")
        XCTAssertLessThan(checking.count, 20, "\(checking.seconds) s")
    }

    /// The strip over the keys: every note of every step falls in one box, and the boxes shown always hold it.
    func testTheStripFollowsEveryNote() throws {
        var withStrip = 0
        for (song, plan) in Self.plans {
            for lesson in plan.lessons {
                for step in lesson.steps {
                    guard let strip = plan.strip(for: step, in: lesson) else { continue }
                    withStrip += 1
                    XCTAssertEqual(step.mode, .wait, "The run in time at a lesson's end is without it")
                    if step.drill.isEmpty {
                        XCTAssertEqual(Set(strip.cells.map(\.bar)), Set(step.bars), "\(song.id) \(step.id)")
                        for n in song.score.notes where n.isAttack && !n.isGrace && step.bars.contains(n.measureIndex) {
                            let here = strip.cells.indices.filter { strip.cells[$0].bar == n.measureIndex && strip.cells[$0].onset <= n.onset && n.onset < strip.cells[$0].end }
                            XCTAssertEqual(here.count, 1, "\(song.id) \(step.id) \(n.id)")
                            XCTAssertEqual(strip.index(measure: n.measureIndex, onset: n.onset), here.first)
                        }
                    } else {
                        for i in step.drill.indices { XCTAssertEqual(strip.index(measure: i / 2, onset: i % 2 == 0 ? .zero : Rational(1, 2)), step.drillBox[i]) }
                    }
                    XCTAssertEqual(strip.bars.flatMap { Array($0.cells) }, Array(strip.cells.indices))
                    for room in [150.0, 380, 1100] {
                        for i in strip.cells.indices {
                            let page = strip.page(at: i, room: room, between: 12) { 16 + 11 * Double($0.label.count) }
                            XCTAssertTrue(page.contains { $0.cells.contains(i) })
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(withStrip, 1500)
    }

    func testYourTurn() throws {
        let plan = try XCTUnwrap(Self.plans.first { $0.song.id == "ode-to-joy" }).plan
        let step = try XCTUnwrap(plan.lessons[0].steps.first { $0.kind == .turn })
        var turn = TeachTurn(step)
        let c: Set = [48, 52, 55], g: Set = [47, 50, 55]
        XCTAssertEqual(step.drill.prefix(2).map { Set($0.map(\.midi)) }, [c, g])
        XCTAssertEqual(turn.question, "What comes first?")
        XCTAssertFalse(turn.isFilled(0))
        // The keys go down one after another; the same chord an octave higher is not a wrong try.
        XCTAssertEqual(turn.hear([48]), .nothing)
        XCTAssertEqual(turn.hear([]), .nothing)
        XCTAssertEqual(turn.hear([60, 64, 67]), .elsewhere)
        XCTAssertEqual(turn.hear([]), .nothing)
        XCTAssertEqual(turn.hear(c), .right)
        XCTAssertTrue(turn.isFilled(0)); XCTAssertFalse(turn.isFilled(1))
        XCTAssertEqual(turn.question, "What comes after C?")
        // Held on is no answer. A wrong try counts once, however many keys; after two the answer is shown.
        XCTAssertEqual(turn.hear(c), .nothing)
        XCTAssertEqual(turn.hear([55]), .nothing, "The thumb may stay")
        XCTAssertEqual(turn.hear([55, 53]), .wrong)
        XCTAssertEqual(turn.hear([55, 53, 57]), .nothing)
        XCTAssertEqual(turn.hear([55]), .nothing)
        XCTAssertFalse(turn.isShown)
        XCTAssertEqual(turn.hear([55, 53]), .shown)
        XCTAssertTrue(turn.isShown && turn.isFilled(1))
        XCTAssertEqual(turn.answer, "It is G: B, D and G.")
        XCTAssertEqual(turn.hear([]), .nothing)
        XCTAssertEqual(turn.hear(g), .right)
        XCTAssertFalse(turn.isShown)
        // Every turn of every song can be played to its end, and its questions say something.
        for (song, plan) in Self.plans {
            for step in plan.lessons.flatMap(\.steps) where step.kind == .turn {
                var turn = TeachTurn(step)
                for (i, keys) in step.drill.enumerated() {
                    XCTAssertFalse(turn.question.isEmpty || turn.answer.isEmpty)
                    _ = turn.hear([])
                    XCTAssertEqual(turn.hear(Set(keys.map(\.midi))), i + 1 == step.drill.count ? .finished : .right, "\(song.id) \(step.id) \(i)")
                }
                XCTAssertTrue(turn.isFinished)
            }
        }
    }

    /// As with the song's steps and By heart: what is saved belongs to one version of the notes. Lessons whose notes did
    /// not change stay learned, as their steps' ticks come along; the lesson with the changed chord starts again.
    func testChangedChordsStartTheirLessonAgain() throws {
        var p = AppProgress()
        let id = try XCTUnwrap(p.finishChordSong("a", sheet: .example, way: .held)), song = try XCTUnwrap(p.chordSongs["a"]?.entry()), plan = try XCTUnwrap(TeachPlan.make(song))
        XCTAssertGreaterThan(plan.lessons.count, 2)
        p.songs[id] = SongProgress(songId: id)
        p.songs[id]!.completedSteps = Set(song.steps.map(\.id))
        var place = TeachPlace(plan: plan, progress: TeachProgress(), songSteps: p.songs[id]!.completedSteps)
        XCTAssertNil(place.next)
        var sheet = ChordSheet.example
        sheet.parts[0].boxes[0] = ChordSheet.Box("Dm")
        let after = try XCTUnwrap(p.finishChordSong("a", sheet: sheet, way: .held)), changed = try XCTUnwrap(p.chordSongs["a"]?.entry())
        XCTAssertNotEqual(after, id)
        place = TeachPlace(plan: try XCTUnwrap(TeachPlan.make(changed)), progress: TeachProgress(), songSteps: p.songs[after]?.completedSteps ?? [])
        XCTAssertEqual(place.next?.number, 1, "The changed chord is in the first part")
        XCTAssertTrue(place.plan.lessons.dropFirst().dropLast().contains { place.isDone($0) }, "What did not change is still learned")
    }
}
