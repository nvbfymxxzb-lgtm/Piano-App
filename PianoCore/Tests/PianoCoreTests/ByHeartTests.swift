import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine

/// "Learn it by heart": the rules in docs/BY-HEART.md, Part 2.
final class ByHeartTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    private let day = "2026-12-24", later = "2026-12-26"

    // MARK: Helpers

    /// A piece whose bars all differ, cut into phrases of these lengths.
    private func piece(_ lengths: [Int], left: Bool = true) throws -> ByHeartPlan {
        let steps = ["C", "D", "E", "F", "G", "A", "B"]
        let n = lengths.reduce(0, +)
        let rh = (0..<n).map { "\(steps[$0 % 7])4:q \(steps[($0 / 7) % 7])5 \(steps[($0 / 49) % 7])4 G4" }.joined(separator: " | ")
        let lh = (0..<n).map { left ? "\(steps[$0 % 7])3:h \(steps[($0 / 7) % 7])2" : "r:w" }.joined(separator: " | ")
        return ByHeartPlan(score: try tiny(rh, lh), phrases: ranges(lengths))
    }
    private func ranges(_ lengths: [Int]) -> [ClosedRange<Int>] {
        var at = 0
        return lengths.map { n in defer { at += n }; return at...(at + n - 1) }
    }
    private func session(_ plan: ByHeartPlan, _ progress: ByHeartProgress = ByHeartProgress(), today: String? = nil) throws -> ByHeartSession {
        try XCTUnwrap(ByHeartSession(plan: plan, progress: progress, today: today ?? day))
    }
    /// A time through with a wrong key in each of these bars (more than a slip for a short part).
    private func report(wrong: [Int] = [], result: AttemptResult? = nil, rewound: Bool = false, scored: Int = 40) -> AttemptReport {
        let e = wrong.map { Evaluation(classification: .wrongPitch, measureIndex: $0) }
        let allowed = Evaluator.slipAllowance(scoredNotes: scored)
        return AttemptReport(mode: .wait, evaluations: e, scoredCount: scored, matchedCount: scored, missedCount: 0, extraCount: 0, wrongCount: wrong.count,
                             onTimeCount: scored, excludedCount: 0, assisted: false, result: result ?? (wrong.count <= allowed ? .pass : .fail),
                             troubleMeasures: wrong, meanOnsetErrorUs: nil, rewound: rewound)
    }
    @discardableResult
    private func go(_ s: inout ByHeartSession, wrong: [Int] = [], show: [Int] = [], today: String? = nil) -> ByHeartSession.Outcome {
        s.begin()
        for b in show { s.show(bar: b) }
        return s.finish(report(wrong: wrong), today: today ?? day)
    }

    // MARK: Parts

    func testThePartsComeInOrder() throws {
        let plan = try piece([4, 4, 4])
        XCTAssertEqual(plan.parts.map(\.id), ["0-3", "4-7", "0-7", "8-11", "4-11", "0-11"])
        XCTAssertEqual(plan.parts.map(plan.title), ["Phrase 1", "Phrase 2", "Phrases 1 and 2", "Phrase 3", "Phrases 2 and 3", "The whole piece"])
    }

    func testAShortPieceHasNoPartTwice() throws {
        XCTAssertEqual(try piece([4]).parts.map(\.kind), [.whole])
        XCTAssertEqual(try piece([4, 4]).parts.map(\.kind), [.phrase(0), .phrase(1), .whole], "Two phrases joined are the whole piece")
    }

    func testAPhraseThatComesBackIsLearnedOnce() throws {
        let a = "C4:q D4 E4 F4 | G4 F4 E4 D4", b = "E4:h G4 | A4:h B4"
        let left = "C3:w | G2:w | F3:w | E3:w | C3:w | G2:w | C3:w | G2:w"
        let plan = ByHeartPlan(score: try tiny([a, b, a, a].joined(separator: " | "), left), phrases: ranges([2, 2, 2, 2]))
        XCTAssertEqual(plan.phrases.map(\.sameAs), [nil, nil, 0, 0])
        XCTAssertEqual(plan.parts.map(\.kind), [.phrase(0), .phrase(1), .joined(1), .joined(2), .joined(3), .whole])
        var s = try session(plan)
        while s.part.kind == .phrase(0) { if go(&s).change == .known { s.goOn() } }
        XCTAssertEqual(s.progress.knownPhrases(in: plan), 3)
        XCTAssertEqual(plan.sameLine(phrase: 2), "Phrase 3 is phrase 1 again, so you learn it there.")
        s.go(toPhrase: 3)
        XCTAssertEqual(s.part.kind, .phrase(0))
        // The same tune over another left hand is new music.
        let other = ByHeartPlan(score: try tiny([a, b, a, a].joined(separator: " | "), "C3:w | G2:w | F3:w | E3:w | E3:w | G2:w | C3:w | G2:w"), phrases: ranges([2, 2, 2, 2]))
        XCTAssertEqual(other.phrases.map(\.sameAs), [nil, nil, nil, 0])
    }

    func testThePlanAgreesWithHowThePieceIsBuilt() {
        for song in Self.pack.songs {
            let plan = ByHeartPlan(song)
            guard plan.phrases.map(\.bars) == song.phrases else { continue }   // Phrases with nothing to play were joined.
            for (i, part) in PieceOutline.make(song).parts.enumerated() {
                if case .same(let first) = part.kind { XCTAssertEqual(plan.phrases[i].sameAs, first, "\(song.id), phrase \(i + 1)") }
                else { XCTAssertNil(plan.phrases[i].sameAs, "\(song.id), phrase \(i + 1)") }
            }
        }
    }

    func testAPhraseWithNothingToPlayGoesWithItsNeighbour() throws {
        let score = try tiny("r:w | C4:w | D4:w | r:w | r:w | E4:w")
        XCTAssertEqual(ByHeartPlan(score: score, phrases: [0...0, 1...2, 3...4, 5...5]).phrases.map(\.bars), [0...4, 5...5])
        XCTAssertEqual(ByHeartPlan(score: score, phrases: []).phrases.map(\.bars), [0...5], "No phrases: the piece is one")
        XCTAssertTrue(ByHeartPlan(score: try tiny("r:w | r:w"), phrases: [0...1]).parts.isEmpty)
        XCTAssertNil(ByHeartSession(plan: ByHeartPlan(score: try tiny("r:w | r:w"), phrases: [0...1]), today: day))
    }

    func testAPickupBelongsToTheFirstPhrase() throws {
        let score = try tiny("G4:q | C5:q D5 E5 F5 | G5:w | A5:w | B5:w", "r:q | C3:w | D3:w | E3:w | F3:w", pickup: true)
        let plan = ByHeartPlan(score: score, phrases: [1...2, 3...4])
        XCTAssertEqual(plan.phrases.map(\.bars), [0...2, 3...4])
        XCTAssertEqual(plan.name([0]), "The opening notes")
        XCTAssertEqual(plan.name([0, 1]), "Bar \(score.measures[1].number) and the opening notes")
    }

    // MARK: Fading (rules 1 and 2)

    func testAPhraseFadesInAtMostFourGoesFromItsEnd() throws {
        for length in 1...8 {
            var s = try session(try piece([length, 4]))
            XCTAssertTrue(s.hidden.isEmpty, "A phrase starts with every bar shown")
            var goes = 0
            while !s.hidesEverything {
                let before = s.hidden
                guard case .hid(let new) = go(&s).change else { return XCTFail("A clean time through hides more") }
                goes += 1
                XCTAssertEqual(new.count, min((length + 3) / 4, length - before.count))
                XCTAssertEqual(s.hidden, Set((length - s.hidden.count)..<length), "From the end backwards")
                XCTAssertTrue(before.isSubset(of: s.hidden))
            }
            XCTAssertLessThanOrEqual(goes, 4)
            XCTAssertEqual(go(&s).change, .known)
        }
    }

    func testTheFirstBarFadesAfterOneTimeThrough() throws {
        var s = try session(try piece([4, 4]))
        let o = go(&s)
        XCTAssertEqual(o.change, .hid([3]))
        XCTAssertEqual(o.line, "Right! Bar 4 is hidden now.")
    }

    /// What the scripted runs in the cloud build expect of the real song (`by-heart-learn`, `-again`, `-slip`).
    func testOdeToJoyFadesAsTheCloudRunsExpect() throws {
        let plan = ByHeartPlan(try XCTUnwrap(Self.pack.songs.first { $0.id == "ode-to-joy" }))
        var s = try session(plan), seen: [[Int]] = []
        repeat { seen.append(s.hidden.sorted()) } while go(&s).change != .known
        XCTAssertEqual(seen, [[], [3], [2, 3], [1, 2, 3], [0, 1, 2, 3]])
        XCTAssertEqual(s.nextTitle, "Next: phrase 2")
        XCTAssertEqual(s.progress.line(in: plan), "By heart: 1 of 4 phrases")
        let again = try session(plan, s.progress)
        XCTAssertEqual(again.title, "Phrase 2")
        XCTAssertTrue(again.hidden.isEmpty && !again.goal.isCheck)
        var slip = try session(plan)
        slip.hideAll()
        XCTAssertEqual(go(&slip, wrong: [1]).line, "Bar 2 is back. Once more.")
        XCTAssertEqual(slip.part.bars.filter { !slip.hidden.contains($0) }, [1])
    }

    func testAMistakeInAHiddenBarBringsItBack() throws {
        var s = try session(try piece([4, 4]))
        go(&s); go(&s)
        XCTAssertEqual(s.hidden, [2, 3])
        let o = go(&s, wrong: [0, 3])
        XCTAssertEqual(o.change, .back([3]))
        XCTAssertEqual(o.line, "Bar 4 is back. Once more.")
        XCTAssertEqual(s.hidden, [2])
        XCTAssertEqual(go(&s).change, .hid([3]), "Played right, it fades again")
    }

    func testAMistakeInABarThatWasShowingChangesNothing() throws {
        var s = try session(try piece([4, 4]))
        go(&s)
        let o = go(&s, wrong: [1])
        XCTAssertEqual(o.change, .nothing)
        XCTAssertEqual(o.line, "Nearly. Look at bar 2 and play it again.")
        XCTAssertEqual(s.hidden, [3])
    }

    func testABarShownOnTheWayIsShownNextTime() throws {
        var s = try session(try piece([4, 4]))
        s.hideAll()
        XCTAssertEqual(go(&s, show: [1]).change, .back([1]))
        XCTAssertEqual(s.hidden, [0, 2, 3])
        XCTAssertEqual(go(&s).change, .hid([1]))
        XCTAssertEqual(go(&s).change, .known)
    }

    func testAJoinedPartAndTheWholePieceStartHidden() throws {
        var s = try session(try piece([2, 2, 2]))
        for part in s.plan.parts {
            s.go(to: part)
            if case .phrase = part.kind { XCTAssertTrue(s.hidden.isEmpty) } else { XCTAssertTrue(s.hidesEverything, part.id) }
        }
    }

    // MARK: Known (rule 3)

    func testOnlyACleanTimeFromMemoryMakesAPartKnown() throws {
        var s = try session(try piece([4, 4]))
        for _ in 0..<4 { XCTAssertNotEqual(go(&s).change, .known) }
        XCTAssertTrue(s.hidesEverything)
        XCTAssertEqual(go(&s, wrong: [2]).change, .back([2]), "One slip is too many for a phrase")
        XCTAssertEqual(go(&s).change, .hid([2]))
        let o = go(&s)
        XCTAssertEqual(o.change, .known)
        XCTAssertTrue(o.change.stops)
        XCTAssertEqual(o.title, "Phrase 1 by heart")
        XCTAssertEqual(o.detail, "You played bars 1–4 from memory.")
        XCTAssertEqual(s.nextTitle, "Next: phrase 2")
        XCTAssertEqual(s.progress.known, ["0-3": day])
        XCTAssertNil(s.progress.hidden["0-3"])
        s.go(to: s.part)
        XCTAssertTrue(s.hidesEverything, "Once more is from memory too")
    }

    func testAnOrdinaryPassIsEnoughForTheWholePiece() throws {
        let plan = try piece([4, 4, 4])
        var s = try session(plan)
        s.go(to: try XCTUnwrap(plan.whole))
        XCTAssertEqual(go(&s, wrong: [1, 2, 3]).change, .back([1, 2, 3]), "Too many slips to pass")
        XCTAssertEqual(go(&s, wrong: [7]).change, .hid([1, 2, 3]), "A pass with a slip hides them again")
        let o = go(&s, wrong: [7, 9])
        XCTAssertEqual(o.change, .known)
        XCTAssertEqual(s.progress.knownPhrases(in: plan), 3)
        XCTAssertEqual(s.progress.line(in: plan), "You know it by heart")
        XCTAssertNil(s.nextPart)
        // The one phrase of a short piece has to be right, like any phrase.
        var short = try session(try piece([4]))
        short.hideAll()
        XCTAssertEqual(go(&short, wrong: [1]).change, .back([1]))
    }

    func testAPieceTheAppCannotFullyGradeCanStillBeKnown() throws {
        let plan = try piece([2, 2, 2])
        var s = try session(plan)
        s.go(to: try XCTUnwrap(plan.whole))
        s.begin()
        XCTAssertEqual(s.finish(report(result: .inconclusive), today: day).change, .known)
    }

    // MARK: Times that change nothing (rules 4 and 7)

    func testStoppingGoingBackAndADroppedPianoChangeNothing() throws {
        var s = try session(try piece([4, 4]))
        go(&s)
        let before = s.progress
        s.begin(); s.show(bar: 3); s.stop()
        XCTAssertEqual(s.covered(), [3])
        s.begin()
        XCTAssertEqual(s.finish(report(result: .interrupted), today: day).change, .nothing)
        s.begin()
        XCTAssertEqual(s.finish(report(wrong: [3], result: .inconclusive, rewound: true), today: day).change, .nothing)
        XCTAssertEqual(s.hidden, [3])
        XCTAssertEqual(s.progress, before)
    }

    func testShowTheMusicStopsTheFading() throws {
        var s = try session(try piece([4, 4]))
        go(&s)
        s.showMusic()
        XCTAssertTrue(s.covered().isEmpty)
        XCTAssertEqual(go(&s).change, .nothing)
        s.begin()
        s.hideAgain()
        XCTAssertEqual(s.covered(), [3])
        XCTAssertEqual(s.finish(report(), today: day).change, .nothing, "It was showing for some of the time")
        XCTAssertEqual(go(&s).change, .hid([2]))
        s.begin(); s.showMusic()
        XCTAssertEqual(s.finish(report(), today: day).change, .nothing)
    }

    func testHideAllHidesThePartAtOnce() throws {
        var s = try session(try piece([4, 4]))
        s.hideAll()
        XCTAssertTrue(s.hidesEverything)
        XCTAssertEqual(go(&s).change, .known)
    }

    // MARK: Hands (rule 5)

    func testOneHandFadesAndTicksNothing() throws {
        var s = try session(try piece([4, 4]))
        go(&s)
        s.choose(hand: .left)
        XCTAssertTrue(s.hidden.isEmpty, "A change of hand starts the fading again")
        for _ in 0..<4 { go(&s) }
        XCTAssertTrue(s.hidesEverything)
        let o = go(&s)
        XCTAssertEqual(o.change, .nothing)
        XCTAssertEqual(o.line, "Your left hand knows it. Now try both hands.")
        XCTAssertTrue(s.progress.known.isEmpty)
        s.choose(hand: .both)
        XCTAssertTrue(s.hidden.isEmpty)
    }

    func testThePiecesOnlyHandCounts() throws {
        var s = try session(try piece([2, 2], left: false))
        s.choose(hand: .right)
        s.hideAll()
        XCTAssertEqual(go(&s).change, .known)
        s.choose(hand: .left)
        XCTAssertFalse(s.counts)
    }

    // MARK: Another day (rule 6)

    /// Phrases 1 to `n` known on `day`.
    private func knowing(_ n: Int, _ plan: ByHeartPlan) throws -> ByHeartProgress {
        var p = ByHeartProgress()
        for i in 0..<n { p.known[try XCTUnwrap(plan.partTeaching(phrase: i)).id] = day }
        return p
    }

    func testAnotherDayStartsWithACheck() throws {
        let plan = try piece([2, 2, 2, 2])
        var p = try knowing(2, plan)
        p.known["6-7"] = day
        XCTAssertFalse(try session(plan, p).goal.isCheck, "Not on the same day")
        var s = try session(plan, p, today: later)
        XCTAssertTrue(s.goal.isCheck)
        XCTAssertEqual(s.part.range, 0...3, "Up to the first phrase not known")
        XCTAssertEqual(s.title, "Phrases 1–2 again")
        XCTAssertTrue(s.hidesEverything)
        let o = go(&s, today: later)
        XCTAssertEqual(o.change, .checked(again: []))
        XCTAssertEqual(o.title, "Still by heart")
        XCTAssertEqual(s.progress.known["2-3"], later)
        XCTAssertEqual(s.nextTitle, "Next: phrases 1 and 2 together")
        XCTAssertFalse(try session(plan, s.progress, today: later).goal.isCheck, "Once a day")
    }

    func testAForgottenPhraseComesBackWithOnlyThoseBarsShowing() throws {
        let plan = try piece([4, 4, 4])
        var s = try session(plan, try knowing(2, plan), today: later)
        let o = go(&s, wrong: [5], show: [6], today: later)
        XCTAssertEqual(o.change, .checked(again: [1]))
        XCTAssertEqual(o.title, "Most of it is still there")
        XCTAssertEqual(o.detail, "Next, phrase 2 again, with a few bars showing.")
        XCTAssertEqual(s.progress.known, ["0-3": later])
        s.goOn()
        XCTAssertEqual(s.part.kind, .phrase(1))
        XCTAssertEqual(s.hidden, [4, 7])
        XCTAssertEqual(try session(plan, s.progress, today: later).part.kind, .phrase(1), "And after the app is opened again")
        XCTAssertEqual(go(&s, today: later).change, .hid([5, 6].suffix(1).map { $0 }))
    }

    func testAMistakeInARepeatedPhraseGoesBackToWhereItIsLearned() throws {
        let a = "C4:q D4 E4 F4 | G4 F4 E4 D4", b = "E4:h G4 | A4:h B4"
        let plan = ByHeartPlan(score: try tiny([a, b, a].joined(separator: " | ")), phrases: ranges([2, 2, 2]))
        var s = try session(plan, try knowing(3, plan), today: later)
        XCTAssertEqual(go(&s, wrong: [5], today: later).change, .checked(again: [0]))
        XCTAssertEqual(s.progress.hidden["0-1"], [0], "Bar 6 is bar 2 again")
    }

    func testACheckOfTheWholePieceMayHaveASlip() throws {
        let plan = try piece([2, 2, 2])
        var s = try session(plan)
        s.go(to: try XCTUnwrap(plan.whole))
        go(&s)
        var checked = try session(plan, s.progress, today: later)
        XCTAssertEqual(checked.title, "The whole piece again")
        XCTAssertEqual(go(&checked, wrong: [3], today: later).change, .checked(again: []))
        XCTAssertTrue(checked.progress.knowsWhole(plan))
        checked = try session(plan, s.progress, today: later)
        XCTAssertEqual(go(&checked, wrong: [3, 3, 3], today: later).change, .checked(again: [1]))
        XCTAssertFalse(checked.progress.knowsWhole(plan))
        XCTAssertEqual(checked.progress.knownPhrases(in: plan), 2)
    }

    func testACheckCanBeLeftOrPlayedWithOneHand() throws {
        let plan = try piece([2, 2, 2])
        let p = try knowing(1, plan)
        var s = try session(plan, p, today: later)
        s.choose(hand: .right)
        XCTAssertEqual(go(&s, wrong: [0], today: later).change, .nothing)
        XCTAssertEqual(s.progress.known, p.known)
        s.go(toPhrase: 1)
        XCTAssertFalse(s.goal.isCheck)
        XCTAssertTrue(try session(plan, s.progress, today: later).goal.isCheck, "Still offered next time")
    }

    // MARK: What is covered

    func testAFinishedBarShowsItsNotesUnlessTheyAreStillToCome() throws {
        var s = try session(try piece([4, 4]))
        s.hideAll()
        XCTAssertEqual(s.covered(ahead: [0, 1, 2, 3]), [0, 1, 2, 3])
        XCTAssertEqual(s.covered(ahead: [2, 3]), [2, 3])
        s.show(bar: 2)
        XCTAssertEqual(s.covered(ahead: [2, 3]), [3])
        XCTAssertEqual(s.covered(ahead: [1, 2, 3]), [1, 3], "Going back hides the bar again")
        // Bars 1 and 3 are the same: bar 1 would give bar 3 away.
        var same = try session(ByHeartPlan(score: try tiny("C4:w | D4:w | C4:w | E4:w"), phrases: [0...3]))
        same.hideAll()
        XCTAssertEqual(same.covered(ahead: [1, 2, 3]), [0, 1, 2, 3])
        XCTAssertEqual(same.covered(ahead: [3]), [3])
    }

    func testTheSameMusicElsewhereOnThePageIsHiddenToo() throws {
        let plan = ByHeartPlan(score: try tiny("C4:w | D4:w | E4:w | D4:w | F4:w | G4:w", "C3:w | G2:w | A2:w | F2:w | C3:w | G2:w"), phrases: ranges([2, 2, 2]))
        var s = try session(plan)
        go(&s)
        XCTAssertEqual(s.hidden, [1])
        XCTAssertEqual(s.covered(), [1, 3, 5], "Bar 4 has its right hand, bar 6 its left")
        s.show(bar: 1)
        XCTAssertEqual(s.covered(), [])
        // What still stands in a bar that is showing is no secret.
        let bass = ByHeartPlan(score: try tiny("C4:w | D4:w | E4:w | F4:w", "C3:w | C3:w | C3:w | C3:w"), phrases: ranges([2, 2]))
        var t = try session(bass)
        go(&t)
        XCTAssertEqual(t.covered(), [1])
        t.hideAll()
        XCTAssertEqual(t.covered(), [0, 1, 2, 3])
    }

    func testABarThatShouldShowStaysEvenWhenItEqualsAHiddenOne() throws {
        var s = try session(ByHeartPlan(score: try tiny("C4:w | D4:w | C4:w | E4:w"), phrases: [0...3]))
        go(&s); go(&s)
        XCTAssertEqual(s.hidden, [2, 3])
        XCTAssertEqual(s.covered(), [2, 3])
        for at in 0...3 { XCTAssertFalse(s.covered(ahead: Set(at...3)).contains(0), "Bar 1 is still to be learned, bar 3 is the same") }
    }

    func testRepeatSigns() throws {
        var score = try tiny("C4:w | D4:w | E4:w | F4:w")
        score.measures[1].repeatEnd = true
        let plan = ByHeartPlan(score: score, phrases: ranges([2, 2]))
        XCTAssertEqual(plan.parts.map(\.bars), [[0, 1], [2, 3], [0, 1, 2, 3]])
        score.measures[1].repeatEnd = false; score.measures[2].repeatEnd = true
        XCTAssertEqual(ByHeartPlan(score: score, phrases: ranges([2, 2])).parts[1].bars, [2, 0, 1, 3], "The repeat plays bars 1 and 2 again")
    }

    // MARK: The mistakes come from the real graders

    func testAWrongKeyCountsForTheBarWhereTheMusicStood() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5", "C3:w | G2:w")
        let plan = ByHeartPlan(score: score, phrases: [0...1])
        let t = score.timeline(passage: score.wholePassage)
        var events = play(t)
        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: 90, velocity: 70, timeUs: 2_700_000))
        events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: 90, velocity: 0, timeUs: 2_750_000))
        events = renumber(events)
        var wait = WaitModeSession(timeline: t, hand: .both, tolerances: Tolerances())
        for e in events { _ = wait.handle(e) }
        for r in [wait.report(), RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events)] {
            XCTAssertEqual(r.mistakeCount, 1, "\(r.mode)")
            XCTAssertEqual(ByHeartSession.mistakes(r, in: plan.parts[0]), [1], "\(r.mode)")
        }
    }

    // MARK: The practice screen

    func testWhereATimeThroughStands() throws {
        // Bars 1 and 2 with a repeat sign, then bar 3.
        let xml = try tiny("C4:w | D4:w | E4:w", "C3:w | C3:w | C3:w")
        var score = xml
        score.measures[1].repeatEnd = true
        let t = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        XCTAssertEqual(t.measureIndexes, [0, 1, 0, 1, 2])
        let place = ByHeartPlace(t)
        let starts = t.measureStartsUs
        XCTAssertEqual(starts.map { place.occurrence(atUs: $0) }, [0, 1, 2, 3, 4])
        XCTAssertEqual(place.occurrence(atUs: starts[3] + 1), 3)
        XCTAssertEqual(place.occurrence(atUs: starts[3] - 1), 2)
        XCTAssertEqual(place.occurrence(atUs: starts[3] - 1, bar: 1), 3, "A grace note just before the bar line")
        XCTAssertEqual(place.occurrence(atUs: -5), 0)
        XCTAssertEqual(place.occurrence(atUs: .max), 4)
        XCTAssertEqual(place.ahead(from: 1), [0, 1, 2], "Bar 1 comes again")
        XCTAssertEqual(place.ahead(from: 3), [1, 2])
        XCTAssertEqual(place.bar(2), 0)
    }

    func testTheLinesOnTheScreen() throws {
        let plan = try piece([4, 4])
        var s = try session(plan)
        XCTAssertEqual(s.openingLine, "Press Start and play phrase 1. Each time you play it right, a little more of the music fades.")
        XCTAssertNil(s.line(entering: 0, hidden: false, afterHidden: false))
        go(&s)
        XCTAssertEqual(s.openingLine, "Press Start. You play bar 4 from memory. If you get stuck, tap a bar to see it.")
        XCTAssertEqual(s.line(entering: 3, hidden: true, afterHidden: false), "Bar 4, from memory.")
        XCTAssertEqual(s.line(entering: 0, hidden: false, afterHidden: true), "Bar 1, with the music.")
        s.begin(); s.show(bar: 3)
        XCTAssertEqual(s.line(entering: 3, hidden: false, afterHidden: true), "Here is bar 4. It fades again once you have it.")
        s.stop(); s.hideAll()
        XCTAssertEqual(s.openingLine, "Phrase 1, all from memory. Press Start. If you get stuck, tap a bar to see it.")
        s.showMusic()
        XCTAssertEqual(s.openingLine, "All the music shows, and none of it fades. Press Hide it again to go on by heart.")
        s.hideAgain(); go(&s)
        XCTAssertEqual(try session(plan, s.progress, today: later).openingLine, "You knew phrase 1. See if it is still there: press Start and play from memory.")
    }

    func testAHandThatRestsInThePartIsSaid() throws {
        let score = try tiny("C4:w | D4:w | E4:w | F4:w", "r:w | r:w | C3:w | C3:w")
        var s = try session(ByHeartPlan(score: score, phrases: ranges([2, 2])))
        XCTAssertTrue(s.hasNotes(in: score))
        s.choose(hand: .left)
        XCTAssertFalse(s.hasNotes(in: score))
        XCTAssertEqual(s.restsLine, "Your left hand rests in phrase 1. Choose the other hand, or both.")
        s.go(toPhrase: 1)
        XCTAssertTrue(s.hasNotes(in: score))
    }

    // MARK: Saving

    func testWhatIsSavedComesBack() throws {
        let plan = try piece([4, 4, 4])
        var s = try session(plan)
        s.hideAll(); go(&s); s.goOn(); go(&s); go(&s)
        let data = try JSONEncoder().encode(s.progress)
        let back = try JSONDecoder().decode(ByHeartProgress.self, from: data)
        XCTAssertEqual(back, s.progress)
        XCTAssertEqual(back.line(in: plan), "By heart: 1 of 3 phrases")
        let reopened = try session(plan, back)
        XCTAssertEqual(reopened.part.kind, .phrase(1))
        XCTAssertEqual(reopened.hidden, [6, 7])
        XCTAssertEqual(try JSONDecoder().decode(ByHeartProgress.self, from: Data("{}".utf8)), ByHeartProgress())
    }

    func testItIsSavedWithTheRestAndADamagedSongLosesOnlyItself() throws {
        var p = AppProgress()
        var s = try session(try piece([4, 4]))
        s.hideAll(); go(&s)
        p.byHeart["ode-to-joy"] = s.progress; p.byHeart["fur-elise"] = s.progress
        let data = try ProgressStore.encodeBackup(p)
        XCTAssertEqual(try ProgressStore.decodeBackup(data), p)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var songs = try XCTUnwrap(json["byHeart"] as? [String: Any])
        songs["fur-elise"] = ["known": 3]
        json["byHeart"] = songs
        let read = try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(read.progress.byHeart, ["ode-to-joy": s.progress])
        XCTAssertEqual(read.lost, ["byHeart/fur-elise"])
        json["byHeart"] = nil
        XCTAssertEqual(try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: json)).lost, [])
    }

    func testBarsThatAreNotInTheSongAreIgnored() throws {
        var p = ByHeartProgress()
        p.known["90-95"] = day; p.hidden["0-3"] = [3, 40, -2]; p.current = "77-80"
        let s = try session(try piece([4, 4]), p, today: later)
        XCTAssertEqual(s.hidden, [3])
        XCTAssertEqual(s.progress.knownPhrases(in: s.plan), 0)
    }

    // MARK: Every song

    func testEverySongCanBeLearnedToTheEnd() throws {
        for song in Self.pack.songs {
            let plan = ByHeartPlan(song)
            XCTAssertEqual(plan.phrases.flatMap { Array($0.bars) }, Array(0..<song.score.measures.count), song.id)
            XCTAssertEqual(Set(plan.parts.map(\.id)).count, plan.parts.count, "\(song.id): a part twice")
            let attacks = Set(song.score.notes.filter(\.isAttack).map(\.measureIndex))
            var s = try session(plan), rounds = 0, seen: [String] = []
            while !s.progress.knowsWhole(plan), rounds < plan.parts.count * 5 + 1 {
                XCTAssertTrue(s.part.bars.contains(where: attacks.contains), "\(song.id): nothing to play in \(s.part.id)")
                rounds += 1
                let o = go(&s)
                if o.change == .known {
                    seen.append(s.part.id)
                    if s.nextPart == nil { break }
                    s.goOn()
                }
            }
            XCTAssertEqual(seen, plan.parts.map(\.id), "\(song.id): every part, once, in order")
            XCTAssertNil(s.nextPart, song.id)
            XCTAssertEqual(s.progress.knownPhrases(in: plan), plan.phrases.count, song.id)
            // From any part there is a way on, whatever was learned before it.
            for part in plan.parts {
                var one = try session(plan)
                one.go(to: part); one.hideAll()
                XCTAssertEqual(go(&one).change, .known, song.id)
                XCTAssertEqual(one.nextPart == nil, plan.isLongWhole(part) || plan.parts.count == 1, "\(song.id), after \(part.id)")
            }
        }
    }

    func testThePlanIsQuickToMake() {
        let song = Self.pack.songs.max { $0.score.notes.count < $1.score.notes.count }!
        let t = yardsticks { _ = ByHeartPlan(song) }
        XCTAssertLessThan(t.count, 3, "\(song.id): \(t.seconds) s")
    }
}
