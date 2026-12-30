import XCTest
import Foundation
@testable import MusicModel
@testable import PracticeEngine
@testable import Curriculum

/// Tests for the roadmap's Stage A: every promise the app makes is kept by the code.
final class StageATests: XCTestCase {

    // A1: a disconnect pauses a wait-mode attempt and a reconnect continues it.
    func testDisconnectThenReconnectResumesWaitMode() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4:w")
        var w = WaitModeSession(timeline: s.timeline(passage: s.wholePassage), hand: .right)
        XCTAssertEqual(w.handle(.noteOn(60, at: 0, seq: 1)), .correct(midi: 60, groupComplete: true))
        XCTAssertEqual(w.handle(.noteOn(62, at: 100, seq: 2)), .correct(midi: 62, groupComplete: true))
        XCTAssertEqual(w.handle(PerformanceEvent(seq: 3, type: .disconnect, timeUs: 200)), .paused)
        XCTAssertEqual(w.handle(.noteOn(99, at: 250, seq: 4)), .paused, "nothing counts while disconnected")
        XCTAssertEqual(w.report().result, .interrupted)
        _ = w.handle(PerformanceEvent(seq: 5, type: .reconnect, timeUs: 300))
        XCTAssertEqual(w.index, 2, "carries on where it stopped")
        for (i, p) in [64, 65, 67].enumerated() { _ = w.handle(.noteOn(p, at: Int64(400 + i), seq: Int64(6 + i))) }
        XCTAssertTrue(w.isFinished)
        let r = w.report()
        XCTAssertEqual(r.result, .pass)
        XCTAssertEqual(r.missedCount, 0); XCTAssertEqual(r.wrongCount, 0); XCTAssertEqual(r.excludedCount, 0)
    }

    func testReconnectReplaysTheSameFromATrace() throws {
        let s = try tiny("C4:q D4 E4 F4")
        let t = s.timeline(passage: s.wholePassage)
        let events: [PerformanceEvent] = [
            .noteOn(60, at: 0, seq: 1), PerformanceEvent(seq: 2, type: .disconnect, timeUs: 10),
            PerformanceEvent(seq: 3, type: .reconnect, timeUs: 20), .noteOn(62, at: 30, seq: 4), .noteOn(64, at: 40, seq: 5), .noteOn(65, at: 50, seq: 6),
        ]
        let trace = PerformanceTrace(header: TraceHeader(songId: "t", passage: t.passage, hand: .right, mode: .wait, tempoPercent: 100), events: events)
        var live = WaitModeSession(timeline: t, hand: .right)
        for e in events { _ = live.handle(e) }
        var replay = WaitModeSession(timeline: t, hand: .right)
        for e in try PerformanceTrace(jsonLines: try trace.jsonLines()).events { _ = replay.handle(e) }
        XCTAssertEqual(live.report(), replay.report())
        XCTAssertEqual(replay.report().result, .pass)
    }

    // A2: pedal changes are checked against the chords the learner actually played.
    func pedalSetup() throws -> (PassageTimeline, [PerformanceEvent], AttemptReport) {
        let s = try tiny("C4:w | D4:w | E4:w | C4:w", "C3:w | G2:w | A2:w | C3:w")
        let t = s.timeline(passage: s.wholePassage)
        let notes = play(t)
        return (t, notes, RhythmEvaluator.evaluate(timeline: t, hand: .both, events: notes))
    }

    func pedal(_ t: Int64, _ v: Int, _ seq: Int64) -> PerformanceEvent { PerformanceEvent(seq: seq, type: .pedal, pedalValue: v, timeUs: t) }

    func testCleanPedalChangesAreRecognised() throws {
        let (t, notes, report) = try pedalSetup()
        let changes = [1, 2, 3].map { ScorePosition(measureIndex: $0) }
        let found = TechniqueMetrics.pedalChanges(timeline: t, report: report, events: notes, changes: changes)
        XCTAssertEqual(found.map { $0.measureIndex }, [1, 2, 3])
        var events = notes + [pedal(50_000, 127, 1000)]
        var seq: Int64 = 1001
        for c in found { events.append(pedal(c.timeUs + 20_000, 0, seq)); events.append(pedal(c.timeUs + 150_000, 127, seq + 1)); seq += 2 }
        let result = TechniqueMetrics.pedal(changes: found, events: events)
        XCTAssertEqual(result.cleanChanges, 3); XCTAssertTrue(result.problemMeasures.isEmpty)
        XCTAssertTrue(TechniqueMetrics.usedPedal(events))
    }

    func testBlurredAndEarlyPedalChangesNameTheMeasure() throws {
        let (t, notes, report) = try pedalSetup()
        let found = TechniqueMetrics.pedalChanges(timeline: t, report: report, events: notes, changes: [1, 2, 3].map { ScorePosition(measureIndex: $0) })
        var events = notes + [pedal(50_000, 127, 1000)]
        // Measure 1 (index 1): clean. Index 2: held through (blur). Index 3: lifted and pressed again before the chord.
        events += [pedal(found[0].timeUs + 20_000, 0, 1001), pedal(found[0].timeUs + 150_000, 127, 1002)]
        events += [pedal(found[2].timeUs - 120_000, 0, 1003), pedal(found[2].timeUs - 60_000, 127, 1004)]
        let result = TechniqueMetrics.pedal(changes: found, events: events)
        XCTAssertEqual(result.cleanChanges, 1)
        XCTAssertEqual(result.problemMeasures, [2, 3])
        XCTAssertEqual(result.details, ["blur:2", "early:3"])
    }

    func testNoPedalUseMeansNoPedalFeedback() throws {
        let (_, notes, _) = try pedalSetup()
        XCTAssertFalse(TechniqueMetrics.usedPedal(notes))
    }

    func testOnlyThePedalPiecesCarryChordChanges() {
        let pack = ContentPack.loadBundled()
        XCTAssertTrue(pack.problems.isEmpty, "\(pack.problems)")
        let withChanges = Set(pack.songs.filter { !$0.chordChanges.isEmpty }.map { $0.id })
        XCTAssertEqual(withChanges, ["gymnopedie-1", "brahms-lullaby", "prelude-in-c", "pachelbel-canon-in-d", "gershwin-rhapsody-highlights-easier",
                                      "gershwin-rhapsody-highlights-fuller", "letters-on-the-stairs", "every-window-singing",
                                      "snow-on-the-observatory"])
        for song in pack.songs where !song.chordChanges.isEmpty {
            // Every change must land on a note the learner plays, or it could never be checked.
            let t = song.score.timeline(passage: song.score.wholePassage)
            let starts = Set(t.attacks.map { ScorePosition(measureIndex: $0.measureIndex, onset: $0.onsetInMeasure) })
            for c in song.chordChanges { XCTAssertTrue(starts.contains(c), "\(song.id) change at measure index \(c.measureIndex)") }
        }
    }

    // A3: clean runs and the error trend.
    func report(_ result: AttemptResult, errors: Int = 0) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 10, matchedCount: 10 - errors, missedCount: errors, extraCount: 0, wrongCount: 0,
                      onTimeCount: 10, excludedCount: 0, assisted: false, result: result, troubleMeasures: [], meanOnsetErrorUs: nil)
    }

    func testRunCountsAndTrend() {
        var p = SongProgress(songId: "x")
        XCTAssertNil(p.passRatio); XCTAssertNil(p.errorFreeRatio)
        let ctx = RunContext(firstMeasure: 0, lastMeasure: 3, hand: .both, mode: .rhythm, tempoPercent: 100, helpLevel: "some")
        for e in [6, 5, 5, 4, 3] { p.record(report(.fail, errors: e), context: ctx) }
        p.record(report(.inconclusive), context: ctx)
        for _ in 0..<5 { p.record(report(.pass), context: ctx) }
        XCTAssertEqual(p.attempts, 11)
        XCTAssertEqual(p.gradedRuns, 10, "an ungradable run is not graded")
        XCTAssertEqual(p.passRatio ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertEqual(p.errorFreeRatio ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertEqual(p.errorTrend(for: ctx)?.earlier ?? -1, 4.6, accuracy: 1e-9)
        XCTAssertEqual(p.errorTrend(for: ctx)?.recent ?? -1, 0, accuracy: 1e-9)
        for _ in 0..<60 { p.record(report(.pass), context: ctx) }
        XCTAssertEqual(p.recentRuns.count, SongProgress.historyLength)
    }

    // A4: next-day review for songs.
    func testSongReviewSchedule() {
        let cal = Calendar(identifier: .gregorian)
        let day0 = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 19))!
        var p = SongProgress(songId: "x")
        XCTAssertFalse(p.isReviewDue(now: day0))
        p.recordFullRun(passed: false, now: day0)
        XCTAssertEqual(p.reviewBox, 0, "a failed first run schedules nothing")
        p.recordFullRun(passed: true, now: day0)
        XCTAssertEqual(p.reviewBox, 1)
        XCTAssertEqual(p.nextReview, cal.startOfDay(for: day0).addingTimeInterval(86_400), "due from the start of tomorrow")
        p.recordFullRun(passed: true, now: day0.addingTimeInterval(3_600))
        XCTAssertEqual(p.reviewBox, 1, "playing again the same evening does not count as the review")
        let day1 = day0.addingTimeInterval(86_400)
        XCTAssertTrue(p.isReviewDue(now: day1))
        p.recordFullRun(passed: true, now: day1)
        XCTAssertEqual(p.reviewBox, 2)
        XCTAssertEqual(p.nextReview, cal.startOfDay(for: day1).addingTimeInterval(3 * 86_400))
        let day4 = day1.addingTimeInterval(3 * 86_400)
        p.recordFullRun(passed: false, now: day4)
        XCTAssertEqual(p.reviewBox, 1, "a failed review steps back")
        XCTAssertEqual(p.nextReview, cal.startOfDay(for: day4).addingTimeInterval(86_400))

        var all = AppProgress()
        all.songs["x"] = p
        var other = SongProgress(songId: "y"); other.recordFullRun(passed: true, now: day0)
        all.songs["y"] = other
        XCTAssertEqual(all.songsDueForReview(now: day4.addingTimeInterval(2 * 86_400)), ["y", "x"])
    }

    // A3/A6: progress saved by the first version of the app still loads, and backups round-trip.
    func testOldProgressFilesStillLoad() throws {
        let old = """
        {"schemaVersion":1,"songs":{"ode-to-joy":{"songId":"ode-to-joy","completedSteps":["listen"],"bestFullTempoPercent":0,"attempts":3}},
         "lessons":{},"skills":{},"settings":{"strictChords":false,"calibrationOffsetMs":12,"demoThroughPiano":true,"metronomeOn":true,
         "showNoteNames":false,"accompanyOtherHand":true,"keyTouchNote":""},"practiceSeconds":120,"techniqueHistory":[]}
        """
        let p = try ProgressStore.decodeBackup(Data(old.utf8))
        XCTAssertEqual(p.songs["ode-to-joy"]?.attempts, 3)
        XCTAssertEqual(p.songs["ode-to-joy"]?.gradedRuns, 0)
        XCTAssertEqual(p.settings.calibrationOffsetMs, 12)
        XCTAssertFalse(p.settings.strictChords)
    }

    func testBackupRoundTripAndRejection() throws {
        var p = AppProgress()
        var song = SongProgress(songId: "ode-to-joy")
        song.record(report(.pass), now: Date(timeIntervalSince1970: 1_800_000_000)); song.recordFullRun(passed: true, now: Date(timeIntervalSince1970: 1_800_000_000)); song.userRating = 4
        p.songs[song.songId] = song
        p.settings.calibrationOffsetMs = 35
        p.record(skills: ["m.triads"], success: true, now: Date(timeIntervalSince1970: 1_800_000_000))
        let data = try ProgressStore.encodeBackup(p)
        XCTAssertEqual(try ProgressStore.decodeBackup(data), p)
        XCTAssertThrowsError(try ProgressStore.decodeBackup(Data("{\"hello\": 1}".utf8))) { XCTAssertEqual($0 as? ProgressStore.ImportError, .notProgressFile) }
        XCTAssertThrowsError(try ProgressStore.decodeBackup(Data("not json".utf8))) { XCTAssertEqual($0 as? ProgressStore.ImportError, .notProgressFile) }
        var future = p; future.schemaVersion = 99
        XCTAssertThrowsError(try ProgressStore.decodeBackup(try ProgressStore.encodeBackup(future))) { XCTAssertEqual($0 as? ProgressStore.ImportError, .newerVersion(99)) }
    }

    // A7: the last ten recordings per song are kept, and the diagnostics file re-grades identically.
    func testTraceStoreKeepsTheLastTen() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("traces-\(UUID().uuidString)")
        let store = TraceStore(folder: folder)
        let s = try tiny("C4:q D4 E4 F4")
        let t = s.timeline(passage: s.wholePassage)
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        for i in 0..<12 {
            var events = play(t); events[0].timeUs += Int64(i * 1000)
            try store.save(PerformanceTrace(header: TraceHeader(songId: "a", passage: t.passage, hand: .right, mode: .rhythm, tempoPercent: 100), events: events),
                           songId: "a", at: base.addingTimeInterval(Double(i)))
        }
        try store.save(PerformanceTrace(header: TraceHeader(songId: "b", passage: t.passage, hand: .right, mode: .rhythm, tempoPercent: 100), events: play(t)), songId: "b", at: base)
        XCTAssertEqual(store.files(songId: "a").count, TraceStore.keepPerSong)
        XCTAssertEqual(store.files(songId: "b").count, 1)
        let oldest = try PerformanceTrace(jsonLines: String(contentsOf: store.files(songId: "a")[0], encoding: .utf8))
        XCTAssertEqual(oldest.events[0].timeUs, 2000, "the two oldest recordings were removed")

        var settings = AppSettings(); settings.calibrationOffsetMs = 40
        let bundle = DiagnosticsBundle.collect(from: store, createdAt: base, appVersion: "0.1 (1)", device: "iPad", system: "iPadOS",
                                               midiInputs: ["FRP-1"], midiOutputs: ["FRP-1"], settings: settings)
        XCTAssertEqual(bundle.recordings.count, 11)
        let back = try DiagnosticsBundle.decode(try bundle.encoded())
        XCTAssertEqual(back, bundle)
        for (a, b) in zip(bundle.recordings, back.recordings) {
            let ta = try PerformanceTrace(jsonLines: a.jsonLines), tb = try PerformanceTrace(jsonLines: b.jsonLines)
            XCTAssertEqual(RhythmEvaluator.evaluate(timeline: t, hand: .right, events: ta.events), RhythmEvaluator.evaluate(timeline: t, hand: .right, events: tb.events))
        }
    }
}

/// Research-based additions from Stage E: help level, one musical cue, today's focus.
final class StageETests: XCTestCase {
    func testHelpLevelControlsWhenHintsAppear() throws {
        let s = try tiny("C4:w")
        let t = s.timeline(passage: s.wholePassage)
        for (level, wrongBeforeHint) in [(HelpLevel.lots, 1), (.some, 3)] {
            var tol = Tolerances(); tol.hintAfterWrongNotes = level.hintAfterWrongNotes
            var w = WaitModeSession(timeline: t, hand: .right, tolerances: tol)
            for i in 0..<wrongBeforeHint { XCTAssertFalse(w.needsHint, "\(level)"); _ = w.handle(.noteOn(61, at: Int64(i), seq: Int64(i))) }
            XCTAssertTrue(w.needsHint, "\(level)")
        }
        var tol = Tolerances(); tol.hintAfterWrongNotes = HelpLevel.little.hintAfterWrongNotes
        var w = WaitModeSession(timeline: t, hand: .right, tolerances: tol)
        for i in 0..<50 { _ = w.handle(.noteOn(61, at: Int64(i), seq: Int64(i))) }
        XCTAssertFalse(w.needsHint, "little help never shows note names")
        XCTAssertFalse(w.report().assisted)
    }

    func testOldSettingsDefaultToSomeHelp() throws {
        let json = #"{"strictChords":true,"calibrationOffsetMs":0,"demoThroughPiano":true,"metronomeOn":true,"showNoteNames":false,"accompanyOtherHand":true,"keyTouchNote":""}"#
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).helpLevel, .some)
        let unknown = #"{"helpLevel":"maximum"}"#
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: Data(unknown.utf8)).helpLevel, .some, "an unknown value falls back rather than failing")
    }

    func testOneCueAtATime() {
        var t = TechniqueReport(outliers: [])
        let rightMelody = MusicalIntent(melody: .right)
        XCTAssertNil(TechniqueMetrics.cue(for: t))
        t.legatoShare = 0.4
        XCTAssertEqual(TechniqueMetrics.cue(for: t)?.kind, .joinNotes)
        t.handBalance = -10
        XCTAssertEqual(TechniqueMetrics.cue(for: t, intent: rightMelody, bothHands: true)?.kind, .melodyOnTop)
        XCTAssertEqual(TechniqueMetrics.cue(for: t, intent: rightMelody, bothHands: false)?.kind, .joinNotes)
        XCTAssertEqual(TechniqueMetrics.cue(for: t)?.kind, .joinNotes, "unknown melody hand: no melody advice (review T9)")
        t.handSyncMs = 60
        XCTAssertEqual(TechniqueMetrics.cue(for: t)?.kind, .handsTogether)
        t.timingSpreadMs = 70
        XCTAssertEqual(TechniqueMetrics.cue(for: t)?.kind, .evenPulse, "the most basic problem comes first")
        for kind in [TechniqueMetrics.cue(for: t)!] {
            for bodyWord in ["wrist", "finger", "arm", "shoulder", "relax"] { XCTAssertFalse(kind.message.lowercased().contains(bodyWord)) }
        }
    }

    func report(trouble: [Int], result: AttemptResult = .fail) -> AttemptReport {
        AttemptReport(mode: .rhythm, evaluations: [], scoredCount: 10, matchedCount: 8, missedCount: 2, extraCount: 0, wrongCount: 0,
                      onTimeCount: 8, excludedCount: 0, assisted: false, result: result, troubleMeasures: trouble, meanOnsetErrorUs: nil)
    }

    func testFocusFindsTheRecurringTroubleSpot() {
        var p = SongProgress(songId: "x")
        XCTAssertNil(p.focusWindow(measureCount: 16))
        p.record(report(trouble: [5]))
        XCTAssertNil(p.focusWindow(measureCount: 16), "one bad run is not a pattern")
        p.record(report(trouble: [6, 2]))
        p.record(report(trouble: [5, 6]))
        p.record(report(trouble: [], result: .pass))
        XCTAssertEqual(p.focusWindow(measureCount: 16), 5...6)
        // A new spot that keeps failing takes over.
        for _ in 0..<4 { p.record(report(trouble: [11, 12])) }
        XCTAssertEqual(p.focusWindow(measureCount: 16), 11...12)
        XCTAssertEqual(p.focusWindow(measureCount: 12), 10...11, "measures beyond the piece are ignored")
        p.record(report(trouble: [0], result: .inconclusive))
        XCTAssertEqual(p.troubleHistory.count, 8, "ungraded runs add nothing")
        for _ in 0..<20 { p.record(report(trouble: [])) }
        XCTAssertEqual(p.troubleHistory.count, SongProgress.troubleHistoryLength)
        XCTAssertNil(p.focusWindow(measureCount: 16), "old trouble ages out once the runs are clean")
    }
}

final class NoteLengthTests: XCTestCase {
    func run(_ release: (ExpectedAttack) -> Int64, pedal: [PerformanceEvent] = []) throws -> TechniqueReport {
        let s = try tiny("C4:h D4 | E4:h F4 | G4:w")
        let t = s.timeline(passage: s.wholePassage)
        var events: [PerformanceEvent] = []
        for a in t.attacks(for: .right) {
            events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: 70, timeUs: a.timeUs))
            events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, velocity: 0, timeUs: release(a)))
        }
        events = renumber(events + pedal)
        let r = RhythmEvaluator.evaluate(timeline: t, hand: .right, events: events)
        XCTAssertEqual(r.result, .pass)
        return TechniqueMetrics.measure(timeline: t, report: r, events: events)
    }

    func testFullLengthNotes() throws {
        let m = try run { $0.timeUs + $0.durationUs - 20_000 }
        XCTAssertEqual(m.heldFullShare ?? -1, 1, accuracy: 1e-9)
        XCTAssertTrue(m.shortNoteMeasures.isEmpty)
    }

    func testClippedNotesAreFound() throws {
        // Every half note let go after a quarter: only the whole note is held.
        let m = try run { $0.durationUs > 1_500_000 ? $0.timeUs + $0.durationUs - 20_000 : $0.timeUs + $0.durationUs / 2 }
        XCTAssertEqual(m.heldFullShare ?? -1, 0.2, accuracy: 1e-9)
        XCTAssertEqual(m.shortNoteMeasures, [0, 1])
        XCTAssertEqual(TechniqueMetrics.cue(for: m)?.message.contains("long notes"), true)
    }

    func testThePedalHoldsNotesTheFingersLetGo() throws {
        let pedal = [PerformanceEvent(seq: 0, type: .pedal, pedalValue: 127, timeUs: 0), PerformanceEvent(seq: 0, type: .pedal, pedalValue: 0, timeUs: 6_100_000)]
        let m = try run({ $0.timeUs + 100_000 }, pedal: pedal)
        XCTAssertEqual(m.heldFullShare ?? -1, 1, accuracy: 1e-9, "held by the pedal counts as held")
    }
}

final class MixTests: XCTestCase {
    func testMixOrderCoversEveryPhraseWithoutRepeats() {
        for seed in UInt64(0)..<200 {
            for count in 2...5 {
                let plan = MixPlan(segmentCount: count, rounds: 2, seed: seed)
                XCTAssertEqual(plan.order.count, count * 2)
                for i in 0..<count { XCTAssertEqual(plan.order.filter { $0 == i }.count, 2) }
                for (a, b) in zip(plan.order, plan.order.dropFirst()) { XCTAssertNotEqual(a, b, "seed \(seed), \(plan.order)") }
            }
        }
        XCTAssertEqual(MixPlan(segmentCount: 3, seed: 7), MixPlan(segmentCount: 3, seed: 7), "same seed, same order")
    }

    func testMixSucceedsOnlyWhenEveryPhraseIsClean() {
        var plan = MixPlan(segmentCount: 2, rounds: 2, seed: 1)
        let first = plan.current!
        while let c = plan.current { plan.record(passed: c != first || plan.passes[first] == nil) }
        XCTAssertTrue(plan.isFinished)
        XCTAssertFalse(plan.succeeded(segmentCount: 2), "3 of 4 clean is below 80%")
        var good = MixPlan(segmentCount: 2, rounds: 2, seed: 1)
        while good.current != nil { good.record(passed: true) }
        XCTAssertTrue(good.succeeded(segmentCount: 2))
    }

    func testLearningPathAddsAMixStep() throws {
        let s = try tiny(Array(repeating: "C4:w", count: 9).joined(separator: " | "), Array(repeating: "C3:w", count: 9).joined(separator: " | "))
        let steps = LearningPath.generate(score: s)
        let mix = try XCTUnwrap(steps.first { $0.kind == .mix })
        XCTAssertEqual(mix.segments, [0...3, 4...8])
        XCTAssertLessThan(steps.firstIndex { $0.kind == .mix }!, steps.firstIndex { $0.kind == .wholeSlow }!)
        let short = try tiny("C4:w | D4:w", "C3:w | D3:w")
        XCTAssertNil(LearningPath.generate(score: short).first { $0.kind == .mix }, "one phrase has nothing to mix")
    }
}

final class WaitModeEvennessTests: XCTestCase {
    func run(_ times: [Int64], disconnect: Bool = false) throws -> TechniqueReport {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let t = s.timeline(passage: s.wholePassage)
        var w = WaitModeSession(timeline: t, hand: .right)
        var events: [PerformanceEvent] = []
        for (i, a) in t.attacks(for: .right).enumerated() {
            if disconnect && i == 4 {
                events.append(PerformanceEvent(seq: Int64(events.count + 1), type: .disconnect, timeUs: times[i] - 10))
                events.append(PerformanceEvent(seq: Int64(events.count + 1), type: .reconnect, timeUs: times[i] - 5))
            }
            events.append(PerformanceEvent(seq: Int64(events.count + 1), type: .noteOn, pitch: a.midi, velocity: 70, timeUs: times[i]))
        }
        for e in events { _ = w.handle(e) }
        XCTAssertEqual(w.report().result, .pass)
        return TechniqueMetrics.measure(timeline: t, report: w.report(), events: events)
    }

    func testFluentWaitModeRunIsMeasured() throws {
        let m = try run((0..<8).map { Int64($0) * 400_000 + ($0 % 2 == 0 ? 15_000 : 0) })
        XCTAssertNotNil(m.timingSpreadMs)
    }

    func testAPauseToThinkIsNotCalledUneven() throws {
        var times = (0..<8).map { Int64($0) * 400_000 }
        for i in 5..<8 { times[i] += 3_000_000 }   // stopped for three seconds before the sixth note
        let m = try run(times)
        XCTAssertNil(m.timingSpreadMs)
        XCTAssertNil(TechniqueMetrics.cue(for: m).flatMap { $0.kind == .evenPulse ? $0 : nil })
    }

    func testADisconnectIsNotCalledUneven() throws {
        let m = try run((0..<8).map { Int64($0) * 400_000 }, disconnect: true)
        XCTAssertNil(m.timingSpreadMs)
    }
}
