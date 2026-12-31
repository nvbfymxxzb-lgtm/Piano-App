import XCTest
import MusicModel
import TheoryKit
import PracticeEngine
@testable import Curriculum

/// Warm-ups 13 to 18 (docs/technique/SCALE-LESSONS.md, part 7), and 6b. `WholeLessonTests` holds every warm-up to the fingering
/// rules; here is what is new in these.
final class MoreWarmUpsTests: XCTestCase {
    private let c = WarmUpKey(NoteName(.c), .major), g = WarmUpKey(NoteName(.g), .major)
    private let a = WarmUpKey(NoteName(.a), .harmonicMinor), d = WarmUpKey(NoteName(.d), .harmonicMinor)
    private func rung(_ n: Int) -> WarmUpRung { WarmUpRung.all.first { $0.number == WarmUpRung.Number(n) }! }
    private let broken = WarmUpRung(kind: .brokenChord)
    /// Progress with these done, each on as many days as it asks for.
    private func saved(done: [WarmUpRung], from first: Int? = nil) throws -> WholeLessonProgress {
        var p = WholeLessonProgress()
        p.firstRung = first
        for r in done { var x = WholeLessonProgress.Rung(); x.days = Array(["2026-12-01", "2026-12-02", "2026-12-03"].prefix(r.days)); x.came = r.days; p.rungs[r.id] = x }
        return try JSONDecoder().decode(WholeLessonProgress.self, from: JSONEncoder().encode(p))
    }
    private func piece(_ n: Int, _ k: WarmUpKey) throws -> SongEntry { try XCTUnwrap(rung(n).entry(in: k), "\(n) in \(k.name)") }
    private func line(_ e: SongEntry, _ h: Hand) -> [ScoreNote] { e.score.notes.filter { $0.isAttack && $0.hand == h }.sorted { WholeLessonCheck.place($0) < WholeLessonCheck.place($1) } }

    /// Progress is saved by these names, so the old ones keep theirs and their numbers; new ones go at the end of the list
    /// of names, wherever they come among the warm-ups.
    func testTheSavedNamesAndNumbersStayAsTheyAre() {
        let old = ["fiveKeys", "short", "fiveAndChord", "scale", "opposite", "chordPlaces", "threeScales", "louder", "twoOctaves", "everyKey", "twoOpposite", "twoTogether",
                   "twoOctavesFlowing", "oppositeFlowing", "togetherFlowing", "togetherKeys", "arpeggio", "twoOctavesFaster"]
        XCTAssertEqual(WarmUpRung.Kind.allCases.map(\.rawValue), old + ["brokenChord"])
        XCTAssertEqual((1...18).map { rung($0).id }, old)
        XCTAssertEqual(WarmUpRung.all.map(\.id), old.prefix(6) + ["brokenChord"] + old.dropFirst(6))
    }

    /// Who had finished the first twelve gets 6b and then goes on with number 13; what was saved is untouched.
    func testAfterTheTwelveComesSixBAndThenThirteen() throws {
        let first = (1...12).map(rung), back = try saved(done: first)
        XCTAssertEqual(back.rungs.count, 12)
        XCTAssertTrue(first.allSatisfy(back.isDone))
        XCTAssertEqual(back.nextRung(touch: true), broken)
        XCTAssertEqual(try saved(done: first + [broken]).nextRung(touch: true)?.number, 13)
        XCTAssertNil(try saved(done: WarmUpRung.all).nextRung(touch: true), "Nothing comes round again yet")
    }

    // MARK: 6b (docs/technique/RESEARCH-ADDITIONS.md)

    /// Old progress of every sort: it takes nothing back, and comes by itself only where it is some use.
    func testSixBComesOnlyWhereItIsSomeUse() throws {
        func next(_ done: [Int], from first: Int?) throws -> String { try saved(done: done.map(rung), from: first).nextRung(touch: true).map { "\($0.number)" } ?? "none" }
        XCTAssertEqual(try next([], from: 1), "1"); XCTAssertEqual(try next([], from: nil), "1")
        XCTAssertEqual(try next([], from: 4), "4"); XCTAssertEqual(try next([], from: 7), "7")
        for from in [1, 4] {
            XCTAssertEqual(try next(Array(from...5), from: from), "6")
            // Six to twelve done: once 6b, and on from there.
            for last in 6...12 { XCTAssertEqual(try next(Array(from...last), from: from), "6b", "\(from) to \(last)") }
            XCTAssertEqual(try next(Array(from...6) + [17], from: from), "7", "the harder form of it is done")
            XCTAssertEqual(try next(Array(from...16), from: from), "6b")
        }
        // Began at 7: never by itself.
        for last in 7...17 { XCTAssertEqual(try next(Array(7...last), from: 7), "\(last + 1)") }
        XCTAssertEqual(try next(Array(7...18), from: 7), "none")
        XCTAssertEqual(try next(Array(1...18), from: 1), "none")
        // From the list it opens for everybody.
        for var p in [try saved(done: [], from: 7), try saved(done: (1...18).map(rung))] {
            p.open(broken)
            XCTAssertEqual(p.rung, "brokenChord")
        }
    }

    /// The warm-up at work today stays the one at work, and one that will not go makes way as the others do.
    func testSixBPushesNothingAside() throws {
        var p = try saved(done: (1...8).map(rung))
        p.rung = rung(9).id
        let pack = ContentPack.loadBundled(), now = Date(timeIntervalSince1970: 1_798_000_000)
        p.day = PracticeLog.dayKey(now, calendar: .autoupdatingCurrent)
        var progress = AppProgress(); progress.wholeLesson = p
        let s = WholeLessonSession(length: .ten, songs: pack.songs, progress: progress, saved: p, now: now, touchLessons: true)
        XCTAssertEqual(s.saved.rung, rung(9).id)
        p.rung = nil
        p.rungs[broken.id] = { var x = WholeLessonProgress.Rung(); x.came = WholeLessonProgress.mostCame; return x }()
        XCTAssertEqual(p.nextRung(touch: true)?.number, 9)
    }

    /// The keys and fingers of the draft; the London College gives the fingers for C major and A minor.
    func testTheNotesOfSixB() throws {
        let e = try XCTUnwrap(broken.entry(in: c))
        XCTAssertEqual(line(e, .right).map { [$0.midi, $0.finger ?? 0] }, [[60, 1], [64, 2], [67, 3], [72, 5], [67, 3], [64, 2], [60, 1]])
        XCTAssertEqual(line(e, .left).map { [$0.midi, $0.finger ?? 0] }, [[48, 5], [52, 4], [55, 2], [60, 1], [55, 2], [52, 4], [48, 5]])
        XCTAssertEqual(e.score.measures.count, 4, "two bars for each hand")
        for h in [Hand.right, .left] {
            let n = line(e, h), at = n.map { Double($0.measureIndex) + $0.onset.doubleValue }
            for (x, y) in zip(at, at.dropFirst()) { XCTAssertEqual(y - x, 0.25, accuracy: 0.0001) }
            XCTAssertEqual(n.last?.duration.doubleValue, 0.5, "the last one is held for two beats")
        }
        XCTAssertEqual(broken.bpm, 60); XCTAssertEqual(broken.days, 2); XCTAssertFalse(broken.isFlowing)
        // The keys warm-up 6 has: all three notes on white keys, and else C major.
        for song in [nil] + ContentPack.loadBundled().songs.map(Optional.some) {
            let own = broken.keysOffered(song)
            XCTAssertEqual(own, rung(6).keysOffered(song))
            for k in own { XCTAssertTrue(["C major", "F major", "G major", "A minor", "D minor", "E minor"].contains(k.name), k.name) }
        }
    }

    /// The words of the draft the owner approved, to the letter.
    func testTheWordsOfSixB() throws {
        XCTAssertEqual(broken.title, "One chord, one key at a time")
        XCTAssertEqual(broken.what(in: c), "The C major chord, one key at a time over one octave, up and down: first the right hand, then the left.")
        XCTAssertEqual("\(broken.number)", "6b"); XCTAssertEqual(broken.number.ofAll, "6b"); XCTAssertEqual(rung(6).number.ofAll, "6 of 18")
        let songs = ContentPack.loadBundled().songs, plans = WholeTrial.Plans()
        let t = WholeTrial(.right, songs: songs, days: 30, plans: plans)
        XCTAssertEqual(t.faults, [])
        let own = t.days.flatMap(\.entries).filter { if case .warmUp(let w) = $0.moment.now { return w.rung == broken }; return false }
        let ends = t.days.compactMap { d -> [String]? in if case .end(let e)? = d.end?.now { return e.lines }; return nil }.flatMap { $0 }
        XCTAssertEqual(Set(own.map(\.moment.intro)).subtracting([""]), ["To warm up, number 6b: one chord, one key at a time."])
        let what = own.map { $0.moment.line.components(separatedBy: " chord, one key").last! }
        XCTAssertEqual(Set(what), [" at a time over one octave, up and down: first the right hand, then the left. With the music, as slowly as you like.",
                                   " at a time over one octave, up and down: first the right hand, then the left. From memory, slowly: 60 beats a minute."])
        XCTAssertTrue(ends.contains("Warm-up 6b went from memory.")); XCTAssertTrue(ends.contains("Warm-up 6b went from memory, and is done."))
        // An untrue sentence about it is found.
        let check = WholeLessonCheck(songs: songs, plans: plans)
        for (from, to) in [("number 6b", "number 6 of 18"), ("number 6b", "number 6b of 18"), ("over one octave", "over two octaves"), ("Warm-up 6b", "Warm-up 7")] {
            var days = t.days, changed = false
            for d in days.indices {
                for e in days[d].entries.indices {
                    guard case .warmUp(let w) = days[d].entries[e].moment.now, w.rung == broken else { continue }
                    let m = days[d].entries[e].moment
                    days[d].entries[e].moment.intro = m.intro.replacingOccurrences(of: from, with: to); days[d].entries[e].moment.line = m.line.replacingOccurrences(of: from, with: to)
                    if m.intro.contains(from) || m.line.contains(from) { changed = true }
                }
                if case .end(var end)? = days[d].end?.now, end.lines.contains(where: { $0.contains(from) }) {
                    end.lines = end.lines.map { $0.replacingOccurrences(of: from, with: to) }; days[d].end?.now = .end(end); changed = true
                }
            }
            XCTAssertTrue(changed, from)
            XCTAssertFalse(check.faults(days).faults.isEmpty, "“\(to)” went unnoticed")
        }
    }

    func testTheKeysTheyComeIn() {
        XCTAssertEqual(rung(14).keysOffered(nil).map(\.name), ["C major", "G major"])
        XCTAssertEqual(rung(16).keysOffered(nil).map(\.name), ["G major", "A minor", "D minor"])
        XCTAssertEqual(rung(16).days, 3)
        for n in [13, 15, 17, 18] { XCTAssertEqual(rung(n).keysOffered(nil).map(\.name), ["C major"], "\(n)") }
    }

    /// Two keys to a beat, or one; every bar is full, the last key lasts to the end of its bar, and the lengths are the draft's.
    func testTheBeats() throws {
        for (n, k, halves, bars) in [(13, c, true, 8), (14, c, true, 2), (14, g, true, 2), (15, c, true, 4), (16, g, false, 8), (16, a, false, 8), (16, d, false, 8), (17, c, false, 8), (18, c, true, 8)] {
            let e = try piece(n, k)
            XCTAssertEqual(rung(n).isFlowing, halves, "\(n)")
            XCTAssertEqual(e.score.measures.count, bars, "\(n)")
            for h in [Hand.right, .left] {
                let at = line(e, h).map { Double($0.measureIndex) + $0.onset.doubleValue }   // bars of four beats: one whole note each
                for (x, y) in zip(at, at.dropFirst()) { XCTAssertEqual(y - x, halves ? 0.125 : 0.25, accuracy: 0.0001, "\(n) in \(k.name)") }
            }
        }
        XCTAssertEqual([13, 14, 15, 16, 17, 18].map { rung($0).bpm }, [52, 52, 44, 80, 60, 66])
    }

    /// The scale tables' own fingers, going on from the thumb in the second octave.
    func testTheScalesHaveTheUsualFingers() throws {
        let right = [1, 2, 3, 1, 2, 3, 4, 1, 2, 3, 1, 2, 3, 4, 5], left = [5, 4, 3, 2, 1, 3, 2, 1, 4, 3, 2, 1, 3, 2, 1]
        for (n, k) in [(13, c), (15, c), (16, g), (16, a), (16, d), (18, c)] {
            let e = try piece(n, k)
            XCTAssertEqual(line(e, .right).map { $0.finger }, right + right.dropLast().reversed(), "\(n) in \(k.name)")
            XCTAssertEqual(line(e, .left).map { $0.finger }, left + left.dropLast().reversed(), "\(n) in \(k.name)")
        }
        for k in [c, g] { for h in [Hand.right, .left] {
            let one = [1, 2, 3, 1, 2, 3, 4, 5]
            XCTAssertEqual(line(try piece(14, k), h).map { $0.finger }, one + one.dropLast().reversed())
        } }
        // The raised seventh of the two minor scales.
        XCTAssertTrue(line(try piece(16, a), .left).contains { $0.midi % 12 == 8 }); XCTAssertFalse(line(try piece(16, a), .left).contains { $0.midi % 12 == 7 })
        XCTAssertTrue(line(try piece(16, d), .right).contains { $0.midi % 12 == 1 }); XCTAssertFalse(line(try piece(16, d), .right).contains { $0.midi % 12 == 0 })
    }

    /// Seventeen is what lesson p7.6 teaches: the same keys and fingers.
    func testTheArpeggioIsTheOneOfItsLesson() throws {
        let songs = try XCTUnwrap(ContentPack.loadBundled().lesson("p7.6")).blocks.compactMap(\.inlineSong), e = try piece(17, c)
        for h in [Hand.right, .left] {
            let own = line(e, h).map { [$0.midi, $0.finger ?? 0] }
            XCTAssertEqual(own.count, 13)
            XCTAssertTrue(songs.contains { line($0, h).map { [$0.midi, $0.finger ?? 0] } == own }, "\(h)")
        }
    }

    /// Weeks of lessons, right through to number 18: every sentence is true, and an untrue one is found.
    func testTheLessonsReachTheLastOneAndSayNothingUntrue() throws {
        let songs = ContentPack.loadBundled().songs, plans = WholeTrial.Plans()
        let t = WholeTrial(.right, songs: songs, days: 52, plans: plans)
        XCTAssertEqual(t.faults, [])
        XCTAssertEqual(WarmUpRung.all.filter { $0.touchLesson == nil && !t.saved.isDone($0) }.map(\.title), [])
        let check = WholeLessonCheck(songs: songs, plans: plans)
        func moments(_ n: Int) -> [(Int, Int)] {
            t.days.indices.flatMap { d in t.days[d].entries.indices.compactMap { e in if case .warmUp(let w) = t.days[d].entries[e].moment.now, w.rung.number == WarmUpRung.Number(n) { return (d, e) }; return nil } }
        }
        for n in 13...18 { XCTAssertFalse(moments(n).isEmpty, "\(n) never came") }
        func changed(_ n: Int, _ from: String, _ to: String) {
            guard let (d, e) = moments(n).first(where: { t.days[$0.0].entries[$0.1].moment.line.contains(from) }) else { return XCTFail("\(n) never said “\(from)”") }
            var days = t.days
            days[d].entries[e].moment.line = days[d].entries[e].moment.line.replacingOccurrences(of: from, with: to)
            XCTAssertFalse(check.faults(days).faults.isEmpty, "\(n): “\(to)” went unnoticed")
        }
        changed(13, "two keys to a beat", "a little faster")
        changed(14, ", two keys to a beat: away", " the same way: away")
        changed(14, "away from each other, and back", "the same way")
        changed(15, ", both hands the same way, two keys to a beat.", ", two keys to a beat: first the right hand, then the left.")
        changed(16, "both hands the same way.", "both hands the same way, two keys to a beat.")
        changed(17, "chord, one key at a time over two octaves", "chord in three places")
        changed(17, "C major", "A minor")
        changed(18, "a little faster", "much faster")
        // Untrue of a slower one.
        changed(13, "over two octaves, two keys to a beat", "over two octaves, a little faster")
    }
}
