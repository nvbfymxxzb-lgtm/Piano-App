import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine
import TheoryKit

/// Today's sight-reading card: eight new bars a day, made by the app.
final class SightReadingTests: XCTestCase {
    private let days = (1...120).map { "2027-\(String(format: "%02d", ($0 - 1) / 28 + 1))-\(String(format: "%02d", ($0 - 1) % 28 + 1))" }

    func testSameDaySamePieceAndAnotherOneDiffers() throws {
        let a = try XCTUnwrap(SightReading.piece(day: "2026-12-09", level: 2))
        let b = try XCTUnwrap(SightReading.piece(day: "2026-12-09", level: 2))
        XCTAssertEqual(a.entry.score.notes, b.entry.score.notes)
        let pieces = (0..<5).compactMap { SightReading.piece(day: "2026-12-09", level: 2, variant: $0)?.entry.score.notes }
        XCTAssertGreaterThan(Set(pieces.map { $0.map(\.midi) }).count, 3, "Another one is another piece")
    }

    func testEveryPieceIsEightFullBarsEndingAtHome() throws {
        for level in 1...4 {
            for day in days {
                let p = try XCTUnwrap(SightReading.piece(day: day, level: level), "\(day) L\(level)")
                let s = p.entry.score
                XCTAssertEqual(s.measures.count, 8)
                XCTAssertTrue(s.warnings.isEmpty, "\(s.warnings)")
                let rh = s.notes.filter { $0.hand == .right }
                let first = try XCTUnwrap(s.measures.first)
                let tonic = first.minor ? Theory.minorTonic(fifths: first.keyFifths) : Theory.majorTonic(fifths: first.keyFifths)
                let last = try XCTUnwrap(rh.filter { $0.measureIndex == 7 }.first)
                XCTAssertEqual(last.midi % 12, tonic.pitchClass, "Ends on the home note: \(day) L\(level)")
                // Bars 5 and 6 repeat bars 1 and 2.
                for (m, earlier) in [(4, 0), (5, 1)] {
                    XCTAssertEqual(rh.filter { $0.measureIndex == m }.map { [$0.midi, Int($0.onset.n), Int($0.onset.d)] },
                                   rh.filter { $0.measureIndex == earlier }.map { [$0.midi, Int($0.onset.n), Int($0.onset.d)] })
                }
                if level <= 3 {
                    // A five-finger position on the home note, with its finger numbers.
                    let low = rh.map(\.midi).min()!, high = rh.map(\.midi).max()!
                    XCTAssertLessThanOrEqual(high - low, 7, "\(day) L\(level)")
                    XCTAssertTrue(rh.allSatisfy { $0.finger != nil })
                }
                XCTAssertLessThanOrEqual(s.notes.filter { $0.hand == .left }.map(\.midi).max() ?? 0, 65, "Left hand stays low")
            }
        }
    }

    /// The four bars of today's lesson: whole bars, out from the home note and back, every note with a finger up to level 3.
    func testTheShortPieces() throws {
        for level in 1...4 {
            var had: Set<Int> = [], fourBarsOfEight = 0
            for day in days {
                let p = try XCTUnwrap(SightReading.piece(day: day, level: level, short: true), "\(day) L\(level)"), s = p.entry.score
                XCTAssertEqual(s.measures.count, 4); XCTAssertTrue(s.warnings.isEmpty, "\(s.warnings)")
                let first = try XCTUnwrap(s.measures.first), tonic = first.minor ? Theory.minorTonic(fifths: first.keyFifths) : Theory.majorTonic(fifths: first.keyFifths)
                let rh = s.notes.filter { $0.hand == .right }, last = rh.filter { $0.measureIndex == 3 }
                XCTAssertEqual(last.count, 1); XCTAssertEqual(last[0].midi % 12, tonic.pitchClass, "\(day) L\(level)")
                for bar in 0..<4 { for h in [Hand.right, .left] { XCTAssertTrue(s.notes.contains { $0.measureIndex == bar && $0.hand == h && $0.onset.n == 0 }, "\(day) L\(level) bar \(bar + 1)") } }
                if level <= 3 { XCTAssertLessThanOrEqual(rh.map(\.midi).max()! - rh.map(\.midi).min()!, 7); XCTAssertTrue(rh.allSatisfy { $0.finger != nil }) }
                for row in FingerNumbersCheck(piece: p.entry).rows() { XCTAssertFalse(row.differs, "\(day) L\(level) bar \(row.bar)") }
                had.insert(p.mark)
                // Whoever plays the day's eight bars too meets other ones.
                let eight = try XCTUnwrap(SightReading.piece(day: day, level: level)).entry.score.notes.filter { $0.measureIndex < 4 && $0.hand == .right }
                if eight.map(\.midi) == rh.map(\.midi) { fourBarsOfEight += 1 }
            }
            XCTAssertEqual(fourBarsOfEight, 0, "level \(level)")
            // By chance the same bars come again now and then at level 1; the lesson passes over those (`WholeLessonTests`).
            XCTAssertGreaterThan(had.count, days.count - 5, "level \(level)")
        }
    }

    /// The eight bars of the Songs page are the ones they were before the short pieces came.
    func testTheEightBarsAreAsTheyWere() {
        var h: UInt64 = 0xcbf29ce484222325
        for level in 1...4 { for day in days.prefix(60) { for variant in 0...1 {
            for n in SightReading.piece(day: day, level: level, variant: variant)?.entry.score.notes ?? [] { for v in [n.midi, n.measureIndex, Int(n.onset.n), Int(n.onset.d), n.finger ?? 0] { h = (h ^ UInt64(v)) &* 0x100000001b3 } }
        } } }
        XCTAssertEqual(h, 15633596691521087485)
    }

    func testLevelsGrowHarder() {
        func mean(_ level: Int) -> Double {
            let notes = days.prefix(40).compactMap { SightReading.piece(day: $0, level: level)?.entry.score.notes.count }
            return Double(notes.reduce(0, +)) / Double(notes.count)
        }
        XCTAssertLessThan(mean(1), mean(2))
        XCTAssertLessThan(mean(2), mean(3))
        XCTAssertLessThan(mean(3), mean(4))
        let keys = Set(days.compactMap { SightReading.piece(day: $0, level: 1)?.entry.score.measures.first?.keyFifths })
        XCTAssertEqual(keys, [0, 1], "Level 1 reads in C and G only")
    }

    func testMinorKeysRaiseTheSeventhInTheDominantChord() {
        var checked = 0
        for day in days {
            guard let p = SightReading.piece(day: day, level: 3), let m = p.entry.score.measures.first, m.minor, m.keyFifths == 0 else { continue }
            // A minor: the E major chord has G sharp, never G natural, in the left hand.
            let lhPitchClasses = Set(p.entry.score.notes.filter { $0.hand == .left && $0.measureIndex == 3 }.map { $0.midi % 12 })
            XCTAssertTrue(lhPitchClasses.contains(8) && !lhPitchClasses.contains(7), "\(lhPitchClasses)")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 0)
    }

    func testReadingLevelSitsBelowWhatIsPlayed() {
        let pack = ContentPack.loadBundled()
        var progress = AppProgress()
        XCTAssertEqual(SightReading.level(progress: progress, songs: pack.songs), 1)
        let level5 = pack.songs.first { $0.level == 5 }!
        progress.songs[level5.id] = SongProgress(songId: level5.id)
        progress.songs[level5.id]?.completedSteps = ["listen"]
        XCTAssertEqual(SightReading.level(progress: progress, songs: pack.songs), 1, "listened to")
        progress.songs[level5.id]?.completedSteps = ["whole.70"]
        XCTAssertEqual(SightReading.level(progress: progress, songs: pack.songs), 4)
        // One below the saved starting point too.
        XCTAssertEqual((1...5).map { n in
            var p = AppProgress(); p.placement = PlacementProfile(adjustment: n - 1)
            return SightReading.level(progress: p, songs: pack.songs)
        }, [1, 1, 2, 3, 4])
    }

    func testTheDayTickIsSavedAndOldFilesStillLoad() throws {
        var progress = AppProgress()
        progress.markSightReadingDone(day: "2026-12-09")
        let data = try JSONEncoder().encode(progress)
        XCTAssertEqual(try JSONDecoder().decode(AppProgress.self, from: data).sightReadingDays, ["2026-12-09"])
        let old = try JSONDecoder().decode(AppProgress.self, from: Data("{}".utf8))
        XCTAssertTrue(old.sightReadingDays.isEmpty)
    }
}
