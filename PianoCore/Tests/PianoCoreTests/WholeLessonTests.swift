import XCTest
@testable import Curriculum
@testable import MusicModel
@testable import PracticeEngine
@testable import TheoryKit

/// Today's lesson as one, with warm-ups that grow (docs/WHOLE-LESSON.md). No piano: made-up learners and plain checks.
final class WholeLessonTests: XCTestCase {
    static let songs = ContentPack.loadBundled().songs
    nonisolated(unsafe) static let plans = WholeTrial.Plans()
    private var songs: [SongEntry] { Self.songs }
    private func song(_ id: String) throws -> SongEntry { try XCTUnwrap(songs.first { $0.id == id }, id) }
    private static let day1 = WholeTrial.start

    private func open(_ length: SessionPlan.Length = .twenty, song: String? = nil, songs: [SongEntry]? = nil, progress: AppProgress = AppProgress(), saved: WholeLessonProgress = WholeLessonProgress(),
                      day: Int = 1, connected: Bool = true, touch: Bool = false, another: Bool = false) -> WholeLessonSession {
        WholeLessonSession(length: length, song: song, songs: songs ?? self.songs, progress: progress, saved: saved, now: Self.day1.addingTimeInterval(86_400 * Double(day - 1)),
                           calendar: WholeTrial.calendar, isConnected: connected, touchLessons: touch, another: another, plans: { Self.plans.of($0) })
    }
    /// Plays a warm-up through the grader: right, or with another key now and then.
    private func play(_ s: inout WholeLessonSession, right: Bool, _ progress: AppProgress = AppProgress()) throws {
        guard case .warmUp(let w) = s.now.now else { return XCTFail("no warm-up: \(s.now)") }
        let line = w.piece.score.timeline(passage: w.piece.score.wholePassage, tempoPercent: 100)
        let ask = LeadAsk(.route, 0...(w.piece.score.measures.count - 1), .both, w.fromMemory ? .rhythm : .wait, 100)
        let events = renumber(line.attacks.enumerated().map { i, a in PerformanceEvent(seq: 0, type: .noteOn, pitch: !right && i % 2 == 0 ? a.midi + 1 : a.midi, velocity: 70, timeUs: a.timeUs) })
        let r = WholeTrial.grade(ask, line, events)
        XCTAssertEqual(r.result == .pass, right)
        s.played(r, timeline: line, seconds: s.now.seconds, progress: progress)
    }

    // MARK: The warm-ups

    /// Every warm-up in every key a song can give it.
    private func pieces() -> [(rung: WarmUpRung, key: WarmUpKey, piece: SongEntry)] {
        var out: [(WarmUpRung, WarmUpKey, SongEntry)] = [], had: Set<String> = []
        for r in WarmUpRung.all { for s in [nil] + songs.map(Optional.some) { for k in r.keysOffered(s) where had.insert(r.id + k.name).inserted { if let e = r.entry(in: k) { out.append((r, k, e)) } } } }
        return out
    }

    /// Five minutes have no warm-up. One opened by hand is played all the same: this lesson then lasts ten minutes, and the
    /// length the learner chose stays the one for the next.
    func testAWarmUpOpenedByHandInAFiveMinuteLesson() throws {
        let rung = try XCTUnwrap(WarmUpRung.all.first { $0.number == 4 })
        var s = open(.five, song: "ode-to-joy")
        s.open(rung)
        XCTAssertEqual(s.here, .warmUp)
        guard case .warmUp(let w) = s.now.now else { return XCTFail("\(s.now)") }
        XCTAssertEqual(w.rung, rung)
        XCTAssertEqual(s.length, .ten)
        XCTAssertEqual(s.rows.map(\.minutes).reduce(0, +), 10)
        XCTAssertEqual(s.saved.minutes, 5)
        // Played, it goes on to the song; left there and opened again today, it goes on or is over, and stays at five.
        for _ in 0..<12 where s.here == .warmUp { try play(&s, right: true) }
        XCTAssertNotEqual(s.here, .warmUp)
        XCTAssertFalse(s.isEnd)
        s.stop()
        let again = open(.five, saved: s.saved)
        XCTAssertNotEqual(again.here, .warmUp)
        XCTAssertEqual(again.saved.minutes, 5)
        // The next day is a lesson of five minutes, as chosen.
        let next = open(.five, saved: s.saved, day: 2)
        XCTAssertEqual(next.length, .five)
        XCTAssertFalse(next.rows.contains { $0.part == .warmUp })
        // Another length stays as it is.
        var twenty = open(.twenty, song: "ode-to-joy")
        twenty.open(rung)
        XCTAssertEqual(twenty.length, .twenty); XCTAssertEqual(twenty.here, .warmUp)
    }

    func testEighteenWarmUpsAndSixBAndTwoOfThemTouchLessons() {
        let labels = WarmUpRung.all.map { "\($0.number)" }
        XCTAssertEqual(labels.joined(separator: " "), "1 2 3 4 5 6 6b 7 8 9 10 11 12 13 14 15 16 17 18")
        XCTAssertEqual(WarmUpRung.count, 18)
        XCTAssertEqual(WarmUpRung.all.filter { $0.touchLesson != nil }.map(\.number), [2, 8])
        XCTAssertEqual(Set(WarmUpRung.all.map(\.title)).count, 19)
        for r in WarmUpRung.all { XCTAssertEqual(r.entry(in: r.key(for: nil)) == nil, r.touchLesson != nil, r.title); XCTAssertTrue((40...80).contains(r.bpm)) }
        XCTAssertGreaterThan(pieces().count, 30)
    }

    /// The project's own rules: a hand can reach from each note to the next with its fingers, and hold every chord; no
    /// finger goes from one key straight to another; the thumb and the little finger keep off the black keys.
    func testEveryFingerOfEveryWarmUpFitsTheFingeringRules() {
        for (r, k, e) in pieces() {
            let name = "\(r.number) in \(k.name)"
            XCTAssertTrue(e.score.notes.allSatisfy { (21...108).contains($0.midi) }, name)
            for h in [Hand.right, .left] {
                let own = Dictionary(grouping: e.score.notes.filter { $0.isAttack && $0.hand == h }, by: WholeLessonCheck.place)
                let struck = own.keys.sorted().map { own[$0]!.sorted { $0.midi < $1.midi } }
                XCTAssertFalse(struck.isEmpty, name)
                for chord in struck {
                    for n in chord {
                        guard let f = n.finger, (1...5).contains(f) else { XCTFail("\(name): no finger"); continue }
                        if [1, 3, 6, 8, 10].contains(n.midi % 12) { XCTAssertTrue((2...4).contains(f), "\(name): finger \(f) on a black key") }
                        for m in chord where m.midi > n.midi { XCTAssertTrue(FingeringRules.withinReach(finger: f, midi: n.midi, finger: m.finger!, midi: m.midi, hand: h), "\(name): \(n.pitch) and \(m.pitch)") }
                    }
                }
                for (a, b) in zip(struck, struck.dropFirst()) where a.count == 1 && b.count == 1 {
                    XCTAssertNotEqual(a[0].finger, b[0].finger, "\(name): one finger for \(a[0].pitch) and \(b[0].pitch)")
                    // Where the arpeggio changes place the whole hand moves over (lesson p7.6): the span table is for a hand that stays.
                    if r.kind == .arpeggio, h == .right ? (Set([a[0].finger!, b[0].finger!]) == [1, 3] && abs(a[0].midi - b[0].midi) == 5)
                        : (Set([a[0].finger!, b[0].finger!]) == [1, 4] && abs(a[0].midi - b[0].midi) == 4) { continue }
                    XCTAssertTrue(FingeringRules.withinReach(finger: a[0].finger!, midi: a[0].midi, finger: b[0].finger!, midi: b[0].midi, hand: h), "\(name): \(a[0].pitch) to \(b[0].pitch)")
                }
            }
            // The music, the keys and the hints show the same numbers, and one for every note.
            for row in FingerNumbersCheck(piece: e).rows() { XCTAssertFalse(row.differs || row.isGap, "\(name), bar \(row.bar)") }
        }
    }

    func testAWarmUpIsInTheSongsKeyWhereItCanBe() throws {
        let five = WarmUpRung.all[0], g = try XCTUnwrap(songs.first { WarmUpKey.of($0) == WarmUpKey(NoteName(.g), .major) })
        XCTAssertEqual(five.key(for: g).name, "G major")
        XCTAssertEqual(five.key(for: nil).name, "C major")
        for s in songs { for r in WarmUpRung.all where r.touchLesson == nil && ![.fiveAndChord, .threeScales, .oppositeFlowing, .togetherKeys].contains(r.kind) { let k = r.key(for: s); XCTAssertTrue(k == WarmUpKey.of(s) || k.name == "C major", "\(s.id) \(r.number)") } }
        // Three goes on to a new key; seven has three scales, one a day.
        let three = WarmUpRung.all[2]
        XCTAssertNotEqual(three.key(for: g), three.key(for: g, had: [three.key(for: g).name]))
        let seven = WarmUpRung.all[7]
        XCTAssertEqual(seven.keysOffered(nil).map(\.name), ["G major", "F major", "A minor"])
    }

    /// With the music until it goes, from memory after that; done on the second day, and then the next one comes.
    func testAWarmUpIsDoneFromMemoryOnTwoDifferentDays() throws {
        var s = open()
        guard case .warmUp(let first) = s.now.now else { return XCTFail() }
        XCTAssertEqual(first.rung.number, 1); XCTAssertFalse(first.fromMemory)
        try play(&s, right: true)
        guard case .warmUp(let second) = s.now.now else { return XCTFail() }
        XCTAssertTrue(second.fromMemory)
        XCTAssertFalse(s.saved.isDone(first.rung))
        try play(&s, right: true)
        XCTAssertEqual(s.now.part, .song)
        XCTAssertFalse(s.saved.isDone(first.rung), "one day is not two")
        // The same day again adds nothing.
        var again = s.saved
        again.open(first.rung)
        var t = open(saved: again)
        try play(&t, right: true)
        XCTAssertFalse(t.saved.isDone(first.rung))
        // The next day it is asked from memory at once.
        var u = open(saved: s.saved, day: 2)
        guard case .warmUp(let third) = u.now.now else { return XCTFail() }
        XCTAssertTrue(third.fromMemory); XCTAssertEqual(third.rung.number, 1)
        try play(&u, right: true)
        XCTAssertTrue(u.saved.isDone(first.rung))
        guard case .warmUp(let next) = open(saved: u.saved, day: 3).now.now else { return XCTFail() }
        XCTAssertEqual(next.rung.number, 3, "two is a touch lesson, not wired yet")
    }

    func testAWarmUpThatWillNotGoMakesWayAndComesBack() throws {
        var saved = WholeLessonProgress(), came: [WarmUpRung.Number] = []
        for day in 1...12 {
            var s = open(saved: saved, day: day)
            guard case .warmUp(let w) = s.now.now else { return XCTFail() }
            came.append(w.rung.number)
            var goes = 0
            while case .warmUp = s.now.now { try play(&s, right: false); goes += 1; XCTAssertLessThanOrEqual(goes, WholeLessonSession.mostGoes) }
            saved = s.saved
        }
        XCTAssertEqual(came, [1, 1, 1, 1, 1, 3, 3, 3, 3, 3, 4, 4])
    }

    /// Every note right from memory and never in time: after a few honest tries the notes are enough, and that is what is said.
    func testSureNotesFinishAWarmUpWithoutTheBeat() {
        let t = WholeTrial(.uneven, songs: songs, days: 10, plans: Self.plans)
        XCTAssertEqual(t.faults, [])
        let sure = WarmUpRung.all.filter { t.saved.isSure($0) }
        XCTAssertGreaterThan(sure.count, 1)
        for r in sure { XCTAssertFalse(t.saved.isInTime(r)); XCTAssertGreaterThanOrEqual(t.saved.rungs[r.id]!.beatTries, 4); XCTAssertGreaterThanOrEqual(Set(t.saved.rungs[r.id]!.sure + t.saved.rungs[r.id]!.days).count, r.days) }
        let said = t.days.flatMap { d -> [String] in if case .end(let e)? = d.end?.now { return e.lines }; return [] }
        XCTAssertTrue(said.contains { $0.hasSuffix("the notes are sure. The beat can come later.") })
        // Tries alone are not days.
        var one = WholeLessonProgress(); one.rungs["fiveKeys"] = .init(); one.rungs["fiveKeys"]!.sure = ["a"]; one.rungs["fiveKeys"]!.beatTries = 9
        XCTAssertFalse(one.isDone(WarmUpRung.all[0]))
    }

    /// Every third 10-minute lesson has the minute in place of the known piece.
    func testEveryThirdTenMinuteLessonHasTheMinute() {
        let t = WholeTrial(.ten, songs: songs, days: 9, plans: Self.plans)
        XCTAssertEqual(t.faults, [])
        for (n, d) in t.days.enumerated() {
            let parts = Set(d.entries.compactMap(\.moment.part))
            XCTAssertEqual(parts.contains(.minute), n % 3 == 2, "lesson \(n + 1)")
            XCTAssertTrue(parts.contains(.reading), "lesson \(n + 1)")
            if n % 3 == 2 { XCTAssertFalse(parts.contains(.known)) }
        }
    }

    /// A look back at a whole song with slips: its weakest bar or two once, before the new song.
    func testTheWeakestBarsComeBackBeforeTheSong() throws {
        let t = WholeTrial(.ordinary, songs: songs, days: 28, plans: Self.plans)
        var seen = 0
        for d in t.days {
            for (i, e) in d.entries.enumerated() {
                guard case .review(let v) = e.moment.now, case .played(_, let slips, true) = e.did else { continue }
                let next = d.entries[i + 1]
                if slips == 0 { XCTAssertNotEqual(next.moment.part, .stayed); continue }
                guard case .spot(let s) = next.moment.now else { XCTFail("day \(d.number)"); continue }
                XCTAssertEqual(s.song.id, v.song.id); XCTAssertLessThanOrEqual(s.step.lastMeasure - s.step.firstMeasure, 1); seen += 1
            }
        }
        XCTAssertGreaterThan(seen, 2)
    }

    // MARK: The minute of reading

    /// Plays the new bars through the grader: right, or with one wrong key in the second bar.
    private func read(_ s: inout WholeLessonSession, right: Bool, file: StaticString = #filePath, at at: UInt = #line) {
        guard case .reading(let p) = s.now.now else { return XCTFail("no new bars: \(s.now)", file: file, line: at) }
        let line = p.entry.score.timeline(passage: p.entry.score.wholePassage, tempoPercent: 100), wrong = line.attacks.firstIndex { $0.measureIndex == 1 }
        let events = renumber(line.attacks.enumerated().map { i, a in PerformanceEvent(seq: 0, type: .noteOn, pitch: !right && i == wrong ? a.midi + 1 : a.midi, velocity: 70, timeUs: a.timeUs) })
        let r = WholeTrial.grade(LeadAsk(.route, 0...3, .both, .rhythm, 100), line, events)
        XCTAssertEqual(r.mistakeCount == 0, right, file: file, line: at)
        s.played(r, timeline: line, seconds: s.now.seconds, progress: AppProgress())
    }
    private func bars(_ s: WholeLessonSession) -> [ScoreNote]? { if case .reading(let p) = s.now.now { return p.entry.score.notes }; return nil }

    /// Three weeks at each length: new bars every day, and never the same twice.
    func testEveryLessonHasNewBars() {
        for l in [WholeLearner.ordinary, .ten, .five] {
            let t = WholeTrial(l, songs: songs, days: 21, plans: Self.plans)
            XCTAssertEqual(t.faults, [])
            XCTAssertEqual(t.days.filter { !$0.isRead && !$0.isFull }.map(\.number), [], l.rawValue)
            XCTAssertGreaterThan(t.days.filter(\.isRead).count, 18, l.rawValue)
            let pieces = t.days.compactMap { d in d.entries.lazy.compactMap { if case .reading(let p) = $0.moment.now { return p.entry.score.notes.map { "\($0.midi) \($0.measureIndex) \($0.onset)" } }; return nil }.first }
            XCTAssertEqual(Set(pieces).count, pieces.count, l.rawValue)
        }
    }

    /// Without a slip once is enough; after a slip the same bars come once more, and then it is over either way.
    func testTheNewBarsComeOnceOrTwice() throws {
        var s = open()
        s.go(to: .reading)
        XCTAssertFalse(s.hasRead)
        XCTAssertEqual(s.now.intro, "Now a minute of reading.")
        read(&s, right: true)
        XCTAssertEqual(s.here, .minute); XCTAssertTrue(s.hasRead); XCTAssertEqual(s.now.over, "Read once through, without a slip.")
        for second in [true, false] {
            s = open(); s.go(to: .reading)
            let first = bars(s)
            read(&s, right: false)
            XCTAssertEqual(s.here, .reading); XCTAssertTrue(s.hasRead); XCTAssertEqual(bars(s), first)
            XCTAssertEqual(s.now.why, "It went, with one slip."); XCTAssertTrue(s.now.line.hasPrefix("The same four bars once more"))
            // Closed here and opened again: the same second go.
            let again = open(progress: { var p = AppProgress(); p.markSightReadingDone(day: s.today); return p }(), saved: s.saved)
            XCTAssertEqual(again.now.line, s.now.line); XCTAssertEqual(bars(again), first)
            read(&s, right: second)
            XCTAssertEqual(s.here, .minute)
            XCTAssertEqual(s.now.over, second ? "Read twice through, the second time without a slip." : "Read twice through: that is all reading asks for.")
            // Asked for by hand, there are others.
            s.go(to: .reading)
            XCTAssertNotNil(bars(s)); XCTAssertNotEqual(bars(s), first); XCTAssertTrue(s.now.line.hasPrefix("Four new bars"))
        }
    }

    /// Half a year at level 1, where chance alone would bring the same bars again: never the same twice, and little is kept.
    func testNewBarsAreNeverOnesReadBefore() throws {
        var saved = WholeLessonProgress(), marks: [Int] = [], byChance: [Int] = []
        for day in 1...180 {
            var s = open(.five, song: "ode-to-joy", saved: saved, day: day)
            s.go(to: .reading)
            guard case .reading(let p) = s.now.now else { return XCTFail("day \(day)") }
            XCTAssertEqual(p.level, 1)
            marks.append(p.mark); byChance.append(try XCTUnwrap(SightReading.piece(day: s.today, level: 1, short: true)).mark)
            read(&s, right: day % 3 > 0)
            if s.here == .reading { XCTAssertEqual(bars(s), p.entry.score.notes); read(&s, right: true) }
            saved = s.saved
        }
        XCTAssertEqual(Set(marks).count, 180); XCTAssertLessThan(Set(byChance).count, 180)
        XCTAssertEqual(saved.seen, marks)
        XCTAssertEqual(try JSONDecoder().decode(WholeLessonProgress.self, from: JSONEncoder().encode(saved)), saved)
    }

    /// A go that was broken off counts for nothing, and it can be passed over like any part.
    func testTheNewBarsCanWaitOrBeSkipped() {
        var s = open()
        s.go(to: .reading)
        guard case .reading(let p) = s.now.now else { return XCTFail() }
        let line = p.entry.score.timeline(passage: p.entry.score.wholePassage, tempoPercent: 100)
        var r = WholeTrial.grade(LeadAsk(.route, 0...3, .both, .rhythm, 100), line, [])
        r.result = .interrupted
        s.played(r, timeline: line, seconds: 9, progress: AppProgress())
        XCTAssertEqual(s.here, .reading); XCTAssertFalse(s.hasRead); XCTAssertEqual(s.now.why, "That time does not count. The same again, when you are ready.")
        s.skip()
        XCTAssertEqual(s.here, .minute); XCTAssertFalse(s.hasRead)
        // Left between the two goes by the list of the parts: read, and not asked again after the song.
        s = open(); s.go(to: .reading); read(&s, right: false); s.go(to: .song)
        XCTAssertTrue(s.hasRead)
        s.skipPart()
        XCTAssertEqual(s.here, .minute)
    }

    /// Read on the Songs page today: the lesson does not ask again, and the song has the minute.
    func testWhoHasReadTodayIsNotAskedAgain() {
        for (length, minutes) in [(SessionPlan.Length.twenty, [2, 17, 1]), (.ten, [1, 9]), (.five, [5])] {
            var p = AppProgress()
            p.markSightReadingDone(day: PracticeLog.dayKey(Self.day1, calendar: WholeTrial.calendar))
            var s = open(length, progress: p)
            XCTAssertEqual(s.rows.map(\.minutes), minutes)
            while !s.isEnd { XCTAssertNotEqual(s.here, .reading); s.skipPart() }
            XCTAssertTrue(open(length, progress: p, day: 2).rows.contains { $0.part == .reading }, "the next day it comes again")
        }
        // One more lesson on the same day.
        var s = open(); s.go(to: .reading); read(&s, right: true)
        while !s.isEnd { s.skipPart() }
        XCTAssertFalse(open(saved: s.saved, another: true).rows.contains { $0.part == .reading })
    }

    /// Looked over, counted in and played, four bars take a minute at most, also twice; eight bars twice would not.
    func testAMinuteOfReadingIsAMinute() throws {
        for level in 1...4 {
            var longest = 0.0, eight = 0.0
            for n in 0..<200 {
                func time(_ short: Bool) throws -> Double { let s = try XCTUnwrap(SightReading.piece(day: "d\(n)", level: level, short: short)).entry.score; return WholeLessonSession.seconds(WholeLessonSession.seconds(s, 0...(s.measures.count - 1)), waits: false) }
                longest = max(longest, try time(true)); eight = max(eight, try time(false))
            }
            XCTAssertLessThanOrEqual(WholeLessonSession.look + longest, WholeLessonSession.readingTime(.five))
            XCTAssertLessThanOrEqual(WholeLessonSession.look + 2 * longest, WholeLessonSession.mostMinute)
            XCTAssertGreaterThan(WholeLessonSession.look + 2 * eight, WholeLessonSession.mostMinute)
        }
    }

    /// A lesson saved half-way before there was a part for reading (30 December 2026): it goes on where it stood, and what
    /// was begun after the song, or was over, is not held up by the new part.
    func testALessonSavedUnderTheOldPlanGoesOn() throws {
        let day = PracticeLog.dayKey(Self.day1, calendar: WholeTrial.calendar), rungs = #""rung":"fiveKeys","rungs":{"fiveKeys":{"days":["\#(day)"],"came":1,"hasLooked":true}}"#
        func old(_ minutes: Int, _ rest: String) throws -> WholeLessonProgress {
            try JSONDecoder().decode(WholeLessonProgress.self, from: Data(#"{"day":"\#(day)","minutes":\#(minutes),"song":"ode-to-joy","seconds":200,\#(rungs),\#(rest)}"#.utf8))
        }
        func check(_ minutes: Int, _ rest: String, _ here: WholePart?, reads: Bool, _ name: String) throws {
            let saved = try old(minutes, rest), length = try XCTUnwrap(SessionPlan.Length(rawValue: minutes))
            var p = AppProgress(); p.wholeLesson = saved
            let offer = WholeOffer.make(songs: songs, progress: p, now: Self.day1, calendar: WholeTrial.calendar)
            var s = open(length, saved: saved)
            XCTAssertEqual(s.here, here, name); XCTAssertEqual(s.goal?.id, "ode-to-joy", name)
            XCTAssertEqual(offer.isDone, here == nil, name)
            XCTAssertEqual(s.saved.seconds, 200, name); XCTAssertEqual(s.saved.rungs["fiveKeys"]?.days, [day], name)
            var seen = false
            while !s.isEnd { seen = seen || s.here == .reading; s.skipPart() }
            XCTAssertEqual(seen, reads, name)
            // Read back once it is taken up, it is not taken up again.
            let kept = open(length, saved: s.saved)
            XCTAssertTrue(kept.isEnd, name)
        }
        try check(20, #""ended":["warmUp","stayed"],"partSeconds":60"#, .song, reads: true, "in the song")
        try check(5, #""ended":["stayed"],"partSeconds":60"#, .song, reads: true, "in the song of five minutes")
        try check(20, #""ended":["warmUp","stayed","song"],"minute":"rhythm","lastMinute":"rhythm","partSeconds":20,"goes":1"#, .minute, reads: false, "in the rhythm")
        try check(20, #""ended":["warmUp","stayed","song"],"minute":"reading","lastMinute":"reading","partSeconds":20"#, .reading, reads: true, "in the reading")
        try check(20, #""ended":["warmUp","stayed","song","minute","known"],"minute":"ear","lastMinute":"ear""#, nil, reads: false, "over")
        try check(5, #""ended":["stayed","song"]"#, nil, reads: false, "five minutes over")
        try check(10, #""ended":["warmUp","stayed","song","known"],"tens":1"#, nil, reads: false, "ten minutes over")
        try check(10, #""ended":["warmUp","stayed","song"],"tens":3,"hasMinute":true,"minute":"ear","lastMinute":"ear""#, .minute, reads: false, "in the ear of ten minutes")
        // The turn after reading was rhythm, and is.
        var s = open(saved: try old(20, #""ended":[],"lastMinute":"reading""#), day: 2)
        s.go(to: .minute)
        guard case .rhythm = s.now.now else { return XCTFail("\(s.now)") }
    }

    // MARK: What the screens use

    /// The rows start the lesson anywhere, and any part can be opened again.
    func testAnyPartCanBeOpened() {
        let date = Date(timeIntervalSince1970: 1_798_000_000)
        var s = WholeLessonSession(length: .twenty, songs: songs, progress: AppProgress(), saved: WholeLessonProgress(), now: date, plans: { Self.plans.of($0) })
        XCTAssertEqual(s.rows.map(\.part), [.warmUp, .song, .reading, .minute])
        XCTAssertEqual(s.minutesLeft, 20)
        XCTAssertEqual(s.shortPlaceLine, "Warm-up · about 20 min")
        s.go(to: .minute)
        XCTAssertEqual(s.shortPlaceLine, "Something else · about 1 min")
        XCTAssertEqual(s.here, .minute)
        XCTAssertEqual(s.rows.map(\.isOver), [true, true, true, false])
        XCTAssertEqual(s.minutesLeft, 1)
        s.go(to: .song)
        guard case .lead = s.now.now else { return XCTFail() }
        XCTAssertTrue(s.now.intro.hasPrefix("Now "))
        s.open(WarmUpRung.all[4])
        guard case .warmUp(let w) = s.now.now else { return XCTFail() }
        XCTAssertEqual(w.rung.number, 5)
        // Nothing to look back at yet: on to what comes.
        s.go(to: .stayed)
        XCTAssertEqual(s.here, .song)
    }

    /// Whatever is left out, the list adds up to the time chosen, and the minutes stand where the lesson takes them.
    func testTheListAddsUpWhateverIsLeftOut() {
        for length in SessionPlan.Length.allCases {
            for withMinute in length == .ten ? [false, true] : [false] {
                let all = WholePart.allCases.filter { length.minutes($0, withMinute: withMinute) > 0 }
                for mask in 0..<(1 << all.count) {
                    let parts = all.indices.filter { mask >> $0 & 1 == 1 }.map { all[$0] }
                    let shared = length.shared(among: Set(parts), withMinute: withMinute), sum = shared.values.reduce(0, +)
                    let name = "\(length.rawValue) minutes with \(parts.map(\.rawValue)): \(shared)"
                    XCTAssertEqual(Set(shared.keys), Set(parts), name)
                    let filler: WholePart? = parts.contains(.song) ? .song : parts.contains(.known) ? .known : nil
                    if filler != nil { XCTAssertEqual(sum, length.rawValue, name) } else { XCTAssertLessThan(sum, length.rawValue, "\(name): nothing fills the time") }
                    for p in parts where p != filler { XCTAssertEqual(shared[p], length.minutes(p, withMinute: withMinute), name) }
                }
            }
        }
    }

    /// The same as the page shows it: a first day has nothing to look back on and nothing known.
    func testTheFirstDaysListAddsUp() {
        for (length, minutes) in [(SessionPlan.Length.twenty, [2, 16, 1, 1]), (.ten, [1, 8, 1]), (.five, [4, 1])] { XCTAssertEqual(open(length).rows.map(\.minutes), minutes) }
        // Every third lesson of ten minutes.
        var saved = WholeLessonProgress(); saved.tens = 2
        XCTAssertEqual(open(.ten, saved: saved).rows.map(\.minutes), [1, 7, 1, 1])
    }

    /// Over the look back stand its own bars, not those of the lesson that comes after it.
    func testTheHeadingNamesWhatIsOnTheScreen() throws {
        let t = WholeTrial(.ordinary, songs: songs, days: 2, plans: Self.plans)
        var s = open(progress: t.kept, saved: t.kept.wholeLesson, day: 3)
        s.go(to: .stayed)
        guard s.here == .stayed, let lead = s.lead, case .turn(let turn) = lead.now else { return XCTFail("no look back: \(s.now)") }
        XCTAssertEqual(lead.heading, "From last time \u{00B7} \(TeachWords.capital(lead.plan.bars(turn.ask.bars)))")
        XCTAssertEqual(lead.shortHeading, "From last time")
        s.skipPart()
        let song = try XCTUnwrap(s.lead)
        XCTAssertEqual(song.heading, "Lesson \(song.lesson.number) \u{00B7} \(TeachWords.capital(song.plan.bars(song.lesson.bars)))")
        XCTAssertEqual(song.shortHeading, "Lesson \(song.lesson.number)")
        XCTAssertEqual(open().turn?.session.heading, "Warm-up 1 of 18")
    }

    /// A warm-up asked for from memory can have the music back, and is asked for from memory again after it.
    func testTheMusicComesBackForAWarmUp() {
        var saved = WholeLessonProgress(); saved.rungs["fiveKeys"] = .init(); saved.rungs["fiveKeys"]!.hasLooked = true
        var s = WholeLessonSession(length: .ten, songs: songs, progress: AppProgress(), saved: saved, now: Date(), plans: { Self.plans.of($0) })
        XCTAssertEqual(s.turn?.isFromMemory, true)
        XCTAssertEqual(s.turn?.session.now, s.turn?.session.now)
        s.withMusic()
        XCTAssertEqual(s.turn?.isFromMemory, false)
        XCTAssertEqual(s.turn?.isSaved, false)
        guard case .turn(let t)? = s.turn?.session.now else { return XCTFail() }
        XCTAssertEqual(t.ask.mode, .wait); XCTAssertTrue(t.showsNames)
    }

    /// What Today's lesson always kept is kept: the parts done and how it felt. Only "Hard" brings the bars back by themselves.
    func testTheLessonIsKeptWithThePractice() throws {
        let t = WholeTrial(.right, songs: songs, days: 1, plans: Self.plans)
        XCTAssertFalse(t.days.isEmpty)
        var s = WholeLessonSession(length: .ten, song: "ode-to-joy", songs: songs, progress: AppProgress(), saved: WholeLessonProgress(), now: Date(), plans: { Self.plans.of($0) })
        XCTAssertNil(s.record(.easy, now: Date()), "nothing was played")
        s.go(to: .song)
        while case .lead(let l) = s.now.now { if case .turn = l { break }; s.went(seconds: 5) }
        let song = try XCTUnwrap(s.turn?.song)
        guard case .turn(let turn)? = s.turn?.session.now else { return XCTFail() }
        let line = song.score.timeline(passage: song.score.passage(measures: turn.ask.first, turn.ask.last), tempoPercent: 100)
        s.played(WaitModeSession(timeline: line, hand: turn.ask.hand, tolerances: Tolerances()).report(), timeline: line, seconds: 20, progress: AppProgress())
        let plain = try XCTUnwrap(s.record(nil, now: Date())), hard = try XCTUnwrap(s.record(.hard, now: Date()))
        XCTAssertEqual(plain.done, [.focus]); XCTAssertNil(plain.lastPassage)
        XCTAssertEqual(hard.lastPassage?.firstMeasure, turn.ask.first)
        var p = AppProgress()
        // A lesson begun with the practice plan of before: its passage still waits, until a lesson has gone on with the song.
        p.recordSession(SessionRecord(date: Date(), minutes: 10, goalSongId: "ode-to-joy", done: [.focus], reflection: nil, checkPassed: nil, lastPassage: hard.lastPassage, focusPassed: true))
        XCTAssertEqual(SessionPlan.continuation(songs: songs, progress: p)?.kind, .check)
        XCTAssertEqual(WholeOffer.make(songs: songs, progress: p, now: Date()).button, "Open lesson · 10 min")
        p.recordSession(plain)
        XCTAssertNil(SessionPlan.continuation(songs: songs, progress: p))
        p.recordSession(hard)
        XCTAssertEqual(SessionPlan.continuation(songs: songs, progress: p)?.kind, .focus)
    }

    /// Today's card: new, in the middle, done.
    /// The cloud build plays these through the app itself (`WholeRobot`) and compares what is saved with the same lists.
    func testWhatTheScriptedLessonsAsk() throws {
        var s = open(touch: true), p = AppProgress(), seen: [String] = []
        func see() { if let t = s.turn { seen.append("\(s.here?.rawValue ?? "") \(t.song.id) \(t.isFromMemory)") } }
        s.go(to: .minute)
        guard case .rhythm(let e, let bpm) = s.now.now else { return XCTFail("\(s.now)") }
        XCTAssertEqual(e.id, RhythmExercise.all[0].id); XCTAssertEqual(bpm, RhythmExercise.fullBPM)
        s = open(touch: true)
        see(); try play(&s, right: true); see()
        XCTAssertTrue(s.turn?.isFromMemory == true); try play(&s, right: true)
        XCTAssertEqual(s.saved.rungs.mapValues { $0.days.count }, ["fiveKeys": 1]); XCTAssertEqual(s.here, .song)
        XCTAssertFalse(s.now.over.isEmpty); XCTAssertFalse(s.now.intro.isEmpty)
        // The first run of the song, then the minute from the list of the parts, then the end: nothing is known yet.
        let goal = try XCTUnwrap(s.goal)
        var ticked: Set<String> = []
        while s.here == .song, ticked.isEmpty {
            guard case .turn(let t)? = s.lead?.now, t.ask.isGraded else { s.went(seconds: 5); continue }
            let line = goal.score.timeline(passage: goal.score.passage(measures: t.ask.first, t.ask.last), tempoPercent: t.ask.percent)
            let own = line.attacks.filter { a in t.ask.hand == .both || a.hand == (t.ask.hand == .right ? .right : .left) }
            let r = WholeTrial.grade(t.ask, line, renumber(own.map { PerformanceEvent(seq: 0, type: .noteOn, pitch: $0.midi, velocity: 70, timeUs: $0.timeUs) }))
            XCTAssertEqual(r.result, .pass)
            ticked = [try XCTUnwrap(t.step)]
            var sp = SongProgress(songId: goal.id); sp.completedSteps = ticked; p.songs[goal.id] = sp
            s.played(r, timeline: line, seconds: 20, progress: p)
        }
        XCTAssertEqual(ticked, ["p0.lh"]); XCTAssertEqual(seen.count, 2)
        s.go(to: .minute); s.skipPart()
        XCTAssertTrue(s.isEnd, "\(s.now)")
        let later = WholeTrial(.ordinary, songs: songs, days: 2, plans: Self.plans).kept
        var third = open(progress: later, saved: later.wholeLesson, day: 3)
        third.go(to: .stayed)
        XCTAssertEqual(third.here, .stayed); XCTAssertNotNil(third.turn)
    }

    func testTodaysCard() {
        let now = Date()
        var p = AppProgress()
        XCTAssertEqual(WholeOffer.make(songs: songs, progress: p, now: now).line, "Warm up, then the first lesson of a new song.")
        var s = WholeLessonSession(length: .five, songs: songs, progress: p, saved: p.wholeLesson, now: now, plans: { Self.plans.of($0) })
        p.wholeLesson = s.saved
        XCTAssertEqual(WholeOffer.make(songs: songs, progress: p, now: now).button, "Open lesson · 5 min")
        s.went(seconds: 20)
        p.wholeLesson = s.saved
        XCTAssertEqual(WholeOffer.make(songs: songs, progress: p, now: now).button, "Go on with the lesson")
        while !s.isEnd { s.skipPart() }
        p.wholeLesson = s.saved
        XCTAssertTrue(WholeOffer.make(songs: songs, progress: p, now: now).isDone)
        XCTAssertEqual(WholeOffer.make(songs: songs, progress: p, now: now.addingTimeInterval(90_000)).button, "Open lesson · 5 min")
    }

    /// Every part the card names is in that lesson's list, and the checker reads it. Five minutes have no warm-up: the card
    /// said "Warm up" there too.
    func testTheCardNamesOnlyWhatTheLessonHas() throws {
        let t = WholeTrial(.mixed, songs: songs, days: 4, plans: Self.plans), done = WholeTrial(.finished, songs: songs, days: 2, plans: Self.plans)
        XCTAssertEqual(t.faults, []); XCTAssertEqual(done.faults, [])
        func lines(_ t: WholeTrial, _ day: Int, _ minutes: Int) -> Set<String> { Set(t.days[day].cards.filter { $0.minutes == minutes }.map(\.line)) }
        for n in [10, 20] {
            XCTAssertEqual(lines(t, 0, n), ["Warm up, then the first lesson of a new song."])
            XCTAssertEqual(lines(t, 1, n), ["Warm up, see what stayed, then on with the song."])
        }
        XCTAssertEqual(lines(t, 0, 5), ["The first lesson of a new song."])
        XCTAssertEqual(lines(t, 1, 5), ["See what stayed, then on with the song."])
        // Every song's lessons done. Every third lesson of ten minutes has no song to end with.
        XCTAssertEqual(lines(done, 0, 20), ["A warm-up, a look back, and songs you know."])
        XCTAssertEqual(lines(done, 0, 10), ["A warm-up, a look back, and songs you know.", "A warm-up, a look back, and four new bars."])
        XCTAssertEqual(lines(done, 0, 5), ["A look back and four new bars."])
        // Every warm-up done as well, and the new bars read on the Songs page.
        let now = WholeTrial.start.addingTimeInterval(3 * 86_400)
        var p = done.kept
        p.markSightReadingDone(day: PracticeLog.dayKey(now, calendar: WholeTrial.calendar))
        for r in WarmUpRung.all { p.wholeLesson.rungs[r.id, default: WholeLessonProgress.Rung()].isSkipped = true }
        func line(_ n: Int) -> String { p.wholeLesson.minutes = n; return WholeOffer.make(songs: songs, progress: p, now: now, calendar: WholeTrial.calendar).line }
        XCTAssertEqual(line(20), "A look back and songs you know."); XCTAssertEqual(line(5), "A look back.")
        // The checker: a part that is not there, a song that is not new, other words.
        let card = try XCTUnwrap(t.days[1].cards.first { $0.minutes == 5 })
        XCTAssertNil(WholeLessonCheck.untrue(card))
        for said in ["Warm up, see what stayed, then on with the song.", "The first lesson of a new song.", "See what stayed, then songs you know.", "See what stayed, then off with the song.", ""] {
            var other = card
            other.line = said
            XCTAssertNotNil(WholeLessonCheck.untrue(other), said)
        }
    }

    func testAnyWarmUpCanBeSkippedAndNoneIsLocked() {
        var s = open()
        s.skipRung()
        guard case .warmUp(let w) = s.now.now else { return XCTFail() }
        XCTAssertEqual(w.rung.number, 3)
        // The last one can be opened on the first day, and a skipped one again.
        for n in [12, 1] {
            var saved = s.saved
            saved.open(try! XCTUnwrap(WarmUpRung.all.first { $0.number == WarmUpRung.Number(n) }))
            guard case .warmUp(let x) = open(saved: saved).now.now else { return XCTFail() }
            XCTAssertEqual(x.rung.number, WarmUpRung.Number(n))
        }
    }

    func testTheTouchLessonsComeWhenTheyAreWired() {
        var saved = WholeLessonProgress()
        saved.rungs["fiveKeys"] = WholeLessonProgress.Rung(); saved.rungs["fiveKeys"]!.days = ["a", "b"]
        var s = open(saved: saved, touch: true)
        guard case .touch(let r) = s.now.now else { return XCTFail() }
        XCTAssertEqual(r.touchLesson, "short")
        s.went(seconds: 100, met: true)
        XCTAssertEqual(s.saved.rungs["short"]?.days.count, 1)
        XCTAssertEqual(s.now.part, .song)
    }

    func testSomeoneWhoPlaysLaterSongsBeginsLater() throws {
        var p = AppProgress()
        XCTAssertEqual(WholeLessonSession.firstRung(songs: songs, progress: p), 1)
        for (level, before, rung) in [(3, 1, 4), (5, 4, 7)] {
            let s = try XCTUnwrap(songs.first { $0.level == level && $0.origin == .bundled })
            p.songs[s.id] = SongProgress(songId: s.id); p.songs[s.id]!.completedSteps = [s.steps[1].id]
            XCTAssertEqual(WholeLessonSession.firstRung(songs: songs, progress: p), before, "a song only begun")
            p.songs[s.id]!.completedSteps = ["whole.70"]
            XCTAssertEqual(WholeLessonSession.firstRung(songs: songs, progress: p), rung)
        }
    }

    /// Decided once: whoever has begun keeps their place in the warm-ups, whatever their level is or comes to be.
    func testTheWarmUpsAreDecidedOnce() throws {
        var p = AppProgress()
        p.placement = PlacementProfile(adjustment: 4)
        for kept in [1, 4, 7] {
            var saved = WholeLessonProgress()
            saved.firstRung = kept
            for progress in [p, AppProgress()] { XCTAssertEqual(open(progress: progress, saved: saved).saved.firstRung, kept) }
        }
        XCTAssertEqual(open(progress: p).saved.firstRung, 7)
    }

    // MARK: Special cases

    func testTheMinutesAddUp() {
        for l in SessionPlan.Length.allCases { XCTAssertEqual(WholePart.allCases.reduce(0) { $0 + l.minutes($1) }, l.rawValue) }
        XCTAssertEqual(SessionPlan.Length.five.parts, [.stayed, .song, .reading])
        XCTAssertFalse(SessionPlan.Length.ten.parts.contains(.minute))
    }

    /// No song begun: the app's own suggestion, nothing to look back on, nothing known yet.
    func testTheFirstDayOfAll() {
        let s = open()
        XCTAssertEqual(s.goal?.id, TodayChoice.suggestedSong(songs: songs, underway: [], progress: AppProgress(), started: { _ in false })?.id)
        XCTAssertNotNil(s.goal)
        let first = WholeTrial(.ordinary, songs: songs, days: 1, plans: Self.plans)
        XCTAssertEqual(first.faults, [])
        let parts = Set(first.days[0].entries.compactMap(\.moment.part))
        XCTAssertEqual(parts, [.warmUp, .song, .reading, .minute])
    }

    func testWithoutAPianoItWaitsAndCountsNoTime() {
        var s = open(connected: false)
        guard case .connect = s.now.now else { return XCTFail() }
        XCTAssertEqual(s.now.line, "Connect your piano, and the lesson begins.")
        XCTAssertNotNil(s.listen); XCTAssertTrue(s.now.why.hasPrefix("Until then you can listen to "))
        let was = s.saved
        s.went(seconds: 100)
        XCTAssertEqual(s.saved, was); XCTAssertTrue(s.log.isEmpty)
        s.connected(true)
        guard case .warmUp = s.now.now else { return XCTFail() }
        s.skipPart(); s.connected(false)
        XCTAssertEqual(s.now.part, .song)
        guard case .connect = s.now.now else { return XCTFail() }
    }

    /// Nothing to look back on: the part does not come, and nobody is told so.
    func testNothingToLookBackOnLeavesThePartOut() {
        var s = open(.five)
        XCTAssertEqual(s.now.part, .song); XCTAssertFalse(s.now.intro.contains("stayed"))
        s.stop()
        XCTAssertTrue(s.saved.ended.contains(.stayed))
    }

    func testASongFromChordsIsLedLikeAnyOther() {
        let t = WholeTrial(.chords, songs: songs, days: 6, plans: Self.plans)
        XCTAssertEqual(t.faults, [])
        XCTAssertEqual(t.days[0].goal, t.songs.last?.id)
        XCTAssertEqual(t.songs.last?.origin == .bundled, false)
        XCTAssertGreaterThan(t.days[0].ticks.count, 0)
    }

    /// Every song's lessons done: reviews that are due, a warm-up, the minute, and songs one knows for the rest.
    func testEverySongFinished() {
        let t = WholeTrial(.finished, songs: songs, days: 6, plans: Self.plans)
        XCTAssertEqual(t.faults, [])
        for d in t.days {
            XCTAssertNil(d.goal)
            XCTAssertFalse(d.entries.contains { $0.moment.part == .song })
            XCTAssertTrue(d.entries.contains { $0.moment.part == .known })
        }
        XCTAssertGreaterThan(t.days.filter { $0.entries.contains { if case .review = $0.moment.now { return true }; return false } }.count, 0)
    }

    /// Lesson days that bring nothing new: the song rests, and asking for it brings it back.
    func testASongThatBringsNothingRests() throws {
        let id = "ode-to-joy"
        var saved = WholeLessonProgress(), goals: [String?] = []
        for day in 1...5 {
            var s = open(.five, song: day == 1 ? id : nil, progress: { var p = AppProgress(); p.songs[id] = SongProgress(songId: id); p.songs[id]!.lastPracticed = Self.day1; p.songs[id]!.completedSteps = [try! song(id).steps[1].id]; return p }(), saved: saved, day: day)
            goals.append(s.goal?.id)
            if day < 5 {
                XCTAssertEqual(s.goal?.id, id)
                // Played, and nothing came of it.
                while s.now.part != .song { s.skipPart() }
                s.went(seconds: 30); s.skipPart()
            }
            saved = s.saved
        }
        XCTAssertNotEqual(goals[4], id)
        XCTAssertEqual(open(song: id, saved: saved, day: 6).goal?.id, id)
        XCTAssertEqual(WholeLessonSession.days(from: "2027-02-27", to: "2027-03-01"), 2)
        XCTAssertEqual(WholeLessonSession.days(from: "2028-02-27", to: "2028-03-01"), 3)
        XCTAssertNil(WholeLessonSession.days(from: "yesterday", to: "2027-03-01"))
    }

    func testOneMoreLessonOnTheSameDay() {
        var s = open()
        while !s.isEnd { s.skipPart() }
        XCTAssertTrue(open(saved: s.saved).isEnd, "opened again it is still over")
        let more = open(saved: s.saved, another: true)
        XCTAssertEqual(more.now.part, .song); XCTAssertEqual(more.saved.seconds, 0)
    }

    // MARK: What is saved

    func testWhatIsSavedIsReadBackAndADamagedPartLosesOnlyItself() throws {
        let t = WholeTrial(.ordinary, songs: songs, days: 4, plans: Self.plans)
        let data = try JSONEncoder().encode(t.saved)
        XCTAssertEqual(try JSONDecoder().decode(WholeLessonProgress.self, from: data), t.saved)
        XCTAssertLessThan(data.count, 2000)
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(WholeLessonProgress()), as: UTF8.self), "{}")
        var raw = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in raw.keys {
            var broken = raw
            broken[key] = ["what": ["is", 7]]
            let read = try JSONDecoder().decode(WholeLessonProgress.self, from: JSONSerialization.data(withJSONObject: broken))
            let back = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(read)) as? [String: Any])
            for (k, v) in raw where k != key { XCTAssertEqual(back[k] as? NSObject, v as? NSObject, "\(key) broken, \(k) lost") }
        }
        // One damaged warm-up loses only itself; a part from a later app is left out.
        var rungs = try XCTUnwrap(raw["rungs"] as? [String: Any])
        let count = rungs.count
        rungs["opposite"] = "?"; raw["rungs"] = rungs; raw["ended"] = ["warmUp", "encore"]
        let read = try JSONDecoder().decode(WholeLessonProgress.self, from: JSONSerialization.data(withJSONObject: raw))
        XCTAssertEqual(read.rungs.count, count); XCTAssertEqual(read.ended, [.warmUp])
    }

    // MARK: Weeks of lessons

    private func weeks(_ all: [WholeLearner], days: Int) {
        for l in all {
            let t = WholeTrial(l, songs: songs, days: days, plans: Self.plans)
            XCTAssertEqual(t.days.count, days)
            for f in t.faults { XCTFail(f) }
        }
    }
    func testFourWeeksOfAnOrdinaryLearner() {
        let t = WholeTrial(.ordinary, songs: songs, days: 28, plans: Self.plans)
        for f in t.faults { XCTFail(f) }
        // New songs, warm-ups that grow, and the minute by turns.
        XCTAssertGreaterThan(Set(t.days.compactMap(\.goal)).count, 3)
        XCTAssertGreaterThan(WarmUpRung.all.filter { t.saved.isDone($0) }.count, 5)
        XCTAssertGreaterThan(t.sentences, 400)
    }
    /// The weeks above are all of one song. Two runs of the long count that broke a rule in another song: a lesson left
    /// with slips when its time was up, and bars left for tomorrow at a lesson's end.
    func testSongsWhoseLessonsStopInTheMiddle() {
        for (learner, id, seed) in [(WholeLearner.mixed, "pachelbel-canon-in-d", UInt64(62)), (.ordinary, "the-easy-winners", 81)] {
            XCTAssertTrue(songs.contains { $0.id == id }, id)
            XCTAssertEqual(WholeTrial(learner, songs: songs, song: id, days: 6, seed: seed, plans: Self.plans).faults, [], id)
        }
    }
    func testAWeekAndAHalfOfTheOthersWhoSlip() { weeks([.right, .weakLeft, .oneBar, .uneven, .late, .worse], days: 10) }
    func testAWeekAndAHalfOfOtherHabits() { weeks([.ten, .five, .mixed, .seldom, .skips, .leaves, .long, .reads], days: 10) }

    // MARK: The sentences

    /// The checker is no rubber stamp: a sentence changed after the fact is found.
    func testAnUntrueOrUnknownSentenceIsFound() throws {
        let t = WholeTrial(.ordinary, songs: songs, days: 6, plans: Self.plans)
        XCTAssertEqual(t.faults, [])
        let check = WholeLessonCheck(songs: songs, plans: Self.plans)
        XCTAssertEqual(check.faults(t.days).faults, [])
        func changed(_ from: String, _ to: String) {
            var days = t.days, found = false
            for d in days.indices where !found {
                for e in days[d].entries.indices where !found {
                    for part in [\WholeMoment.over, \.intro, \.line, \.why] where !found && days[d].entries[e].moment[keyPath: part].contains(from) {
                        days[d].entries[e].moment[keyPath: part] = days[d].entries[e].moment[keyPath: part].replacingOccurrences(of: from, with: to); found = true
                    }
                }
                if !found, let end = days[d].end, case .end(var card) = end.now, card.lines.contains(where: { $0.contains(from) }) {
                    card.lines = card.lines.map { $0.replacingOccurrences(of: from, with: to) }
                    days[d].end!.now = .end(card); found = true
                }
            }
            XCTAssertTrue(found, "nothing said “\(from)”")
            XCTAssertFalse(check.faults(days).faults.isEmpty, "“\(to)” went unnoticed")
        }
        changed("number 1 of 18", "number 2 of 18")
        changed("number 1 of 18", "number 1 of 12")
        changed("in C major", "in G major")
        changed("60 beats a minute", "90 beats a minute")
        changed("on another day", "today")
        changed("No slips.", "There were two slips.")
        changed("lesson 1:", "lesson 2:")
        changed("Now a minute of rhythm.", "Now a minute of reading.")
        changed("Four new bars", "Eight new bars")
        changed("The same four bars once more, slowly.", "The same four bars once more, slowly. No slips.")
        changed("Read twice through: that", "Read once through: that")
        changed("both hands, in time", "left hand, in time")
        changed("Nothing is marked.", "Every note is marked.")
        changed("went from memory", "went perfectly from memory")
        changed("did not stay without a slip", "stayed")
    }
}
