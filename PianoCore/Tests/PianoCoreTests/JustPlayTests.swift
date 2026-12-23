import XCTest
import PianoCore

final class JustPlayTests: XCTestCase {
    private func range(_ c: BarChoice) -> ClosedRange<Int> { c.first...c.last }
    private func piece(_ first: Int = 0, _ last: Int = 15, count: Int = 16, pickup: Bool = false) -> BarChoice {
        BarChoice(first: first, last: last, measureCount: count, hasPickup: pickup)
    }

    /// The owner's report: a tap on a bar must not leave only that bar to play.
    func testATapKeepsTheNumberOfBars() {
        var four = piece(0, 3)
        four.tap(8)
        XCTAssertEqual(range(four), 8...11)
        four.settle()
        four.tap(2)
        XCTAssertEqual(range(four), 2...5)

        var whole = piece()
        whole.tap(8)
        XCTAssertEqual(range(whole), 8...15, "from there to the end")
        whole.settle()
        whole.tap(3)
        XCTAssertEqual(range(whole), 3...15)
    }

    func testASecondTapSetsTheEndOrThatBarAlone() {
        var c = piece(0, 3)
        c.tap(4); c.tap(9)
        XCTAssertEqual(range(c), 4...9)
        XCTAssertEqual(c.length, .bars(6))
        c.tap(1)
        XCTAssertEqual(range(c), 1...6, "a third tap is a new start with the same six bars")

        var one = piece(0, 3)
        one.tap(5); one.tap(5)
        XCTAssertEqual(range(one), 5...5)
        one.tap(7)
        XCTAssertEqual(range(one), 5...7, "still choosing the end")

        var back = piece(0, 3)
        back.tap(8); back.tap(2)
        XCTAssertEqual(range(back), 2...5)

        var played = piece(0, 3)
        played.tap(4); played.settle(); played.tap(9)
        XCTAssertEqual(range(played), 9...12, "after playing, a later bar is a new start")
    }

    func testNearTheEndATapIsCutShortAndALengthIsNot() {
        var c = piece(0, 3)
        c.tap(14)
        XCTAssertEqual(range(c), 14...15)
        XCTAssertEqual(c.length, .bars(4))
        c.settle(); c.tap(4)
        XCTAssertEqual(range(c), 4...7, "four bars again where there is room")
        c.settle(); c.tap(14); c.choose(bars: 8)
        XCTAssertEqual(range(c), 8...15)
    }

    func testLengthsFromTheStartChosen() {
        var c = piece()
        XCTAssertEqual(c.lengths, [1, 2, 4, 8])
        XCTAssertEqual(c.length, .toEnd)
        for n in [1, 2, 4, 8] {
            c.choose(bars: n)
            XCTAssertEqual(range(c), 0...(n - 1))
            XCTAssertEqual(c.length, .bars(n))
        }
        c.chooseWholePiece()
        XCTAssertTrue(c.isWholePiece)
        XCTAssertEqual(piece(0, 7, count: 8).lengths, [1, 2, 4], "all eight bars is the whole piece")
        XCTAssertEqual(piece(0, 0, count: 1).lengths, [])
        var small = piece(0, 1, count: 6)
        small.choose(bars: 8)
        XCTAssertTrue(small.isWholePiece)
    }

    func testMovingOnAndBack() {
        var c = piece(0, 3, count: 10)
        XCTAssertFalse(c.canMoveBack)
        c.moveOn(); XCTAssertEqual(range(c), 4...7)
        c.moveOn(); XCTAssertEqual(range(c), 8...9)
        XCTAssertFalse(c.canMoveOn)
        c.moveBack(); XCTAssertEqual(range(c), 4...7)
        c.moveBack(); c.moveBack()
        XCTAssertEqual(range(c), 0...3)
        var whole = piece()
        XCTAssertFalse(whole.canMoveOn || whole.canMoveBack)
        whole.moveOn(); whole.moveBack()
        XCTAssertTrue(whole.isWholePiece)
    }

    /// Bars are counted as a player counts them: the pickup comes with bar 1.
    func testAPickupIsNotCounted() {
        var c = piece(0, 16, count: 17, pickup: true)
        XCTAssertEqual(c.barCount, 16)
        c.choose(bars: 4)
        XCTAssertEqual(range(c), 0...4)
        XCTAssertEqual(c.barsChosen, 4)
        c.moveOn(); XCTAssertEqual(range(c), 5...8)
        c.moveBack(); XCTAssertEqual(range(c), 0...4)
        c.choose(bars: 1)
        XCTAssertEqual(range(c), 0...1)
        XCTAssertEqual(piece(0, 4, count: 17, pickup: true).length, .bars(4))
    }

    func testSteppersNeverCross() {
        var c = piece(4, 7)
        c.set(first: 9, last: 7); XCTAssertEqual(range(c), 9...9)
        c.set(first: 9, last: 5); XCTAssertEqual(range(c), 5...5)
        c.set(first: 0, last: 15); XCTAssertEqual(c.length, .toEnd)
        c.set(first: -3, last: 99); XCTAssertEqual(range(c), 0...15)
    }

    /// Every choice from every start stays inside the piece, in order, with the number of bars asked for.
    func testEveryChoiceStaysInThePiece() {
        for count in 1...20 {
            for pickup in [false, true] {
                for start in 0..<count {
                    for n in BarChoice.offered {
                        var c = piece(start, start, count: count, pickup: pickup)
                        c.choose(bars: n)
                        XCTAssertTrue(0 <= c.first && c.first <= c.last && c.last < count)
                        if n < c.barCount { XCTAssertEqual(c.barsChosen, n, "\(count) \(pickup) \(start) \(n)") }
                        else { XCTAssertTrue(c.isWholePiece) }
                        for step in 0..<count {
                            var t = c
                            t.tap(step)
                            XCTAssertTrue(t.first == step && t.last >= step && t.last < count)
                            t.moveOn(); t.moveBack()
                            XCTAssertTrue(0 <= t.first && t.first <= t.last && t.last < count)
                        }
                    }
                }
            }
        }
    }

    func testWhatComesAfterARound() throws {
        let score = try tiny("C4:h D4 | E4:w")
        let t = score.timeline(passage: score.wholePassage)
        let good = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(t))
        let bad = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: play(t).filter { $0.pitch != 62 })
        for report in [good, bad] {
            XCTAssertEqual(JustPlay.next(after: report, length: .bars(2), heardNotes: true), .again, "right or wrong, it goes round")
            XCTAssertEqual(JustPlay.next(after: report, length: .toEnd, heardNotes: true), .stop(.endOfPiece))
            XCTAssertEqual(JustPlay.next(after: report, length: .bars(2), heardNotes: false), .stop(.noNotes))
        }
        let cut = RhythmEvaluator.evaluate(timeline: t, hand: .right,
                                           events: [PerformanceEvent(seq: 1, type: .disconnect, timeUs: 100_000)])
        XCTAssertEqual(cut.result, .interrupted)
        XCTAssertEqual(JustPlay.next(after: cut, length: .bars(2), heardNotes: true), .stop(.disconnected))
    }

    func testTheWords() {
        XCTAssertEqual(JustPlay.title(first: "5", last: "8", wholePiece: false), "Bars 5–8")
        XCTAssertEqual(JustPlay.title(first: "5", last: "5", wholePiece: false), "Bar 5")
        XCTAssertEqual(JustPlay.title(first: "1", last: "8", wholePiece: true), "Whole piece")
        XCTAssertTrue(JustPlay.stoppedLine(rounds: 0).hasPrefix("Stopped. "))
        XCTAssertTrue(JustPlay.stoppedLine(rounds: 1).contains("through once"))
        XCTAssertTrue(JustPlay.stoppedLine(rounds: 2).contains("through twice"))
        XCTAssertTrue(JustPlay.stoppedLine(rounds: 3).contains("through 3 times"))
        // Nothing said between rounds is a verdict on the playing.
        for line in [JustPlay.againLine(bar: "5"), JustPlay.stoppedLine(rounds: 2), JustPlay.line(.endOfPiece)] {
            for word in ["pass", "mistake", "slip", "good", "well done", "again next"] {
                XCTAssertFalse(line.lowercased().contains(word), line)
            }
        }
    }
}
