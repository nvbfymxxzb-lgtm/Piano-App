import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import TheoryKit
@testable import Curriculum

/// New bars grow by themselves, one small step at a time (docs/WHOLE-LESSON.md, "Reading grows by itself").
final class ReadingStepsTests: XCTestCase {
    static let pack = ContentPack.loadBundled()
    lazy var songs = ContentPack.ranked(Self.pack.songs)
    let days = (1...28).map { String(format: "2027-01-%02d", $0) }

    /// How a reading went: a pass without a slip, a pass with some, or many.
    func report(_ slips: Int, passed: Bool? = nil, assisted: Bool = false, result: AttemptResult? = nil) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 20, matchedCount: 20 - slips, missedCount: slips, extraCount: 0, wrongCount: 0, onTimeCount: 20 - slips,
                      excludedCount: 0, assisted: assisted, result: result ?? (passed ?? (slips < 2) ? .pass : .fail), troubleMeasures: [], meanOnsetErrorUs: nil)
    }
    /// One reading a day, from day `from` on; the steps read at.
    @discardableResult
    func read(_ r: inout ReadingProgress, _ slips: [Int], from: Int = 0, most: Int = 6) throws -> [Int] {
        try slips.enumerated().map { n, slips in
            let day = days[from + n], step = r.step(on: day, most: most)
            r.record(try XCTUnwrap(SightReading.piece(day: day, step: step, short: true)), report(slips), day: day, most: most)
            XCTAssertEqual(r.step(on: day, most: most), step, "the day keeps its step")
            return step
        }
    }

    func testUpAfterThreeDaysWithoutASlip() throws {
        var r = ReadingProgress()
        r.step = 1
        XCTAssertEqual(try read(&r, [0, 0, 0, 0, 0, 0, 0]), [1, 1, 1, 2, 2, 2, 3])
        // A few slips hold nothing back and bring nothing; many begin the count again.
        r = ReadingProgress(); r.step = 1
        XCTAssertEqual(try read(&r, [0, 2, 0, 4, 0, 0]), [1, 1, 1, 1, 1, 2])
        r = ReadingProgress(); r.step = 1
        XCTAssertEqual(try read(&r, [0, 0, 5, 0, 0, 0, 0]), [1, 1, 1, 1, 1, 1, 2])
    }

    func testDownAfterTwoRunningWithManySlips() throws {
        var r = ReadingProgress()
        r.step = 4
        XCTAssertEqual(try read(&r, [5, 9, 5, 0, 7, 5, 0]), [4, 4, 3, 3, 3, 3, 2])
        r = ReadingProgress(); r.step = 1
        XCTAssertEqual(try read(&r, [9, 9, 9, 9]), [1, 1, 1, 1])
    }

    /// Three on one day are one day; the same bars again, with the dots, or broken off are no reading.
    func testWhatIsNoNewReading() throws {
        var r = ReadingProgress()
        r.step = 2
        for variant in 0..<4 { r.record(try XCTUnwrap(SightReading.piece(day: days[0], step: 2, variant: variant)), report(0), day: days[0], most: 6) }
        XCTAssertEqual(r.clean, [days[0]]); XCTAssertEqual(r.step(on: days[1], most: 6), 2)
        let old = try XCTUnwrap(SightReading.piece(day: days[0], step: 2)), kept = r
        XCTAssertTrue(r.hasBegun); XCTAssertFalse(ReadingProgress().hasBegun)
        r.record(old, report(0), day: days[1], most: 6); r.record(old, report(9), day: days[1], most: 6)
        XCTAssertEqual(r, kept)
        r.record(try XCTUnwrap(SightReading.piece(day: days[1], step: 2)), report(0, result: .interrupted), day: days[1], most: 6)
        XCTAssertEqual(r, kept)
        r.record(try XCTUnwrap(SightReading.piece(day: days[1], step: 2)), report(0, assisted: true), day: days[1], most: 6)
        // Every note there and not on the beat.
        r.record(try XCTUnwrap(SightReading.piece(day: days[2], step: 2)), report(0, passed: false), day: days[2], most: 6)
        XCTAssertEqual(r.clean, [days[0]])
    }

    /// It begins one below the learner's level, never passes it, and does not jump when the level does.
    func testNeverPastTheLearnersLevel() throws {
        func placed(_ n: Int) -> AppProgress { var p = AppProgress(); p.placement = PlacementProfile(adjustment: n - 1); return p }
        XCTAssertEqual((1...5).map { SightReading.step(progress: placed($0), songs: songs, day: days[0]) }, [1, 1, 2, 5, 6])
        for n in 1...5 { XCTAssertEqual(SightReading.level(ofStep: SightReading.hardestStep(progress: placed(n), songs: songs)), SightReading.level(progress: placed(n), songs: songs)) }
        var r = ReadingProgress()
        XCTAssertEqual(try read(&r, Array(repeating: 0, count: 6), most: 2), Array(repeating: 2, count: 6))
        // The level rises: the good days are kept, so the next one brings the first new step, and only that.
        XCTAssertEqual(try read(&r, [0, 0, 0, 0, 0], from: 6, most: 5), [2, 3, 3, 3, 4])
        XCTAssertEqual(r.step(on: days[20], most: 1), 1)
    }

    /// The lesson and the Songs page count alike.
    func testTheSongsPageCountsToo() throws {
        var p = AppProgress()
        p.placement = PlacementProfile(adjustment: 3)
        p.reading.step = 2
        for day in days.prefix(3) {
            let step = SightReading.step(progress: p, songs: songs, day: day)
            XCTAssertEqual(step, 2)
            p.recordSightReading(try XCTUnwrap(SightReading.piece(day: day, step: step)), report(0), day: day, songs: songs)
        }
        XCTAssertEqual(p.sightReadingDays, Set(days.prefix(3)))
        XCTAssertEqual(SightReading.step(progress: p, songs: songs, day: days[3]), 3)
        p.recordSightReading(try XCTUnwrap(SightReading.piece(day: days[3], step: 3)), report(0, result: .interrupted), day: days[3], songs: songs)
        XCTAssertFalse(p.sightReadingDays.contains(days[3]))
    }

    /// One new thing at each step between level 2 and level 3: keys, dotted notes, chords.
    func testEachStepBringsOneNewThing() throws {
        XCTAssertEqual((1...6).map(SightReading.level(ofStep:)), [1, 2, 2, 2, 3, 4])
        struct What: Equatable { var newKeys = false, dotted = false, chords = false }
        func what(_ step: Int) throws -> What {
            var w = What()
            for day in days { for short in [true, false] {
                let p = try XCTUnwrap(SightReading.piece(day: day, step: step, short: short)), s = p.entry.score
                XCTAssertEqual(p.step, step); XCTAssertTrue(s.warnings.isEmpty)
                let first = try XCTUnwrap(s.measures.first)
                if first.minor || first.keyFifths == 2 { w.newKeys = true }
                for bar in s.measures.indices { for h in [Hand.right, .left] {
                    let n = s.notes.filter { $0.measureIndex == bar && $0.hand == h }, at = Dictionary(grouping: n) { $0.onset.doubleValue }
                    if at.values.contains(where: { $0.count > 1 }) { w.chords = true }
                    let starts = at.keys.sorted()
                    if h == .right, zip(starts, starts.dropFirst()).contains(where: { $1 - $0 == 0.375 }) { w.dotted = true }
                } }
                if step < 6 {
                    let rh = s.notes.filter { $0.hand == .right }.map(\.midi)
                    XCTAssertLessThanOrEqual(rh.max()! - rh.min()!, 7); XCTAssertTrue(s.notes.allSatisfy { $0.finger != nil || $0.hand == .left && w.chords })
                }
                for row in FingerNumbersCheck(piece: p.entry).rows() { XCTAssertFalse(row.differs, "\(day) step \(step) bar \(row.bar)") }
            } }
            return w
        }
        XCTAssertEqual(try (2...5).map(what), [What(), What(newKeys: true), What(newKeys: true, dotted: true), What(newKeys: true, dotted: true, chords: true)])
        // The four levels are the pieces they were.
        for (level, step) in [(1, 1), (2, 2), (3, 5), (4, 6)] {
            XCTAssertEqual(SightReading.piece(day: "d", level: level)?.entry.score.notes, SightReading.piece(day: "d", step: step)?.entry.score.notes)
        }
    }

    func testSavedAndReadBack() throws {
        var p = AppProgress()
        p.reading.step = 1
        try read(&p.reading, [0, 7, 0, 0, 0])
        XCTAssertNotNil(p.reading.moved)
        XCTAssertEqual(try JSONDecoder().decode(AppProgress.self, from: JSONEncoder().encode(p)).reading, p.reading)
        // A file from before; numbers no app ever wrote; a damaged part.
        XCTAssertEqual(try JSONDecoder().decode(AppProgress.self, from: Data(#"{"sightReadingDays":["2026-12-01"]}"#.utf8)).reading, ReadingProgress())
        let odd = try JSONDecoder().decode(ReadingProgress.self, from: Data(#"{"step":99,"was":-4,"hard":"x","clean":["a","b","c","d"],"marks":7}"#.utf8))
        XCTAssertEqual(odd.step, 6); XCTAssertEqual(odd.was, 1); XCTAssertEqual(odd.hard, 0); XCTAssertEqual(odd.clean, ["b", "c", "d"]); XCTAssertEqual(odd.marks, [])
    }

    /// Weeks of lessons: whoever is always right gets to the hardest bars allowed, step by step; whoever is never quite right stays.
    func testWeeksOfLessons() throws {
        let plans = WholeTrial.Plans()
        func steps(_ l: WholeLearner, level: Int = 5) -> [Int] {
            var start = AppProgress()
            start.placement = PlacementProfile(adjustment: level - 1); start.reading.step = 1
            let t = WholeTrial(l, songs: songs, song: "ode-to-joy", days: 17, plans: plans, progress: start)
            XCTAssertEqual(t.faults, [], l.rawValue)
            return t.days.compactMap { d in d.entries.lazy.compactMap { if case .reading(let p) = $0.moment.now { return p.step }; return nil }.first }
        }
        XCTAssertEqual(steps(.right), [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6])
        XCTAssertEqual(steps(.right, level: 3), [1, 1, 1] + Array(repeating: 2, count: 14))
        XCTAssertEqual(steps(.oneBar), Array(repeating: 1, count: 17))
    }

    /// In the lesson itself: only the first time through counts, the second time brings the same bars, and it goes down.
    func testManySlipsInTheLesson() throws {
        var progress = AppProgress(), saved = WholeLessonProgress(), at: [Int] = []
        progress.placement = PlacementProfile(adjustment: 4); progress.reading.step = 4
        for n in 0..<5 {
            let date = WholeTrial.start.addingTimeInterval(86_400 * Double(n)), plans = WholeTrial.Plans()
            var s = WholeLessonSession(length: .ten, song: "ode-to-joy", songs: songs, progress: progress, saved: saved, now: date, calendar: WholeTrial.calendar, plans: { plans.of($0) })
            s.go(to: .reading)
            guard case .reading(let p) = s.now.now else { return XCTFail("day \(n)") }
            at.append(p.step)
            let line = p.entry.score.timeline(passage: p.entry.score.wholePassage, tempoPercent: 100)
            s.played(report(6), timeline: line, seconds: 15, progress: progress)
            guard case .reading(let q) = s.now.now else { return XCTFail("no second time") }
            XCTAssertEqual(q.mark, p.mark, "the same bars, also when the step has changed")
            s.played(report(0), timeline: line, seconds: 15, progress: progress)
            XCTAssertNotEqual(s.now.part, .reading)
            progress.reading = s.reading; saved = s.saved
        }
        XCTAssertEqual(at, [4, 4, 3, 3, 2])
    }
}
