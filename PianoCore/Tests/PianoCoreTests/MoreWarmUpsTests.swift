import XCTest
import MusicModel
import TheoryKit
import PracticeEngine
@testable import Curriculum

/// Warm-ups 13 to 18 (docs/technique/SCALE-LESSONS.md, part 7). `WholeLessonTests` holds every warm-up to the fingering
/// rules; here is what is new in these.
final class MoreWarmUpsTests: XCTestCase {
    private let c = WarmUpKey(NoteName(.c), .major), g = WarmUpKey(NoteName(.g), .major)
    private let a = WarmUpKey(NoteName(.a), .harmonicMinor), d = WarmUpKey(NoteName(.d), .harmonicMinor)
    private func rung(_ n: Int) -> WarmUpRung { WarmUpRung.all[n - 1] }
    private func piece(_ n: Int, _ k: WarmUpKey) throws -> SongEntry { try XCTUnwrap(rung(n).entry(in: k), "\(n) in \(k.name)") }
    private func line(_ e: SongEntry, _ h: Hand) -> [ScoreNote] { e.score.notes.filter { $0.isAttack && $0.hand == h }.sorted { WholeLessonCheck.place($0) < WholeLessonCheck.place($1) } }

    /// Progress is saved by these names, so the first twelve keep theirs and their places; new ones go at the end.
    func testTheSavedNamesStayAsTheyAre() {
        XCTAssertEqual(WarmUpRung.all.map(\.id), ["fiveKeys", "short", "fiveAndChord", "scale", "opposite", "chordPlaces", "threeScales", "louder", "twoOctaves", "everyKey", "twoOpposite", "twoTogether",
                                                  "twoOctavesFlowing", "oppositeFlowing", "togetherFlowing", "togetherKeys", "arpeggio", "twoOctavesFaster"])
    }

    /// Who had finished all twelve gets number 13, and what was saved is untouched.
    func testAfterTheTwelveComesThirteen() throws {
        var old = WholeLessonProgress()
        for r in WarmUpRung.all.prefix(12) { var x = WholeLessonProgress.Rung(); x.days = Array(["2026-12-01", "2026-12-02", "2026-12-03"].prefix(r.days)); old.rungs[r.id] = x }
        let back = try JSONDecoder().decode(WholeLessonProgress.self, from: JSONEncoder().encode(old))
        XCTAssertEqual(back.rungs.count, 12)
        XCTAssertTrue(WarmUpRung.all.prefix(12).allSatisfy(back.isDone))
        XCTAssertEqual(back.nextRung(touch: true)?.number, 13)
        var all = back
        for r in WarmUpRung.all.dropFirst(12) { var x = WholeLessonProgress.Rung(); x.days = Array(["2026-12-04", "2026-12-05", "2026-12-06"].prefix(r.days)); all.rungs[r.id] = x }
        XCTAssertNil(all.nextRung(touch: true), "Nothing comes round again yet")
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
        let t = WholeTrial(.right, songs: songs, days: 48, plans: plans)
        XCTAssertEqual(t.faults, [])
        XCTAssertEqual(WarmUpRung.all.filter { $0.touchLesson == nil && !t.saved.isDone($0) }.map(\.number), [])
        let check = WholeLessonCheck(songs: songs, plans: plans)
        func moments(_ n: Int) -> [(Int, Int)] {
            t.days.indices.flatMap { d in t.days[d].entries.indices.compactMap { e in if case .warmUp(let w) = t.days[d].entries[e].moment.now, w.rung.number == n { return (d, e) }; return nil } }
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
