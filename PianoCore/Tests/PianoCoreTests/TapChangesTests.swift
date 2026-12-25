import XCTest
@testable import Curriculum

/// Tap the changes: from the times of taps to boxes and a speed (docs/PLAY-FROM-CHORDS.md). Made-up songs only.
final class TapChangesTests: XCTestCase {
    private typealias Box = ChordSheet.Box

    private func sheet(_ parts: [(String, String)], order: [Int]? = nil, beats: ChordSheet.Beats = .four) -> ChordSheet {
        var s = ChordSheet(name: "Made up", parts: [], order: [], beats: beats)
        for p in parts { s.addPart(named: p.0, boxes: p.1.split(separator: " ").map { Box(String($0)) }) }
        if let order { s.order = order.map { s.parts[$0].id } }
        return s
    }

    /// Eight taps with the beat from 0, then a pause.
    private func begin(_ sheet: ChordSheet, beat: Double = 0.5) throws -> TapChanges {
        var t = try XCTUnwrap(TapChanges(sheet))
        for i in 0..<8 { XCTAssertEqual(t.stage, .beat); t.tap(at: Double(i) * beat) }
        XCTAssertEqual(t.stage, .changes)
        return t
    }

    /// Taps at the start of each chord of `beats` beats and at the end of the last, from `start`. Returns the end.
    @discardableResult
    private func tap(_ t: inout TapChanges, _ beats: [Int], from start: Double, beat: Double = 0.5, first: Bool = true) -> Double {
        var at = start
        if first { t.tap(at: at) }
        for b in beats { at += Double(b) * beat; t.tap(at: at) }
        return at
    }

    /// Beats each box of a part is heard for, by the bars it is packed into; a chord's boxes added up.
    private func heard(_ boxes: [Box], _ beats: ChordSheet.Beats) -> [Int] {
        var eighths = [Int](repeating: 0, count: boxes.count)
        for bar in ChordSheet.pack(boxes, beats: beats) { for slot in bar { eighths[slot.box] += slot.length } }
        return TapChanges.joined(boxes).map { $0.boxes.reduce(0) { $0 + eighths[$1] } / (beats == .six ? 3 : 2) }
    }

    // MARK: Exact taps

    func testEveryLengthComesBackExactlyInItsBoxes() {
        for beats in ChordSheet.Beats.allCases {
            let bar = beats.count
            for from in 0..<bar {
                for n in 1...(6 * bar) {
                    // Something before it to begin inside a bar, and something after it to fill the last one.
                    let left = (bar - (from + n) % bar) % bar
                    var boxes: [Box] = []
                    var want: [Int] = []
                    if from > 0 { boxes += TapResult.boxes([Box("C")], beats: from, from: 0, beats); want.append(from) }
                    boxes += TapResult.boxes([Box("G")], beats: n, from: from, beats); want.append(n)
                    if left > 0 { boxes += TapResult.boxes([Box("D")], beats: left, from: (from + n) % bar, beats); want.append(left) }
                    XCTAssertEqual(heard(boxes, beats), want, "\(beats.rawValue), \(n) from \(from)")
                }
            }
        }
    }

    func testExactTapsGiveExactLengths() throws {
        let lengths: [ChordSheet.Beats: [[Int]]] = [
            .four: [[4, 4, 4, 4], [2, 2, 4, 2, 2], [8, 4, 4], [12, 4], [6, 2, 4, 4], [1, 3, 4, 4], [3, 1, 4, 4], [2, 1, 1, 4, 4], [16, 4, 4], [4], [2, 4, 2, 4, 4]],
            .three: [[3, 3, 3, 3], [2, 1, 3, 3], [6, 3, 3], [9, 3], [1, 1, 1, 3, 3], [1, 2, 3, 3], [5, 1, 3, 3], [3]],
            .six: [[2, 2, 2, 2], [1, 1, 2, 2], [4, 2, 2], [6, 2], [3, 1, 2, 2], [2]],
        ]
        let names = ["C", "G", "Am", "F", "Dm", "E7", "Bb"]
        for (beats, all) in lengths {
            for beat in [0.35, 0.5, 0.8] {
                for one in all {
                    let s = sheet([("Verse", names.prefix(one.count).joined(separator: " "))], beats: beats)
                    var t = try begin(s, beat: beat)
                    tap(&t, one, from: 20, beat: beat)
                    XCTAssertEqual(t.stage, .done)
                    let result = try XCTUnwrap(t.result)
                    let note = "\(beats.rawValue) \(one) at \(beat)"
                    XCTAssertEqual(heard(result.parts[0].boxes, beats), one, note)
                    XCTAssertEqual(result.speed, Int((60 / beat).rounded()), note)
                    XCTAssertEqual(result.unsureCount, 0, note)
                    let after = result.applied(to: s)
                    XCTAssertEqual(after.barCount * beats.count, one.reduce(0, +), note)
                    // What is saved reads back the same.
                    let data = try JSONEncoder().encode(after)
                    XCTAssertEqual(try JSONDecoder().decode(ChordSheet.self, from: data), after)
                }
            }
        }
    }

    func testThreeBarsAndABarAndAHalfAreTwoBoxes() throws {
        var t = try begin(sheet([("Verse", "C G Am F")]))
        tap(&t, [12, 6, 2, 4], from: 10)
        XCTAssertEqual(try XCTUnwrap(t.result).parts[0].boxes, [Box("C", length: 8), Box("C"), Box("G"), Box("G", length: 2), Box("Am", length: 2), Box("F")])
    }

    // MARK: What is one tap

    func testChordsThatSoundTheSameAreOneTap() throws {
        let s = sheet([("Verse", "C C G A# Bb N.C. NC Zz9 Zz9 C")])
        XCTAssertEqual(TapChanges.joined(s.parts[0].boxes).map(\.boxes), [0..<2, 2..<3, 3..<5, 5..<7, 7..<9, 9..<10])
        var t = try begin(s)
        tap(&t, [8, 2, 2, 4, 4, 4], from: 10)
        let boxes = try XCTUnwrap(t.result).parts[0].boxes
        // The learner's own two boxes of C stay two. The silence and the name the app does not know are kept.
        XCTAssertEqual(boxes, [Box("C"), Box("C"), Box("G", length: 2), Box("A#", length: 2), Box("N.C."), Box("Zz9"), Box("C")])
        XCTAssertNotNil(boxes[5].reading.help)
    }

    func testTwoTouchesAreOneTap() throws {
        var t = try begin(sheet([("Verse", "C G")]))
        XCTAssertTrue(t.tap(at: 10))
        XCTAssertFalse(t.tap(at: 10.1))
        XCTAssertEqual(t.coming?.tapped, 1)
        XCTAssertTrue(t.tap(at: 12))
        XCTAssertFalse(t.tap(at: 11.95))      // the touch that landed first but was told of second
        XCTAssertTrue(t.tap(at: 14))
        XCTAssertEqual(t.stage, .done)
        XCTAssertFalse(t.tap(at: 16))
    }

    // MARK: The beat

    func testTheBeat() throws {
        XCTAssertEqual(TapChanges.beat(of: [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5]), 0.5, accuracy: 1e-9)
        XCTAssertEqual(TapChanges.beat(of: [0, 0.5, 1, 2, 2.5, 3, 3.5, 4]), 0.5, accuracy: 1e-9)      // one left out
        var t = try XCTUnwrap(TapChanges(sheet([("Verse", "C G")])))
        for i in 0..<5 { t.tap(at: Double(i) * 0.5) }
        XCTAssertEqual(t.beatsTapped, 5)
        t.tap(at: 9)                          // a pause: counted from the start
        XCTAssertEqual(t.beatsTapped, 1)
        for i in 1..<8 { t.tap(at: 9 + Double(i) * 0.75) }
        XCTAssertEqual(t.tappedSpeed, 80)
        // Fingers that go on with the beat start no chord.
        XCTAssertFalse(t.tap(at: 9 + 8 * 0.75))
        XCTAssertFalse(t.tap(at: 9 + 9 * 0.75))
        XCTAssertEqual(t.coming?.tapped, 0)
        XCTAssertTrue(t.tap(at: 9 + 12 * 0.75))
        XCTAssertEqual(t.coming?.tapped, 1)
    }

    // MARK: Parts

    func testAPartThatComesBackIsNotTappedAgain() throws {
        let s = sheet([("Verse", "C G"), ("Chorus", "F G"), ("Bridge", "Am E")], order: [0, 1, 0, 1, 2, 1])
        var t = try begin(s)
        XCTAssertEqual(t.partsToTap, 3)
        XCTAssertEqual(t.coming?.line, "Tap when the Verse starts.")
        XCTAssertEqual(t.coming?.chord, "C")
        XCTAssertEqual(t.coming?.after, ["G"])
        t.tap(at: 10)
        XCTAssertEqual(t.coming?.spoken, "Tap at the change to G")
        t.tap(at: 12)
        XCTAssertEqual(t.coming?.line, "Tap when the Chorus starts.")
        XCTAssertEqual(t.coming?.chord, "F")
        t.tap(at: 14)                         // ends the Verse and begins the Chorus
        XCTAssertEqual(t.partsDone, 1)
        XCTAssertEqual(t.coming?.part, "Chorus")
        XCTAssertEqual(t.coming?.tapped, 1)
        t.tap(at: 16)
        XCTAssertEqual(t.coming?.line, "Tap when the Verse starts again.")
        t.tap(at: 18)
        XCTAssertEqual(t.stage, .resting)
        XCTAssertEqual(t.coming?.part, "Verse, then Chorus again")
        XCTAssertEqual(t.coming?.line, "Rest, and tap when the Bridge starts.")
        XCTAssertEqual(t.coming?.chord, "Am")
        t.tap(at: 60)                         // a long rest is no stop
        XCTAssertFalse(t.stopped)
        XCTAssertEqual(t.stage, .changes)
        t.tap(at: 64)
        XCTAssertEqual(t.coming?.line, "Tap when the Chorus starts again.")
        t.tap(at: 66)
        XCTAssertEqual(t.stage, .done)
        XCTAssertNil(t.coming)
        let after = try XCTUnwrap(t.result).applied(to: s)
        XCTAssertEqual(after.order, s.order)
        XCTAssertEqual(after.parts.map(\.boxes), [[Box("C"), Box("G")], [Box("F"), Box("G")], [Box("Am", length: 8), Box("E")]])
        XCTAssertEqual(after.speed, 120)
    }

    func testTheLastPartEndsTheSong() throws {
        var t = try begin(sheet([("Verse 2", "C G")]))
        XCTAssertEqual(t.coming?.line, "Tap when Verse 2 starts.")
        t.tap(at: 10); t.tap(at: 12)
        XCTAssertEqual(t.coming?.line, "Tap when it ends.")
        XCTAssertEqual(t.coming?.chord, "End")
        // A part straight after itself is a rest too.
        var twice = try begin(sheet([("Verse", "C G"), ("Chorus", "F")], order: [0, 0, 1]))
        tap(&twice, [4, 4], from: 10)
        XCTAssertEqual(twice.stage, .resting)
        XCTAssertEqual(twice.coming?.part, "Verse again")
    }

    func testWhatWasNotTappedIsUnchanged() throws {
        var s = sheet([("Verse", "C G"), ("Chorus", "F G Zz9"), ("Spare", "Am"), ("Empty", "")], order: [3, 0, 1])
        s.way = .steady; s.capo = 2; s.moved = 1; s.chosenKey = ChordKey(fifths: 1)
        var t = try begin(s)
        tap(&t, [2, 2], from: 10)
        t.tap(at: 14)                         // the Chorus is left half way
        let result = try XCTUnwrap(t.result)
        XCTAssertEqual(result.parts.map(\.name), ["Verse"])
        var want = s
        want.parts[0].boxes = [Box("C", length: 2), Box("G", length: 2)]
        want.speed = 120
        XCTAssertEqual(result.applied(to: s), want)
        XCTAssertNil(TapChanges(ChordSheet()))
        XCTAssertNil(TapChanges(sheet([("Verse", "C")], order: [])))
        var none = try begin(s)
        XCTAssertNil(none.result)
        none.tap(at: 10)
        XCTAssertNil(none.result)
    }

    // MARK: Slips

    func testATapIsTakenBack() throws {
        let s = sheet([("Verse", "C G"), ("Chorus", "F G")])
        var t = try begin(s)
        t.tap(at: 10); t.tap(at: 12)
        t.tap(at: 12.6)                       // a slip: it ended the Verse
        XCTAssertEqual(t.coming?.part, "Chorus")
        t.takeBack()
        XCTAssertEqual(t.coming?.line, "Tap when the Chorus starts.")
        t.tap(at: 14); t.tap(at: 16); t.tap(at: 18)
        XCTAssertEqual(t.stage, .done)
        t.takeBack()
        XCTAssertEqual(t.stage, .changes)
        t.tap(at: 18)
        XCTAssertEqual(try XCTUnwrap(t.result).applied(to: s).parts.map(\.boxes), s.parts.map(\.boxes))
        // All the way back, and no further.
        while t.canTakeBack { t.takeBack() }
        XCTAssertEqual(t.stage, .beat)
        XCTAssertEqual(t.beatsTapped, 0)
        t.takeBack()
        XCTAssertEqual(t.beatsTapped, 0)
    }

    func testAPartIsStartedAgainAndTheOnesBeforeItStay() throws {
        var t = try begin(sheet([("Verse", "C G"), ("Chorus", "F G")]))
        XCTAssertFalse(t.canStartPartAgain)
        tap(&t, [4, 4, 1], from: 10)
        XCTAssertTrue(t.canStartPartAgain)
        t.again()
        XCTAssertFalse(t.canStartPartAgain)
        XCTAssertFalse(t.canTakeBack)
        XCTAssertEqual(t.partsDone, 1)
        XCTAssertEqual(t.coming?.line, "Tap when the Chorus starts.")
        tap(&t, [2, 2], from: 50)
        XCTAssertEqual(try XCTUnwrap(t.result).parts.map { $0.boxes.map(\.length) }, [[4, 4], [2, 2]])
        // While the beat is tapped, the beat again.
        var early = try XCTUnwrap(TapChanges(sheet([("Verse", "C G")])))
        early.tap(at: 0); early.tap(at: 0.5)
        early.again()
        XCTAssertEqual(early.beatsTapped, 0)
    }

    func testALongStopStartsThePartAgain() throws {
        var t = try begin(sheet([("Verse", "C G"), ("Chorus", "F G")]))
        tap(&t, [4, 4, 4], from: 10)
        XCTAssertTrue(t.tap(at: 70))
        XCTAssertTrue(t.stopped)
        XCTAssertEqual(t.partsDone, 1)
        XCTAssertEqual(t.coming?.tapped, 0)
        t.tap(at: 80)
        XCTAssertFalse(t.stopped)
        XCTAssertEqual(t.coming?.tapped, 1)
        // Ten bars of one chord that the boxes already show are no stop.
        var long = try begin(sheet([("Intro", Array(repeating: "Em", count: 10).joined(separator: " "))]))
        tap(&long, [40], from: 10)
        XCTAssertEqual(long.stage, .done)
        XCTAssertEqual(try XCTUnwrap(long.result).parts[0].boxes.count, 10)
    }

    /// The cloud build's scripted run (`OwnSongLaunchScreen`, `own:tap@…`), with the same times: what it must find there.
    func testTheScriptedRunOfTheCloudBuild() throws {
        let verse = [4.0, 4, 4, 4, 2, 2, 8, 4], chorus = [4.0, 4, 4, 4, 4, 4, 2, 2, 8], off = [0.0, 0.02, -0.015, 0.025, -0.02, 0.01, -0.025]
        func run(_ sheet: ChordSheet, _ verse: [Double]) throws -> TapChanges {
            var t = try XCTUnwrap(TapChanges(sheet)), places = (0..<8).map(Double.init), at = 16.0
            places.append(at)
            for n in verse + chorus { at += n; places.append(at) }
            for (i, p) in places.enumerated() { t.tap(at: 1000 + p * 0.6 + off[i % off.count]) }
            return t
        }
        let done = try run(.example, verse), result = try XCTUnwrap(done.result)
        XCTAssertEqual(done.stage, .done)
        XCTAssertEqual(result.parts.map { $0.boxes.map(\.length) }, [verse.map { Int($0) }, chorus.map { Int($0) }])
        XCTAssertEqual(result.unsureCount, 0)
        XCTAssertEqual(result.speed, 100)
        XCTAssertEqual(result.applied(to: .example).barCount, 34)
        // A change tapped half way between two beats is marked.
        let unsure = try XCTUnwrap(try run(.example, [4, 4, 4.5, 3.5, 2, 2, 8, 4]).result)
        XCTAssertEqual(unsure.parts[0].unsure, [2, 3])
        XCTAssertEqual(unsure.unsureCount, 2)
        var longer = ChordSheet.example
        longer.addPart(named: "Bridge", boxes: [Box("Em")])
        XCTAssertEqual(try run(longer, verse).coming?.part, "Verse, then Chorus again")
    }

    // MARK: Twice and half

    func testTwiceAndHalf() throws {
        let s = sheet([("Verse", "C G Am F")])
        var t = try begin(s, beat: 1)         // every other beat was tapped
        tap(&t, [2, 2, 2, 2], from: 20, beat: 1)
        let found = try XCTUnwrap(t.result)
        XCTAssertEqual(found.speed, 60)
        let twice = try XCTUnwrap(found.twiceAsLong)
        XCTAssertEqual(twice.applied(to: s).parts, s.parts)
        XCTAssertEqual(twice.speed, 120)
        XCTAssertEqual(twice.halfAsLong, found)
        XCTAssertNil(twice.twiceAsLong)       // 240 is faster than the app goes
        // Single beats do not halve.
        var uneven = try begin(s)
        tap(&uneven, [1, 1, 1, 1], from: 20)
        XCTAssertNil(try XCTUnwrap(uneven.result).halfAsLong)

        var two = try begin(s, beat: 0.4)     // two taps were made to a beat
        tap(&two, [8, 8, 4, 4], from: 20, beat: 0.4)
        let half = try XCTUnwrap(try XCTUnwrap(two.result).halfAsLong)
        XCTAssertEqual(half.parts[0].boxes.map(\.length), [4, 4, 2, 2])
        XCTAssertEqual(half.speed, 75)
        XCTAssertEqual(half.twiceAsLong, two.result)
    }

    func testTheLimitOfBars() throws {
        let s = sheet([("Verse", "C G Am F")], order: Array(repeating: 0, count: 30))
        var t = try begin(s)
        tap(&t, [8, 8, 8, 8], from: 20)
        let result = try XCTUnwrap(t.result)
        XCTAssertEqual(result.problem, "This makes the song 240 bars long. The app takes up to 200.")
        XCTAssertNil(try XCTUnwrap(result.halfAsLong).problem)
        XCTAssertEqual(t.stage, .done)
    }

    /// Taps that follow no beat at all still come to an end, in whole bars.
    func testTapsMadeByChanceComeToAnEnd() {
        var random = Seeded(state: 5)
        for i in 0..<150 {
            let bar = [4, 3, 2][i % 3]
            var taps = [0.0]
            for _ in 0..<Int.random(in: 1...24, using: &random) { taps.append(taps.last! + Double.random(in: 0.15...(i % 2 == 0 ? 2 : 40), using: &random)) }
            guard let found = ChordLengths(bar: bar, beat: Double.random(in: 0.27...2, using: &random)).find(taps) else { continue }
            XCTAssertEqual(found.beats.count, taps.count - 1)
            XCTAssertTrue(found.beats.allSatisfy { $0 > 0 })
            XCTAssertEqual(found.beats.reduce(0, +) % bar, 0)
        }
    }

    // MARK: How well the lengths are found

    /// Songs made by chance, tapped by a hand that is not exact. The aims are the plan's; the figures are in
    /// docs/PLAY-FROM-CHORDS.md, from the same songs, many more of them.
    func testHowWellLengthsAreFound() {
        func tried(_ scatter: Double, seed: UInt64) -> (right: Double, marked: Double, falselyMarked: Double) {
            var random = Seeded(state: seed), right = 0, wrong = 0, marked = 0, falsely = 0
            for bar in [4, 3, 2] {
                for kind in 0..<3 {
                    for _ in 0..<40 {
                        let song = MadeUpTaps(bar: bar, kind: kind, scatter: scatter, using: &random)
                        guard let found = ChordLengths(bar: bar, beat: song.guess).find(song.taps) else { XCTFail("nothing found"); continue }
                        for (i, n) in song.beats.enumerated() {
                            let check = found.sureness[i] < TapResult.sure
                            if found.beats[i] == n { right += 1; if check { falsely += 1 } } else { wrong += 1; if check { marked += 1 } }
                        }
                    }
                }
            }
            return (Double(right) / Double(right + wrong), wrong == 0 ? 1 : Double(marked) / Double(wrong), Double(falsely) / Double(right))
        }
        let careful = tried(0.04, seed: 1), loose = tried(0.08, seed: 2)
        print("Tap the changes, right: \(careful.right) at 40 ms, \(loose.right) at 80 ms (wrong ones marked \(loose.marked), right ones marked \(loose.falselyMarked))")
        XCTAssertGreaterThanOrEqual(careful.right, 0.99)
        XCTAssertGreaterThanOrEqual(loose.right, 0.95)
        XCTAssertGreaterThanOrEqual(loose.marked, 0.5)
        XCTAssertLessThan(careful.falselyMarked, 0.02)
        XCTAssertLessThan(loose.falselyMarked, 0.05)
    }
}

/// The same numbers every time (SplitMix64).
private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A part of 4 to 24 chords at 60 to 180 beats a minute. `kind` 0: bars and two bars; 1: halves; 2: all of these with
/// single beats, three beats, a bar and a half, three bars and four. The band drifts by up to 3% over the part, evenly or
/// there and back; the tapped beat is up to 4% off.
private struct MadeUpTaps {
    var beats: [Int] = []
    var taps: [Double]
    var guess: Double

    init(bar: Int, kind: Int, scatter: Double, using random: inout Seeded) {
        let whole = [[bar], [bar], [bar], [2 * bar]]
        let halves = bar == 4 ? [[2, 2]] : bar == 3 ? [[2, 1]] : [[1, 1]]
        let rarer = bar == 4 ? [[3, 1], [1, 3], [2, 1, 1], [6, 2], [12], [16]] : bar == 3 ? [[1, 1, 1], [1, 2], [5, 1], [9], [12]] : [[3, 1], [6], [8]]
        let choice = kind == 0 ? whole : kind == 1 ? halves : whole + whole + halves + halves + halves + rarer
        let chords = Int.random(in: 4...24, using: &random)
        while beats.count < chords { beats += choice.randomElement(using: &random)! }
        let beat = 60 / Double.random(in: 60...180, using: &random), all = Double(beats.reduce(0, +))
        let drift = Double.random(in: -0.03...0.03, using: &random), thereAndBack = Bool.random(using: &random)
        guess = beat * Double.random(in: 0.96...1.04, using: &random)
        var count = 0.0
        taps = []
        for n in [0] + beats {
            count += Double(n)
            let share = count / all
            let time = beat * (count + (thereAndBack ? drift / 2 * all * (1 - cos(2 * .pi * share)) / (2 * .pi) : drift * all * share * share / 2))
            let u = Double.random(in: 1e-12...1, using: &random), v = Double.random(in: 0...1, using: &random)
            let tap = time + scatter * (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
            taps.append(taps.last.map { max(tap, $0 + TapChanges.together) } ?? tap)
        }
    }
}
