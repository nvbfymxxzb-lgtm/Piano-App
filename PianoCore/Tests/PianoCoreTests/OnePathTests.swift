import XCTest
@testable import Curriculum
import PracticeEngine

/// The one path (docs/technique/ONE-PATH.md): a table that names lessons, touch lessons, warm-ups and songs, and the lines
/// the learner reads.
final class OnePathTests: XCTestCase {
    typealias Stop = OnePath.Stop
    static let pack = ContentPack.loadBundled()
    static let touch = (try? TouchPack.load().lessons) ?? []
    static let path = OnePath(pack: pack, touch: touch)
    /// With what is still being made on other branches.
    static let whole = OnePath(pack: pack, touch: touch, coming: true)
    private let table = OnePath.stages.flatMap(\.steps)

    private var technique: [Lesson] { Self.pack.units(in: .pianoTechnique).flatMap(\.lessons) }
    private func exists(_ s: Stop) -> Bool {
        switch s {
        case .lesson(let id): return Self.pack.lesson(id) != nil
        case .touch(let k): return Self.touch.contains { $0.kind == k }
        case .song(let id): return Self.pack.songs.contains { $0.id == id }
        case .warmUp(let n): return WarmUpRung.all.contains { $0.number == n }
        }
    }
    private func stops(_ s: OnePath.Step) -> [Stop] {
        [.lesson(s.lesson)] + s.touch.map(Stop.touch) + s.warmUps.map(Stop.warmUp) + (s.song.map { [Stop.song($0)] } ?? [])
    }

    func testEverythingTheTableNamesExistsOrIsBeingMade() {
        XCTAssertFalse(Self.touch.isEmpty)
        for stop in table.flatMap(stops) where !exists(stop) { XCTAssertNotNil(OnePath.coming[stop], "\(stop) is not in the app") }
    }

    /// When a lesson or warm-up has come, its line in `coming` goes.
    func testNothingIsCalledComingOnceItIsThere() {
        for stop in OnePath.coming.keys { XCTAssertFalse(exists(stop), "\(stop) is there now: take it out of OnePath.coming") }
        let named = Set(table.flatMap(stops))
        for stop in OnePath.coming.keys { XCTAssertTrue(named.contains(stop), "\(stop) has no place in the table") }
    }

    func testEveryTechniqueLessonHasOnePlaceAndNoTheoryLessonHas() {
        let ids = table.map(\.lesson)
        XCTAssertEqual(ids.count, Set(ids).count, "a lesson stands twice")
        for l in technique { XCTAssertTrue(ids.contains(l.id), "\(l.id) \(l.title) is not on the path") }
        for l in Self.pack.units(in: .musicTheory).flatMap(\.lessons) { XCTAssertFalse(ids.contains(l.id), l.id) }
    }

    func testEveryTouchLessonAndWarmUpComesFromOneLesson() {
        let touches = table.flatMap(\.touch), warmUps = table.flatMap(\.warmUps), songs = table.compactMap(\.song)
        XCTAssertEqual(touches.count, Set(touches).count); XCTAssertEqual(warmUps.count, Set(warmUps).count); XCTAssertEqual(songs.count, Set(songs).count)
        for k in TouchLesson.Kind.allCases { XCTAssertNotNil(Self.path.lesson(of: k), k.rawValue) }
        for r in WarmUpRung.all {
            XCTAssertNotNil(Self.whole.lesson(of: r), r.title)
            // Without a line only while its lesson is being made.
            if Self.path.lesson(of: r) == nil { XCTAssertNotNil(OnePath.coming[.lesson(Self.whole.lesson(of: r) ?? "")], r.title) }
            // The two that are touch lessons come from where the touch lesson comes from, and are not named twice.
            if r.touchLesson != nil { XCTAssertFalse(warmUps.contains(r.number), r.title) }
        }
    }

    /// Following the lines, trying each thing they name and finishing each lesson, goes through every lesson once and then ends.
    func testNoDeadEndsAndNoCircles() {
        for path in [Self.path, Self.whole] {
            var seen: [String] = [], tried: Set<Stop> = [], at = path.steps[0].lesson, goes = 0
            walk: while goes < 500 {
                goes += 1
                if seen.last != at { XCTAssertFalse(seen.contains(at), "a circle at \(at)"); seen.append(at) }
                switch path.next(after: at, tried: tried.contains) {
                case .lesson(let next)?: tried.insert(.lesson(at)); at = next
                // A touch lesson, a warm-up or a song: the learner comes back to the lesson, and its line goes on.
                case let stop?: XCTAssertTrue(tried.insert(stop).inserted, "\(stop) is asked for twice")
                case nil: break walk
                }
            }
            XCTAssertEqual(seen, path.steps.map(\.lesson))
            XCTAssertNil(path.next(after: at, tried: tried.contains))
            // From wherever a learner begins, what was left out before comes too.
            for start in path.steps.map(\.lesson) {
                var done: Set<Stop> = [], at = start
                while case .lesson(let next)? = path.next(after: at, tried: { if case .lesson = $0 { return done.contains($0) } else { return true } }) { done.insert(.lesson(at)); at = next }
                XCTAssertEqual(done.count, path.steps.count - 1, start)
            }
        }
        XCTAssertEqual(Self.path.steps.count, technique.count)
    }

    func testHowToPractiseAndSittingComeFirst() {
        XCTAssertEqual(Array(table.map(\.lesson).prefix(2)), ["p4.4", "p1.1"])
    }

    func testEverySongFitsTheLevelOfItsStage() throws {
        for stage in OnePath.stages {
            for id in stage.steps.compactMap(\.song) {
                let song = try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id)
                XCTAssertTrue(stage.levels.contains(song.level), "\(id) is level \(song.level); \(stage.name) has \(stage.levels)")
            }
        }
        let tops = OnePath.stages.map(\.levels.upperBound)
        XCTAssertEqual(tops, tops.sorted(), "a later stage has easier songs")
    }

    /// A song belongs to its lesson: the lesson links to it, or both have a skill in common. Two were chosen by their
    /// notes (docs/technique/ONE-PATH.md).
    func testEverySongUsesWhatItsLessonTeaches() throws {
        let byNotes: Set = ["bizet-habanera", "burgmuller-arabesque"]
        for step in table {
            guard let id = step.song, let lesson = Self.pack.lesson(step.lesson), !byNotes.contains(id) else { continue }
            let song = try XCTUnwrap(Self.pack.songs.first { $0.id == id }, id)
            XCTAssertTrue(lesson.blocks.contains { $0.songId == id } || !Set(song.skillIds).isDisjoint(with: lesson.skillIds), "\(step.lesson): \(id)")
        }
    }

    /// A lesson that builds on another comes after it, wherever both are on the path.
    func testWhatALessonBuildsOnComesBeforeIt() {
        let order = Self.path.steps.map(\.lesson)
        for (i, id) in order.enumerated() {
            guard let lesson = Self.pack.lesson(id) else { continue }
            for wanted in lesson.skillIds.flatMap({ Self.pack.skill($0)?.prerequisites ?? [] }) where !lesson.skillIds.contains(wanted) {
                let teachers = order.indices.filter { Self.pack.lesson(order[$0])?.skillIds.contains(wanted) == true }
                if let first = teachers.min() { XCTAssertLessThan(first, i, "\(id) builds on \(wanted)") }
            }
        }
    }

    func testTheLines() {
        let p = Self.path
        XCTAssertEqual(p.line(after: "p4.4"), "Next on this path: the lesson “Sitting and hand shape”")
        XCTAssertEqual(p.line(after: "p4.1"), "Next on this path: the touch lesson “Joined notes”")
        XCTAssertEqual(p.line(after: "p4.1", tried: { $0 == .touch(.joined) }), "Next on this path: the touch lesson “Short and light”")
        XCTAssertEqual(p.line(after: "p2.1"), "Next on this path: the warm-up “The C major scale”")
        XCTAssertEqual(p.line(after: "p2.3"), "Next on this path: the song “Greensleeves”")
        XCTAssertNil(p.line(after: "m1.1"))
        XCTAssertEqual(p.line(after: p.steps.last!.lesson, tried: { _ in true }), OnePath.end)
        XCTAssertEqual(p.lesson(of: .joined).map(p.line(from:)), "This comes from the lesson “Legato: joining the notes”")
        XCTAssertEqual(WarmUpRung.of("short").flatMap(p.lesson(of:)), "p4.1")
        // No empty names, and the app's own word for a bar.
        for step in Self.whole.steps {
            var tried: Set<Stop> = []
            while let line = Self.whole.line(after: step.lesson, tried: tried.contains) {
                XCTAssertFalse(line.contains("“”") || line.lowercased().contains("measure"), line)
                guard let stop = Self.whole.next(after: step.lesson, tried: tried.contains), tried.insert(stop).inserted else { break }
                if case .lesson = stop { break }
            }
        }
    }

    func testTheLineGoesOnWhenAThingWasTried() throws {
        var progress = AppProgress()
        let p = Self.path
        func next(_ id: String) -> Stop? { p.next(after: id, tried: progress.hasTried) }
        XCTAssertEqual(next("p6.1"), .touch(.even))
        progress.finishTouchLesson(try XCTUnwrap(Self.touch.first { $0.kind == .even }), day: "2026-12-30")
        XCTAssertEqual(next("p6.1"), .warmUp(1))
        // Passed over by the learner: not asked for again.
        progress.wholeLesson.rungs["fiveKeys", default: .init()].isSkipped = true
        XCTAssertEqual(next("p6.1"), .song("first-spark"))
        progress.songs["first-spark", default: SongProgress(songId: "first-spark")].lastPracticed = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(next("p6.1"), .lesson("p6.2"))
        // Someone who began further on is not sent back to the easy warm-ups.
        XCTAssertEqual(next("p2.1"), .warmUp(4))
        progress.wholeLesson.firstRung = 6
        XCTAssertEqual(next("p2.1"), .lesson("p4.1"))
    }

    /// Nobody is sent back through lessons they have finished.
    func testTheLinePassesOverFinishedLessons() {
        var progress = AppProgress()
        let p = Self.path, all = p.steps.map(\.lesson)
        func finish(_ ids: [String]) { for id in ids { progress.lessons[id, default: LessonProgress()].completed = true } }
        func line(_ id: String) -> String? { p.line(after: id, tried: progress.hasTried) }
        // Opened and not finished is not finished.
        progress.lessons["p1.1", default: LessonProgress()].lastOpened = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(line("p4.4"), "Next on this path: the lesson “Sitting and hand shape”")
        finish(["p1.1", "p1.2"])
        XCTAssertEqual(line("p4.4"), "Next on this path: the lesson “Landmark notes”")
        // Everything further on is finished: the first one left out before.
        finish(all.filter { !["b1.1", "p3.3"].contains($0) })
        XCTAssertEqual(line("p5.1"), "Next on this path: the lesson “Landmark notes”")
        finish(["b1.1"])
        XCTAssertEqual(line("p5.1"), "Next on this path: the lesson “Changing chords smoothly”")
        finish(["p3.3"])
        XCTAssertEqual(line("p5.1"), OnePath.end)
    }

    /// Asking changes nothing that is saved.
    func testNothingIsSaved() throws {
        let progress = AppProgress(), encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(progress)
        for step in table { for stop in stops(step) { _ = progress.hasTried(stop) } }
        XCTAssertEqual(try encoder.encode(progress), before)
    }
}
