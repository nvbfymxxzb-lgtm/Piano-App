import XCTest
@testable import MusicModel
@testable import ScoreImport
@testable import PracticeEngine
@testable import Curriculum

/// Correction brief R5: malformed numbers in MusicXML return an import error instead of stopping the app.
final class R5ImportNumbersTests: XCTestCase {
    func doc(divisions: String = "1", beats: String = "4", beatType: String = "4", duration: String = "4", extraAttributes: String = "",
             noteExtra: String = "", direction: String = "", alter: String? = nil, octave: String = "4") -> Data {
        let alterXML = alter.map { "<alter>\($0)</alter>" } ?? ""
        return Data("""
        <score-partwise><part-list><score-part id="P1"><part-name>P</part-name></score-part></part-list><part id="P1">
        <measure number="1"><attributes><divisions>\(divisions)</divisions><time><beats>\(beats)</beats><beat-type>\(beatType)</beat-type></time>\(extraAttributes)</attributes>
        \(direction)<note><pitch><step>C</step>\(alterXML)<octave>\(octave)</octave></pitch><duration>\(duration)</duration><voice>1</voice><type>whole</type>\(noteExtra)</note>
        </measure></part></score-partwise>
        """.utf8)
    }

    /// Imports and returns either the score or the error text. A trap would stop the whole test run, which is the failure.
    func outcome(_ data: Data) -> String {
        do { let r = try ScoreImporter.importXML(data); return "ok \(r.score.notes.count)" }
        catch { return "error: \(error)" }
    }

    func testTheReviewersFileIsAnErrorNotACrash() {
        let xml = #"<score-partwise><part id="P1"><measure number="1"><attributes><divisions>2305843009213693952</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes><note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration></note></measure></part></score-partwise>"#
        let result = outcome(Data(xml.utf8))
        XCTAssertTrue(result.hasPrefix("error"), result)
        XCTAssertTrue(result.contains("divisions"), result)
    }

    func testOutOfRangeNumbersAreRejectedWithAnExplanation() {
        let hostile: [(String, Data)] = [
            ("zero divisions", doc(divisions: "0")),
            ("negative divisions", doc(divisions: "-4")),
            ("Int64 max divisions", doc(divisions: "9223372036854775807")),
            ("negative duration", doc(duration: "-4")),
            ("huge duration", doc(duration: "9223372036854775807")),
            ("Int64 min duration", doc(duration: "-9223372036854775808")),
            ("zero beat type", doc(beatType: "0")),
            ("odd beat type", doc(beatType: "7")),
            ("huge beats", doc(beats: "9223372036854775807")),
            ("huge backup", doc(noteExtra: "", direction: "<backup><duration>9223372036854775807</duration></backup>")),
        ]
        for (name, data) in hostile {
            let result = outcome(data)
            XCTAssertTrue(result.hasPrefix("error"), "\(name): \(result)")
        }
    }

    func testNonFiniteAndHugeTempoAndAlterAreIgnoredSafely() {
        for tempo in ["inf", "nan", "1e308", "-5", "0", "100000"] {
            let data = doc(direction: "<direction><sound tempo=\"\(tempo)\"/></direction>")
            let result = outcome(data)
            XCTAssertEqual(result, "ok 1", "tempo \(tempo)")
            if let score = try? ScoreImporter.importXML(data).score { XCTAssertTrue((10...600).contains(score.baseTempo), "tempo \(tempo) gave \(score.baseTempo)") }
        }
        for perMinute in ["inf", "1e308", "nan"] {
            let data = doc(direction: "<direction><direction-type><metronome><beat-unit>quarter</beat-unit><per-minute>\(perMinute)</per-minute></metronome></direction-type></direction>")
            XCTAssertEqual(outcome(data), "ok 1", "per-minute \(perMinute)")
        }
        for alter in ["1e300", "inf", "nan", "-9223372036854775808", "3"] {
            XCTAssertTrue(outcome(doc(alter: alter)).hasPrefix("error"), "alter \(alter)")
        }
        for octave in ["99", "-1", "9223372036854775807"] {
            XCTAssertTrue(outcome(doc(octave: octave)).hasPrefix("error"), "octave \(octave)")
        }
    }

    func testDivisionsThatKeepChangingCannotGrowFractionsWithoutBound() {
        // Each measure uses a different prime number of divisions: the common denominator would overflow.
        let primes = [9973, 9967, 9949, 9941, 9931, 9929, 9923, 9907, 9901, 9887]
        var measures = ""
        for (i, p) in primes.enumerated() {
            measures += "<measure number=\"\(i + 1)\"><attributes><divisions>\(p)</divisions>\(i == 0 ? "<time><beats>4</beats><beat-type>4</beat-type></time>" : "")</attributes><note><pitch><step>C</step><octave>4</octave></pitch><duration>\(p)</duration><voice>1</voice><type>quarter</type></note><note><pitch><step>D</step><octave>4</octave></pitch><duration>\(3 * p)</duration><voice>1</voice><type>half</type></note></measure>"
        }
        let data = Data("<score-partwise><part-list><score-part id=\"P1\"><part-name>P</part-name></score-part></part-list><part id=\"P1\">\(measures)</part></score-partwise>".utf8)
        let result = outcome(data)
        // Either a clean import whose timeline can be built, or an explanatory error: never a trap.
        if result.hasPrefix("ok"), let score = try? ScoreImporter.importXML(data).score {
            _ = score.timeline(passage: score.wholePassage)
        } else {
            XCTAssertTrue(result.contains("divisions"), result)
        }
    }

    func testOrdinaryFilesStillImport() {
        XCTAssertEqual(outcome(doc()), "ok 1")
        XCTAssertEqual(outcome(doc(divisions: "10080", duration: "40320")), "ok 1")
        XCTAssertEqual(outcome(doc(alter: "-1")), "ok 1")
        XCTAssertEqual(outcome(doc(beats: "6", beatType: "8", duration: "6")), "ok 1")
    }

    func testDamagedFractionsInSavedFilesDoNotLoad() {
        XCTAssertThrowsError(try JSONDecoder().decode(Rational.self, from: Data(#"{"n":1,"d":0}"#.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(Rational.self, from: Data(#"{"n":-9223372036854775808,"d":1}"#.utf8)))
        XCTAssertEqual(try JSONDecoder().decode(Rational.self, from: Data(#"{"n":2,"d":4}"#.utf8)), Rational(1, 2))
    }
}

/// Correction brief R4: an automatically chosen piano is pinned; a different device never silently continues an attempt.
final class R4MIDIPinningTests: XCTestCase {
    let pianoA = MIDIEndpointInfo(id: 1, name: "FRP-1", driver: "com.apple.AppleMIDIBluetoothDriver")
    let pianoB = MIDIEndpointInfo(id: 2, name: "Keyboard", driver: "com.apple.AppleMIDIUSBDriver")

    func testAutoSelectedInputReplacedInOneRefreshDisconnectsAndWaits() {
        var tracker = MIDIRouting.Tracker()
        let first = tracker.update(inputs: [pianoA], outputs: [], savedInput: nil, savedOutput: nil)
        XCTAssertEqual(first.choice.input, 1)
        XCTAssertEqual(first.changes, [.connected(1)])
        // A disappears and B appears in the same refresh: the attempt sees a disconnect, and B is not taken over.
        let swapped = tracker.update(inputs: [pianoB], outputs: [], savedInput: nil, savedOutput: nil)
        XCTAssertNil(swapped.choice.input)
        XCTAssertTrue(swapped.choice.needsChoice, "wait for A or an explicit choice")
        XCTAssertEqual(swapped.changes, [.disconnected(1)])
        // A comes back: reconnected to A.
        let back = tracker.update(inputs: [pianoA, pianoB], outputs: [], savedInput: nil, savedOutput: nil)
        XCTAssertEqual(back.choice.input, 1)
        XCTAssertEqual(back.changes, [.connected(1)])
    }

    func testAddingASecondInputDoesNotDropTheFirst() {
        var tracker = MIDIRouting.Tracker()
        _ = tracker.update(inputs: [pianoA], outputs: [], savedInput: nil, savedOutput: nil)
        let both = tracker.update(inputs: [pianoA, pianoB], outputs: [], savedInput: nil, savedOutput: nil)
        XCTAssertEqual(both.choice.input, 1)
        XCTAssertFalse(both.choice.needsChoice)
        XCTAssertEqual(both.changes, [])
    }

    func testManualSelectionIsABoundaryToo() {
        var tracker = MIDIRouting.Tracker()
        _ = tracker.update(inputs: [pianoA, pianoB], outputs: [], savedInput: 1, savedOutput: nil)
        // Choosing B while A is connected: the attempt on A ends before B is listened to.
        let switched = tracker.update(inputs: [pianoA, pianoB], outputs: [], savedInput: 2, savedOutput: nil)
        XCTAssertEqual(switched.choice.input, 2)
        XCTAssertEqual(switched.changes, [.disconnected(1), .connected(2)])
        // A saved choice that disappears is a disconnect; the other input does not take over.
        let gone = tracker.update(inputs: [pianoA], outputs: [], savedInput: 2, savedOutput: nil)
        XCTAssertNil(gone.choice.input)
        XCTAssertEqual(gone.changes, [.disconnected(2)])
    }

    func testForgettingThePinAllowsANewAutomaticChoice() {
        var tracker = MIDIRouting.Tracker()
        _ = tracker.update(inputs: [pianoA], outputs: [], savedInput: nil, savedOutput: nil)
        _ = tracker.update(inputs: [], outputs: [], savedInput: nil, savedOutput: nil)
        tracker.forgetAutomaticChoice()
        let fresh = tracker.update(inputs: [pianoB], outputs: [], savedInput: nil, savedOutput: nil)
        XCTAssertEqual(fresh.choice.input, 2)
        XCTAssertEqual(fresh.changes, [.connected(2)])
    }
}

/// Correction brief R2: saved lesson answers are not new evidence; each assessment counts once.
final class R2LessonCreditTests: XCTestCase {
    let lesson = ContentPack.loadBundled().lesson("p3.2")!
    let day0 = Date(timeIntervalSince1970: 1_800_000_000)
    let dayLength: TimeInterval = 86_400

    func answers(at date: Date) -> [Int: TaskResult] {
        Dictionary(uniqueKeysWithValues: LessonScoring.requiredTasks(lesson).map { ($0, TaskResult(score: 1, assisted: false, answeredAt: date)) })
    }
    var checks: Set<Int> { Set(LessonScoring.selfChecks(lesson)) }
    func skills(_ p: AppProgress) -> [String: SkillProgress] { p.skills.filter { lesson.skillIds.contains($0.key) } }

    func testReopeningAndFinishingWithoutNewAnswersChangesNothing() throws {
        var progress = AppProgress()
        XCTAssertTrue(progress.saveLesson(lesson, results: answers(at: day0), checklistsDone: checks, now: day0).credited)
        let afterFirst = skills(progress)
        XCTAssertFalse(afterFirst.isEmpty)
        // Due day: reopen (the saved answers come back) and finish again with nothing new.
        let restored = try XCTUnwrap(progress.lessons[lesson.id]).results
        let due = day0.addingTimeInterval(2 * dayLength)
        XCTAssertFalse(progress.saveLesson(lesson, results: restored, checklistsDone: checks, now: due).credited)
        XCTAssertEqual(skills(progress), afterFirst, "box, counters and next review unchanged")
    }

    func testAFreshReviewAdvancesOnceAndOnlyOnce() {
        var progress = AppProgress()
        progress.saveLesson(lesson, results: answers(at: day0), checklistsDone: checks, now: day0)
        let due = day0.addingTimeInterval(2 * dayLength)
        let fresh = answers(at: due)
        XCTAssertTrue(progress.saveLesson(lesson, results: fresh, checklistsDone: checks, now: due).credited)
        let afterReview = skills(progress)
        XCTAssertTrue(afterReview.values.allSatisfy { $0.box == 2 }, "\(afterReview.mapValues { $0.box })")
        // Saving the same review again, even later, cannot count twice.
        XCTAssertFalse(progress.saveLesson(lesson, results: fresh, checklistsDone: checks, now: due.addingTimeInterval(60)).credited)
        XCTAssertEqual(skills(progress), afterReview)
    }

    func testMixingOldAndNewAnswersIsNotAFreshAssessment() {
        var progress = AppProgress()
        progress.saveLesson(lesson, results: answers(at: day0), checklistsDone: checks, now: day0)
        let due = day0.addingTimeInterval(2 * dayLength)
        var mixed = answers(at: day0)
        if let first = mixed.keys.sorted().first { mixed[first] = TaskResult(score: 1, assisted: false, answeredAt: due) }
        XCTAssertFalse(progress.saveLesson(lesson, results: mixed, checklistsDone: checks, now: due).credited)
    }

    func testOlderSavedLessonsDoNotCountAgain() throws {
        // A lesson completed before answer times were kept: its answers have no time and it is already credited.
        let json = #"{"completed":true,"bestScore":1,"completedAt":"2026-11-01T10:00:00Z","taskResults":{"1":{"score":1,"assisted":false}}}"#
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        let old = try d.decode(LessonProgress.self, from: Data(json.utf8))
        XCTAssertNotNil(old.creditedThrough)
        var progress = AppProgress(); progress.lessons[lesson.id] = old
        let legacy = Dictionary(uniqueKeysWithValues: LessonScoring.requiredTasks(lesson).map { ($0, TaskResult(score: 1, assisted: false, answeredAt: nil)) })
        XCTAssertFalse(progress.saveLesson(lesson, results: legacy, checklistsDone: checks, now: day0).credited)
        XCTAssertTrue(skills(progress).isEmpty)
    }
}

/// Correction brief R1: credit goes only to the task actually played, judged from what was frozen at Start.
final class R1TaskIdentityTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func spec(_ song: SongEntry, _ step: LearningStep, hand: HandSelection? = nil, mode: PracticeMode? = nil, tempo: Int? = nil,
              first: Int? = nil, last: Int? = nil) -> AttemptSpec {
        AttemptSpec(songId: song.id, firstMeasure: first ?? step.firstMeasure, lastMeasure: last ?? step.lastMeasure,
                    hand: hand ?? step.hand, mode: mode ?? step.mode, tempoPercent: tempo ?? step.tempoPercent, helpLevel: "some")
    }

    func testAnEasierHandAndModeCannotCompleteTheWholePieceStep() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        let whole = try XCTUnwrap(song.steps.first { $0.kind == .wholeFull })
        XCTAssertEqual(whole.mode, .rhythm); XCTAssertEqual(whole.tempoPercent, 100)
        let assignment = TaskAssignment(songId: song.id, step: whole)
        XCTAssertTrue(assignment.isSatisfied(by: spec(song, whole)))
        XCTAssertFalse(assignment.isSatisfied(by: spec(song, whole, hand: .right, mode: .wait)), "right hand + Wait is free practice")
        XCTAssertFalse(assignment.isSatisfied(by: spec(song, whole, tempo: 60)), "slower than the step asks")
        XCTAssertTrue(assignment.isSatisfied(by: spec(song, whole, tempo: 110)), "faster still counts")
        XCTAssertFalse(assignment.isSatisfied(by: spec(song, whole, last: 1)), "a shorter passage is not the step")
    }

    func testALessonPhraseNeedsItsOwnPassageAndHand() throws {
        let block = try XCTUnwrap(pack.lesson("b1.2")?.blocks.first { $0.type == .phrase && $0.hand == .both })
        let m = try XCTUnwrap(block.measures)
        let assignment = TaskAssignment(songId: block.songId!, firstMeasure: m[0], lastMeasure: m[1], hand: .both, mode: .wait, minTempoPercent: 0)
        let asked = AttemptSpec(songId: block.songId!, firstMeasure: m[0], lastMeasure: m[1], hand: .both, mode: .wait, tempoPercent: 100, helpLevel: "some")
        XCTAssertTrue(assignment.isSatisfied(by: asked))
        var oneMeasure = asked; oneMeasure.lastMeasure = m[0]
        var oneHand = asked; oneHand.hand = .right
        XCTAssertFalse(assignment.isSatisfied(by: oneMeasure))
        XCTAssertFalse(assignment.isSatisfied(by: oneHand))
    }

    func testTheSpecIsFrozenAtStart() {
        var life = AttemptLifecycle()
        let started = AttemptSpec(songId: "s", firstMeasure: 0, lastMeasure: 7, hand: .both, mode: .rhythm, tempoPercent: 100, helpLevel: "little")
        let token = life.begin(started)
        // Whatever the controls show later, the attempt carries what was started.
        let done = life.scoringFinished(token, report: report(.pass), stillSounding: false, now: 0)
        guard case .complete(let completed) = done else { return XCTFail("\(done)") }
        XCTAssertEqual(completed.spec, started)
    }

    func report(_ result: AttemptResult) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 4, matchedCount: 4, missedCount: 0, extraCount: 0, wrongCount: 0,
                      onTimeCount: 4, excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }
}

/// Correction brief R6: the release tail is cancellable and completes an attempt at most once.
final class R6TailLifecycleTests: XCTestCase {
    let spec = AttemptSpec(songId: "s", firstMeasure: 0, lastMeasure: 3, hand: .both, mode: .wait, tempoPercent: 100, helpLevel: "some")
    func report(_ result: AttemptResult = .pass) -> AttemptReport {
        AttemptReport(mode: .wait, evaluations: [], scoredCount: 4, matchedCount: 4, missedCount: 0, extraCount: 0, wrongCount: 0,
                      onTimeCount: 4, excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    func testStopListenOrLeavingDuringTheTailSavesNothingLater() {
        for _ in ["Stop", "Listen", "leave"] {
            var life = AttemptLifecycle()
            let token = life.begin(spec)
            XCTAssertEqual(life.scoringFinished(token, report: report(), stillSounding: true, now: 10), .observe(until: 11.5))
            life.cancel()
            // The old timer fires after the deadline: nothing completes.
            XCTAssertNil(life.timerFired(token, now: 12))
            XCTAssertNil(life.tailEnded(token))
            XCTAssertEqual(life.state, .idle)
        }
    }

    func testANewAttemptIsNotCutShortByTheOldTimer() {
        var life = AttemptLifecycle()
        let first = life.begin(spec)
        _ = life.scoringFinished(first, report: report(), stillSounding: true, now: 10)
        let second = life.begin(spec)   // Start pressed again within the old tail
        XCTAssertNil(life.timerFired(first, now: 11.6), "the first attempt's timer cannot finish the second")
        XCTAssertEqual(life.scoringFinished(second, report: report(), stillSounding: true, now: 11.0), .observe(until: 12.5))
        XCTAssertNil(life.timerFired(second, now: 12.0), "not before its own deadline")
        XCTAssertNotNil(life.timerFired(second, now: 12.5))
    }

    func testEarlyReleaseOrTimeoutCompletesExactlyOnce() {
        var life = AttemptLifecycle()
        let token = life.begin(spec)
        _ = life.scoringFinished(token, report: report(), stillSounding: true, now: 0)
        XCTAssertNotNil(life.tailEnded(token), "keys up early")
        XCTAssertNil(life.timerFired(token, now: 2), "the timer afterwards does nothing")
        var other = AttemptLifecycle()
        let t2 = other.begin(spec)
        _ = other.scoringFinished(t2, report: report(), stillSounding: true, now: 0)
        XCTAssertNotNil(other.timerFired(t2, now: 1.5), "timeout")
        XCTAssertNil(other.tailEnded(t2), "a late release afterwards does nothing")
    }

    func testUngradedOrSilentRunsCompleteAtOnceAndStaleScoringIsIgnored() {
        var life = AttemptLifecycle()
        let token = life.begin(spec)
        guard case .complete = life.scoringFinished(token, report: report(.interrupted), stillSounding: true, now: 0) else { return XCTFail() }
        let t2 = life.begin(spec)
        life.cancel()
        XCTAssertEqual(life.scoringFinished(t2, report: report(), stillSounding: false, now: 0), .stale, "scoring after Stop is ignored")
    }
}

/// Correction brief R3: rhythm-only runs record disconnects and are reported as interrupted, never failed.
final class R3RhythmOnlyDisconnectTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func session() throws -> (RhythmOnlySession, PassageTimeline) {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        let t = song.score.timeline(passage: song.score.passage(measures: 0, 1), tempoPercent: 80)
        return (RhythmOnlySession(timeline: t, hand: .right, tolerances: Tolerances()), RhythmOnly.timeline(t, hand: .right))
    }

    func testDisconnectDuringCountInHalfwayOrAfterTheLastTapIsInterrupted() throws {
        let (fresh, taps) = try session()
        for when in ["count-in", "halfway", "after last onset"] {
            var s = fresh
            let cut: Int64
            switch when {
            case "count-in": cut = -400_000
            case "halfway": cut = taps.attacks[taps.attacks.count / 2].timeUs - 10_000
            default: cut = taps.attacks.last!.timeUs + 100_000
            }
            for a in taps.attacks where a.timeUs < cut { s.keyDown(pitch: 50, velocity: 64, timeUs: a.timeUs) }
            let r = s.disconnected(timeUs: cut)
            XCTAssertEqual(r.result, .interrupted, when)
            XCTAssertFalse(r.result.isGraded, when)
            // Later presses and a second finish do not change it.
            s.keyDown(pitch: 50, velocity: 64, timeUs: cut + 1)
            XCTAssertEqual(s.finish().result, .interrupted, when)
        }
    }

    func testANormalRunStillPasses() throws {
        var (s, taps) = try session()
        for a in taps.attacks { s.keyDown(pitch: 40, velocity: 64, timeUs: a.timeUs) }
        XCTAssertEqual(s.finish().result, .pass)
    }
}

func plainReport(_ result: AttemptResult, mode: PracticeMode = .rhythm, extra: Int = 0, onTime: Int = 10, assisted: Bool = false) -> AttemptReport {
    AttemptReport(mode: mode, evaluations: [], scoredCount: 10, matchedCount: 10, missedCount: 0, extraCount: extra, wrongCount: 0,
                  onTimeCount: onTime, excludedCount: 0, assisted: assisted, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
}

/// Correction brief R7: a plan item takes its result from the exact run launched for it.
final class R7PlanCheckOutcomeTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func checkItem() throws -> SessionPlan.Item {
        let goal = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        return try XCTUnwrap(SessionPlan.make(length: .ten, goal: goal, songs: pack.songs, progress: AppProgress()).items.first { $0.kind == .check })
    }

    func spec(for item: SessionPlan.Item) -> AttemptSpec {
        let s = item.step!
        return AttemptSpec(songId: item.songId!, firstMeasure: s.firstMeasure, lastMeasure: s.lastMeasure, hand: s.hand, mode: s.mode,
                           tempoPercent: s.tempoPercent, helpLevel: "little")
    }

    func testDisconnectedOrInconclusiveChecksAreNotGradedWhateverCameBefore() throws {
        let item = try checkItem()
        // Previous pass, previous fail or no history: the song-wide last run is never consulted.
        for _ in ["previous pass", "previous fail", "no history"] {
            XCTAssertEqual(item.outcome(of: plainReport(.interrupted), playing: spec(for: item)), .notGraded)
            XCTAssertEqual(item.outcome(of: plainReport(.inconclusive), playing: spec(for: item)), .notGraded)
        }
        XCTAssertEqual(item.outcome(of: plainReport(.pass), playing: spec(for: item)), .passed)
        XCTAssertEqual(item.outcome(of: plainReport(.fail), playing: spec(for: item)), .notYet)
    }

    func testAChangedPassageDoesNotCount() throws {
        let item = try checkItem()
        var changed = spec(for: item); changed.lastMeasure = changed.firstMeasure
        XCTAssertEqual(item.outcome(of: plainReport(.pass), playing: changed), .differentTask)
    }
}

/// Correction brief R8: retention needs the same or a faster speed and no visible help.
final class R8StrictRetentionTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    func ctx(tempo: Int, names: Bool = false) -> RunContext {
        RunContext(firstMeasure: 0, lastMeasure: 3, hand: .both, mode: .rhythm, tempoPercent: tempo, helpLevel: "little", noteNamesShown: names)
    }

    func testSlowerNextDayIsNotRetention() {
        var p = SongProgress(songId: "x")
        p.record(plainReport(.pass), context: ctx(tempo: 100), now: start)
        p.record(plainReport(.pass), context: ctx(tempo: 40), now: start.addingTimeInterval(86_400))
        XCTAssertEqual(p.recentRuns.last?.phase, .acquisition)
    }

    func testNoteNamesShownIsNotUnassistedRetention() {
        var p = SongProgress(songId: "x")
        p.record(plainReport(.pass), context: ctx(tempo: 100, names: true), now: start)
        p.record(plainReport(.pass), context: ctx(tempo: 100, names: true), now: start.addingTimeInterval(86_400))
        XCTAssertEqual(p.recentRuns.last?.phase, .acquisition)
    }

    func testSameOrFasterWithoutHelpOnALaterDayIsRetention() {
        for tempo in [100, 110] {
            var p = SongProgress(songId: "x")
            p.record(plainReport(.pass), context: ctx(tempo: 100), now: start)
            p.record(plainReport(.pass), context: ctx(tempo: tempo), now: start.addingTimeInterval(86_400))
            XCTAssertEqual(p.recentRuns.last?.phase, .retention, "\(tempo)%")
        }
    }
}

/// Correction brief R9: "clean" and "every tap in time" mean what they say.
final class R9HonestWordingTests: XCTestCase {
    func testTwoPassesWithAnExtraNoteAreNotTwoCleanRuns() throws {
        var coach = Coach()
        let s = try tiny("C4:q D4 E4 F4")
        let slip = plainReport(.pass, extra: 1)
        XCTAssertFalse(slip.isErrorFree)
        _ = coach.record(slip, score: s, firstMeasure: 0, lastMeasure: 0, hand: .both, tempoPercent: 80)
        let advice = coach.record(slip, score: s, firstMeasure: 0, lastMeasure: 0, hand: .both, tempoPercent: 80)
        XCTAssertFalse(advice.message.lowercased().contains("clean"), advice.message)
        XCTAssertNotEqual(advice.action, .speedUp)
        // Two passes with no mistakes do earn the speed-up.
        var clean = Coach()
        _ = clean.record(plainReport(.pass), score: s, firstMeasure: 0, lastMeasure: 0, hand: .both, tempoPercent: 80)
        XCTAssertEqual(clean.record(plainReport(.pass), score: s, firstMeasure: 0, lastMeasure: 0, hand: .both, tempoPercent: 80).action, .speedUp)
    }

    func testEightOfTenOnTimeIsNotEveryTapInTime() throws {
        let score = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5 | D5:h E5")
        let timeline = score.timeline(passage: score.wholePassage)
        var es = play(timeline, hand: .right)
        var shifted = 0
        for i in es.indices where es[i].type == .noteOn && shifted < 2 { es[i].timeUs += 150_000; shifted += 1 }
        let r = RhythmOnly.evaluate(timeline: timeline, hand: .right, events: renumber(es))
        XCTAssertEqual(r.result, .pass)
        XCTAssertTrue(r.isErrorFree, "pitch-error-free on purpose: timing is separate")
        XCTAssertNotEqual(RhythmOnly.headline(r), "Every tap in time.")
        XCTAssertEqual(RhythmOnly.headline(plainReport(.pass)), "Every tap in time.")
    }

    /// UX plan 7.4: the rhythm result as a card, its title the headline without the full stop and one line under it.
    func testRhythmResultCardText() {
        XCTAssertEqual(RhythmOnly.cardTitle(plainReport(.pass)), "Every tap in time")
        XCTAssertEqual(RhythmOnly.cardLine(plainReport(.pass)), "10 of 10 taps on time.")
        XCTAssertEqual(RhythmOnly.cardLine(plainReport(.pass, extra: 1, onTime: 9)), "9 of 10 taps on time, 1 missed or extra.")
        XCTAssertEqual(RhythmOnly.cardTitle(plainReport(.interrupted)), "Stopped: the piano disconnected")
        XCTAssertTrue(RhythmOnly.cardLine(plainReport(.interrupted)).contains("not graded"))
        XCTAssertEqual(RhythmOnly.cardLine(plainReport(.inconclusive)), "")
        XCTAssertEqual(RhythmOnly.cardTitle(plainReport(.fail)), "Not yet: try it again")
    }
}

/// Correction brief R10: a first plan starts at the first playable step, not the whole piece at full speed.
final class R10FirstPlanSliceTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func focus(_ song: SongEntry, _ progress: AppProgress = AppProgress()) -> LearningStep? {
        SessionPlan.make(length: .five, goal: song, songs: pack.songs, progress: progress).items.first { $0.kind == .focus }?.step
    }

    func testNewTwoHandSongStartsWithItsFirstPhrase() throws {
        for id in ["ode-to-joy", "amazing-grace", "when-the-saints"] {   // two hands; the last two start with a pickup
            let song = try XCTUnwrap(pack.songs.first { $0.id == id })
            let step = try XCTUnwrap(focus(song))
            XCTAssertNotEqual(step.kind, .wholeFull, id)
            XCTAssertEqual(step.id, song.steps.first { $0.kind != .listen }?.id, id)
            XCTAssertNotEqual(step.hand, .both, "\(id): first one hand")
        }
    }

    func testOneHandSongStartsWithItsFirstPlayableStep() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5 | C5 B4 A4 G4 | F4 E4 D4 C4")
        let song = SongEntry(id: "one-hand", origin: .bundled, level: 1, score: s)
        let step = try XCTUnwrap(focus(song))
        XCTAssertNotEqual(step.kind, .wholeFull)
        XCTAssertNotEqual(step.kind, .listen)
    }

    func testALearnedSongStillGetsTheWholePieceCheck() throws {
        let song = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        var p = SongProgress(songId: song.id)
        p.completedSteps = Set(song.steps.map { $0.id })
        var progress = AppProgress(); progress.songs[song.id] = p
        XCTAssertEqual(focus(song, progress)?.kind, .wholeFull)
    }
}

/// Correction brief R11: release-only means lift and stay up.
final class R11ReleaseOnlyTests: XCTestCase {
    func ped(_ t: Int64, _ v: Int) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .pedal, pedalValue: v, timeUs: t) }
    let mark: Int64 = 1_000_000

    func check(_ events: [PerformanceEvent], task: PedalTask = .releaseOnly, next: Int64? = nil, end: Int64? = 3_000_000) -> PedalReport {
        var changes = [PedalChange(timeUs: mark, measureIndex: 1, task: task)]
        if let next { changes.append(PedalChange(timeUs: next, measureIndex: 2, task: .unknown)) }
        return TechniqueMetrics.pedal(changes: changes, events: renumber(events), passageEndUs: end)
    }

    func testLiftAndRemainUpIsClean() {
        XCTAssertEqual(check([ped(0, 127), ped(1_000_000, 0), ped(3_000_000, 0)]).cleanChanges, 1)
    }

    func testImmediateRepressIsNotCleanForReleaseOnlyButIsForClearAndRepedal() {
        let events = [ped(0, 127), ped(1_000_000, 0), ped(1_010_000, 127), ped(3_000_000, 0)]
        let release = check(events)
        XCTAssertEqual(release.cleanChanges, 0)
        XCTAssertEqual(release.repedalInRelease, 1)
        XCTAssertEqual(release.details, ["repedal:1"])
        XCTAssertEqual(check(events, task: .clearAndRepedal).cleanChanges, 1)
    }

    func testRepressAtTheNextPedalMarkIsAllowed() {
        let r = check([ped(0, 127), ped(1_000_000, 0), ped(2_000_000, 127), ped(3_000_000, 0)], next: 2_000_000)
        XCTAssertEqual(r.cleanChanges, 1)
    }

    func testAShortRecordingIsUnknown() {
        XCTAssertEqual(check([ped(0, 127), ped(1_000_000, 0)]).checkedChanges, 0)
        XCTAssertEqual(check([ped(0, 127), ped(1_000_000, 0)], end: nil).checkedChanges, 0)
    }
}

/// Correction brief R12: a note ends at the earliest terminating event.
final class R12EarliestEndTests: XCTestCase {
    /// Four quarter notes at 120 bpm (0.5 s each); a run graded in time.
    func measure(_ build: (ExpectedAttack) -> [PerformanceEvent], extra: [PerformanceEvent] = []) throws -> TechniqueReport {
        let s = try tiny("C4:q D4 E4 F4")
        let t = s.timeline(passage: s.wholePassage)
        let es = renumber(t.attacks(for: .right).flatMap(build) + extra)
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: es)
        return TechniqueMetrics.measure(timeline: t, report: r, events: es)
    }
    func on(_ a: ExpectedAttack, channel: Int? = nil) -> PerformanceEvent {
        PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 70, channel: channel, timeUs: a.timeUs)
    }
    func off(_ a: ExpectedAttack, after: Int64, channel: Int? = nil) -> PerformanceEvent {
        PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, velocity: 0, channel: channel, timeUs: a.timeUs + after)
    }
    func reset(_ t: Int64, channel: Int? = nil) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .allNotesOff, channel: channel, timeUs: t) }

    func testAnEarlierResetWinsOverALaterKeyUp() throws {
        // Pedal up; note-on at 0, all-notes-off at 50 ms, key-up at 450 ms: each sounded 50 ms, so none was held.
        let m = try measure { a in [self.on(a), self.reset(a.timeUs + 50_000), self.off(a, after: 450_000)] }
        XCTAssertEqual(m.heldFullShare, 0)
    }

    func testResetWithNoLaterKeyUp() throws {
        XCTAssertEqual(try measure { a in [self.on(a), self.reset(a.timeUs + 50_000)] }.heldFullShare, 0)
    }

    func testResetWhilePedalHeldSustainsUntilThePedalLifts() throws {
        let pedal = [PerformanceEvent(seq: 0, type: .pedal, pedalValue: 127, timeUs: -100_000), PerformanceEvent(seq: 0, type: .pedal, pedalValue: 0, timeUs: 2_500_000)]
        let m = try measure({ a in [self.on(a), self.reset(a.timeUs + 50_000)] }, extra: pedal)
        XCTAssertEqual(m.heldFullShare, 1, "all-notes-off honours the sustain pedal")
    }

    func testADisconnectEndsWhatWasObserved() throws {
        // Keys never released; the piano drops out 100 ms after the last note. The first three were observed long
        // enough to count as held; the last one's length is unknown and is left out, not counted as held.
        let late = try measure({ a in [self.on(a)] }, extra: [PerformanceEvent(seq: 0, type: .disconnect, timeUs: 1_600_000)])
        XCTAssertEqual(late.heldFullShare, 1)
        // Dropping out 200 ms in: nothing was observed long enough to judge, so no figure at all.
        let early = try measure({ a in [self.on(a)] }, extra: [PerformanceEvent(seq: 0, type: .disconnect, timeUs: 200_000)])
        XCTAssertNil(early.heldFullShare)
    }

    func testResetsOnAnotherChannelDoNotEndTheNote() throws {
        let m = try measure { a in [self.on(a, channel: 0), self.reset(a.timeUs + 50_000, channel: 5), self.off(a, after: 450_000, channel: 0)] }
        XCTAssertEqual(m.heldFullShare, 1)
        let same = try measure { a in [self.on(a, channel: 0), self.reset(a.timeUs + 50_000, channel: 0), self.off(a, after: 450_000, channel: 0)] }
        XCTAssertEqual(same.heldFullShare, 0)
    }
}

/// Wishlist item 0: the hand-position guide (Light). Advice from the score's fingering only.
final class HandGuideTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    func attacks(_ source: String) throws -> [ExpectedAttack] {
        let s = try tiny(source)
        return s.timeline(passage: s.wholePassage).attacks(for: .right)
    }

    func testAStepwiseScaleWithItsFingeringNeedsNoMove() throws {
        // C major, one octave up and back: the hand stays in position while the thumb passes under once.
        let a = try attacks("C4:q/1 D4/2 E4/3 F4/1 | G4/2 A4/3 B4/4 C5/5")
        XCTAssertEqual(HandGuide.shiftIds(a), [], "the thumb passing under after the third finger is one hand position")
    }

    func testAJumpToAnotherPositionIsAShift() throws {
        // Finger 1 on C4, then finger 1 on G4: the thumb has moved a fifth, so the hand must move.
        let a = try attacks("C4:q/1 G4/1 r:h")
        let shifts = HandGuide.shiftIds(a)
        XCTAssertEqual(shifts, [a[1].id])
    }

    func testNoFingeringMeansNoCues() throws {
        let a = try attacks("C4:q D4 G4 C5")
        XCTAssertEqual(HandGuide.shiftIds(a), [])
    }

    func testChordNotesAreNotCuedSeparately() throws {
        let s = try tiny("C4:q/1 D4/2 r:h", "[C3 G3]:h [C3 G3]:h")
        let left = s.timeline(passage: s.wholePassage).attacks(for: .left)
        XCTAssertEqual(HandGuide.shiftIds(left), [], "chords have no fingering in the notation")
    }

    func testEveryBundledSongLoadsAndHasSuggestedFingers() {
        XCTAssertTrue(pack.problems.isEmpty, "\(pack.problems)")
        for song in pack.songs where song.origin == .bundled {
            let timeline = song.score.timeline(passage: song.score.wholePassage)
            let singles = timeline.attacks.filter { $0.finger != nil }
            XCTAssertTrue(singles.allSatisfy { (1...5).contains($0.finger!) }, song.id)
            XCTAssertFalse(singles.isEmpty, "\(song.id) has no suggested fingers")
        }
    }

    func testTheSettingDefaultsToLightAndOldFilesKeepIt() throws {
        XCTAssertEqual(AppSettings().handGuide, .light)
        let old = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"strictChords":true}"#.utf8))
        XCTAssertEqual(old.handGuide, .light)
        let off = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"handGuide":"off"}"#.utf8))
        XCTAssertEqual(off.handGuide, .off)
        let full = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"handGuide":"full"}"#.utf8))
        XCTAssertEqual(full.handGuide, .full)
        XCTAssertEqual(full.handGuide.title, "Full")
        let unknown = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"handGuide":"nope"}"#.utf8))
        XCTAssertEqual(unknown.handGuide, .light, "an unknown value falls back rather than failing")
        XCTAssertEqual(AppSettings().musicSize, .stand)
        XCTAssertEqual(old.musicSize, .stand, "a saved file from before music size keeps the stand size")
        let closer = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"musicSize":"smaller"}"#.utf8))
        XCTAssertEqual(closer.musicSize, .smaller)
        XCTAssertEqual(closer.musicSize.zoom, 1.05)
        let badSize = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"musicSize":"huge"}"#.utf8))
        XCTAssertEqual(badSize.musicSize, .stand)
    }

    func testFiveKeySpanFollowsTheFingering() throws {
        // Right hand: finger 1 on C, then the thumb passes under onto F. The span moves; the move is not announced.
        let right = try attacks("C4:q/1 D4/2 E4/3 F4/1 | r:w")
        XCTAssertEqual(HandGuide.shiftIds(right), [])
        let opening = HandGuide.spans(in: right, atUs: right[0].timeUs)
        XCTAssertEqual(opening, [HandSpan(hand: .right, lowMidi: 60, highMidi: 67)])
        let afterThumb = HandGuide.spans(in: right, atUs: right[3].timeUs)
        XCTAssertEqual(afterThumb, [HandSpan(hand: .right, lowMidi: 65, highMidi: 72)])
        // Before any note, the outline already shows where the hand will start.
        XCTAssertEqual(HandGuide.spans(in: right, atUs: -1), opening)

        // A jump of the same finger is a shift, and the outline moves with it.
        let jump = try attacks("C4:q/1 G4/1 r:h")
        XCTAssertEqual(HandGuide.shiftIds(jump), [jump[1].id])
        XCTAssertEqual(HandGuide.spans(in: jump, atUs: jump[1].timeUs).first?.lowMidi, 67)
    }

    func testLeftHandSpanUsesTheThumbAsTheTopKey() throws {
        // C major, left hand, one octave up. The thumb passes onto A; that is not announced as a move.
        let s = try tiny("r:w | r:w", "C3:q/5 D3/4 E3/3 F3/2 | G3/1 A3/3 B3/2 C4/1")
        let left = s.timeline(passage: s.wholePassage).attacks(for: .left)
        XCTAssertEqual(HandGuide.shiftIds(left), [])
        XCTAssertEqual(HandGuide.spans(in: left, atUs: left[0].timeUs), [HandSpan(hand: .left, lowMidi: 48, highMidi: 55)])
        XCTAssertEqual(HandGuide.spans(in: left, atUs: left[5].timeUs), [HandSpan(hand: .left, lowMidi: 53, highMidi: 60)])

        // Finger 5 moving from C to G is a real change of position.
        let moved = try tiny("r:w", "C3:h/5 G3:h/5")
        let jump = moved.timeline(passage: moved.wholePassage).attacks(for: .left)
        XCTAssertEqual(HandGuide.shiftIds(jump), [jump[1].id])
        XCTAssertEqual(HandGuide.spans(in: jump, atUs: jump[1].timeUs), [HandSpan(hand: .left, lowMidi: 55, highMidi: 62)])
    }

    func testABrokenChordIsNotAnnouncedAsAMove() throws {
        // G C E with fingers 1 3 5 is one hand. The white-key count is one key off a perfect grid, and that is a reach, not a move.
        let s = try tiny("G4:q/1 C5/3 E5/5 G4/1 | C5/3 E5/5 r:h")
        let a = s.timeline(passage: s.wholePassage).attacks(for: .right)
        XCTAssertEqual(HandGuide.shiftIds(a), [])
        XCTAssertEqual(HandGuide.spans(in: a, atUs: a[2].timeUs), [HandGuide.span(midi: a[2].midi, finger: 5, hand: .right)])
    }

    func testAShiftIsAnnouncedOnTheNoteBeforeIt() throws {
        // C D E F stay in one place. C5 with the thumb is a new place, not a thumb-under (that would be a step).
        // The cue belongs on F, before C5, and it is still there when C5 itself is the note to play.
        let s = try tiny("C4:q/1 D4/2 E4/3 F4/4 | C5:q/1 r:h r:q")
        let a = s.timeline(passage: s.wholePassage).attacks(for: .right)
        let shifts = HandGuide.shiftIds(a)
        XCTAssertEqual(shifts, [a[4].id])
        XCTAssertNil(HandGuide.announcedShift(among: [a[1]], in: a, shifts: shifts), "D is not the note before the shift")
        XCTAssertEqual(HandGuide.announcedShift(among: [a[3]], in: a, shifts: shifts)?.id, a[4].id, "F warns that the high C needs a move")
        XCTAssertEqual(HandGuide.announcedShift(among: [a[4]], in: a, shifts: shifts)?.midi, a[4].midi)
        // A rest between the notes: the cue is already showing on C, so the hand can move during the rest.
        let opening = try tiny("C4:q/1 r:h r:q | G4:q/1 r:h r:q")
        let open = opening.timeline(passage: opening.wholePassage).attacks(for: .right)
        XCTAssertEqual(HandGuide.shiftIds(open), [open[1].id])
        XCTAssertEqual(HandGuide.announcedShift(among: [open[0]], in: open, shifts: HandGuide.shiftIds(open))?.id, open[1].id)
    }

    func testAChordDoesNotSetAHandSpan() throws {
        let s = try tiny("C4:q/1 D4/2 r:h", "[C3 E3 G3]:w")
        let both = s.timeline(passage: s.wholePassage).attacks
        XCTAssertEqual(HandGuide.spans(in: both, atUs: 0).map(\.hand), [.right])
    }
}

/// Songs converted from a published public-domain score (tools/midi_to_musicxml.py). The reference values are computed
/// from the published MIDI file itself, independently of the converter's own check.
final class ConvertedScoreSongsTests: XCTestCase {
    let pack = ContentPack.loadBundled()

    /// (notes, sum of MIDI pitches, sum of start times in 96ths of a whole note), from the Mutopia MIDI files.
    /// Grace notes (notes shorter than 40 ticks in the MIDI file) are not part of the reference: the converter leaves them out.
    let reference: [String: (count: Int, pitchSum: Int, startSum: Int, measures: Int)] = [
        "the-entertainer": (2621, 170_134, 9_198_540, 152),
        "clair-de-lune": (1468, 97_228, 5_520_122, 72),
        "rondo-alla-turca": (1442, 99_272, 4_324_836, 128),
        "traumerei": (339, 20_981, 404_669, 25),
        "march-of-the-wooden-soldiers": (318, 21_751, 357_738, 48),
        "old-french-song": (188, 12_156, 144_474, 33),
        "morning-prayer": (246, 14_510, 208_464, 24),
        // Without the two grace notes the converter is told about (grace_ticks in tools/build_songs.py).
        "gluckes-genug": (400, 24_045, 234_066, 25),
        // Without the first endings, Mutopia measures 10 and 27 (skip in tools/build_songs.py).
        "burgmuller-arabesque": (271, 17_874, 204_132, 31),
        // Without the one grace note before measure 8 (grace_ticks).
        "minuet-in-g-complete": (203, 13_377, 232_992, 32),
        // With measures 1-8 written out again at the end as a da capo (da_capo in tools/build_songs.py).
        "musette-in-d": (241, 14_810, 159_654, 28),
    ]

    func testTheAppPlaysTheSameNotesAsThePublishedMIDI() throws {
        for (id, want) in reference {
            let song = try XCTUnwrap(pack.songs.first { $0.id == id }, id)
            XCTAssertEqual(song.score.measures.count, want.measures, id)
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            XCTAssertEqual(attacks.count, want.count, "\(id): notes the learner has to play")
            XCTAssertEqual(attacks.reduce(0) { $0 + $1.midi }, want.pitchSum, "\(id): pitches")
            let starts = attacks.reduce(0) { $0 + Int(($1.position * Rational(96)).rounded) }
            XCTAssertEqual(starts, want.startSum, "\(id): when each note starts")
            // Only a chord wider than a tenth is left ungraded, and only a few measures at most.
            XCTAssertLessThanOrEqual(song.score.unscoredMeasures.count, 2, "\(id): measures not graded \(song.score.unscoredMeasures.sorted())")
        }
    }

    func testTheSongsKeepTheirRecordAndDisplayTheFile() throws {
        for id in reference.keys {
            let song = try XCTUnwrap(pack.songs.first { $0.id == id }, id)
            XCTAssertEqual(song.origin, .bundled)
            XCTAssertTrue(song.displayXML.contains("<work-title>"), "the notation shown is the converted file")
            XCTAssertEqual(song.displayXMLWithChords, song.displayXML, "a converted file is never rewritten for chord names")
            XCTAssertEqual(song.reviewState, .draft)
        }
    }

    func testConvertedPiecesCarryUncheckedDraftFingerings() throws {
        for id in reference.keys {
            let song = try XCTUnwrap(pack.songs.first { $0.id == id }, id)
            XCTAssertTrue(song.displayXML.contains("<fingering>"), "\(id): the file shows finger numbers")
            let draft = song.provenance?.arrangementChanges.contains { $0.contains("unchecked draft") } ?? false
            XCTAssertTrue(draft, "\(id): the record says the fingering is an unchecked draft")
            let attacks = song.score.timeline(passage: song.score.wholePassage).attacks
            let fingered = attacks.filter { $0.finger != nil }
            XCTAssertTrue(fingered.allSatisfy { (1...5).contains($0.finger!) }, id)
            XCTAssertTrue(fingered.contains { $0.hand == .right }, "\(id): right hand")
            XCTAssertTrue(fingered.contains { $0.hand == .left }, "\(id): left hand")
            XCTAssertGreaterThan(fingered.count, attacks.count / 5, "\(id): too few draft fingers for the single notes")
            // A written chord is left without a finger, as in the hand-written songs. One note struck while a tie holds the
            // others is a note of the line, not a chord, and has one.
            var chord: [String] = []
            func check() {
                let struck = chord.filter { !$0.contains("<tie type=\"stop\"") }
                if struck.count > 1 { XCTAssertFalse(struck.contains { $0.contains("<fingering>") }, "\(id): a chord note was given a finger") }
                XCTAssertFalse(chord.contains { $0.contains("<tie type=\"stop\"") && $0.contains("<fingering>") }, "\(id): a finger on a key that is only held")
            }
            for note in song.displayXML.components(separatedBy: "<note>").dropFirst() {
                if !note.contains("<chord/>") { check(); chord = [] }
                chord.append(note)
            }
            check()
        }
    }

    func testASongWithNeitherNotationNorFileIsAContentProblem() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("pack-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("songs"), withIntermediateDirectories: true)
        let json = #"{"id":"x","level":1,"about":"","skillIds":[],"reviewState":"draft","rights":""}"#
        try json.write(to: root.appendingPathComponent("songs/x.json"), atomically: true, encoding: .utf8)
        let loaded = ContentPack.load(from: root)
        XCTAssertTrue(loaded.songs.isEmpty)
        XCTAssertTrue(loaded.problems.contains { $0.message.contains("neither notation nor a score file") }, "\(loaded.problems)")
    }
}

/// A chord no hand can play at once is shown but not graded, instead of making the measure impossible.
final class WideChordTests: XCTestCase {
    /// One part with two staves. `right` and `left` are (step, octave) pairs sounding together in measure 1.
    func import_(right: [(String, Int)], left: [(String, Int)]) throws -> Score {
        func note(_ p: (String, Int), staff: Int, chord: Bool) -> String {
            "<note>\(chord ? "<chord/>" : "")<pitch><step>\(p.0)</step><octave>\(p.1)</octave></pitch><duration>4</duration><voice>\(staff == 1 ? 1 : 5)</voice><type>whole</type><staff>\(staff)</staff></note>"
        }
        let top = right.enumerated().map { note($1, staff: 1, chord: $0 > 0) }.joined()
        let bottom = left.enumerated().map { note($1, staff: 2, chord: $0 > 0) }.joined()
        let xml = """
        <score-partwise><part-list><score-part id="P1"><part-name>P</part-name></score-part></part-list><part id="P1">
        <measure number="1"><attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time><staves>2</staves></attributes>
        \(top)<backup><duration>4</duration></backup>\(bottom)</measure></part></score-partwise>
        """
        return try ScoreImporter.importXML(Data(xml.utf8)).score
    }

    func testAChordWiderThanATenthIsNotGraded() throws {
        // C3 to F4 is 17 semitones in one hand: wider than a tenth.
        let wide = try import_(right: [("C", 5)], left: [("C", 3), ("F", 4)])
        XCTAssertEqual(wide.unscoredMeasures, [0])
        XCTAssertTrue(wide.warnings.contains { $0.code == "wideChord" })
    }

    func testATenthIsStillGraded() throws {
        // C3 to E4 is 16 semitones: a tenth, within reach of a large hand.
        let tenth = try import_(right: [("C", 5)], left: [("C", 3), ("E", 4)])
        XCTAssertTrue(tenth.unscoredMeasures.isEmpty)
        XCTAssertFalse(tenth.warnings.contains { $0.code == "wideChord" })
    }

    func testNotesInDifferentHandsMayBeFarApart() throws {
        let hands = try import_(right: [("C", 6)], left: [("C", 2)])
        XCTAssertTrue(hands.unscoredMeasures.isEmpty)
    }
}
