import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Rhythm practice's saved results (24 December 2026) and the picture of an exercise.
final class RhythmProgressTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rhythm-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func exercise(_ id: String) throws -> RhythmExercise { try XCTUnwrap(RhythmExercise.all.first { $0.id == id }) }

    /// A graded run: `shift` moves taps by their number, `skip` leaves them out, `extra` adds taps at those times.
    private func run(_ id: String, tempo: Int = 100, shift: [Int: Int64] = [:], skip: Set<Int> = [], extra: [Int64] = []) throws
        -> (report: AttemptReport, taps: PassageTimeline) {
        let score = try exercise(id).song.score
        let whole = score.timeline(passage: score.passage(measures: 0, 1), tempoPercent: tempo)
        let taps = RhythmOnly.timeline(whole, hand: .right)
        var session = RhythmOnlySession(timeline: whole, hand: .right, tolerances: Tolerances())
        let times = taps.attacks.enumerated().filter { !skip.contains($0.offset) }.map { $0.element.timeUs + (shift[$0.offset] ?? 0) } + extra
        for t in times.sorted() { session.keyDown(pitch: 60, velocity: 64, timeUs: t) }
        return (session.finish(), taps)
    }

    // MARK: - What is kept

    func testTheBestRunIsKeptForEachExerciseAndSpeed() throws {
        var p = RhythmProgress()
        XCTAssertTrue(p.isEmpty)
        XCTAssertNil(p.best("eighths", bpm: 80))
        XCTAssertTrue(p.record("eighths", bpm: 80, report: try run("eighths", shift: [3: 170_000, 5: 170_000]).report))
        XCTAssertEqual(p.best("eighths", bpm: 80)?.line, "9 of 11 on time")
        XCTAssertFalse(p.record("eighths", bpm: 80, report: try run("eighths", shift: [2: 170_000, 3: 170_000, 5: 170_000]).report), "a worse run")
        XCTAssertEqual(p.best("eighths", bpm: 80)?.onTime, 9)
        XCTAssertTrue(p.record("eighths", bpm: 80, report: try run("eighths").report))
        XCTAssertEqual(p.best("eighths", bpm: 80), .init(onTime: 11, taps: 11, mistakes: 0))
        XCTAssertEqual(p.best("eighths", bpm: 80)?.line, "Every tap in time")
        XCTAssertFalse(p.record("eighths", bpm: 80, report: try run("eighths").report), "the same again saves nothing")
        XCTAssertNil(p.best("eighths", bpm: 60), "the other speed is its own")
        XCTAssertNil(p.best("steady", bpm: 80))
        XCTAssertTrue(p.valid)
    }

    func testACleanRunMeansWhatTheResultCardMeans() throws {
        for r in [try run("steady"), try run("steady", shift: [2: 170_000]), try run("steady", skip: [4]), try run("steady", extra: [900_000]),
                  try run("ties", tempo: 75)] {
            var p = RhythmProgress()
            p.record("x", bpm: 80, report: r.report)
            XCTAssertEqual(p.best("x", bpm: 80)?.clean, r.report.isErrorFree && r.report.allOnTime)
        }
        XCTAssertEqual(RhythmProgress.Best(onTime: 8, taps: 8, mistakes: 1).line, "8 of 8 on time, 1 extra tap")
        XCTAssertEqual(RhythmProgress.Best(onTime: 8, taps: 8, mistakes: 2).line, "8 of 8 on time, 2 extra taps")
        XCTAssertEqual(RhythmProgress.Best(onTime: 6, taps: 8, mistakes: 2).line, "6 of 8 on time")
    }

    func testARunThatWasNotGradedKeepsNothing() throws {
        let score = try exercise("steady").song.score
        let whole = score.timeline(passage: score.passage(measures: 0, 1), tempoPercent: 100)
        var session = RhythmOnlySession(timeline: whole, hand: .right, tolerances: Tolerances())
        let report = session.disconnected(timeUs: 100_000)
        XCTAssertFalse(report.result.isGraded)
        var p = RhythmProgress()
        XCTAssertFalse(p.record("steady", bpm: 80, report: report))
        XCTAssertTrue(p.isEmpty)
        XCTAssertNil(RhythmPicture.marks(report: report, taps: RhythmOnly.timeline(whole, hand: .right)))
    }

    func testWhereToPickUp() throws {
        var p = RhythmProgress()
        XCTAssertEqual(p.next(), .init(exerciseID: "steady", bpm: 80, started: false), "a first day starts at the first")
        p.record("steady", bpm: 60, report: try run("steady", tempo: 75, shift: [2: 170_000]).report)
        XCTAssertEqual(p.next(), .init(exerciseID: "steady", bpm: 60, started: true), "not clean yet at the slower speed")
        p.record("steady", bpm: 60, report: try run("steady", tempo: 75).report)
        XCTAssertEqual(p.next(), .init(exerciseID: "steady", bpm: 80, started: true), "clean at the slower speed: on to the full one")
        p.record("steady", bpm: 80, report: try run("steady").report)
        XCTAssertEqual(p.next(), .init(exerciseID: "eighths", bpm: 80, started: false))
        p.record("eighths", bpm: 80, report: try run("eighths", shift: [2: 170_000]).report)
        XCTAssertEqual(p.next(), .init(exerciseID: "eighths", bpm: 80, started: true), "tried at the full speed: stays there")
        for id in ["eighths", "rests", "ties"] { p.record(id, bpm: 80, report: try run(id).report) }
        XCTAssertNil(p.next(), "all clean")
    }

    // MARK: - Saving it

    func testAFileFromBeforeRhythmResultsLoadsWithNone() throws {
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(AppProgress())) as? [String: Any])
        XCTAssertNotNil(old.removeValue(forKey: "rhythm"))
        let url = try folder().appendingPathComponent("progress.json")
        try JSONSerialization.data(withJSONObject: old).write(to: url)
        let loaded = ProgressStore.load(from: url, now: now)
        XCTAssertEqual(loaded.progress.rhythm, RhythmProgress())
        XCTAssertEqual(loaded.lost, [], "an absent value is not damage")
        XCTAssertNil(loaded.message)
    }

    func testDamagedRhythmResultsLoseOnlyThemselves() throws {
        for bad in ["42", "{\"best\":7}", "{\"best\":{\"steady@80\":{\"onTime\":9,\"taps\":8,\"mistakes\":0}}}",
                    "{\"best\":{\"steady@80\":{\"onTime\":-1,\"taps\":8,\"mistakes\":0}}}"] {
            let url = try folder().appendingPathComponent("progress.json")
            try Data("{\"practiceSeconds\":600,\"rhythm\":\(bad)}".utf8).write(to: url)
            let loaded = ProgressStore.load(from: url, now: now)
            XCTAssertEqual(loaded.progress.rhythm, RhythmProgress(), bad)
            XCTAssertEqual(loaded.progress.practiceSeconds, 600, bad)
            XCTAssertEqual(loaded.lost, ["rhythm"], bad)
        }
    }

    func testABackupBringsRhythmResultsBack() throws {
        var p = AppProgress()
        p.practiceSeconds = 60
        p.rhythm.record("eighths", bpm: 80, report: try run("eighths", shift: [3: 170_000]).report)
        p.rhythm.record("eighths", bpm: 60, report: try run("eighths", tempo: 75).report)
        let back = try ProgressStore.decodeBackup(ProgressStore.encodeBackup(p))
        XCTAssertEqual(back, p)
        XCTAssertEqual(back.rhythm.best("eighths", bpm: 80)?.line, "10 of 11 on time")
        XCTAssertEqual(back.rhythm.best("eighths", bpm: 60)?.clean, true)
        // One made before rhythm results were kept.
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: ProgressStore.encodeBackup(p)) as? [String: Any])
        XCTAssertNotNil(object.removeValue(forKey: "rhythm"))
        let (old, lost) = try ProgressStore.readBackup(JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(lost, [])
        XCTAssertTrue(old.rhythm.isEmpty)
        XCTAssertEqual(old.practiceSeconds, 60)
    }

    // MARK: - The picture

    func testEachPictureHasItsTapsAndSaysItself() throws {
        XCTAssertEqual(RhythmExercise.all.map(\.picture.tapCount), [8, 11, 6, 8])
        XCTAssertEqual(RhythmExercise.all.map(\.adds), ["Quarter notes", "Adds eighth notes", "Adds rests", "Adds tied notes"])
        XCTAssertEqual(try exercise("eighths").picture.spoken(), "4 4 time. Bar 1: quarter note, two eighth notes, quarter note, quarter note. Bar 2: two eighth notes, quarter note, two eighth notes, quarter note. 11 taps.")
        XCTAssertEqual(try exercise("rests").picture.spoken(), "4 4 time. Bar 1: quarter note, quarter rest, quarter note, quarter note. Bar 2: quarter rest, quarter note, two eighth notes, quarter rest. 6 taps.")
        XCTAssertEqual(try exercise("ties").picture.spoken(), "4 4 time. Bar 1: quarter note, two eighth notes, quarter note held from the note before, quarter note. Bar 2: two eighth notes, quarter note held from the note before, quarter note, quarter note. 8 taps.")
        for e in RhythmExercise.all {
            XCTAssertEqual(e.picture.tapCount, e.song.score.notes.filter(\.isAttack).count, e.id)
        }
    }

    func testEveryTapGetsItsOwnMark() throws {
        let r = try run("eighths", shift: [3: 170_000, 6: -170_000], skip: [9])
        let marks = try XCTUnwrap(RhythmPicture.marks(report: r.report, taps: r.taps))
        XCTAssertEqual(marks.map(\.kind), [.onTime, .onTime, .onTime, .late, .onTime, .onTime, .early, .onTime, .onTime, .missed, .onTime])
        let picture = try exercise("eighths").picture
        let words = picture.shapes(width: 700, marks: marks).compactMap { shape -> String? in
            if case .text(let t, _, _, _, _, .timing) = shape { return t }
            return nil
        }
        XCTAssertEqual(words, ["late", "early", "no tap"])
        XCTAssertTrue(picture.spoken(marks: marks).hasSuffix("8 of 11 taps on time."))
    }

    /// Nothing is drawn outside the space the picture asks for, at any width it is used at.
    func testThePictureStaysInItsSpace() throws {
        for e in RhythmExercise.all {
            let marks = (0..<e.picture.tapCount).map { RhythmPicture.Mark($0 % 2 == 0 ? .late : .missed) }
            for (width, look) in [(700.0, RhythmPicture.Look()), (300, .init(stacked: true)), (900, .init(scale: 1.3)), (220, .init(counts: false, scale: 0.7)),
                                  (150, .init(counts: false, onlyBar: 0, scale: 0.8))] {
                let height = e.picture.height(look)
                func inside(_ p: RhythmPicture.Point, _ r: Double) {
                    XCTAssertTrue(p.x - r >= -0.5 && p.x + r <= width + 0.5 && p.y - r >= -0.5 && p.y + r <= height + 0.5, "\(e.id) \(width): \(p) ± \(r) of \(height)")
                }
                for shape in e.picture.shapes(width: width, look: look, marks: look.counts ? marks : nil) {
                    switch shape {
                    case .line(let points, let w, _): points.forEach { inside($0, w / 2) }
                    case .fill(let points, _): points.forEach { inside($0, 0) }
                    case .head(let p, let w, _): inside(p, w / 2)
                    case .disc(let p, let r, _): inside(p, r)
                    case .ring(let p, let r, let w, _, _): inside(p, r + w / 2)
                    case .text(_, let p, let size, _, _, _): inside(p, size * 0.6)
                    }
                }
            }
        }
    }
}
