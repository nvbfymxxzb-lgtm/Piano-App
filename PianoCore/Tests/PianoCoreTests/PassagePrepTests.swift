import XCTest
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Audit finding 12: the practice screen's hand guide and hand-position hints are built once per passage, speed, hand
/// and hand size (`PassagePrepCache`), and its keyboard range once per passage (`KeyboardRangeMemo`). What they answer
/// must not change at all.
final class PassagePrepTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func song(_ id: String) throws -> SongEntry {
        try XCTUnwrap(pack.songs.first { $0.id == id }, id)
    }

    /// Built the way the practice screen builds them (`PracticeViewModel.guidePrepared` and `captionsPrepared`).
    struct Screen {
        let song: SongEntry
        var cache = PassagePrepCache()

        func timeline(_ key: PassagePrepKey) -> PassageTimeline {
            song.score.timeline(passage: song.score.passage(measures: key.firstMeasure, key.lastMeasure), tempoPercent: key.tempoPercent)
        }

        func freshGuide(_ key: PassagePrepKey) -> HandGuide.Prepared {
            HandGuide.Prepared(attacks: timeline(key).attacks(for: key.hand), handSize: key.handSize)
        }

        func freshPlaces(_ key: PassagePrepKey, guide: HandGuide.Prepared) -> HandPlaces {
            let names = song.score.notes.reduce(into: [String: String]()) { $0[$1.id] = MIDINote.name($1.midi) }
            return HandPlaces(attacks: timeline(key).attacks(for: key.hand), handSize: key.handSize, names: names,
                              guide: guide, level: song.hintLevel, preferFlats: song.score.prefersFlats)
        }

        mutating func guide(_ key: PassagePrepKey) -> HandGuide.Prepared {
            let fresh = freshGuide
            return cache.guide(for: key) { fresh(key) }
        }

        func freshCaptions(_ key: PassagePrepKey, inTime: Bool, guide: HandGuide.Prepared) -> HandCaptions {
            let t = timeline(key), names = song.score.notes.reduce(into: [String: String]()) { $0[$1.id] = MIDINote.name($1.midi) }
            return HandCaptions(attacks: t.attacks(for: key.hand), places: freshPlaces(key, guide: guide), guide: guide, names: names,
                                level: song.hintLevel, preferFlats: song.score.prefersFlats, barStartsUs: t.measureStartsUs, inTime: inTime)
        }

        mutating func captions(_ key: PassagePrepKey, inTime: Bool = false) -> HandCaptions {
            let fresh = freshGuide, build = freshCaptions
            return cache.captions(for: key, inTime: inTime, buildGuide: { fresh(key) }, build: { build(key, inTime, $0) })
        }

        /// What `PracticeViewModel.passageChanged` asks for: the drawn hands (`refreshHandPosition`: the guide, then the
        /// start lines), then the bar's fingering tip (`showHarmonyHint` → `fingeringTip`: the changes).
        mutating func passageChanged(_ key: PassagePrepKey) {
            _ = guide(key)
            _ = captions(key).startLines
            _ = captions(key).changes
        }
    }

    func key(_ first: Int, _ last: Int, tempo: Int = 100, hand: HandSelection = .both, size: HandSize = .average) -> PassagePrepKey {
        PassagePrepKey(firstMeasure: first, lastMeasure: last, tempoPercent: tempo, hand: hand, handSize: size)
    }

    /// Before the fix, one change of hand, mode or loop built the guide three times and the hints twice (the cache was
    /// kept only while a run's timeline existed). Now once each, and starting the run at the same speed builds nothing.
    func testAChangeBuildsTheGuideOnceAndTheHintsOnce() throws {
        let entertainer = try song("the-entertainer")
        var screen = Screen(song: entertainer)
        let whole = key(0, entertainer.score.measures.count - 1)
        screen.passageChanged(whole)
        XCTAssertEqual(screen.cache.guideBuilds, 1)
        XCTAssertEqual(screen.cache.captionBuilds, 1)
        // Start (`makeTimeline` → `refreshHandPosition`), then every note (`showDue`): all from the same key.
        screen.passageChanged(whole)
        for _ in 0..<50 { _ = screen.guide(whole); _ = screen.captions(whole) }
        XCTAssertEqual(screen.cache.guideBuilds, 1)
        XCTAssertEqual(screen.cache.captionBuilds, 1)
        // In time has lines of its own, from the same guide; going back to Wait for me builds nothing.
        _ = screen.captions(whole, inTime: true)
        _ = screen.captions(whole)
        _ = screen.captions(whole, inTime: true)
        XCTAssertEqual(screen.cache.guideBuilds, 1)
        XCTAssertEqual(screen.cache.captionBuilds, 2)
        // Another hand: built again, once each.
        screen.passageChanged(key(0, entertainer.score.measures.count - 1, hand: .right))
        XCTAssertEqual(screen.cache.guideBuilds, 2)
        XCTAssertEqual(screen.cache.captionBuilds, 3)
    }

    /// Every input the guide and hints depend on builds them again: a stale guide is never returned.
    func testEveryInputBuildsThemAgain() throws {
        var screen = Screen(song: try song("ode-to-joy"))
        let start = key(0, 3)
        let changes = [key(1, 3), key(0, 2), key(0, 3, tempo: 60), key(0, 3, hand: .left), key(0, 3, size: .smaller)]
        for (n, changed) in changes.enumerated() {
            screen.passageChanged(start)
            let builds = screen.cache.guideBuilds, captionBuilds = screen.cache.captionBuilds
            screen.passageChanged(changed)
            XCTAssertEqual(screen.cache.guideBuilds, builds + 1, "change \(n)")
            XCTAssertEqual(screen.cache.captionBuilds, captionBuilds + 1, "change \(n)")
        }
        // Clearing (a hand-size change in Settings) builds them again for the same key.
        screen.passageChanged(start)
        let builds = screen.cache.guideBuilds
        screen.cache.clear()
        screen.passageChanged(start)
        XCTAssertEqual(screen.cache.guideBuilds, builds + 1)
    }

    /// The same drawn hands and the same hints as freshly built ones, through a run of changes that goes back and forth.
    func testCachedAnswersMatchFreshOnes() throws {
        for id in ["the-entertainer", "minuet-in-g", "clair-de-lune", "ode-to-joy"] {
            let s = try song(id)
            let last = s.score.measures.count - 1
            var screen = Screen(song: s)
            let keys = [key(0, last), key(0, last, hand: .right), key(0, last), key(0, min(3, last), hand: .left),
                        key(0, min(3, last), tempo: 70, hand: .left), key(0, last, size: .smaller), key(0, last, size: .smaller),
                        key(min(2, last), last, hand: .both), key(0, last)]
            for k in keys {
                let guide = screen.guide(k), captions = screen.captions(k), inTime = screen.captions(k, inTime: true)
                let freshGuide = screen.freshGuide(k), fresh = screen.freshCaptions(k, inTime: false, guide: freshGuide)
                let freshInTime = screen.freshCaptions(k, inTime: true, guide: freshGuide)
                let label = "\(id) \(k)"
                XCTAssertEqual(guide.shifts, freshGuide.shifts, label)
                XCTAssertEqual(guide.allShapes, freshGuide.allShapes, label)
                XCTAssertEqual(guide.openingUs, freshGuide.openingUs, label)
                XCTAssertEqual(captions.changes, fresh.changes, label)
                XCTAssertEqual(captions.startLines, fresh.startLines, label)
                let attacks = screen.timeline(k).attacks(for: k.hand)
                let times = Array(Set(attacks.map { $0.timeUs })).sorted()
                for (i, time) in times.enumerated() {
                    XCTAssertEqual(guide.shapes(atUs: time), freshGuide.shapes(atUs: time), "\(label) at \(time)")
                    let next = i + 1 < times.count ? times[i + 1] : nil
                    XCTAssertEqual(captions.lines(atUs: time, nextAtUs: next), fresh.lines(atUs: time, nextAtUs: next), "\(label) at \(time)")
                    XCTAssertEqual(inTime.lines(atUs: time, nextAtUs: next), freshInTime.lines(atUs: time, nextAtUs: next), "\(label) at \(time)")
                }
            }
        }
    }

    /// The range the screen drew before the fix, kept here as the reference.
    func oldRange(_ score: Score, _ first: Int, _ last: Int) -> ClosedRange<Int> {
        let notes = score.notes.filter { $0.measureIndex >= first && $0.measureIndex <= last }.map { $0.midi }
        var low = (notes.min() ?? 48) - 3, high = (notes.max() ?? 84) + 3
        while high - low < 36 { low -= 2; high += 2 }
        return max(21, low - (low % 12))...min(108, high + (11 - high % 12))
    }

    /// The same range as before, for every song: the whole piece, each bar, each bar to the end, and a passage with no
    /// notes.
    func testKeyboardRangeIsTheSameAsBefore() {
        for s in pack.songs {
            let score = s.score, last = score.measures.count - 1
            var passages = [(0, last), (last + 5, last + 6)]
            for m in 0...max(last, 0) { passages.append((m, m)); passages.append((m, last)) }
            for (first, end) in passages {
                XCTAssertEqual(KeyboardRange.forPassage(score, firstMeasure: first, lastMeasure: end), oldRange(score, first, end),
                               "\(s.id) \(first)–\(end)")
            }
        }
    }

    /// Read on every screen update (each key press in a run), worked out only when the passage changes.
    func testKeyboardRangeIsWorkedOutOncePerPassage() throws {
        let score = try song("the-entertainer").score
        var memo = KeyboardRangeMemo()
        let last = score.measures.count - 1
        for _ in 0..<200 { XCTAssertEqual(memo.range(score, firstMeasure: 0, lastMeasure: last), oldRange(score, 0, last)) }
        XCTAssertEqual(memo.computations, 1)
        XCTAssertEqual(memo.range(score, firstMeasure: 4, lastMeasure: 7), oldRange(score, 4, 7))
        XCTAssertEqual(memo.range(score, firstMeasure: 4, lastMeasure: 7), oldRange(score, 4, 7))
        XCTAssertEqual(memo.computations, 2)
        XCTAssertEqual(memo.range(score, firstMeasure: 4, lastMeasure: 8), oldRange(score, 4, 8))
        XCTAssertEqual(memo.computations, 3)
    }
}
