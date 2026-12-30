import XCTest
@testable import Curriculum
@testable import ScoreImport
@testable import MusicModel
@testable import PracticeEngine

/// The touch lessons (docs/TOUCH-LESSONS.md): made-up playing with known gaps, lengths, loudness and pedal.
/// Automated only; the limits are drafts.
final class TouchLessonTests: XCTestCase {
    static let pack = try! TouchPack.load()
    private var turns: [TouchLesson.Turn] { Self.pack.lessons.flatMap(\.turns) }
    private func turn(_ g: TouchGoal) -> TouchLesson.Turn { turns.first { $0.goal == g }! }
    private func good(_ g: TouchGoal, beat: Int64 = 700_000) -> TouchVersion { TouchVersion(g, task: turn(g).task, good: true, beatUs: beat) }

    /// Judges, and has the sentence read back.
    @discardableResult
    private func judge(_ g: TouchGoal, _ events: [PerformanceEvent], file: StaticString = #filePath, line: UInt = #line) -> TouchOutcome {
        let t = turn(g), outcome = TouchJudge.judge(g, task: t.task, events: events)
        let sentence = TouchWords.sentence(outcome, turn: t, shared: Self.pack.shared)
        XCTAssertFalse(sentence.isEmpty || sentence.contains("{"), "\(outcome): \(sentence)", file: file, line: line)
        XCTAssertNil(TouchCheck.fault(sentence, turn: t, events: events), "\(outcome): \(sentence)", file: file, line: line)
        return outcome
    }
    private func fault(_ g: TouchGoal, _ events: [PerformanceEvent], file: StaticString = #filePath, line: UInt = #line) -> TouchFault? {
        if case .notYet(let f) = judge(g, events, file: file, line: line) { return f }
        return nil
    }
    private func changed(_ g: TouchGoal, _ change: (inout TouchVersion.Key) -> Void) -> [PerformanceEvent] {
        var v = good(g)
        for i in v.keys.indices { change(&v.keys[i]) }
        return v.events
    }

    // MARK: Content

    func testSevenLessonsWithWordsForEveryOutcome() throws {
        XCTAssertEqual(Self.pack.lessons.map(\.kind), TouchLesson.Kind.allCases)
        XCTAssertEqual(Set(turns.map(\.goal)), Set(TouchGoal.allCases))
        let kinds: [TouchGoal: [TouchFault.Kind]] = [
            .even: [.louder, .softer, .late, .early], .joined: [.gap, .gaps, .blur], .short: [.long, .longs, .shortLouder], .grow: [.flat, .dip],
            .lean: [.notSofter, .gap, .gaps, .blur], .tune: [.under, .little], .together: [.apart, .aparts],
            .pedal: [.pedalStayed, .pedalEarly, .pedalLate, .pedalNotAgain, .pedalNotDown, .silence]]
        for t in turns { XCTAssertEqual(Set(t.notYet.keys), Set(kinds[t.goal]!.map(\.rawValue)), "\(t.goal)") }
        XCTAssertEqual(Set(Self.pack.shared.cannotTell.keys), Set(TouchPlaying.Problem.allCases.map(\.rawValue)))
        let first = turns.map(\.listen.goodFirst)
        XCTAssertTrue(first.contains(true) && first.contains(false), "The better one is not always first")
    }

    func testTheWordsKeepTheRules() throws {
        let text = try String(contentsOf: XCTUnwrap(ContentPack.bundledURL).appendingPathComponent("touch/touch-lessons.json"), encoding: .utf8).replacingOccurrences(of: "wrongNotes", with: "").lowercased()
        for word in ["measure", "correct", "wrong", "great", "perfect", "well done", "proven", "mistake", "you must"] { XCTAssertFalse(text.contains(word), word) }
        // Only the advice, shown apart, speaks of the body.
        for t in turns {
            for s in [t.met, t.how, t.play, t.ask, t.listen.ask] + Array(t.notYet.values) {
                for body in ["wrist", "shoulder", "elbow", "arm", "relax", "tense"] { XCTAssertFalse(s.lowercased().split { !$0.isLetter }.contains(Substring(body)), s) }
            }
        }
        XCTAssertTrue(TouchLimits.areDrafts)
        for (name, l) in TouchLimits.all { XCTAssertFalse(l.from.isEmpty, name) }
    }

    // MARK: The two versions

    func testTheTwoVersionsFallOnTheTwoSides() {
        for t in turns {
            for beat in [nil, 450_000, 700_000, 1_100_000] as [Int64?] {
                let a = TouchVersion(t.goal, task: t.task, good: true, beatUs: beat), b = TouchVersion(t.goal, task: t.task, good: false, beatUs: beat)
                XCTAssertEqual(judge(t.goal, a.events), .met, "\(t.goal) \(beat ?? 0)")
                if case .notYet = judge(t.goal, b.events) {} else { XCTFail("\(t.goal) \(beat ?? 0): the other version should not meet the goal") }
            }
        }
    }

    func testTheVersionsDifferInNothingElse() {
        func mean(_ v: TouchVersion) -> Double { Double(v.keys.map(\.velocity).reduce(0, +)) / Double(v.keys.count) }
        for t in turns {
            let a = TouchVersion(t.goal, task: t.task, good: true), b = TouchVersion(t.goal, task: t.task, good: false)
            XCTAssertEqual(a.keys.map(\.pitch).sorted(), b.keys.map(\.pitch).sorted())
            let ends = [a, b].map { $0.keys.map(\.onUs).max()! }
            XCTAssertLessThanOrEqual(abs(ends[0] - ends[1]), 150_000, "\(t.goal): as fast")
            // The tune on top has six low keys and five high ones, so its averages differ by a few steps.
            XCTAssertEqual(mean(a), mean(b), accuracy: 3.5, "\(t.goal): as loud")
            if ![.even, .together].contains(t.goal) { XCTAssertEqual(a.keys.map(\.onUs), b.keys.map(\.onUs), "\(t.goal)") }
            if ![.even, .grow, .lean, .tune].contains(t.goal) {
                XCTAssertEqual(a.keys.sorted { ($0.step, $0.pitch) < ($1.step, $1.pitch) }.map(\.velocity), b.keys.sorted { ($0.step, $0.pitch) < ($1.step, $1.pitch) }.map(\.velocity))
            }
        }
    }

    func testTheCuesPlayBothVersionsAndLetEveryKeyGo() {
        for t in turns {
            var transport = ComparisonTransport(), begun = 0
            let token = transport.start(with: .mine), cues = TouchVersion.pair(t.goal, task: t.task, goodFirst: true)
            XCTAssertEqual(cues.map(\.timeUs), cues.map(\.timeUs).sorted())
            for c in cues {
                XCTAssertTrue(transport.accept(c.action, token: token))
                if case .begin = c.action { begun += 1; XCTAssertTrue(transport.sounding.isEmpty) }
            }
            XCTAssertEqual(begun, 2)
            XCTAssertTrue(transport.sounding.isEmpty); XCTAssertFalse(transport.isPlaying)
        }
    }

    // MARK: The measures agree with the app's own, for five notes too

    func testTheFiguresAgreeWithTechniqueMetrics() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4:w", "G3:q F3 E3 D3 | C3:w", tempo: 86)
        let line = score.timeline(passage: score.wholePassage)
        let t = turn(.together).task
        for goodOne in [true, false] {
            var v = TouchVersion(.together, task: t, good: goodOne)
            for i in v.keys.indices { v.keys[i].offUs -= Int64(i) * 9_000; v.keys[i].velocity += v.keys[i].hand == .right ? 17 : 0 }
            var s = WaitModeSession(timeline: line, hand: .both, tolerances: { var x = Tolerances(); x.strictChords = false; return x }())
            for e in v.events { _ = s.handle(e) }
            let m = TechniqueMetrics.measure(timeline: line, report: s.report(), events: v.events, intent: MusicalIntent(touch: .legato))
            let f = TouchFigures(TouchPlaying(task: t, events: v.events))
            XCTAssertEqual(try XCTUnwrap(m.handSyncMs), f.leftFirst.map { abs($0.ms) }.reduce(0, +) / 5, accuracy: 0.01)
            XCTAssertEqual(try XCTUnwrap(m.handBalance), try XCTUnwrap(f.rightOver), accuracy: 0.01)
        }
        // Joined, in one hand.
        let one = try tiny("C4:q D4 E4 F4 | G4:w"), oneLine = one.timeline(passage: one.wholePassage)
        let events = changed(.joined) { k in k.offUs -= Int64(k.step) * 40_000 }
        var s = WaitModeSession(timeline: oneLine, hand: .right)
        for e in events { _ = s.handle(e) }
        let m = TechniqueMetrics.measure(timeline: oneLine, report: s.report(), events: events, intent: MusicalIntent(touch: .legato))
        XCTAssertEqual(try XCTUnwrap(m.legatoOverlapMs), TouchFigures(TouchPlaying(task: turn(.joined).task, events: events)).overlap.reduce(0, +) / 4, accuracy: 0.01)
    }

    // MARK: Each goal, on both sides of its limit

    /// `amount` of the fault at 60% and 150% of its limit.
    private func sides(_ g: TouchGoal, _ kind: TouchFault.Kind, _ limit: TouchLimit, step: Int?, file: StaticString = #filePath, line: UInt = #line, _ make: (Double) -> [PerformanceEvent]) {
        XCTAssertEqual(judge(g, make(limit.value * 0.6), file: file, line: line), .met, "\(kind) inside", file: file, line: line)
        let f = fault(g, make(limit.value * 1.5), file: file, line: line)
        XCTAssertEqual(f?.kind, kind, file: file, line: line)
        if let step { XCTAssertEqual(f?.step, step, file: file, line: line) }
    }

    func testEven() {
        // All later notes a little late, so that one gap is longer (measured against the average, which grows a little too).
        for (kind, sign) in [(TouchFault.Kind.late, 1.0), (.early, -1.0)] {
            sides(.even, kind, TouchLimits.spacing, step: 3) { a in
                let shift = Int64(sign * a / 100 * 700_000 * 1.4)
                return changed(.even) { if $0.step >= 3 { $0.onUs += shift; $0.offUs += shift } }
            }
        }
        for (kind, sign) in [(TouchFault.Kind.louder, 1.0), (.softer, -1.0)] {
            sides(.even, kind, TouchLimits.loudness, step: 2) { a in changed(.even) { $0.velocity = 70 + ($0.step == 2 ? Int(sign * a * 1.25) : $0.step % 2) } }
        }
    }

    func testJoined() {
        sides(.joined, .gap, TouchLimits.gap, step: 2) { a in changed(.joined) { if $0.step == 2 { $0.offUs = 3 * 700_000 + Int64(a * 1000) * -1 } } }
        sides(.joined, .blur, TouchLimits.blur, step: 1) { a in changed(.joined) { if $0.step == 1 { $0.offUs = 2 * 700_000 + Int64(a * 1000) } } }
        XCTAssertEqual(fault(.joined, changed(.joined) { if $0.step == 0 { $0.offUs -= 150_000 }; if $0.step == 3 { $0.offUs -= 250_000 } })?.places, [0, 3])
        // A key never let go is not a gap, and still a try.
        XCTAssertEqual(fault(.joined, good(.joined).events.filter { !($0.type == .noteOff && $0.pitch == 60) })?.kind, .blur)
    }

    func testShort() {
        sides(.short, .long, TouchLimits.shortMs, step: 7) { a in changed(.short) { if $0.step == 7 { $0.offUs = $0.onUs + Int64(a * 1000) } } }
        sides(.short, .shortLouder, TouchLimits.shortLouder, step: nil) { a in changed(.short) { $0.velocity = $0.step >= 5 ? 60 + Int(a) : 60 + $0.step % 2 } }
        // Quick playing: a key held as long as the notes are apart is not short, however few milliseconds that is.
        let quick = TouchVersion(.short, task: turn(.short).task, good: false, beatUs: 250_000)
        XCTAssertEqual(fault(.short, quick.events)?.kind, .longs)
    }

    func testLouderAndSofter() {
        XCTAssertEqual(fault(.grow, changed(.grow) { $0.velocity = 60 + $0.step * 2 })?.kind, .flat)
        XCTAssertEqual(judge(.grow, changed(.grow) { $0.velocity = 50 + $0.step * 8 }), .met)
        sides(.grow, .dip, TouchLimits.dip, step: 3) { a in changed(.grow) { if $0.step == 3 { $0.velocity = 70 - Int(a) } else { $0.velocity = 50 + $0.step * 10 } } }
        XCTAssertEqual(fault(.lean, changed(.lean) { $0.velocity = 70 - $0.step * Int(TouchLimits.lean.value * 0.5) })?.kind, .notSofter)
        XCTAssertEqual(judge(.lean, changed(.lean) { $0.velocity = 70 - $0.step * Int(TouchLimits.lean.value * 1.5) }), .met)
        XCTAssertEqual(fault(.lean, changed(.lean) { if $0.step == 0 { $0.offUs -= 200_000 } })?.kind, .gap)
    }

    func testTheTuneOnTop() {
        func over(_ d: Int) -> [PerformanceEvent] { changed(.tune) { $0.velocity = 60 + $0.step % 2 + ($0.hand == .right ? d : 0) } }
        XCTAssertEqual(fault(.tune, over(-6))?.kind, .under)
        XCTAssertEqual(fault(.tune, over(Int(TouchLimits.tune.value * 0.5)))?.kind, .little)
        XCTAssertEqual(judge(.tune, over(Int(TouchLimits.tune.value * 1.5))), .met)
    }

    func testHandsTogether() {
        for hand in [Hand.right, .left] {
            sides(.together, .apart, TouchLimits.together, step: 3) { a in changed(.together) { if $0.step == 3 && $0.hand == hand { $0.onUs -= Int64(a * 1000) } } }
            XCTAssertEqual(fault(.together, changed(.together) { if $0.step == 3 && $0.hand == hand { $0.onUs -= 90_000 } })?.hand, hand)
        }
    }

    func testThePedal() {
        let beat: Int64 = 1_000_000, on = (0..<4).map { Int64($0) * 2 * beat }
        func pedal(_ moves: [(Int64, Bool)]) -> [PerformanceEvent] {
            var v = good(.pedal, beat: beat); v.pedal = moves.map { ($0.0, $0.1) }; return v.events
        }
        /// Clean everywhere but at one chord.
        func at(_ i: Int, _ moves: [(Int64, Bool)]) -> [PerformanceEvent] {
            var all: [(Int64, Bool)] = [(250_000, true)]
            for k in 1..<4 {
                let here: [(Int64, Bool)] = k == i ? moves : [(60_000, false), (250_000, true)]
                for m in here { all.append((on[k] + m.0, m.1)) }
            }
            return pedal(all)
        }
        XCTAssertEqual(judge(.pedal, at(9, [])), .met)
        XCTAssertEqual(fault(.pedal, at(2, [])), TouchFault(.pedalStayed, step: 2))
        XCTAssertEqual(fault(.pedal, at(2, [(-120_000, false), (-60_000, true)])), TouchFault(.pedalEarly, step: 2))
        XCTAssertEqual(fault(.pedal, at(1, [(60_000, false), (1_300_000, true)])), TouchFault(.pedalLate, step: 1))
        XCTAssertEqual(fault(.pedal, at(1, [(60_000, false)])), TouchFault(.pedalNotAgain, step: 1))
        XCTAssertEqual(fault(.pedal, at(3, [(60_000, false)])), TouchFault(.pedalNotAgain, step: 3))
        XCTAssertEqual(fault(.pedal, at(2, [(-900_000, false), (300_000, true)])), TouchFault(.pedalNotDown, step: 2))
        XCTAssertEqual(fault(.pedal, at(2, [(-140_000, false), (200_000, true)])), TouchFault(.silence, step: 2))
        // Never pressed, or not all the way: the app cannot tell why.
        XCTAssertEqual(judge(.pedal, pedal([])), .cannotTell(.noPedal))
        XCTAssertEqual(judge(.pedal, at(9, []).map { var e = $0; if e.type == .pedal { e.pedalValue = e.pedalValue! / 3 }; return e }), .cannotTell(.noPedal))
    }

    // MARK: Cannot tell

    func testCannotTellIsNeverNotYet() {
        for t in turns {
            let g = t.goal, e = good(g).events
            let firstOn = e.firstIndex { $0.type == .noteOn }!
            XCTAssertEqual(judge(g, e.map { var x = $0; if x.pitch == e[firstOn].pitch { x.pitch! += 1 }; return x }), .cannotTell(.wrongNotes))
            XCTAssertEqual(judge(g, Array(e.prefix(firstOn + 1))), .cannotTell(.tooFew))
            XCTAssertEqual(judge(g, []), .cannotTell(.tooFew))
            var cut = Array(e.prefix(firstOn + 1)); cut.append(PerformanceEvent(seq: 99, type: .disconnect, timeUs: cut.last!.timeUs + 1))
            XCTAssertEqual(judge(g, cut), .cannotTell(.disconnected))
            // One loudness for every key.
            let flat = e.map { var x = $0; if x.type == .noteOn { x.velocity = 64 }; return x }
            if g.needsLoudness && t.task.steps.count > 2 { XCTAssertEqual(judge(g, flat), .cannotTell(.noLoudness), "\(g)") }
            else if !g.needsLoudness { XCTAssertEqual(judge(g, flat), .met, "\(g) needs no loudness") }
            let down = [PerformanceEvent(seq: 0, type: .pedal, pedalValue: 127, timeUs: -1)] + e
            if g.needsNoPedal { XCTAssertEqual(judge(g, down), .cannotTell(.pedalDown), "\(g)") }
        }
    }

    func testHowFarATryHasCome() {
        let t = turn(.joined).task, e = good(.joined).events
        XCTAssertEqual(TouchPlaying(task: t, events: []).progress, .waiting(step: 0))
        XCTAssertEqual(TouchPlaying(task: t, events: Array(e.prefix(2))).progress, .waiting(step: 2), "Two keys down")
        XCTAssertEqual(TouchPlaying(task: t, events: Array(e.dropLast())).progress, .lettingGo)
        XCTAssertEqual(TouchPlaying(task: t, events: e).progress, .over)
        XCTAssertEqual(TouchPlaying(task: t, events: [.noteOn(61, at: 0)]).progress, .wrongNote)
    }

    // MARK: Human unevenness, and every sentence read back

    private struct Dice { var x: UInt64
        mutating func one() -> Double { x ^= x << 13; x ^= x >> 7; x ^= x << 17; return Double(x % 1_000_000) / 1_000_000 }
        /// About normal, spread 1.
        mutating func wobble() -> Double { (0..<12).map { _ in one() }.reduce(0, +) - 6 }
    }
    private func human(_ v: TouchVersion, _ size: Double, _ d: inout Dice) -> [PerformanceEvent] {
        var v = v
        for i in v.keys.indices {
            let same = i > 0 && v.keys[i].step == v.keys[i - 1].step && v.keys[i].hand == v.keys[i - 1].hand
            v.keys[i].onUs = max(0, v.keys[i].onUs + Int64(d.wobble() * 15_000 * size) / (same ? 2 : 1))
            v.keys[i].offUs = max(v.keys[i].onUs + 40_000, v.keys[i].offUs + Int64(d.wobble() * 15_000 * size))
            v.keys[i].velocity = min(127, max(1, v.keys[i].velocity + Int((d.wobble() * 4 * size).rounded())))
        }
        for i in v.pedal.indices { v.pedal[i].timeUs += Int64(d.wobble() * 30_000 * size) }
        v.pedal.sort { $0.timeUs < $1.timeUs }
        return v.events
    }

    /// One plain slip in an otherwise good try: a note 45% of a beat late, a gap of 120 ms, a pair 110 ms apart …
    private func oneSlip(_ g: TouchGoal) -> TouchVersion {
        var v = good(g)
        for i in v.keys.indices {
            let s = v.keys[i].step
            switch g {
            case .even: if s >= 3 { v.keys[i].onUs += 315_000; v.keys[i].offUs += 315_000 }
            case .joined: if s == 2 { v.keys[i].offUs = 3 * 700_000 - 120_000 }
            case .short: if s == 7 { v.keys[i].offUs = v.keys[i].onUs + 500_000 }
            case .grow: if s == 3 { v.keys[i].velocity -= 36 }
            case .lean: v.keys[i].velocity = 70
            case .tune: v.keys[i].velocity = 70
            case .together: if s == 3 && v.keys[i].hand == .left { v.keys[i].onUs -= 130_000 }
            case .pedal: break
            }
        }
        if g == .pedal { v.pedal.removeSubrange(3...4) }      // stays down through the third chord
        return v
    }

    /// Made-up unevenness, not measured from anyone: each key 15 ms early or late, 4 steps louder or softer, the pedal 30 ms.
    /// A good try wrongly refused is worse than a slightly loose one let through: under 1 in 50, in every lesson.
    func testHumanUnevennessCanPass() {
        var d = Dice(x: 20_261_227), report: [String] = []
        let tries = 1000
        for t in turns {
            var met = 0, missed = 0, slips = 0
            for _ in 0..<tries {
                if TouchJudge.judge(t.goal, task: t.task, events: human(good(t.goal), 1, &d)) == .met { met += 1 }
                if case .notYet = TouchJudge.judge(t.goal, task: t.task, events: human(TouchVersion(t.goal, task: t.task, good: false, beatUs: 700_000), 1, &d)) { missed += 1 }
                if case .notYet = TouchJudge.judge(t.goal, task: t.task, events: human(oneSlip(t.goal), 1, &d)) { slips += 1 }
            }
            func share(_ n: Int) -> String { String(format: "%.1f%%", Double(n) * 100 / Double(tries)) }
            report.append("\(t.goal) \(share(met)) \(share(missed)) \(share(slips))")
            XCTAssertGreaterThan(met, tries * 98 / 100, "\(t.goal): \(met) of \(tries) good tries pass")
            XCTAssertGreaterThan(missed, tries * 95 / 100, "\(t.goal): \(missed) of \(tries) other tries are not there yet")
            XCTAssertGreaterThan(slips, tries * 90 / 100, "\(t.goal): \(slips) of \(tries) tries with one plain slip are not there yet")
        }
        print("TOUCH met by good, missed by the other version, missed with one slip:", report.joined(separator: ", "))
    }

    func testEverySentenceIsTrueForWildPlaying() {
        var d = Dice(x: 77), seen = Set<String>()
        for t in turns {
            for size in [2.0, 4, 7] {
                for goodOne in [true, false] {
                    for _ in 0..<150 {
                        let o = judge(t.goal, human(TouchVersion(t.goal, task: t.task, good: goodOne, beatUs: 350_000 + Int64(d.one() * 700_000)), size, &d))
                        if case .notYet(let f) = o { seen.insert("\(t.goal) \(f.kind)") }
                    }
                }
            }
        }
        XCTAssertGreaterThan(seen.count, 15, "\(seen.sorted())")
    }

    func testTheCheckerCatchesAFalseSentence() {
        let t = turn(.joined), gap = changed(.joined) { if $0.step == 2 { $0.offUs -= 200_000 } }
        XCTAssertNotNil(TouchCheck.fault(t.met, turn: t, events: gap))
        XCTAssertNotNil(TouchCheck.fault("There was a gap after the second note, D.", turn: t, events: gap))
        XCTAssertNotNil(TouchCheck.fault("There was a gap after the third note, F.", turn: t, events: gap), "The wrong name")
        XCTAssertNil(TouchCheck.fault("There was a gap after the third note, E.", turn: t, events: gap))
        XCTAssertNotNil(TouchCheck.fault("Lovely.", turn: t, events: gap), "A sentence it cannot read")
    }

    // MARK: The picture

    func testThePicture() throws {
        let t = turn(.joined), gap = changed(.joined) { if $0.step == 2 { $0.offUs -= 200_000 } }
        let p = try XCTUnwrap(TouchPicture.pair(.joined, task: t.task, events: gap))
        XCTAssertEqual(p.mine.blocks.count, 5); XCTAssertEqual(p.aim.blocks.count, 5)
        XCTAssertEqual(p.mine.zones.count, 1); XCTAssertTrue(p.aim.zones.isEmpty)
        XCTAssertEqual(p.mine.words.filter { $0.kind == .mark }.map(\.text), ["gap"])
        let hole = p.mine.blocks[3].x - (p.mine.blocks[2].x + p.mine.blocks[2].width)
        XCTAssertEqual(p.mine.zones[0].width, hole, accuracy: 0.1); XCTAssertGreaterThan(hole, 10)
        XCTAssertNil(TouchPicture.pair(.joined, task: t.task, events: []), "Nothing to compare")
        for t in turns {
            for g in [true, false] {
                let p = try XCTUnwrap(TouchPicture.pair(t.goal, task: t.task, events: TouchVersion(t.goal, task: t.task, good: g).events))
                XCTAssertEqual(p.mine.words.contains { $0.kind == .mark }, !g, "\(t.goal): what stands out has a word, not only a colour")
                for pic in [p.mine, p.aim] {
                    for b in pic.blocks { XCTAssertTrue(b.x >= 0 && b.x + b.width <= pic.width + 0.1 && b.y >= 0 && b.y + b.height <= pic.height + 0.1, "\(t.goal) \(b)") }
                    for w in pic.words { XCTAssertTrue((0...pic.width).contains(w.x) && (0...pic.height).contains(w.y), "\(t.goal) \(w)") }
                }
            }
        }
    }

    // MARK: The session

    private func session(_ kind: TouchLesson.Kind, song: SongEntry? = nil) -> TouchSession { TouchSession(lesson: Self.pack.lesson(kind)!, shared: Self.pack.shared, song: song) }

    func testALessonFromStartToEnd() {
        var s = session(.joined)
        let yes = good(.joined).events, no = TouchVersion(.joined, task: s.turn.task, good: false).events
        XCTAssertEqual(s.now, .listen); s.goOn(); XCTAssertEqual(s.now, .listen, "It waits for the tap")
        s.answer(first: false); XCTAssertEqual(s.now, .listened(found: false))
        s.goOn(); XCTAssertEqual(s.now, .how); s.goOn(); XCTAssertEqual(s.now, .play)
        s.played([]); XCTAssertEqual(s.now, .result, "Cannot tell: no question first")
        s.goOn(); s.played(no); XCTAssertEqual(s.now, .ask, "Your ears before the picture")
        s.judged(yes: true); XCTAssertEqual(s.result?.heard, Self.pack.shared.heardOther); XCTAssertEqual(s.now, .result)
        s.goOn(); s.played(yes); XCTAssertEqual(s.now, .result, "Asked once"); XCTAssertEqual(s.inARow, 1)
        s.goOn(); s.played(Array(yes.prefix(1))); XCTAssertEqual(s.inARow, 1, "Cannot tell takes nothing away")
        s.goOn(); s.played(no); XCTAssertEqual(s.inARow, 0)
        for _ in 0..<2 { s.goOn(); s.played(yes) }
        XCTAssertEqual(s.result?.next, Self.pack.shared.goalMet)
        s.goOn(); XCTAssertEqual(s.now, .done); XCTAssertEqual(s.line, Self.pack.shared.done)
        s.startAgain(); XCTAssertEqual(s.now, .listen)
    }

    func testAfterThreeMissesItPlaysTheTwoAgain() {
        var s = session(.joined)
        s.skip(); s.goOn()
        for _ in 0..<3 { s.played(TouchVersion(.joined, task: s.turn.task, good: false).events); s.judged(yes: false); XCTAssertEqual(s.now, .result); if s.result?.next != Self.pack.shared.listenAgain { s.goOn() } }
        s.goOn(); XCTAssertEqual(s.now, .listen)
    }

    func testEveryLessonEndsWhateverIsSkippedOrPlayed() {
        let song = ContentPack.loadBundled().songs.first { TouchBars.find(.joined, in: $0) != nil && TouchBars.find(.pedal, in: $0) == nil }!
        for l in Self.pack.lessons {
            for playing in [true, false] {
                var s = session(l.kind, song: song), steps = 0
                while s.now != .done && steps < 60 {
                    steps += 1
                    XCTAssertFalse(s.line.isEmpty || s.line.contains("{"), "\(l.kind) \(s.now)")
                    guard playing else { s.skip(); continue }
                    switch s.now {
                    case .listen: s.answer(first: true)
                    case .play: s.played(TouchVersion(s.turn.goal, task: s.turn.task, good: true).events)
                    case .ask: s.judged(yes: true)
                    default: s.goOn()
                    }
                }
                XCTAssertEqual(s.now, .done, "\(l.kind)"); XCTAssertLessThan(steps, 25)
                XCTAssertEqual(s.line, !playing ? Self.pack.shared.stopped : TouchBars.find(l.kind, in: song) == nil ? Self.pack.shared.noBars : Self.pack.shared.done)
            }
        }
    }

    // MARK: With a piano on it

    private func run(_ kind: TouchLesson.Kind, song: SongEntry? = nil) -> TouchRun { TouchRun(session(kind, song: song)) }
    private func play(_ r: inout TouchRun, _ e: [PerformanceEvent], from us: inout Int64) {
        for x in e { var y = x; y.timeUs += us; r.receive(y) }
        us += (e.last?.timeUs ?? 0) + 1_000_000
    }

    func testAWholeLessonWithTheHandsOnThePiano() {
        for l in Self.pack.lessons {
            var r = run(l.kind), us: Int64 = 0
            for i in l.turns.indices {
                XCTAssertEqual(r.session.turnIndex, i)
                r.answer(first: true); r.goOn()
                XCTAssertEqual(r.session.now, .how)
                let e = TouchVersion(r.session.turn.goal, task: r.session.turn.task, good: true).events
                play(&r, e, from: &us)      // straight from the sentence on how
                XCTAssertEqual(r.session.now, .ask, "\(l.kind)"); XCTAssertEqual(r.session.inARow, 1)
                play(&r, e, from: &us); XCTAssertEqual(r.session.now, .ask, "Keys do not answer a question")
                r.judged(yes: true)
                play(&r, e, from: &us)      // straight from the picture
                XCTAssertEqual(r.session.inARow, 2, "\(l.kind)"); XCTAssertFalse(r.session.nextIsATry)
                play(&r, e, from: &us); XCTAssertEqual(r.session.now, .result, "The goal is met: keys start nothing")
                XCTAssertFalse(r.session.isFinished)
                r.goOn()
            }
            XCTAssertEqual(r.session.now, .done); XCTAssertTrue(r.session.isFinished, "\(l.kind)")
        }
    }

    func testATryThatStopsIsHandedInAfterAPause() {
        var r = run(.joined), us: Int64 = 0
        r.skip(); r.goOn()
        let e = good(.joined).events
        r.tick(at: 99_000_000); XCTAssertEqual(r.session.now, .play, "Nothing was tried")
        play(&r, Array(e.prefix(4)), from: &us)
        let last = us - 1_000_000
        r.tick(at: last + 2_000_000); XCTAssertEqual(r.session.now, .play)
        r.tick(at: last + 7_000_000); XCTAssertEqual(r.session.result?.outcome, .cannotTell(.tooFew))
        // Every note played, the last key kept down.
        us += 9_000_000
        play(&r, Array(e.dropLast()), from: &us); XCTAssertEqual(r.session.now, .play)
        r.tick(at: us - 1_000_000 + 3_000_000); XCTAssertEqual(r.session.result?.outcome, .met)
    }

    func testPlayingOnAfterOtherNotesIsNoNewTry() {
        var r = run(.joined), us: Int64 = 0
        r.skip(); r.goOn()
        // F sharp for E, then on to the end and at once back to C.
        for (i, p) in [60, 62, 66, 65, 67, 60].enumerated() { r.receive(.noteOn(p, at: Int64(i) * 400_000)); r.receive(.noteOff(p, at: Int64(i) * 400_000 + 380_000)) }
        XCTAssertEqual(r.session.now, .result); XCTAssertEqual(r.session.result?.outcome, .cannotTell(.wrongNotes)); XCTAssertFalse(r.hasBegun)
        us = 4_000_000
        play(&r, good(.joined).events, from: &us)
        XCTAssertEqual(r.session.result?.outcome, .met, "After a moment's quiet the first note starts again")
    }

    func testThePedalAndTheCable() {
        func down(_ on: Bool, _ us: Int64) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .pedal, pedalValue: on ? 100 : 0, timeUs: us) }
        // Pressed before the first note, and never again.
        var r = run(.joined), us: Int64 = 1_000_000
        r.skip(); r.goOn(); r.receive(down(true, 0)); XCTAssertTrue(r.pedalDown); XCTAssertFalse(r.hasBegun)
        play(&r, good(.joined).events, from: &us); r.tick(at: us + 5_000_000)
        XCTAssertEqual(r.session.result?.outcome, .cannotTell(.pedalDown))
        // Pressed and let go before the first note: up.
        r = run(.joined); us = 1_000_000
        r.skip(); r.goOn(); r.receive(down(true, 0)); r.receive(down(false, 10)); play(&r, good(.joined).events, from: &us)
        XCTAssertEqual(r.session.now, .ask); XCTAssertEqual(r.session.inARow, 1)
        // The pedal lesson without a pedal: cannot tell, and never "not yet".
        r = run(.pedal); us = 0
        r.skip(); r.goOn(); play(&r, good(.pedal).events.filter { $0.type != .pedal }, from: &us)
        XCTAssertEqual(r.session.now, .result); XCTAssertEqual(r.session.result?.outcome, .cannotTell(.noPedal)); XCTAssertFalse(r.pedalHeard)
        // Unplugged before a note: nothing. In the middle: cannot tell.
        r = run(.joined); r.skip(); r.goOn(); r.receive(PerformanceEvent(seq: 0, type: .disconnect, timeUs: 0)); XCTAssertEqual(r.session.now, .play)
        r.receive(.noteOn(60, at: 10)); r.receive(PerformanceEvent(seq: 0, type: .disconnect, timeUs: 20))
        XCTAssertEqual(r.session.result?.outcome, .cannotTell(.disconnected))
    }

    func testTheDotsFollowTheKeys() {
        var r = run(.together); r.skip(); XCTAssertNil(r.step); r.goOn()
        XCTAssertEqual(r.step, 0); r.receive(.noteOn(60, at: 0)); XCTAssertEqual(r.step, 0, "The left hand's key is still to come")
        r.receive(.noteOn(55, at: 9)); XCTAssertEqual(r.step, 1)
    }

    // MARK: What is saved, and the way in after a run

    func testWhatIsSaved() throws {
        var p = AppProgress()
        let l = Self.pack.lesson(.joined)!, before = p
        p.finishTouchLesson(l, day: "2026-12-28"); p.finishTouchLesson(l, day: "2026-12-29")
        XCTAssertEqual(p.touch, ["touch.joined": TouchProgress(times: 2, day: "2026-12-29")])
        var rest = p; rest.touch = [:]; XCTAssertEqual(rest, before, "Nothing else changes")
        XCTAssertEqual(try ProgressStore.readBackup(ProgressStore.encodeBackup(p)).progress.touch, p.touch)
        // An older file has none; a damaged entry loses only itself; a field of a later version is passed over.
        XCTAssertTrue(try JSONDecoder().decode(AppProgress.self, from: Data("{}".utf8)).touch.isEmpty)
        let odd = try JSONDecoder().decode(AppProgress.self, from: Data(#"{"touch":{"touch.joined":{"times":3,"later":[1]},"touch.even":7,"touch.short":{"times":"x"}}}"#.utf8))
        XCTAssertEqual(odd.touch, ["touch.joined": TouchProgress(times: 3), "touch.short": TouchProgress()])
        p.resetKeepingSettings(); XCTAssertTrue(p.touch.isEmpty)
        // Something skipped: not finished.
        var s = session(.joined); while s.now != .done { s.skip() }
        XCTAssertFalse(s.isFinished)
    }

    func testTheHintOffersALessonOnlyWhenItIsAboutThatTouch() throws {
        func offer(_ intent: MusicalIntent = MusicalIntent(melody: .right), _ set: (inout TechniqueReport) -> Void) -> TouchLesson.Kind? {
            var t = TechniqueReport(outliers: []); set(&t)
            return TouchLesson.offered(after: TechniqueMetrics.cue(for: t, intent: intent, bothHands: true), technique: t)
        }
        XCTAssertNil(offer { _ in }, "No hint, no lesson")
        XCTAssertEqual(offer { $0.timingSpreadMs = 60 }, .even)
        XCTAssertEqual(offer { $0.handSyncMs = 60 }, .together)
        XCTAssertEqual(offer { $0.handBalance = -9 }, .tune)
        XCTAssertEqual(offer { $0.legatoShare = 0.2 }, .joined)
        XCTAssertNil(offer { $0.heldFullShare = 0.2; $0.legatoShare = 0.2 }, "That hint is about long notes")
        XCTAssertNil(TouchLesson.offered(after: nil as PedalReport?))
        XCTAssertNil(TouchLesson.offered(after: PedalReport(cleanChanges: 4)))
        XCTAssertEqual(TouchLesson.offered(after: PedalReport(cleanChanges: 4, blurredChanges: 1)), .pedal)
        // What the cloud build's `touch-hint` plays: Ode to Joy, bars 1-4 on the beat, every key let go after 85% of its length.
        let ode = try XCTUnwrap(ContentPack.loadBundled().songs.first { $0.id == "ode-to-joy" })
        let t = ode.score.timeline(passage: ode.score.passage(measures: 0, 3), tempoPercent: 60)
        var events = t.attacks(for: .both).flatMap { [PerformanceEvent.noteOn($0.midi, at: $0.timeUs), .noteOff($0.midi, at: $0.timeUs + $0.durationUs * 85 / 100)] }.sorted { $0.timeUs < $1.timeUs }
        for i in events.indices { events[i].seq = Int64(i + 1) }
        let report = RhythmEvaluator.evaluate(timeline: t, hand: .both, events: events)
        XCTAssertEqual(report.result, .pass)
        let measured = TechniqueMetrics.measure(timeline: t, report: report, events: events, intent: ode.intent)
        let cue = TechniqueMetrics.cue(for: measured, intent: ode.intent, bothHands: true)
        XCTAssertEqual(TouchLesson.offered(after: cue, technique: measured), .joined, "\(String(describing: cue))")
        XCTAssertEqual(Self.pack.lesson(.joined)!.offer, "Joined notes, 3 min")
    }

    func testTheSongAndItsTwoBars() throws {
        let songs = ContentPack.loadBundled().songs, joined = Self.pack.lesson(.joined)!
        var p = AppProgress()
        XCTAssertNil(joined.song(from: songs, progress: p), "Nothing practised yet")
        let fits = songs.filter { TouchBars.find(.joined, in: $0) != nil }, other = try XCTUnwrap(songs.first { TouchBars.find(.joined, in: $0) == nil })
        for (i, s) in [fits[0], fits[1], other].enumerated() { var x = SongProgress(songId: s.id); x.lastPracticed = Date(timeIntervalSince1970: Double(i)); p.songs[s.id] = x }
        XCTAssertEqual(joined.song(from: songs, progress: p)?.id, fits[1].id, "The last one practised that has bars")
        XCTAssertNil(Self.pack.lesson(.short)!.song(from: songs, progress: p))
        // The two bars alone can be written out and read again, in every song.
        for s in songs { for kind in TouchLesson.Kind.allCases {
            guard let b = TouchBars.find(kind, in: s) else { continue }
            let two = b.excerpt(of: s.score)
            XCTAssertEqual(two.measures.map(\.index), [0, 1]); XCTAssertFalse(two.notes.isEmpty)
            XCTAssertEqual(two.timeline(passage: two.wholePassage).measureIndexes, [0, 1], "\(s.id) \(kind)")
            let again = try ScoreImporter.importXML(Data(MusicXMLWriter.write(two, singleStaff: b.hand != .both, showTempo: false).utf8), fallbackTitle: "x").score
            XCTAssertEqual(again.notes.filter(\.isAttack).map(\.midi).sorted(), two.notes.filter(\.isAttack).map(\.midi).sorted(), "\(s.id) \(kind)")
            XCTAssertTrue(b.names(in: s.score).hasPrefix("bars "))
        } }
    }

    // MARK: The owner's ten minutes

    func testTheTouchTestIsReadBackFromARecording() throws {
        let xml = try TouchTest.musicXML(Self.pack), score = try ScoreImporter.importXML(Data(xml.utf8), fallbackTitle: "x").score
        XCTAssertEqual(score.title, TouchTest.title); XCTAssertEqual(score.measures.count, 33)
        for w in TouchTest.ways { XCTAssertTrue(xml.contains(">\(w.words)<"), w.words) }
        // Bar after bar as its words ask; the pedal stays down between two tries now and then.
        var events: [PerformanceEvent] = [], at: Int64 = 0
        for bar in 0..<33 {
            let w = TouchTest.ways[bar / 3]
            var v = TouchVersion(w.goal ?? .grow, task: TouchTest.task(w, Self.pack), good: w.asked)
            if w.goal == nil { for (i, loud) in [45, 60, 80, 62, 44].enumerated() { v.keys[i].velocity = loud } }
            if w.goal == .short { for i in v.keys.indices { v.keys[i].offUs = v.keys[i].onUs + 130_000 } }
            events += v.events.map { var e = $0; e.timeUs += at; return e }
            at = events.last!.timeUs + 900_000
        }
        // One wrong key on the way in the second bar.
        let slip = events.firstIndex { $0.timeUs > 5_500_000 }!
        events.insert(.noteOn(73, at: events[slip].timeUs), at: slip)
        for i in events.indices { events[i].seq = Int64(i + 1) }
        let trace = PerformanceTrace(header: TraceHeader(songId: "import-x", passage: score.wholePassage, hand: .both, mode: .wait, tempoPercent: 100, score: score), events: events)
        let tries = TouchTest.read(try PerformanceTrace(jsonLines: trace.jsonLines()), pack: Self.pack)
        XCTAssertEqual(tries.count, 33)
        var unread = 0
        for t in tries {
            let p = TouchPlaying(task: t.task, events: t.events)
            guard p.problem == nil else { unread += 1; continue }
            // The short notes stand alone here, without the five before them.
            guard let goal = t.way.goal else { XCTAssertEqual(TouchFigures(p).loudness, [45, 60, 80, 62, 44]); continue }
            if goal != .short {
                let outcome = TouchJudge.judge(goal, task: t.task, events: t.events)
                XCTAssertEqual(outcome == .met, t.way.asked, "\(t.way.words): \(outcome)")
            } else { XCTAssertLessThan(TouchFigures(p).held.max()!, 200) }
        }
        XCTAssertEqual(unread, 1, "Only the try with the wrong key")
        XCTAssertTrue(TouchTest.report(tries).contains("Pedal values that arrived: 0 127"))
        XCTAssertTrue(TouchTest.report(tries).contains("11 rise, fall\n  loudness 45 60 80 62 44"))
        XCTAssertNil(TouchTest.refusal(trace))
        // A recording of the piece as it was before, with 30 bars, gets a sentence and no figures.
        var old = trace
        old.header.scoreSnapshot?.measures.removeLast(3)
        XCTAssertEqual(TouchTest.read(old, pack: Self.pack).count, 0)
        XCTAssertEqual(TouchTest.refusal(old), "This recording is of a touch test with 30 bars. The touch test now has 33, so this one is not read. Import the new file and play that.")
        // The file the owner imports is this piece.
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../docs/touch-test/touch-test.musicxml").standardized
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), xml)
    }

    // MARK: Bars of a song

    func testBarsThatFit() throws {
        func song(_ rh: String, _ lh: String = "", _ intent: MusicalIntent = .unknown) throws -> SongEntry { SongEntry(id: "t", origin: .bundled, score: try tiny(rh, lh), intent: intent) }
        let steps = try song("C4:w | C4:q D4 E4 F4 | G4 F4 E4 D4 | C4:w")
        XCTAssertEqual(TouchBars.find(.joined, in: steps)?.bars, 1...2)
        XCTAssertEqual(TouchBars.find(.even, in: steps)?.hand, .right)
        XCTAssertNil(TouchBars.find(.short, in: steps)); XCTAssertNil(TouchBars.find(.tune, in: steps)); XCTAssertNil(TouchBars.find(.pedal, in: steps)); XCTAssertNil(TouchBars.find(.together, in: steps))
        XCTAssertNil(TouchBars.find(.joined, in: try song("C4:q D4 E4 F4 | G4 F4 E4 D4", "", MusicalIntent(touch: .mixed))), "No slur in a piece of mixed touch")
        XCTAssertEqual(TouchBars.find(.louder, in: steps)?.bars, 1...2)
        XCTAssertNil(TouchBars.find(.louder, in: try song("G4:q F4 E4 D4 | C4:w")))
        let both = try song("C4:q D4 E4 F4 | G4:h E4", "C3:h G2 | C3:h C3", MusicalIntent(melody: .right))
        XCTAssertEqual(TouchBars.find(.tune, in: both), TouchBars(bars: 0...1, hand: .both, tuneHand: .right))
        XCTAssertEqual(TouchBars.find(.together, in: both)?.hand, .both)
        var dots = steps
        for i in dots.score.notes.indices { dots.score.notes[i].staccato = true }
        XCTAssertNotNil(TouchBars.find(.short, in: dots)); XCTAssertNil(TouchBars.find(.joined, in: dots))
    }
}
