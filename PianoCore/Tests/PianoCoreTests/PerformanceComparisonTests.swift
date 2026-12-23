import XCTest
import PianoCore   // not @testable: this file sees what the iPad app sees

/// "Hear the difference": a graded run beside the written music, and the sound of both.
final class PerformanceComparisonTests: XCTestCase {
    private typealias Cue = ComparisonPlayback.Cue

    /// Four bars of 4/4 at 120: a quarter is 0.5 s, a bar 2 s.
    private func piece() throws -> Score { try tiny(twoHandPiece.rh, twoHandPiece.lh) }

    private struct Run { var comparison: PerformanceComparison?; var report: AttemptReport; var events: [PerformanceEvent] }

    private func inTime(_ score: Score, bars: ClosedRange<Int>? = nil, hand: HandSelection = .both, tempo: Int = 100, offsetUs: Int64 = 0,
                        kept: Set<String>? = nil, change: (inout [PerformanceEvent], PassageTimeline) -> Void = { _, _ in }) -> Run {
        let b = bars ?? 0...(score.measures.count - 1)
        var t = score.timeline(passage: score.passage(measures: b.lowerBound, b.upperBound), tempoPercent: tempo)
        if let kept { t = t.keeping(noteIds: kept) }
        var events = play(t, hand: hand)
        change(&events, t)
        for i in events.indices { events[i].timeUs += offsetUs }
        events = renumber(events)
        var tolerances = Tolerances()
        tolerances.calibrationOffsetUs = offsetUs
        let report = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events, tolerances: tolerances)
        return Run(comparison: PerformanceComparison(score: score, timeline: t, hand: hand, events: events, report: report,
                                                     calibrationOffsetUs: offsetUs), report: report, events: events)
    }

    private func waitForMe(_ score: Score, hand: HandSelection = .both, events: [PerformanceEvent]) -> Run {
        let t = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        var session = WaitModeSession(timeline: t, hand: hand)
        for e in events { _ = session.handle(e) }
        let report = session.report()
        return Run(comparison: PerformanceComparison(score: score, timeline: t, hand: hand, events: events, report: report), report: report, events: events)
    }

    /// Each written moment played 3 s after the last, held 0.4 s.
    private func slowly(_ score: Score, hand: HandSelection = .both, gapMs: Int64 = 3000, add: (Int, Int64) -> [PerformanceEvent] = { _, _ in [] }) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        let t = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        for (i, group) in ExpectedAttack.groupedByTime(t.attacks(for: hand)).enumerated() {
            let at = Int64(i) * gapMs * 1000
            out += add(i, at)
            for a in group.value { out += [.noteOn(a.midi, at: at), .noteOff(a.midi, at: at + 400_000)] }
        }
        return renumber(out)
    }

    private func move(_ events: inout [PerformanceEvent], pitch: Int, at time: Int64, by: Int64) {
        for i in events.indices where events[i].pitch == pitch && events[i].type == .noteOn && events[i].timeUs == time { events[i].timeUs += by }
    }
    private func swap(_ events: inout [PerformanceEvent], pitch: Int, at time: Int64, to: Int?, lengthUs: Int64 = 499_000) {
        for i in events.indices.reversed() where events[i].pitch == pitch && (events[i].timeUs == time || events[i].timeUs == time + lengthUs) {
            if let to { events[i].pitch = to } else { events.remove(at: i) }
        }
    }

    private func cues(_ c: PerformanceComparison, _ span: PerformanceComparison.Span, _ choice: ComparisonPlayback.Choice, speed: Int = 100,
                      clicks: Bool = false) -> [Cue] {
        ComparisonPlayback.cues(c, span: span, page: c.page(span), choice: choice, speed: speed, clicks: clicks)
    }
    private func ons(_ cues: [Cue]) -> [(ms: Int64, pitch: Int, velocity: Int, wrong: Bool)] {
        cues.compactMap { if case .noteOn(let p, let v, let w) = $0.action { return ($0.timeUs / 1000, p, v, w) }; return nil }
    }
    private func offs(_ cues: [Cue], _ pitch: Int) -> [Int64] {
        cues.compactMap { if case .noteOff(let p) = $0.action, p == pitch { return $0.timeUs / 1000 }; return nil }
    }
    private func clickTimes(_ cues: [Cue]) -> [Int64] { cues.compactMap { if case .click = $0.action { return $0.timeUs / 1000 }; return nil } }

    // MARK: What was different

    func testAWrongKeyIsNamedWithItsHandOnlyWhenOneHandPlayed() throws {
        // Bar 3 starts at 4 s in the right hand with C5; F is played for its third note, A4.
        let change: (inout [PerformanceEvent], PassageTimeline) -> Void = { self.swap(&$0, pitch: 69, at: 5_000_000, to: 65); _ = $1 }
        let right = try XCTUnwrap(inTime(piece(), hand: .right, change: change).comparison)
        XCTAssertEqual(right.headline, "Your right hand played F instead of A in bar 3.")
        XCTAssertEqual(right.problemBar, 2)
        let both = try XCTUnwrap(inTime(piece(), change: change).comparison)
        XCTAssertEqual(both.headline, "You played F instead of the right hand's A in bar 3.")
        XCTAssertEqual(both.counts(.bar), "1 wrong note")
        let wrong = ons(cues(both, .bar, .mine)).filter(\.wrong)
        XCTAssertEqual(wrong.map(\.pitch), [65])
        XCTAssertFalse(ons(cues(both, .bar, .example)).contains { $0.wrong || $0.pitch == 65 })
        XCTAssertEqual(both.marks(on: both.page(.bar)), ["wrong": ["1:69:1/2"]], "Bar 3 is the second bar drawn, after bar 2")
    }

    func testTheLeftHandAndAnOctave() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .left) { e, _ in self.swap(&e, pitch: 48, at: 0, to: 36, lengthUs: 999_000) }.comparison)
        XCTAssertEqual(c.headline, "Your left hand played C an octave too low in bar 1.")
        XCTAssertEqual(Set(ons(cues(c, .whole, .example)).map(\.velocity)), [62])
        XCTAssertTrue(c.page(.bar).singleStaff)
        XCTAssertTrue(c.page(.bar).score.notes.allSatisfy { $0.hand == .left })
    }

    func testAMissedNoteAndAnExtraKey() throws {
        let missed = try XCTUnwrap(inTime(piece(), hand: .right) { e, _ in self.swap(&e, pitch: 71, at: 3_000_000, to: nil) }.comparison)
        XCTAssertEqual(missed.headline, "Your right hand missed B in bar 2.")
        XCTAssertEqual(ons(cues(missed, .bar, .mine)).count, 3)
        XCTAssertEqual(ons(cues(missed, .bar, .example)).count, 4)
        XCTAssertEqual(missed.marks(on: missed.page(.bar)), ["missed": ["1:71:1/2"]])

        let extra = try XCTUnwrap(inTime(piece()) { e, _ in e += [.noteOn(90, at: 2_250_000), .noteOff(90, at: 2_300_000)] }.comparison)
        XCTAssertEqual(extra.headline, "You played an extra F♯ in bar 2.")
        XCTAssertTrue(extra.marks(on: extra.page(.bar)).isEmpty, "No written note to mark; the keyboard shows it")
        XCTAssertTrue(ons(cues(extra, .bar, .mine)).contains { $0.pitch == 90 && $0.wrong })
    }

    func testEarlyAndLateNotesStayEarlyAndLate() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .right) { e, _ in
            self.move(&e, pitch: 67, at: 2_000_000, by: 150_000)       // the first note of bar 2, late
            self.move(&e, pitch: 71, at: 3_000_000, by: -100_000)
        }.comparison)
        XCTAssertEqual(c.problemBar, 1)
        XCTAssertEqual(c.headline, "Your right hand played G about 0.2 seconds late in bar 2.")
        XCTAssertEqual(c.counts(.bar), "1 late note, 1 early note")
        XCTAssertEqual(ons(cues(c, .bar, .mine)).map(\.ms), [150, 500, 900, 1500], "The late first note keeps its lateness")
        XCTAssertEqual(ons(cues(c, .bar, .example)).map(\.ms), [0, 500, 1000, 1500])
        XCTAssertEqual(c.marks(on: c.page(.bar)), ["late": ["1:67:0/1"], "early": ["1:71:1/2"]])
        // With the beat: two beats before, in both parts, so the same click is the bar's first beat.
        for choice in [ComparisonPlayback.Choice.mine, .example] {
            XCTAssertEqual(clickTimes(cues(c, .bar, choice, clicks: true)), [0, 500, 1000, 1500, 2000, 2500])
        }
        XCTAssertEqual(ons(cues(c, .bar, .mine, clicks: true)).first?.ms, 1150)
        XCTAssertEqual(ons(cues(c, .bar, .example, clicks: true)).first?.ms, 1000)
    }

    func testAnEarlyFirstNoteAndALateLastOneStayInTheirBar() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .right) { e, _ in
            self.move(&e, pitch: 67, at: 2_000_000, by: -120_000)     // before the bar line
            self.move(&e, pitch: 72, at: 3_500_000, by: 120_000)
            self.move(&e, pitch: 72, at: 4_000_000, by: -120_000)     // bar 3's first note, also C5, before its bar line
        }.comparison)
        XCTAssertEqual(c.bars(.bar), 1...1)
        XCTAssertEqual(ons(cues(c, .bar, .mine)).map(\.ms), [0, 620, 1120, 1740])
        XCTAssertEqual(ons(cues(c, .bar, .mine)).map(\.pitch), [67, 69, 71, 72])
    }

    func testTheRightKeyFarTooLateIsOneDifference() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .right) { e, _ in
            for i in e.indices where e[i].pitch == 71 && e[i].timeUs >= 3_000_000 && e[i].timeUs < 4_000_000 { e[i].timeUs += 300_000 }
        }.comparison)
        XCTAssertEqual(c.differences.map(\.kind), [.outOfTime])
        XCTAssertEqual(c.headline, "Your right hand played B about 0.3 seconds late in bar 2, too far from the beat to count.")
        XCTAssertEqual(c.marks(on: c.page(.bar)), ["late": ["1:71:1/2"]])
    }

    func testTheGradersTimingCorrectionIsTakenOff() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .right, offsetUs: 90_000) { e, _ in self.move(&e, pitch: 67, at: 2_000_000, by: 100_000) }.comparison)
        XCTAssertEqual(ons(cues(c, .bar, .mine)).map(\.ms), [100, 500, 1000, 1500])
    }

    func testKeysInTheCountInAreLeftOut() throws {
        let c = try XCTUnwrap(inTime(piece()) { e, _ in e += [.noteOn(40, at: -900_000), .noteOff(40, at: -800_000)] }.comparison)
        XCTAssertFalse(c.presses.contains { $0.pitch == 40 })
        XCTAssertEqual(c.headline, "No wrong, missed, early or late notes in this run.")
        XCTAssertEqual(c.spans, [.whole])
        XCTAssertNil(c.counts(.whole))
        XCTAssertEqual(ons(cues(c, .whole, .mine)).map(\.ms), ons(cues(c, .whole, .example)).map(\.ms))
    }

    /// Only the keys the grader itself leaves out are left out: one early on the first beat, but accepted, is heard early.
    func testAnEarlyFirstNoteOfThePassageIsStillHeard() throws {
        for early in [40_000, 120_000, 200_000] as [Int64] {
            let run = try inTime(piece(), hand: .right) { e, t in
                self.move(&e, pitch: t.attacks(for: .right)[0].midi, at: 0, by: -early)
                e += [.noteOn(40, at: -900_000), .noteOff(40, at: -800_000)]
            }
            let c = try XCTUnwrap(run.comparison), graded = Set(run.report.evaluations.flatMap(\.observedSeqs))
            XCTAssertEqual(Set(c.presses.map(\.seq)), graded)
            XCTAssertEqual(c.presses.first?.timeUs, -early)
            let mine = ons(cues(c, .whole, .mine, clicks: true)), example = ons(cues(c, .whole, .example, clicks: true))
            XCTAssertEqual(mine.map(\.pitch), example.map(\.pitch))
            // Two clicked beats lead in, so the early key sounds before the beat the example starts on.
            XCTAssertEqual(mine[0].ms, example[0].ms - early / 1000)
            XCTAssertEqual(mine.dropFirst().map(\.ms), example.dropFirst().map(\.ms))
        }
    }

    func testARunWithoutMistakesOpensOnTheWholePassageAndNamesNoFault() throws {
        for run in [try inTime(piece()), try waitForMe(piece(), events: slowly(piece()))] {
            let c = try XCTUnwrap(run.comparison)
            XCTAssertTrue(PerformanceComparison.isOffered(run.report))
            XCTAssertNil(c.problemBar)
            XCTAssertEqual(c.spans, [.whole])
            XCTAssertTrue(c.differences.isEmpty)
            XCTAssertTrue(c.marks(on: c.page(.whole)).isEmpty)
            XCTAssertTrue(c.headline.hasPrefix("No wrong"), c.headline)
            XCTAssertNil(c.counts(.whole))
        }
    }

    // MARK: Which part, how fast

    func testThreeRangesAroundTheProblemBar() throws {
        let c = try XCTUnwrap(inTime(piece()) { e, _ in self.swap(&e, pitch: 71, at: 3_000_000, to: 70) }.comparison)
        XCTAssertEqual(c.spans, [.bar, .context, .whole])
        XCTAssertEqual(c.spans.map(c.name), ["Bar 2", "Bars 1–3", "Bars 1–4"])
        XCTAssertEqual([PerformanceComparison.Span.bar, .context, .whole].map { ons(cues(c, $0, .example)).count }, [8, 24, 31])
        XCTAssertEqual(c.page(.bar).highlighted, 1...1)
        XCTAssertEqual(c.page(.context).highlighted, 0...2)
        XCTAssertEqual(c.page(.bar).score.measures.count, 3)
        // A one-bar run has one range; a two-bar run no separate one for its neighbours.
        let one = try XCTUnwrap(inTime(piece(), bars: 1...1) { e, _ in self.swap(&e, pitch: 71, at: 1_000_000, to: 70) }.comparison)
        XCTAssertEqual(one.spans, [.whole])
        XCTAssertEqual(one.name(.whole), "Bar 2")
        let two = try XCTUnwrap(inTime(piece(), bars: 1...2) { e, _ in self.swap(&e, pitch: 71, at: 1_000_000, to: 70) }.comparison)
        XCTAssertEqual(two.spans, [.bar, .whole])
    }

    func testTheSameSpeedAppliesToBoth() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .right, tempo: 80) { e, t in
            self.move(&e, pitch: 67, at: t.measureStartsUs[1], by: 120_000)
        }.comparison)
        XCTAssertEqual(ons(cues(c, .bar, .mine)).map(\.ms), [120, 625, 1250, 1875], "At the 80% practised")
        XCTAssertEqual(ons(cues(c, .bar, .mine, speed: 50)).map(\.ms), [240, 1250, 2500, 3750])
        XCTAssertEqual(ons(cues(c, .bar, .example, speed: 50)).map(\.ms), [0, 1250, 2500, 3750])
        XCTAssertEqual(ons(cues(c, .bar, .example, speed: 75)).map(\.ms), [0, 833, 1666, 2500])
        XCTAssertEqual(clickTimes(cues(c, .bar, .mine, speed: 50, clicks: true)), [0, 1250, 2500, 3750, 5000, 6250])
    }

    func testCompareIsMineThenAPauseThenTheExample() throws {
        let c = try XCTUnwrap(inTime(piece()) { e, _ in self.swap(&e, pitch: 71, at: 3_000_000, to: 70) }.comparison)
        for speed in ComparisonPlayback.speeds {
            let all = cues(c, .bar, .compare, speed: speed)
            let parts = all.filter { if case .begin = $0.action { return true }; return $0.action == .pause || $0.action == .finish }
            XCTAssertEqual(parts.map(\.action), [.begin(.mine), .pause, .begin(.example), .finish])
            XCTAssertEqual(parts[2].timeUs - parts[1].timeUs, ComparisonPlayback.pauseUs, "The pause is not stretched")
            XCTAssertGreaterThanOrEqual(parts[1].timeUs, 2_000_000 * 100 / Int64(speed))
            let i = try XCTUnwrap(all.firstIndex(of: parts[1]))
            var transport = ComparisonTransport()
            let token = transport.start(with: .mine)
            for cue in all[..<i] { XCTAssertTrue(transport.accept(cue.action, token: token)) }
            XCTAssertTrue(transport.sounding.isEmpty, "Silent between the two")
        }
    }

    func testPractiseOpensTheBarsSlower() throws {
        let c = try XCTUnwrap(inTime(piece(), tempo: 80) { e, t in self.swap(&e, pitch: 71, at: t.measureStartsUs[1] + 1_250_000, to: 70, lengthUs: 624_000) }.comparison)
        XCTAssertEqual(c.headline, "You played A♯ instead of the right hand's B in bar 2.")
        func practice(_ span: PerformanceComparison.Span, _ percent: Int) -> [Int] {
            let p = c.practice(span, listeningAt: percent)
            return [p.firstMeasure, p.lastMeasure, p.tempoPercent]
        }
        XCTAssertEqual(practice(.bar, 100), [1, 1, 60])
        XCTAssertEqual(practice(.bar, 75), [1, 1, 60])
        XCTAssertEqual(practice(.context, 50), [0, 2, 40])
        XCTAssertEqual(practice(.whole, 100), [0, 3, 60])
    }

    // MARK: Chords, held notes, pedal

    func testAChordFollowsAsOneAndHeldNotesKeepTheirLength() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .left) { e, _ in
            for i in e.indices where e[i].pitch == 55 && e[i].type == .noteOn && e[i].timeUs == 0 { e[i].timeUs = 40_000 }
        }.comparison)
        let mine = cues(c, .whole, .mine)
        let follows = mine.compactMap { cue -> [String]? in if case .follow(let k) = cue.action { return k }; return nil }
        XCTAssertEqual(follows.prefix(2).map(\.count), [1, 2], "The chord's second key joins the first")
        XCTAssertEqual(offs(mine, 48).first, 999)
        XCTAssertEqual(offs(cues(c, .whole, .example), 48).first, 970)
    }

    func testATieSoundsOnceAndIsHeldAcrossTheBarLine() throws {
        let score = try tiny("C4:q D4 E4:h~ | E4:h G4 | A4:w")
        let c = try XCTUnwrap(inTime(score, hand: .right) { e, _ in self.swap(&e, pitch: 60, at: 0, to: 61) }.comparison)
        let whole = cues(c, .whole, .example)
        XCTAssertEqual(ons(whole).map(\.pitch), [60, 62, 64, 67, 69])
        XCTAssertEqual(offs(whole, 64), [2970], "Struck in bar 1, held to the middle of bar 2")
        XCTAssertEqual(offs(cues(c, .bar, .example), 64), [2500], "Bar 1 alone: rings half a second past the bar")
        XCTAssertEqual(offs(cues(c, .bar, .mine), 64), [2500])
        // Bar 2 alone starts in the held note: left out of both, and said.
        let second = try XCTUnwrap(inTime(score, hand: .right) { e, _ in self.swap(&e, pitch: 67, at: 3_000_000, to: 66, lengthUs: 999_000) }.comparison)
        XCTAssertEqual(ons(cues(second, .bar, .example)).map(\.pitch), [67])
        XCTAssertEqual(ons(cues(second, .bar, .mine)).map(\.pitch), [66])
        XCTAssertTrue(second.notes(.bar).contains { $0.contains("held over") })
        XCTAssertFalse(second.notes(.whole).contains { $0.contains("held over") })
        XCTAssertEqual(ons(cues(second, .bar, .mine)).first?.ms, 1000, "The rest before it is kept")
    }

    func testThePedalHoldsMyNotesAsItDid() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let run = inTime(score, hand: .right) { e, _ in
            self.swap(&e, pitch: 71, at: 3_000_000, to: 70)
            e.append(PerformanceEvent(seq: 0, type: .pedal, pedalValue: 127, timeUs: -100_000))
            e.append(PerformanceEvent(seq: 0, type: .pedal, pedalValue: 0, timeUs: 1_800_000))
        }
        let c = try XCTUnwrap(run.comparison)
        XCTAssertEqual(offs(cues(c, .whole, .mine), 60), [1800], "Let go at 0.5 s, sounding until the pedal came up")
        XCTAssertEqual(offs(cues(c, .whole, .example), 60), [470])
    }

    func testVelocityIsAsPlayed() throws {
        let c = try XCTUnwrap(inTime(piece(), hand: .right) { e, _ in for i in e.indices where e[i].type == .noteOn { e[i].velocity = 20 + i } }.comparison)
        XCTAssertGreaterThan(Set(ons(cues(c, .whole, .mine)).map(\.velocity)).count, 8)
        XCTAssertEqual(Set(ons(cues(c, .whole, .example)).map(\.velocity)), [78])
    }

    // MARK: Repeats, easier versions

    func testARepeatedBarUsesTheTimeThatWentWorse() throws {
        var score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5 | C5 B4 A4 G4")
        score.measures[0].repeatStart = true
        score.measures[1].repeatEnd = true
        XCTAssertEqual(score.playbackOrder().map(\.measureIndex), [0, 1, 0, 1, 2])
        // The first note of bar 1, late the first time and missed the second.
        let c = try XCTUnwrap(inTime(score, hand: .right) { e, t in
            self.move(&e, pitch: 60, at: 0, by: 100_000)
            self.swap(&e, pitch: 60, at: t.measureStartsUs[2], to: nil)
        }.comparison)
        XCTAssertEqual(c.problemBar, 2)
        XCTAssertEqual(c.headline, "Your right hand missed C in bar 1, the second time through.")
        XCTAssertEqual(ons(cues(c, .bar, .mine)).map(\.pitch), [62, 64, 65])
        // Its neighbours are the bars played around it: 2, 1, 2. They cannot be one practice loop.
        XCTAssertEqual(ons(cues(c, .context, .example)).map(\.pitch), [67, 69, 71, 72, 60, 62, 64, 65, 67, 69, 71, 72])
        XCTAssertEqual(c.page(.context).score.measures.map(\.number), ["2", "1", "2"])
        XCTAssertEqual(c.marks(on: c.page(.bar)), ["missed": ["1:60:0/1"]])
        XCTAssertEqual(c.practice(.context, listeningAt: 100).lastMeasure, 0)
        // The whole passage is drawn as printed: the more serious mark shows.
        XCTAssertEqual(c.page(.whole).score.measures.count, 3)
        XCTAssertEqual(c.marks(on: c.page(.whole)), ["missed": ["0:60:0/1"]])
        XCTAssertEqual(ons(cues(c, .whole, .example)).count, 20)
    }

    func testAnEasierVersionPlaysOnlyItsNotes() throws {
        let score = try piece()
        let kept = Set(score.notes.filter { $0.hand == .right }.map(\.id))
        let c = try XCTUnwrap(inTime(score, kept: kept).comparison)
        XCTAssertEqual(ons(cues(c, .whole, .example)).count, 16)
        XCTAssertFalse(c.droppedKeys(on: c.page(.whole)).isEmpty)
    }

    /// A chord is drawn as one shape in the last colour it is given, so the order decides what a mixed chord shows.
    func testTheMostSeriousMarkIsDrawnLast() {
        XCTAssertEqual(PerformanceComparison.markOrder, ["early", "late", "missed", "wrong"])
    }

    // MARK: Wait for me

    func testWaitForMeComparesNotesNotTiming() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let run = waitForMe(score, hand: .right, events: slowly(score, hand: .right) { i, at in
            i == 5 ? [.noteOn(68, at: at - 200_000), .noteOff(68, at: at - 100_000)] : []
        })
        XCTAssertEqual(run.report.result, .pass)
        let c = try XCTUnwrap(run.comparison)
        XCTAssertEqual(c.headline, "Your right hand played G♯ instead of A in bar 2.")
        XCTAssertEqual(c.differences.map(\.kind), [.wrong])
        XCTAssertNil(c.differences.first?.errorUs)
        XCTAssertEqual(c.notes(.bar), ["The music waited for you, so listen to the notes, not the timing. Your long pauses are shortened."])
        let mine = cues(c, .bar, .mine, clicks: true)
        XCTAssertTrue(clickTimes(mine).isEmpty, "There was no beat")
        XCTAssertEqual(ons(mine).map(\.pitch), [67, 68, 69, 71, 72])
        XCTAssertEqual(ons(mine).first?.ms, 0)
        let times = ons(mine).map(\.ms)
        XCTAssertTrue(zip(times, times.dropFirst()).allSatisfy { $1 - $0 <= 1700 }, "Three seconds between notes, shortened: \(times)")
        XCTAssertEqual(c.marks(on: c.page(.bar)), ["wrong": ["1:69:1/4"]])
        // Quick enough: no word about pauses.
        let quick = try XCTUnwrap(waitForMe(score, hand: .right, events: slowly(score, hand: .right, gapMs: 600)).comparison)
        XCTAssertEqual(quick.headline, "No wrong keys in this run.")
        XCTAssertEqual(quick.notes(.whole), ["The music waited for you, so listen to the notes, not the timing."])
    }

    func testWaitForMeAfterAReconnect() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        var events = slowly(score, hand: .right, gapMs: 600)
        events.append(PerformanceEvent(seq: 0, type: .disconnect, timeUs: 1_000_000))
        for i in events.indices where events[i].timeUs > 1_000_000 { events[i].timeUs += 60_000_000 }
        events.append(PerformanceEvent(seq: 0, type: .reconnect, timeUs: 60_000_000))
        let c = try XCTUnwrap(waitForMe(score, hand: .right, events: renumber(events)).comparison)
        XCTAssertEqual(ons(cues(c, .whole, .mine)).map(\.pitch), [60, 62, 64, 65, 67, 69, 71, 72])
        XCTAssertLessThan(try XCTUnwrap(cues(c, .whole, .mine).last).timeUs, 10_000_000)
    }

    // MARK: Safeguards

    func testOnlyAGradedRunCanBeCompared() throws {
        XCTAssertNil(inTime(try piece()) { e, _ in e.append(PerformanceEvent(seq: 0, type: .disconnect, timeUs: 3_000_000)) }.comparison)
        XCTAssertNil(inTime(try piece()) { e, _ in e = [] }.comparison)
        let back = inTime(try piece()) { e, _ in e.append(PerformanceEvent(seq: 0, type: .seek, timeUs: 2_000_000)) }
        XCTAssertNil(back.comparison)
    }

    func testComparingChangesNoGradeAndNoProgress() throws {
        let score = try piece()
        let run = inTime(score) { e, _ in self.swap(&e, pitch: 71, at: 3_000_000, to: 70) }
        var progress = SongProgress(songId: "test")
        progress.record(run.report, context: nil, now: Date(timeIntervalSince1970: 0))
        let before = progress, hash = Replay.hash(run.report), events = run.events
        let c = try XCTUnwrap(run.comparison)
        for span in PerformanceComparison.Span.allCases {
            for choice in ComparisonPlayback.Choice.allCases { _ = cues(c, span, choice, speed: 50, clicks: true) }
        }
        let t = score.timeline(passage: score.wholePassage, tempoPercent: 100)
        XCTAssertEqual(Replay.hash(RhythmEvaluator.evaluate(timeline: t, hand: .both, events: run.events)), hash)
        XCTAssertEqual(run.events, events)
        XCTAssertEqual(progress, before)
    }

    func testStopLetsGoOfEveryKeyAndRefusesWhatWasScheduled() throws {
        let c = try XCTUnwrap(inTime(piece()) { e, _ in self.swap(&e, pitch: 71, at: 3_000_000, to: 70) }.comparison)
        let all = cues(c, .bar, .compare)
        var transport = ComparisonTransport()
        let token = transport.start(with: .mine)
        let half = try XCTUnwrap(all.firstIndex { if case .noteOn(70, _, true) = $0.action { return true }; return false })
        for cue in all[...half] { XCTAssertTrue(transport.accept(cue.action, token: token)) }
        XCTAssertEqual(transport.state, .playing(.mine))
        XCTAssertEqual(transport.wrong, [70])
        // Leaving, going to the background, a disconnect and Stop all end here.
        let ringing = transport.stop()
        XCTAssertTrue(ringing.contains(70))
        XCTAssertTrue(transport.sounding.isEmpty && transport.wrong.isEmpty && !transport.isPlaying)
        for cue in all[half...] { XCTAssertFalse(transport.accept(cue.action, token: token)) }
        XCTAssertTrue(transport.sounding.isEmpty)
        // A new start does not let the old one back in.
        let next = transport.start(with: .example)
        XCTAssertFalse(transport.accept(.noteOn(pitch: 60, velocity: 80, wrong: false), token: token))
        XCTAssertTrue(transport.accept(.noteOn(pitch: 60, velocity: 80, wrong: false), token: next))
        XCTAssertEqual(transport.stop(), [60])
    }

    // MARK: Every song

    /// Each song, each hand, one slip in the middle: every sound that starts ends, no key starts twice, the parts keep
    /// one length, and every key shown is on the drawn page.
    func testEverySongPlaysAndDrawsCleanly() throws {
        for song in ContentPack.loadBundled().songs {
            for hand in HandSelection.allCases {
                let score = song.score
                let t = score.timeline(passage: score.wholePassage, tempoPercent: 70)
                let mine = t.attacks(for: hand).filter { !$0.unscored }
                guard mine.count > 4 else { continue }
                let slip = mine[mine.count / 2]
                let events = renumber(play(t, hand: hand).filter { !($0.pitch == slip.midi && $0.timeUs == slip.timeUs) })
                let report = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: events)
                guard report.result.isGraded else { continue }
                let c = try XCTUnwrap(PerformanceComparison(score: score, timeline: t, hand: hand, events: events, report: report), song.id)
                XCTAssertNotNil(c.problemBar, song.id)
                for span in c.spans {
                    let page = c.page(span)
                    let drawn = Set(page.score.notes.map(\.matchKey))
                    for choice in [ComparisonPlayback.Choice.mine, .example] {
                        var down: Set<Int> = []
                        let all = cues(c, span, choice, speed: 75, clicks: true)
                        XCTAssertEqual(all.map(\.timeUs), all.map(\.timeUs).sorted(), song.id)
                        XCTAssertGreaterThanOrEqual(all.first?.timeUs ?? 0, 0)
                        for cue in all {
                            switch cue.action {
                            case .noteOn(let p, _, _): XCTAssertTrue(down.insert(p).inserted, "\(song.id) \(span) \(choice): \(p) struck while sounding")
                            case .noteOff(let p): XCTAssertNotNil(down.remove(p), "\(song.id) \(span) \(choice): \(p)")
                            case .follow(let keys): XCTAssertTrue(drawn.isSuperset(of: keys), "\(song.id) \(span)")
                            default: break
                            }
                        }
                        XCTAssertTrue(down.isEmpty, "\(song.id) \(span) \(choice)")
                    }
                    XCTAssertTrue(drawn.isSuperset(of: c.marks(on: page).values.joined()), song.id)
                    XCTAssertTrue(Set(PerformanceComparison.markOrder).isSuperset(of: c.marks(on: page).keys), song.id)
                }
            }
        }
    }
}
