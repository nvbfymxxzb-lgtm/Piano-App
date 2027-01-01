import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// The hand lines above the keys are true, about the notes due now, and useful (docs/CAPTION-AUDIT.md). `CaptionCheck`
/// reads them as the learner does. Automated, from the draft finger numbers: nobody has checked them at the piano.
final class CaptionTests: XCTestCase {
    /// Loaded once: XCTest makes one of these for each test before it starts.
    static let bundled = ContentPack.loadBundled()
    var pack: ContentPack { Self.bundled }

    func song(_ id: String) throws -> SongEntry { try XCTUnwrap(pack.songs.first { $0.id == id }, id) }

    /// "F4/1 A4/2: Right hand: …" at each moment of these bars (as numbered in the music), and at the end.
    func shown(_ piece: SongEntry, _ first: String, _ last: String, _ hand: HandSelection = .right, tempo: Int? = nil) throws -> [CaptionCheck.Moment] {
        let bars = piece.score.measures
        let a = try XCTUnwrap(bars.firstIndex { $0.number == first }), b = try XCTUnwrap(bars.firstIndex { $0.number == last })
        let all = CaptionAudit(piece: piece).shown(.init(measures: a...b, hand: hand, tempoPercent: tempo)).hands
        return try XCTUnwrap(all.first { ($0.hand == .right) == (hand != .left) }).moments
    }

    /// A made-up line for the right hand with these finger numbers; notes past the last of them get none.
    func madeUp(_ rh: String, _ lh: String = "", fingers: [Int], level: Int = 1) throws -> SongEntry {
        var score = try tiny(rh, lh)
        var k = 0
        for i in score.notes.indices where score.notes[i].hand == .right { score.notes[i].finger = k < fingers.count ? fingers[k] : nil; k += 1 }
        var song = SongEntry(id: "made-up", origin: .bundled, score: score)
        song.level = level
        return song
    }

    // MARK: The settled lines

    /// The owner's clip: Für Elise, complete, bars 60 and 61, right hand, Wait for me. It read "stay, thumb (1) on E.",
    /// "Next: move right hand 3 white keys to the right, thumb (1) on B.", "move 3 white keys to the right, thumb (1) on
    /// B.", "move 2 white keys to the right, thumb (1) on D."
    func testTheOwnersClip() throws {
        let lines = try shown(song("fur-elise-complete"), "60", "61")
        XCTAssertEqual(lines.map(\.words), ["E4/1 G4/2 A♯4/3 C♯5/5", "F4/1 A4/2 D5/5", "C♯5/3 E5/5", "D5/1 F5/3", "–"])
        XCTAssertEqual(lines.map(\.line), [
            "Right hand: thumb (1) on E, little finger (5) on C♯.",
            "Right hand: thumb (1) on F, little finger (5) on D.",
            "Right hand: finger 3 on C♯, little finger (5) on E.",
            "Right hand: move to the right, thumb (1) on D.",
            "",
        ])
    }

    /// The owner's own example of December: "keep your left hand with your first finger on C … now shift your left hand 2
    /// spots to the right with your first finger on E", as a made-up line for the right hand.
    func testTheOwnersExample() throws {
        let lines = try shown(madeUp("C4:q D4 E4 C4 | E4 F4 G4:h", fingers: [1, 2, 3, 1, 1, 2, 3]), "1", "2").map(\.line)
        XCTAssertEqual(lines, [
            "Right hand: thumb (1) on C, finger 3 on E.",
            "Right hand: stay.",
            "Right hand: stay.",
            "Right hand: stay. Then 2 white keys to the right, thumb (1) on E.",
            "Right hand: move 2 white keys to the right, thumb (1) on E.",
            "Right hand: stay.",
            "Right hand: stay.",
            "",
        ])
    }

    func testAuldLangSyne() throws {
        let piece = try song("auld-lang-syne")
        XCTAssertEqual(Array(try shown(piece, "1", "2").map(\.line).suffix(5)), [
            "Right hand: stay. Then 1 white key to the right, thumb (1) on F.",
            "Right hand: move 1 white key to the right, thumb (1) on F.",
            "Right hand: stay.",
            "Right hand: stay.",
            "",
        ])
        // C, then three times F with 2: on the third the thumb closes in. It said "move 2 white keys to the right".
        let whole = CaptionAudit(piece: piece)
        let hands = whole.shown(.init(measures: whole.whole, hand: .both)).hands
        let start = try XCTUnwrap(hands.first { $0.hand == .right }).moments.filter { !$0.notes.isEmpty }.prefix(5)
        XCTAssertEqual(start.map(\.words), ["C4/1", "F4/2", "F4/2", "F4/2", "A4/4"])
        XCTAssertEqual(start.last { $0.words == "F4/2" }?.line, "Right hand: finger 2 on F.")
    }

    func testOdeToJoyGoesDownForOneNoteAndBack() throws {
        XCTAssertEqual(try shown(song("ode-to-joy"), "12", "13").suffix(6).prefix(4).map(\.line), [
            "Right hand: move 3 white keys to the left, thumb (1) on G.",
            "Right hand: move 3 white keys to the right, finger 3 on E.",
            "Right hand: stay.",
            "Right hand: stay.",
        ])
        XCTAssertEqual(try shown(song("ode-to-joy"), "12", "13")[1].line, "Right hand: stay. Then 3 white keys to the left, thumb (1) on G.")
    }

    // MARK: Every line of every song

    private func run(_ jobs: [CaptionSweep.Job], file: StaticString = #filePath, line: UInt = #line) -> [String: CaptionAudit.Counts] {
        let counts = CaptionSweep.run(jobs)
        for (kind, c) in counts {
            XCTAssertGreaterThan(c.played, 0, kind, file: file, line: line)
            XCTAssertEqual(c.faults, [:], "\(kind):\n" + c.examples.prefix(12).map { "\($0.0.rawValue): \($0.1)" }.joined(separator: "\n"), file: file, line: line)
        }
        return Dictionary(uniqueKeysWithValues: counts.map { ($0.kind, $0.counts) })
    }

    /// Whole songs, both hands and each alone. No faults is not enough, as "name the fingers" at every moment would pass:
    /// so as many true distances as the plan asks for (1,750), and "stay" wherever the hand does stay.
    func testEveryLineOfEverySongIsTrueAndUseful() throws {
        let c = try XCTUnwrap(run(CaptionSweep.whole(pack.songs)).values.first)
        XCTAssertGreaterThanOrEqual(c.distances, 2_500)
        XCTAssertGreaterThanOrEqual(Double(c.stays), 0.999 * Double(c.couldStay))
    }

    func testEveryLineInTimeIsTrueAndLongEnoughToRead() {
        _ = run(CaptionSweep.inTime(pack.songs, 100) + CaptionSweep.inTime(pack.songs, 60))
    }

    /// A fixed sample of every song, so that a new song is in it too; `pianotool captions -every` goes through them all.
    func testShortStretchesAndGoingBack() {
        let some = pack.songs.enumerated().filter { $0.offset % 9 == 0 }.map(\.element)
        _ = run(CaptionSweep.stretches(pack.songs, every: 21) + CaptionSweep.stretches(pack.songs, every: 33, tempoPercent: 100)
            + CaptionSweep.goingBack(some))
    }

    func testWarmUpsHardPartsEasierVersionsLessonsAndSongsFromChords() {
        let some = pack.songs.enumerated().filter { $0.offset % 6 == 1 }.map(\.element)
        _ = run(CaptionSweep.madeFrom(some) + CaptionSweep.handSizes(some)
            + CaptionSweep.pieces("Lessons", pack.lessons.flatMap(\.blocks).compactMap(\.inlineSong))
            + CaptionSweep.pieces("Songs from chords", CaptionSweep.fromChords))
    }

    /// The songs whose level moved on 30 December 2026 and whose old level still decides how they are taught: the level now,
    /// and the level kept. The other moved songs come out the same without it.
    static let kept: [String: (level: Int, hint: Int)] = [
        "fur-elise-complete": (6, 5), "late-bus-swing": (4, 3), "uneven-ground": (5, 6), "velvet-hour": (2, 3),
    ]

    /// A moved level changes no line and no hint: every one is word for word what the old level gives. Every other song goes
    /// by its own level. (The finger numbers are kept by `FingeringLockTests`, the hard parts by `HardPartsTests`.)
    func testSongsWhoseLevelMovedKeepTheirLines() throws {
        for s in pack.songs where Self.kept[s.id] == nil {
            XCTAssertNil(s.ownHintLevel, s.id)
            XCTAssertEqual(s.hintLevel, s.level, s.id)
        }
        func lines(_ s: SongEntry, _ size: HandSize) -> [String] {
            let audit = CaptionAudit(piece: s, size: size)
            return [HandSelection.both, .left, .right].flatMap { hand in
                [nil, 100, 60].flatMap { tempo in
                    audit.shown(.init(measures: audit.whole, hand: hand, tempoPercent: tempo)).hands.flatMap { $0.moments.map(\.line) }
                }
            }
        }
        func hints(_ s: SongEntry) -> [Int: HarmonyHint] { HarmonyHints.make(score: s.score, chordNames: s.chordNames, level: s.hintLevel) }
        for (id, want) in Self.kept {
            let now = try song(id)
            XCTAssertEqual(now.level, want.level, id); XCTAssertEqual(now.hintLevel, want.hint, id)
            var before = now, bare = now
            before.ownHintLevel = nil; before.level = want.hint
            bare.ownHintLevel = nil
            for size in [HandSize.average, .smaller] {
                let kept = lines(now, size)
                XCTAssertGreaterThan(kept.count, 500, id)
                XCTAssertEqual(kept, lines(before, size), id)
            }
// These two would be told differently; the others keep their level for the fingers and hard parts.
            if ["fur-elise-complete", "uneven-ground"].contains(id) {
                XCTAssertNotEqual(lines(now, .average), lines(bare, .average), "\(id): the hint level is not needed any more for the lines")
            }
            XCTAssertEqual(hints(now), hints(before), id)
        }
    }

    // MARK: At the edges

    func captions(_ id: String, _ hand: HandSelection = .both, inTime: Bool = false, tempo: Int = 100) throws -> (HandCaptions, [Int64], PassageTimeline) {
        let piece = try song(id), score = piece.score, t = score.timeline(passage: score.wholePassage, tempoPercent: tempo)
        let attacks = t.attacks(for: hand), guide = HandGuide.Prepared(attacks: attacks)
        let names = Dictionary(score.notes.map { ($0.id, $0.pitch.name) }, uniquingKeysWith: { a, _ in a })
        let places = HandPlaces(attacks: attacks, names: names, guide: guide, level: piece.hintLevel, preferFlats: score.prefersFlats)
        return (HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: piece.hintLevel, preferFlats: score.prefersFlats,
                             barStartsUs: t.measureStartsUs, inTime: inTime), ExpectedAttack.groupedByTime(attacks).map(\.key), t)
    }

    /// The last instruction goes away, and the line keeps its room: one for each hand, as at the start.
    func testNothingLeftToPlayIsAnEmptyLine() throws {
        let (c, _, _) = try captions("minuet-in-g")
        XCTAssertEqual(c.endLines.map(\.hand), c.startLines.map(\.hand))
        for line in c.endLines {
            XCTAssertTrue(line.isEmpty)
            XCTAssertEqual(line.sentence, "")
            XCTAssertNil(line.then)
        }
    }

    /// Before Start, on a passage's first notes and after going back, the player puts the hand down: both ends of its
    /// place, and the finger that begins when that is neither. Then the usual lines again. A hand that waits for its first
    /// notes is told both ends too.
    func testPuttingTheHandDownNamesThePositionInFull() throws {
        let (c, times, t) = try captions("ode-to-joy", .right)
        let back = t.measureStartsUs[2], k = try XCTUnwrap(times.firstIndex { $0 >= back })
        XCTAssertEqual(c.lines(atUs: times[k], nextAtUs: times[k + 1]).map(\.sentence), ["Right hand: stay."])
        XCTAssertEqual(c.lines(atUs: times[k], nextAtUs: times[k + 1], wentBackTo: back).map(\.sentence),
                       ["Right hand: thumb (1) on C, little finger (5) on G."])
        XCTAssertEqual(c.lines(atUs: times[k + 1], nextAtUs: times[k + 2], wentBackTo: back).map(\.sentence), ["Right hand: stay."])
        let start = "Right hand: thumb (1) on C, little finger (5) on G. Start with finger 3 on E."
        for inTime in [false, true] { XCTAssertEqual(try captions("ode-to-joy", .right, inTime: inTime).0.startLines.map(\.sentence), [start]) }
        XCTAssertEqual(c.lines(atUs: times[0], nextAtUs: times[1]).map(\.sentence), [start])
        let line = try XCTUnwrap(c.startLines.first)
        XCTAssertEqual([line.rest, line.startRest, line.startRestShort], ["thumb (1) on C, little finger (5) on G.", "Start with finger 3 on E.", "Start with finger 3."])
        // Two bars back, to a middle finger; and once it has been played, only what plays.
        let third = t.measureStartsUs[1], j = try XCTUnwrap(times.firstIndex { $0 >= third })
        XCTAssertEqual(c.lines(atUs: times[j], nextAtUs: times[j + 1], wentBackTo: third).map(\.sentence).first?.contains("thumb (1) on C"), true)
        let waits = try shown(madeUp("r:w | C4:q D4 E4 C4", "C3:w | r:w", fingers: [1, 2, 3, 1]), "1", "2", .both)
        XCTAssertEqual(waits.first?.line, "Right hand: thumb (1) on C, finger 3 on E.")
        // Once a hand has played, its lines are the usual ones again.
        for id in ["minuet-in-g", "the-entertainer"] {
            let (c, times, t) = try captions(id)
            let back = t.measureStartsUs[3], from = try XCTUnwrap(times.firstIndex { $0 >= back })
            for i in from + 12..<times.count - 1 {
                XCTAssertEqual(c.lines(atUs: times[i], nextAtUs: times[i + 1], wentBackTo: back), c.lines(atUs: times[i], nextAtUs: times[i + 1]), "\(id) \(i)")
            }
        }
    }

    /// Learn it by heart hides the next bar and passes no `nextAtUs`: no line may then say what comes next, and what is
    /// left of it is still true. On the last note there is nothing to say either way.
    func testNoThenWhenTheNextNotesAreHidden() throws {
        var cut = 0
        for id in ["ode-to-joy", "minuet-in-g", "the-entertainer", "fur-elise-complete"] {
            for inTime in [false, true] {
                let (c, times, _) = try captions(id, inTime: inTime, tempo: inTime ? 60 : 100)
                for (i, time) in times.enumerated() {
                    let open = c.lines(atUs: time, nextAtUs: i + 1 < times.count ? times[i + 1] : nil)
                    let hidden = c.lines(atUs: time, nextAtUs: nil), back = c.lines(atUs: time, nextAtUs: nil, wentBackTo: time)
                    for (o, h) in zip(open, hidden) {
                        XCTAssertNil(h.then)
                        XCTAssertFalse(h.handGoesAhead, "the drawn hand stays too")
                        if o.then != nil { cut += 1; XCTAssertEqual(h.now?.verb, .stay) } else { XCTAssertEqual(o.sentence, h.sentence) }
                    }
                    XCTAssertTrue(back.allSatisfy { $0.then == nil && !$0.handGoesAhead })
                }
            }
        }
        XCTAssertGreaterThan(cut, 100)
        _ = run(CaptionSweep.nextHidden(pack.songs.enumerated().filter { $0.offset % 4 == 0 }.map(\.element)))
    }

    /// In time a hand's line changes with its place, not with its notes, and too fast to read it says one steady thing.
    func testInTimeTheLineIsSteady() throws {
        let slow = try shown(song("ode-to-joy"), "1", "4", tempo: 60).map(\.line)
        XCTAssertEqual(Set(slow.dropLast()), ["Right hand: thumb (1) on C, little finger (5) on G."])
        let (c, times, _) = try captions("maple-leaf-rag", inTime: true)
        let quick = times.filter { c.lines(atUs: $0, nextAtUs: nil).contains { $0.sentence == "Left hand: quick moves here, follow the finger numbers." } }
        XCTAssertGreaterThan(quick.count, 50)
    }

    /// A finger is only named with a number the screen shows: a note without one is never given to a finger, and notes
    /// with none at all are named by their keys.
    func testNotesWithoutNumbersAreNotGivenToAFinger() throws {
        // More than any hand spans, so only the two ends get suggested numbers.
        let lines = try shown(madeUp("C4:h E4 | [C4 G4 C5 G5 C6 E6]:w", fingers: [1, 3]), "1", "2")
        XCTAssertEqual(lines[2].words, "C4/1 G4/- C5/- G5/- C6/- E6/5")
        XCTAssertEqual(lines[2].line, "Right hand: thumb (1) on C, little finger (5) on E.")
        let keys = [(60, "C"), (64, "E"), (67, "G")].map { HandSay.Named(finger: nil, midi: $0.0, name: $0.1) }
        XCTAssertEqual(HandCueLine.words(HandSay(verb: .keys, named: keys), hand: .right), "play C, E and G.")
    }

    /// The hint strip's hand tip shows only where this passage's own line says the same (rule 13).
    func testTheStripsTipIsOneOfThePassagesOwnLines() throws {
        let piece = try song("ode-to-joy"), (whole, _, _) = try captions("ode-to-joy", .right)
        let tips = FingeringTips.all(score: piece.score).values.flatMap { $0 }.filter { $0.moveNoteId != nil }
        XCTAssertEqual(tips.count, 2)
        for tip in tips { XCTAssertTrue(whole.says(tip.text, onNote: tip.moveNoteId!), tip.text) }
        XCTAssertFalse(whole.says(tips[0].text, onNote: tips[1].moveNoteId!))
        // Alone, bar 13 starts where the hand goes back to C: its position, no move.
        let back = try XCTUnwrap(tips.first { $0.text.contains("to the right") }), at = try XCTUnwrap(piece.score.notes.first { $0.id == back.moveNoteId }).measureIndex
        let attacks = piece.score.timeline(passage: piece.score.passage(measures: at, at)).attacks(for: .right), guide = HandGuide.Prepared(attacks: attacks)
        let alone = HandCaptions(attacks: attacks, places: HandPlaces(attacks: attacks, guide: guide, level: 1), guide: guide, level: 1)
        XCTAssertFalse(alone.says(back.text, onNote: back.moveNoteId!))
    }

    /// True, but it would puzzle a beginner (found by reading 40 lines picked at random): "thumb (1) on C" while the dot is
    /// on the C below, for the little finger, and in time "finger 3 on F♯" while finger 4 plays that key.
    func testAnIdleFingerIsNotNamedByTheLetterOfTheDot() throws {
        let entertainer = try song("the-entertainer")
        let low = try shown(entertainer, "32", "33", .left)
        XCTAssertEqual([low[0].words, low[0].line], ["C3/5", "Left hand: little finger (5) on C."])
        XCTAssertEqual(low[1].line, "Left hand: thumb (1) on C, little finger (5) on E.")
        XCTAssertEqual(try shown(entertainer, "32", "33", .left, tempo: 60)[0].line, "Left hand: finger 3 on G.")
        let clair = try shown(song("clair-de-lune"), "39", "39", .left, tempo: 100)
        XCTAssertEqual(clair[0].words, "E4/5 F♯4/4")
        XCTAssertFalse(clair[0].line.contains("F♯"), clair[0].line)
    }

    /// A stride names a finger that plays, on both of its sides. In time one line holds for all of it, "(chord: …)".
    func testAStrideNamesTheSideThatPlays() throws {
        let lines = try shown(song("the-entertainer"), "38", "39", .left)
        XCTAssertEqual(lines[2...5].map { "\($0.words): \($0.line)" }, [
            "G2/5: Left hand: jump between bass and chord, little finger (5) on G.",
            "G3/5 C4/2 E4/1: Left hand: jump between bass and chord, thumb (1) on E.",
            "F2/5: Left hand: jump between bass and chord, little finger (5) on F.",
            "A3/5 C4/3 F4/1: Left hand: move far to the right, finger 5 on A.",
        ])
    }

    /// Up to an octave a move is counted; beyond it is only "far".
    func testNobodyCountsBeyondAnOctave() throws {
        let lines = try shown(song("gymnopedie-1"), "5", "6", .left).map(\.line)
        XCTAssertTrue(lines.contains("Left hand: move far to the right, finger 5 on B."), lines.joined(separator: "\n"))
        for (name, moments) in try [("ode-to-joy", shown(song("ode-to-joy"), "1", "16")), ("solace", shown(song("solace"), "60", "143", .left))] {
            for m in moments {
                guard let r = m.line.range(of: "[0-9]+ white key", options: .regularExpression) else { continue }
                XCTAssertLessThan(Int(m.line[r].prefix { $0.isNumber })!, 7, "\(name) \(m.bar): \(m.line)")
            }
        }
    }

    /// "Move to the right" on a note that goes down puzzles: without a distance the line leaves the way out, and "Then" too.
    func testAWayAgainstTheNotesIsLeftOut() throws {
        let mars = try shown(song("holst-mars"), "8", "12").map { "\($0.words): \($0.line)" }
        let at = try XCTUnwrap(mars.firstIndex { $0.hasPrefix("D♭4/2") })
        XCTAssertEqual(mars[(at - 1)...at], ["D4/3: Right hand: stay.", "D♭4/2: Right hand: finger 2 on D♭."])
    }

    /// While a hand has notes to play, its line names fingers that play them: the dot and the lit key show those, and
    /// another finger on another key would send it there. In time a line for a whole place names both ends of the hand, or
    /// a finger that plays while it is up.
    func testALineNamesTheFingersThatPlay() throws {
        for id in ["ode-to-joy", "hatikvah", "the-entertainer", "clair-de-lune"] {
            let piece = try song(id)
            for hand in CaptionAudit(piece: piece).shown(.init(measures: 0...(piece.score.measures.count - 1), hand: .both)).hands {
                for m in hand.moments.dropFirst() where !m.notes.isEmpty {
                    // What comes behind "Then" is about the next notes: `CaptionCheck` tests that it plays there.
                    let now = m.line.components(separatedBy: ". Then ")[0]
                    for f in 1...5 where now.range(of: "(finger \(f)|\\(\(f)\\)) on [A-Gt]", options: .regularExpression) != nil {
                        XCTAssertTrue(m.notes.contains { $0.finger == f }, "\(id) \(m.bar) \(m.words): \(m.line)")
                    }
                }
            }
        }
        let elise = try shown(song("fur-elise-complete"), "28", "28", .left, tempo: 60)
        XCTAssertTrue(elise.contains { $0.line == "Left hand: thumb (1) on C, little finger (5) on E." }, elise.map(\.line).joined(separator: "\n"))
    }

    // MARK: The message line

    /// A wrong key in Wait for me: the message is about the keys with a dot, as they are named on the keys.
    func testTheWrongKeyLineFitsTheDots() throws {
        let score = try tiny("[F4 A4 D5]:w | E4:w"), t = score.timeline(passage: score.wholePassage)
        func name(_ midi: Int) -> String { MIDINote.name(midi).filter { !$0.isNumber } }
        var seq: Int64 = 0
        func press(_ midi: Int, _ s: inout WaitModeSession) -> WaitFeedback {
            seq += 1
            return s.handle(PerformanceEvent(seq: seq, type: .noteOn, pitch: midi, velocity: 80, timeUs: seq * 1_000))
        }
        for strict in [true, false] {
            var tolerances = Tolerances()
            tolerances.strictChords = strict
            tolerances.hintAfterWrongNotes = 2
            var s = WaitModeSession(timeline: t, hand: .right, tolerances: tolerances)
            _ = press(64, &s)
            XCTAssertEqual(s.wrongKeyLine(64, octave: false, name: name), "Not E. Find the keys with a dot.")
            XCTAssertEqual(s.wrongKeyLine(64, octave: false, dots: false, name: name), "Not E. Look at the music again.")
            XCTAssertEqual(s.wrongKeyLine(65 + 12, octave: true, name: name), "Right note, wrong octave. Look for the key with a dot.")
            // With F held: a strict chord keeps all its dots, and the message names them all; else only what is left.
            _ = press(65, &s)
            _ = press(64, &s)
            XCTAssertEqual(s.wrongKeyLine(64, octave: false, name: name), strict ? "Not E. The notes are F, A and D." : "Not E. The notes are A and D.")
            for key in [65, 69, 74] { _ = press(key, &s) }
            XCTAssertEqual(s.index, 1)
            XCTAssertEqual(s.wrongKeyLine(65, octave: false, name: name), "Not F. Find the key with a dot.")
            _ = press(65, &s)
            _ = press(65, &s)
            XCTAssertEqual(s.wrongKeyLine(65, octave: false, name: name), "Not F. The note is E.")
        }
    }

    // MARK: The checker itself

    /// Every kind of wrong line is found: the checker is not blind.
    func testTheCheckerFindsWrongLines() throws {
        let right = try shown(song("ode-to-joy"), "12", "13")
        XCTAssertEqual(CaptionCheck.check(right, hand: .right).faults.count, 0)
        func faults(_ at: Int, _ line: String) -> [CaptionCheck.Fault] {
            var wrong = right
            wrong[at].line = line
            return CaptionCheck.check(wrong, hand: .right).faults.filter { $0.index == at }.map(\.fault)
        }
        XCTAssertEqual(right.map(\.words).prefix(4), ["C4/1", "D4/2", "G3/1", "E4/3"])
        XCTAssertTrue(faults(0, "Right hand: stay, thumb (1) on C.").contains(.stayAtStart))
        XCTAssertTrue(faults(1, "Next: move right hand 3 white keys to the left, thumb (1) on G.").contains(.onlyNext))
        XCTAssertTrue(faults(1, "Right hand: stay. Then 2 white keys to the left, thumb (1) on G.").contains(.then))
        XCTAssertTrue(faults(1, "Right hand: stay. Then 3 white keys to the left, thumb (1) on A.").contains(.then))
        XCTAssertTrue(faults(1, "Right hand: stay. Then move 3 white keys to the left.").contains(.words))
        XCTAssertTrue(faults(2, "Right hand: move 2 white keys to the left, thumb (1) on G.").contains(.distance))
        XCTAssertTrue(faults(2, "Right hand: move to the right, thumb (1) on G.").contains(.way))
        XCTAssertTrue(faults(2, "Right hand: move far to the left, thumb (1) on G.").contains(.distance))
        XCTAssertTrue(faults(2, "Right hand: move 9 white keys to the left, thumb (1) on G.").contains(.words))
        // Auld Lang Syne, from G for finger 3 down to F for the thumb: the hand goes to the right, the notes to the left.
        let down = try shown(song("auld-lang-syne"), "1", "2")
        let at = try XCTUnwrap(down.firstIndex { $0.line == "Right hand: move 1 white key to the right, thumb (1) on F." })
        var against = down
        against[at].line = "Right hand: move to the right, thumb (1) on F."
        XCTAssertEqual(CaptionCheck.check(against, hand: .right).faults.map(\.fault), [.against])
        XCTAssertTrue(faults(2, "Right hand: thumb (1) on A.").contains(.wrongKey))
        XCTAssertTrue(faults(2, "Right hand: stay, thumb (1) on G.").contains(.stayButMoves))
        XCTAssertTrue(faults(2, "Right hand: pass the thumb (1) under to G.").contains(.pass))
        XCTAssertTrue(faults(3, "Right hand: hold tight.").contains(.words))
        XCTAssertTrue(faults(3, "Right hand: finger 2 on E.").contains(.notItsKey))
        XCTAssertEqual(faults(3, "Right hand: move 3 white keys to the right, thumb (1) on C.").sorted { $0.rawValue < $1.rawValue }, [.idleFinger])
        // "Start with": only where the hand is put down, the finger that plays, and only when it is not named already.
        let ode = try shown(song("ode-to-joy"), "1", "2")
        func start(_ at: Int, _ line: String) -> [CaptionCheck.Fault] {
            var wrong = ode
            wrong[at].line = line
            return CaptionCheck.check(wrong, hand: .right).faults.filter { $0.index == at }.map(\.fault)
        }
        let whole = "Right hand: thumb (1) on C, little finger (5) on G."
        XCTAssertEqual(ode.map(\.words).prefix(3), ["E4/3", "E4/3", "F4/4"])
        XCTAssertEqual(start(0, whole + " Start with finger 3 on E."), [])
        XCTAssertEqual(start(0, whole), [.idleFinger])
        XCTAssertEqual(start(0, whole + " Start with finger 2 on D."), [.start])
        XCTAssertEqual(start(0, whole + " Start with finger 3 on F."), [.start])
        XCTAssertEqual(start(0, "Right hand: finger 3 on E, little finger (5) on G. Start with finger 3 on E."), [.start])
        XCTAssertTrue(start(1, whole + " Start with finger 3 on E.").contains(.start))
        XCTAssertFalse(faults(right.count - 1, "Right hand: stay, thumb (1) on C.").isEmpty)
    }

    /// After a wrong key a hand that stays is told its finger and key again, without what comes next; other lines are as before.
    func testAfterASlipAStayNamesItsFinger() throws {
        let (c, times, _) = try captions("ode-to-joy", .right)
        let move = try XCTUnwrap(times.indices.first { c.lines(atUs: times[$0], nextAtUs: times[$0 + 1])[0].then != nil })
        func slip(_ i: Int) -> String { c.lines(atUs: times[i], nextAtUs: times[i + 1], slipped: true)[0].sentence }
        XCTAssertEqual(slip(move), "Right hand: stay, finger 2 on D.")
        XCTAssertEqual(slip(move - 1), "Right hand: stay, thumb (1) on C.")
        XCTAssertEqual(slip(move + 1), "Right hand: move 3 white keys to the left, thumb (1) on G.")
        // With the beat nobody waits for the right key: the line stays.
        let beat = try captions("ode-to-joy", .right, inTime: true).0
        for i in times.indices.dropLast() {
            XCTAssertEqual(beat.lines(atUs: times[i], nextAtUs: times[i + 1], slipped: true), beat.lines(atUs: times[i], nextAtUs: times[i + 1]))
        }
    }

    /// The arrow in the music is there well before the move, for one move of each hand, and goes on to the next one after it.
    func testTheArrowStandsAtTheNextMove() throws {
        let (c, times, _) = try captions("ode-to-joy", .right)
        let move = try XCTUnwrap(times.indices.first { c.lines(atUs: times[$0], nextAtUs: times[$0 + 1])[0].then != nil }) + 1
        for i in 0...move { XCTAssertEqual(c.nextMoves(atUs: times[i]).map(\.timeUs), [times[move]], "moment \(i)") }
        XCTAssertEqual(c.nextMoves(atUs: times[0]).first?.direction, -1)
        XCTAssertEqual(c.nextMoves(atUs: times[move + 1]).first?.direction, 1, "back to E")
        XCTAssertEqual(c.nextMoves(atUs: times.last! + 1), [])
    }

    /// The four reasons, each where the notes show it, and none where they do not.
    func testAMoveHasItsReason() throws {
        func why(_ notes: String, _ fingers: [Int], on i: Int) throws -> String? {
            let audit = try CaptionAudit(piece: madeUp(notes, fingers: fingers))
            let (shown, c, _) = audit.prepared(.init(measures: audit.whole))
            XCTAssertEqual(c.whys(atUs: shown.groups[i - 1].key, nextAtUs: nil), [], "hidden notes are not given away")
            return c.whys(atUs: shown.groups[i - 1].key, nextAtUs: shown.groups[i].key).first?.words
        }
        XCTAssertEqual(try why("C4:q D4 E4 F4 | G4 A4 B4 C5", [1, 2, 3, 1, 2, 3, 4, 5], on: 3), "The run goes on: the thumb gives the right hand new fingers.")
        XCTAssertNil(try why("C4:q D4 E4 F4 | G4 E4 C4:h", [1, 2, 3, 1, 2, 3, 1], on: 3), "two notes, and two fingers left")
        XCTAssertEqual(try why("G4:q F4 E4 D4 | C4:w", [3, 2, 1, 3, 2], on: 3), "The run goes on past the right thumb: a finger steps over.")
        XCTAssertEqual(try why("C4:q D4 E4 C6 | D6 E6 C6:h", [1, 2, 3, 1, 2, 3, 1], on: 3), "Too far for the right hand to reach: look early, go early.")
        XCTAssertEqual(try why("C4:q D4 E4:h | A4:q B4 C5:h", [1, 2, 3, 1, 2, 3], on: 3), "There is time here: lift the right hand and set it down.")
        XCTAssertNil(try why("C4:q D4 E4 A4 | B4 C5 A4:h", [1, 2, 3, 1, 2, 3, 1], on: 3), "no gap, and in reach")
        // (The coordinator's doubts, 1 January.) An octave is in reach of most hands, so it is not too far; where there is
        // a gap, the gap is the reason, however far the hand goes; and a key along needs no lifting, unless in a rest.
        XCTAssertNil(try why("C4:q D4 E4 E5 | D5 C5 E5:h", [1, 2, 3, 3, 2, 1, 3], on: 3), "an octave, and no gap")
        XCTAssertEqual(try why("C4:q D4 E4:h | C6:q D6 E6:h", [1, 2, 3, 1, 2, 3], on: 3), "There is time here: lift the right hand and set it down.")
        XCTAssertNil(try why("C4:q D4 E4:h | D4:q E4 F4:h", [1, 2, 3, 1, 2, 3], on: 3), "one key along")
    }

    /// Each kind of reason once, and again after a slip on such a move.
    func testAReasonIsSaidOnce() {
        var said = HandWhy.Said()
        let time = HandWhy(kind: .time, hand: .left), leap = HandWhy(kind: .leap, hand: .right)
        XCTAssertEqual(said.say([time]), time)
        XCTAssertNil(said.say([HandWhy(kind: .time, hand: .right)]), "the same kind, in the other hand")
        XCTAssertEqual(said.say([time, leap]), leap)
        XCTAssertNil(said.say([time, leap]))
        said.slipped(on: [leap])
        XCTAssertEqual(said.say([time, leap]), leap)
    }

    /// What comes behind "Then", the reasons and the arrows, each spoiled in turn: the checker objects each time.
    func testTheCheckerFindsEverySpoiledWarning() throws {
        func changed(_ line: String, _ pattern: String, _ change: (String) -> String) -> String? {
            guard let r = line.range(of: pattern, options: .regularExpression) else { return nil }
            return line.replacingCharacters(in: r, with: change(String(line[r])))
        }
        let letters = Array("CDEFGAB"), then = "(?<=Then ).*"
        func inThen(_ line: String, _ pattern: String, _ change: (String) -> String) -> String? {
            guard let r = line.range(of: then, options: .regularExpression), let new = changed(String(line[r]), pattern, change) else { return nil }
            return line.replacingCharacters(in: r, with: new)
        }
        let ways: [(String, (String) -> String?)] = [
            ("its finger", { inThen($0, "(thumb \\(1\\)|finger [2-5]) on") { $0 == "finger 3 on" ? "finger 4 on" : "finger 3 on" } }),
            ("its key", { inThen($0, "(on|to) [A-G]") { String($0.dropLast()) + String(letters[(letters.firstIndex(of: $0.last!)! + 1) % 7]) } }),
            ("its way", { inThen($0, "to the (left|right)") { $0 == "to the left" ? "to the right" : "to the left" } }),
            ("its distance", { inThen($0, "[0-9] white keys?") { $0.hasPrefix("1") ? "2 white keys" : "1 white key" } }),
            ("no key", { changed($0, "(?<=Then [^,]{3,60}), .*") { _ in "." } }),
        ]
        var seen: [String: Int] = [:]
        for id in ["ode-to-joy", "minuet-in-g-complete", "canon-in-d", "morning-prayer", "the-entertainer", "clair-de-lune"] {
            let audit = CaptionAudit(piece: try song(id))
            let (shown, captions, _) = audit.prepared(.init(measures: audit.whole))
            for (h, one) in shown.hands.enumerated() {
                for (name, spoil) in ways {
                    for (i, m) in one.moments.enumerated().filter({ $0.element.line.contains("Then") }).prefix(40) {
                        guard let line = spoil(m.line), line != m.line else { continue }
                        var wrong = Array(one.moments[max(0, i - 60)..<min(one.moments.count, i + 60)])
                        let at = i - max(0, i - 60)
                        wrong[at].line = line
                        seen[name, default: 0] += 1
                        XCTAssertTrue(CaptionCheck.check(wrong, hand: one.hand).faults.contains { $0.index == at }, "\(id) bar \(m.bar), \(name): \(line)")
                    }
                }
                func faults(_ s: CaptionAudit.Shown) -> [CaptionCheck.Fault: Int] {
                    var c = CaptionAudit.Counts()
                    audit.checkMore(s, captions, h, one.moments, one.lines, inTime: false, id, &c)
                    return c.faults
                }
                XCTAssertEqual(faults(shown), [:], id)
                // Every reason said as each of the other three: a pass is never a move, and where there is time, the time is
                // the reason.
                for kind in HandWhy.Kind.allCases {
                    func said(_ new: HandWhy) -> (wrong: Int, found: Int) {
                        var s = shown, n = 0
                        s.whys = s.whys.map { $0.compactMap { why in
                            guard why.hand == one.hand, why.kind == kind else { return nil }
                            n += 1
                            return new
                        } }
                        // (Read by the same hand's check: its own reasons are those that name it.)
                        return (n, faults(s)[.why] ?? 0)
                    }
                    for other in HandWhy.Kind.allCases where other != kind {
                        let r = said(HandWhy(kind: other, hand: one.hand))
                        XCTAssertEqual(r.found, r.wrong, "\(id): \(kind) said as \(other)")
                        seen["reason \(kind)", default: 0] += r.wrong
                    }
                }
                var s = shown
                s.arrows = s.arrows.map { $0.map { HandMove(hand: $0.hand, timeUs: $0.timeUs, matchKey: $0.matchKey, measureIndex: $0.measureIndex, direction: -$0.direction) } }
                let arrows = shown.arrows.filter { $0.contains { $0.hand == one.hand } }.count
                seen["arrow", default: 0] += arrows
                XCTAssertEqual(faults(s)[.arrow] ?? 0, arrows, "\(id): every arrow the other way")
                s.arrows = s.arrows.map { _ in [] }
                XCTAssertEqual(faults(s)[.arrow] ?? 0, arrows, "\(id): no arrows")
            }
        }
        print("spoiled warnings:", seen.sorted { $0.key < $1.key })
        for (name, _) in ways { XCTAssertGreaterThan(seen[name] ?? 0, 40, name) }
        for kind in HandWhy.Kind.allCases { XCTAssertGreaterThan(seen["reason \(kind)"] ?? 0, 5, "\(kind)") }
        XCTAssertFalse(CaptionCheck.isTrue("The notes are far away, so the right hand moves.", of: .right, [], at: 0))
    }

    /// Real songs with every line spoiled in turn, in seven ways: a wrong finger, a wrong key, the wrong way, a wrong
    /// distance, "stay" when the hand moves, the line of the notes after these, and the thumb on the key where it does
    /// rest, while another finger plays. The checker has to object each time.
    func testTheCheckerFindsEverySpoiledLine() throws {
        func replaced(_ line: String, _ pattern: String, _ change: (String) -> String) -> String? {
            guard let r = line.range(of: pattern, options: .regularExpression) else { return nil }
            return line.replacingCharacters(in: r, with: change(String(line[r])))
        }
        let letters = Array("CDEFGAB")
        let ways: [(name: String, spoil: ([CaptionCheck.Moment], Int) -> String?)] = [
            ("finger", { m, i in replaced(m[i].line, "(thumb \\(1\\)|little finger \\(5\\)|finger [2-5]) on") { $0.hasPrefix("finger 3") ? "finger 4 on" : "finger 3 on" } }),
            ("key", { m, i in replaced(m[i].line, "on (the )?[A-G]") { $0.dropLast() + String(letters[(letters.firstIndex(of: $0.last!)! + 1) % 7]) } }),
            ("way", { m, i in replaced(m[i].line, "to the (left|right)") { $0 == "to the left" ? "to the right" : "to the left" } }),
            ("distance", { m, i in replaced(m[i].line, "far to|[0-9]+ white keys?") {
                $0 == "far to" ? "3 white keys to" : "\(Int($0.prefix { $0.isNumber })! + 1) white keys"
            } }),
            ("stay", { m, i in replaced(m[i].line, "hand: move [^,]*,") { _ in "hand: stay," } }),
            ("next notes", { m, i in
                guard i + 1 < m.count, !m[i].notes.isEmpty, !m[i + 1].notes.isEmpty, m[i].notes.map(\.midi) != m[i + 1].notes.map(\.midi),
                      m[i + 1].line.contains("hand: move ") else { return nil }
                return m[i + 1].line
            }),
            ("idle thumb", { m, i in
                guard !m[i].notes.isEmpty, !m[i].notes.contains(where: { $0.finger == 1 }), let tip = m[i].tips?[0],
                      let key = (21...108).first(where: { abs(HandShape.centre(of: $0) - tip) < 0.1 }) else { return nil }
                return replaced(m[i].line, "(little finger \\(5\\)|finger [2-5]) on [A-G][♯♭]?") { _ in "thumb (1) on " + MIDINote.name(key).filter { !$0.isNumber } }
            }),
        ]
        var spoiled = [String: Int](), missed = [String: [String]]()
        for id in ["ode-to-joy", "minuet-in-g-complete", "fur-elise-complete", "morning-prayer", "the-entertainer", "clair-de-lune"] {
            let piece = try song(id)
            for shown in CaptionAudit(piece: piece).shown(.init(measures: 0...(piece.score.measures.count - 1), hand: .both)).hands {
                // Every fourth line at a time, or each check would go through the whole song for one line.
                for (name, spoil) in ways { for turn in 0..<4 {
                    var wrong = shown.moments, at: [Int] = []
                    for i in stride(from: turn, to: wrong.count, by: 4) {
                        guard let line = spoil(shown.moments, i), line != shown.moments[i].line else { continue }
                        wrong[i].line = line
                        at.append(i)
                    }
                    let found = Set(CaptionCheck.check(wrong, hand: shown.hand).faults.map(\.index))
                    spoiled[name, default: 0] += at.count
                    missed[name, default: []] += at.filter { !found.contains($0) }.map { "\(id) bar \(wrong[$0].bar) \(wrong[$0].words): \(wrong[$0].line)" }
                } }
            }
        }
        print("spoiled lines:", spoiled.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
        for (name, _) in ways {
            XCTAssertGreaterThan(spoiled[name] ?? 0, 100, name)
            XCTAssertEqual(missed[name]?.count ?? 0, 0, "\(name): \n\((missed[name] ?? []).prefix(12).joined(separator: "\n"))")
        }
    }
}
