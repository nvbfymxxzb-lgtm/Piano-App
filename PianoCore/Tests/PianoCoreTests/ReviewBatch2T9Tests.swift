import XCTest
@testable import MusicModel
@testable import ScoreImport
@testable import PracticeEngine
@testable import Curriculum

/// Review T9: musical advice only where the music's intent is known, measured against the right beat and tempo.
final class T9ConservativeMetricsTests: XCTestCase {
    // MARK: helpers

    func on(_ p: Int, _ t: Int64, v: Int = 70) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .noteOn, pitch: p, velocity: v, timeUs: t) }
    func off(_ p: Int, _ t: Int64) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .noteOff, pitch: p, velocity: 0, timeUs: t) }
    func ped(_ t: Int64, _ v: Int) -> PerformanceEvent { PerformanceEvent(seq: 0, type: .pedal, pedalValue: v, timeUs: t) }

    /// Plays every attack of a hand, releasing each at `fraction` of its length, with time stretched by `stretch`.
    func perform(_ t: PassageTimeline, hand: HandSelection = .right, fraction: Double = 0.98, stretch: Double = 1, velocity: (ExpectedAttack) -> Int = { _ in 70 }) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        for a in t.attacks(for: hand) {
            let start = Int64(Double(a.timeUs) * stretch)
            out.append(on(a.midi, start, v: velocity(a)))
            out.append(off(a.midi, start + Int64(Double(a.durationUs) * stretch * fraction)))
        }
        return renumber(out)
    }

    func rhythm(_ t: PassageTimeline, _ e: [PerformanceEvent], hand: HandSelection = .right, intent: MusicalIntent = .unknown) -> (AttemptReport, TechniqueReport) {
        let r = RhythmEvaluator.evaluate(timeline: t, hand: hand, events: e)
        return (r, TechniqueMetrics.measure(timeline: t, report: r, events: e, intent: intent))
    }

    func waitRun(_ t: PassageTimeline, _ e: [PerformanceEvent], hand: HandSelection = .right, intent: MusicalIntent = .unknown) -> (AttemptReport, TechniqueReport) {
        var w = WaitModeSession(timeline: t, hand: hand)
        for ev in e { _ = w.handle(ev) }
        let r = w.report()
        return (r, TechniqueMetrics.measure(timeline: t, report: r, events: e, intent: intent))
    }

    func xml(_ measures: String, divisions: Int = 1, extraDirections: String = "") -> String {
        "<score-partwise><part-list><score-part id=\"P1\"><part-name>P</part-name></score-part></part-list><part id=\"P1\">\(measures)</part></score-partwise>"
    }

    func note(_ step: String, _ octave: Int, _ dur: Int, _ type: String, notations: String = "", alter: Int = 0) -> String {
        "<note><pitch><step>\(step)</step>\(alter != 0 ? "<alter>\(alter)</alter>" : "")<octave>\(octave)</octave></pitch><duration>\(dur)</duration><voice>1</voice><type>\(type)</type><staff>1</staff>\(notations.isEmpty ? "" : "<notations>\(notations)</notations>")</note>"
    }

    let header = "<attributes><divisions>1</divisions><key><fifths>0</fifths></key><time><beats>4</beats><beat-type>4</beat-type></time><staves>1</staves><clef><sign>G</sign><line>2</line></clef></attributes><direction><sound tempo=\"120\"/></direction>"

    // MARK: beat and tempo

    func testSixEightQuarterNotesAreLongNotes() throws {
        // A quarter note in 6/8 is a long note even though the click is a dotted quarter.
        let s = try tiny("C4:q D4:e E4:q F4:e | G4:q A4:e B4:q C5:e", "r:h. | r:h.", time: "6/8")
        let t = s.timeline(passage: s.wholePassage)
        let (_, cut) = rhythm(t, perform(t, fraction: 0.25))
        XCTAssertEqual(cut.heldFullShare, 0, "every quarter note was cut to a quarter of its length")
        let (_, full) = rhythm(t, perform(t))
        XCTAssertEqual(full.heldFullShare, 1)
    }

    func testRhythmModeAtHalfAndFullTempoJudgesLengthsTheSame() throws {
        let s = try tiny("C4:h D4 | E4:h F4 | G4:w")
        for percent in [50, 100] {
            let t = s.timeline(passage: s.wholePassage, tempoPercent: percent)
            XCTAssertEqual(rhythm(t, perform(t)).1.heldFullShare, 1, "\(percent)%: held")
            XCTAssertEqual(rhythm(t, perform(t, fraction: 0.4)).1.heldFullShare, 0, "\(percent)%: cut short")
        }
    }

    func testWaitModeScalesNoteLengthsToTheLearnersSteadyTempo() throws {
        // Played steadily at half speed in wait mode: notes held for their (slower) full length are full,
        // even though they last twice the written time; notes cut to 40% are short.
        let s = try tiny("C4:h D4 | E4:h F4 | G4:h A4 | B4:h C5")
        let t = s.timeline(passage: s.wholePassage)
        let (r, slowFull) = waitRun(t, perform(t, stretch: 2))
        XCTAssertEqual(r.result, .pass)
        XCTAssertEqual(slowFull.heldFullShare, 1)
        // Played at double speed and fully held relative to that speed: still full, not "too short".
        XCTAssertEqual(waitRun(t, perform(t, stretch: 0.5)).1.heldFullShare, 1)
        XCTAssertEqual(waitRun(t, perform(t, fraction: 0.4, stretch: 2)).1.heldFullShare, 0)
    }

    func testWaitModeWithholdsNoteLengthsWhenTheTempoIsUnstable() throws {
        let s = try tiny("C4:h D4 | E4:h F4 | G4:h A4 | B4:h C5")
        let t = s.timeline(passage: s.wholePassage)
        // Speeds up and slows down wildly: no stable local tempo, so no judgement about lengths.
        let stretches: [Double] = [1, 3, 0.6, 2.5, 0.7, 3, 1, 2]
        var events: [PerformanceEvent] = []
        var clock: Int64 = 0
        for (a, k) in zip(t.attacks(for: .right), stretches) {
            events.append(on(a.midi, clock)); events.append(off(a.midi, clock + Int64(Double(a.durationUs) * k * 0.98)))
            clock += Int64(Double(a.durationUs) * k)
        }
        XCTAssertNil(waitRun(t, renumber(events)).1.heldFullShare)
    }

    func testTiesRestsAndTheLastNoteSustained() throws {
        // Tied half notes are one long note; a rest is not a gap to fix; the last note is still down when the recording stops.
        let s = try tiny("C4:h~ C4:h | r:q E4:q F4:h | G4:w")
        let t = s.timeline(passage: s.wholePassage)
        var e = perform(t, fraction: 1.02)
        let last = t.attacks.last!
        e.removeAll { $0.type == .noteOff && $0.pitch == last.midi }
        e.append(PerformanceEvent(seq: 0, type: .pedal, pedalValue: 0, timeUs: last.timeUs + last.durationUs * 9 / 10))  // tail ends here
        let (r, m) = rhythm(t, renumber(e), intent: MusicalIntent(touch: .legato))
        XCTAssertEqual(r.result, .pass)
        XCTAssertEqual(m.heldFullShare, 1, "tied note held through its tie; final note still sounding covered its length")
        XCTAssertEqual(m.legatoShare, 1, "the rest in measure 2 is not counted as a gap")
    }

    // MARK: touch and phrasing

    func testRepeatedPitchesAreNeverALegatoGap() throws {
        let s = try tiny("C4:q C4 C4 C4 | C4 C4 C4 C4")
        let t = s.timeline(passage: s.wholePassage)
        let (_, m) = rhythm(t, perform(t, fraction: 0.9), intent: MusicalIntent(touch: .legato))
        XCTAssertNil(m.legatoShare, "a repeated key has to come up before it can sound again")
        XCTAssertNil(TechniqueMetrics.cue(for: m, intent: MusicalIntent(touch: .legato), bothHands: false))
    }

    func testLegatoIsNotJudgedWhenTheTouchIsUnknown() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let t = s.timeline(passage: s.wholePassage)
        let detached = perform(t, fraction: 0.5)
        XCTAssertNil(rhythm(t, detached).1.legatoShare, "no slur and no stated touch: unknown, not 'gappy'")
        let (_, asked) = rhythm(t, detached, intent: MusicalIntent(touch: .legato))
        XCTAssertEqual(asked.legatoShare, 0, "a piece marked legato is judged")
        XCTAssertEqual(TechniqueMetrics.cue(for: asked, intent: MusicalIntent(touch: .legato), bothHands: false)?.kind, .joinNotes)
    }

    func testDeliberateStaccatoAndSlurEndsAreNotCorrected() throws {
        // Measure 1 slurred C–D–E–F with the slur ending on F; measure 2 staccato quarters.
        let slurred = note("C", 4, 1, "quarter", notations: "<slur type=\"start\" number=\"1\"/>") + note("D", 4, 1, "quarter") + note("E", 4, 1, "quarter")
            + note("F", 4, 1, "quarter", notations: "<slur type=\"stop\" number=\"1\"/>")
        let stacc = (["G", "A", "B"].map { note($0, 4, 1, "quarter", notations: "<articulations><staccato/></articulations>") } + [note("C", 5, 1, "quarter", notations: "<articulations><staccato/></articulations>")]).joined()
        let score = try ScoreImporter.importXML(Data(xml("<measure number=\"1\">\(header)\(slurred)</measure><measure number=\"2\">\(stacc)</measure>").utf8)).score
        XCTAssertEqual(score.notes.filter { $0.staccato == true }.count, 4)
        XCTAssertEqual(score.notes.first?.slur, .start)
        XCTAssertEqual(score.notes[3].slur, .end)
        let t = score.timeline(passage: score.wholePassage)
        // Joined inside the slur, a lift at its end, and short staccato notes: exactly what the score asks.
        var e: [PerformanceEvent] = []
        for (i, a) in t.attacks.enumerated() {
            e.append(on(a.midi, a.timeUs))
            let length: Int64 = i < 3 ? a.durationUs + 30_000 : a.durationUs / 3
            e.append(off(a.midi, a.timeUs + length))
        }
        let (r, m) = rhythm(t, renumber(e), intent: score.musicalIntent)
        XCTAssertEqual(r.result, .pass)
        XCTAssertEqual(m.legatoShare, 1, "only the three joins inside the slur are judged")
        XCTAssertNil(TechniqueMetrics.cue(for: m, intent: score.musicalIntent, bothHands: false))
        // Gaps inside the slur are still noticed.
        let gappy = renumber(t.attacks.flatMap { [on($0.midi, $0.timeUs), off($0.midi, $0.timeUs + $0.durationUs / 3)] })
        XCTAssertEqual(rhythm(t, gappy, intent: score.musicalIntent).1.legatoShare, 0)
    }

    func testBreathMarkEndsAPhrase() throws {
        let m = note("C", 4, 1, "quarter", notations: "<slur type=\"start\" number=\"1\"/>") + note("D", 4, 1, "quarter", notations: "<articulations><breath-mark/></articulations>")
            + note("E", 4, 1, "quarter") + note("F", 4, 1, "quarter", notations: "<slur type=\"stop\" number=\"1\"/>")
        let score = try ScoreImporter.importXML(Data(xml("<measure number=\"1\">\(header)\(m)</measure>").utf8)).score
        XCTAssertEqual(score.notes[1].phraseEnd, true)
        let t = score.timeline(passage: score.wholePassage)
        XCTAssertEqual(t.attacks[1].phraseEnd, true)
    }

    // MARK: melody and dynamics

    func testLeftHandMelodyIsNotToldToMoveToTheRightHand() throws {
        let s = try tiny(twoHandPiece.rh, twoHandPiece.lh)
        let t = s.timeline(passage: s.wholePassage)
        // Left hand louder: right for a left-hand melody, wrong for a right-hand melody, unknown otherwise.
        let e = perform(t, hand: .both, velocity: { $0.hand == .left ? 95 : 60 })
        let (r, m) = rhythm(t, e, hand: .both)
        XCTAssertEqual(r.result, .pass)
        XCTAssertNil(TechniqueMetrics.cue(for: m, intent: MusicalIntent(melody: .left), bothHands: true))
        XCTAssertNil(TechniqueMetrics.cue(for: m, intent: .unknown, bothHands: true), "no melody role, no melody advice")
        XCTAssertEqual(TechniqueMetrics.cue(for: m, intent: MusicalIntent(melody: .right), bothHands: true)?.kind, .melodyOnTop)
        // A quiet left-hand melody gets the advice, worded for the left hand.
        let quietLeft = rhythm(t, perform(t, hand: .both, velocity: { $0.hand == .left ? 55 : 90 }), hand: .both).1
        let cue = TechniqueMetrics.cue(for: quietLeft, intent: MusicalIntent(melody: .left), bothHands: true)
        XCTAssertEqual(cue?.kind, .melodyOnTop)
        XCTAssertTrue(cue?.message.contains("left hand") == true, cue?.message ?? "")
    }

    func testCrescendoIsNotUnevenLoudness() throws {
        let s = try tiny("C4:q D4 E4 F4 | G4 A4 B4 C5")
        let t = s.timeline(passage: s.wholePassage)
        let rising = perform(t, velocity: { a in 40 + (t.attacks.firstIndex(of: a) ?? 0) * 10 })
        let shaped = rhythm(t, rising, intent: MusicalIntent(dynamics: .shaped)).1
        XCTAssertFalse(shaped.outliers.contains { $0.reason == "louder" }, "the crescendo's loudest notes are intended")
        XCTAssertFalse(rhythm(t, rising).1.outliers.contains { $0.reason == "louder" }, "unknown dynamics: no loudness judgement")
        // When the piece is meant to stay at one level, a single bang is still pointed out.
        let bang = perform(t, velocity: { a in a.midi == 67 ? 120 : 60 })
        XCTAssertTrue(rhythm(t, bang, intent: MusicalIntent(dynamics: .even)).1.outliers.contains { $0.reason == "louder" })
    }

    func testImportedDynamicsMarkTheMusicAsShaped() throws {
        let cresc = "<direction><direction-type><dynamics><p/></dynamics></direction-type></direction><direction><direction-type><wedge type=\"crescendo\"/></direction-type></direction>"
        let body = note("C", 4, 1, "quarter") + note("D", 4, 1, "quarter") + note("E", 4, 1, "quarter") + note("F", 4, 1, "quarter")
        let score = try ScoreImporter.importXML(Data(xml("<measure number=\"1\">\(header)\(cresc)\(body)</measure>").utf8)).score
        XCTAssertEqual(score.musicalIntent.dynamics, .shaped)
        let plain = try ScoreImporter.importXML(Data(xml("<measure number=\"1\">\(header)\(body)</measure>").utf8)).score
        XCTAssertNil(plain.musicalIntent.dynamics)
        XCTAssertNil(plain.musicalIntent.touch)
        XCTAssertNil(plain.musicalIntent.melody)
    }

    func testBundledSongsStateTheirIntentAndOldFilesStillLoad() throws {
        let pack = ContentPack.loadBundled()
        XCTAssertTrue(pack.problems.isEmpty, "\(pack.problems)")
        let prelude = try XCTUnwrap(pack.songs.first { $0.id == "prelude-in-c" })
        XCTAssertEqual(prelude.intent.melody, MusicalIntent.Melody.none, "broken chords: no single melody to bring out")
        let ode = try XCTUnwrap(pack.songs.first { $0.id == "ode-to-joy" })
        XCTAssertEqual(ode.intent.melody, .right)
        // A song file without the new fields decodes, with every intent unknown.
        let json = #"{"id":"x","level":1,"about":"","skillIds":[],"reviewState":"draft","rights":"","source":{"title":"X","composer":"","keyFifths":0,"minor":false,"time":"4/4","tempo":90,"pickup":false,"rh":"C4:w","lh":"r:w"}}"#
        let file = try JSONDecoder().decode(SongFile.self, from: Data(json.utf8))
        XCTAssertNil(file.intent)
        XCTAssertNil(file.pedalTasks)
    }

    // MARK: pedal

    let change: Int64 = 1_000_000
    func pedalResult(_ events: [PerformanceEvent], task: PedalTask = .clearAndRepedal, next: Int64? = nil) -> PedalReport {
        var changes = [PedalChange(timeUs: change, measureIndex: 1, task: task)]
        if let next { changes.append(PedalChange(timeUs: next, measureIndex: 2, task: .unknown)) }
        return TechniqueMetrics.pedal(changes: changes, events: renumber(events))
    }

    func testCleanRepedal() {
        let r = pedalResult([ped(0, 127), ped(1_050_000, 0), ped(1_200_000, 127)])
        XCTAssertEqual(r.cleanChanges, 1); XCTAssertEqual(r.checkedChanges, 1)
    }

    func testLiftWithoutRepressIsNotClean() {
        let r = pedalResult([ped(0, 127), ped(1_050_000, 0)])
        XCTAssertEqual(r.cleanChanges, 0)
        XCTAssertEqual(r.noRepress, 1)
        XCTAssertEqual(r.details, ["norepress:1"])
    }

    func testVeryLateRepressIsNamed() {
        let r = pedalResult([ped(0, 127), ped(1_050_000, 0), ped(3_000_000, 127)])
        XCTAssertEqual(r.cleanChanges, 0)
        XCTAssertEqual(r.lateRepress, 1)
        XCTAssertEqual(r.details, ["late:1"])
    }

    func testEarlyCatchIsNamedAsCarryingTheOldHarmony() {
        let r = pedalResult([ped(0, 127), ped(880_000, 0), ped(920_000, 127)])
        XCTAssertEqual(r.earlyChanges, 1)
        XCTAssertEqual(r.details, ["early:1"])
        XCTAssertFalse(TechniqueMetrics.pedalAdvice("early").contains("gap"), "an early catch carries the old chord over; it does not leave a gap")
    }

    func testPedalHeldFromBeforeTheRecordingStarted() {
        // The only pedal event is the lift at the end: the pedal was down all along, through the change.
        let r = pedalResult([ped(4_000_000, 0)])
        XCTAssertEqual(r.blurredChanges, 1)
    }

    func testReleaseOnlyAndCadenceReleaseNeedNoRepress() {
        // Lift and stay up until the passage ends (review R11 needs the span observed).
        let stayedUp = TechniqueMetrics.pedal(changes: [PedalChange(timeUs: change, measureIndex: 1, task: .releaseOnly)],
                                              events: renumber([ped(0, 127), ped(1_050_000, 0), ped(2_000_000, 0)]), passageEndUs: 2_000_000)
        XCTAssertEqual(stayedUp.cleanChanges, 1)
        XCTAssertEqual(pedalResult([ped(0, 127)], task: .releaseOnly).blurredChanges, 1)
    }

    func testHeldThroughIsCleanWhenTheFootStaysDown() {
        XCTAssertEqual(pedalResult([ped(0, 127), ped(4_000_000, 0)], task: .holdThrough).cleanChanges, 1)
        let lifted = pedalResult([ped(0, 127), ped(1_050_000, 0), ped(1_200_000, 127)], task: .holdThrough)
        XCTAssertEqual(lifted.liftedInHold, 1)
        XCTAssertEqual(lifted.cleanChanges, 0)
    }

    func testUnknownTasksAndMissingPedalDataAreNotGraded() {
        XCTAssertEqual(pedalResult([ped(0, 127), ped(1_050_000, 0)], task: .unknown).checkedChanges, 0)
        XCTAssertEqual(pedalResult([]).checkedChanges, 0, "no pedal data: unknown, not 'held through'")
        // Pedal data that stops before the change (for example the pedal was unplugged) says nothing about the change.
        XCTAssertEqual(pedalResult([ped(0, 127), ped(200_000, 0)]).checkedChanges, 0)
    }

    func testBundledPedalTasksLoad() throws {
        let pack = ContentPack.loadBundled()
        for song in pack.songs where !song.chordChanges.isEmpty {
            XCTAssertEqual(song.pedalTasks.count, song.chordChanges.count, song.id)
        }
    }
}

/// Review T9: calibration corrects the tap-to-click offset and only changes the saved value on confirmation.
final class T9CalibrationTests: XCTestCase {
    func clicks(_ n: Int = 16) -> [Int64] { (0..<n).map { Int64($0) * 600_000 } }

    func testTrialReportsCountMedianAndSpread() {
        let offsets: [Int64] = [40, 42, 38, 41, 39, 40, 43, 37, 40, 41, 39, 40, 42, 38, 40, 41].map { $0 * 1000 }
        let trial = TapCalibration.trial(clicks: clicks(), taps: zip(clicks(), offsets).map { $0 + $1 })
        XCTAssertEqual(trial.count, 16)
        XCTAssertEqual(trial.medianMs, 40)
        XCTAssertLessThan(trial.spreadMs, 5)
        XCTAssertTrue(trial.isStable)
    }

    func testTooFewOrScatteredTapsAreUnstable() {
        let scattered: [Int64] = [-120, 90, 10, 150, -60, 200, 30, -150, 120, 0, -90, 60].map { $0 * 1000 }
        let trial = TapCalibration.trial(clicks: clicks(12), taps: zip(clicks(12), scattered).map { $0 + $1 })
        XCTAssertFalse(trial.isStable)
        let few = TapCalibration.trial(clicks: clicks(), taps: clicks(4).map { $0 + 30_000 })
        XCTAssertEqual(few.count, 4)
        XCTAssertFalse(few.isStable)
    }

    func testSuggestionNeedsTwoStableAgreeingTrials() {
        func trial(_ ms: Int64) -> TapCalibration.Trial { TapCalibration.trial(clicks: clicks(), taps: clicks().map { $0 + ms * 1000 }) }
        XCTAssertEqual(TapCalibration.suggestion(trials: [trial(40)], currentMs: 0), .needMoreTrials)
        XCTAssertEqual(TapCalibration.suggestion(trials: [trial(40), trial(44)], currentMs: 0), .change(toMs: 42, fromMs: 0))
        XCTAssertEqual(TapCalibration.suggestion(trials: [trial(40), trial(90)], currentMs: 25), .keep(currentMs: 25, reason: .notRepeatable))
        // Within a few ms of the saved value: nothing to change.
        XCTAssertEqual(TapCalibration.suggestion(trials: [trial(22), trial(26)], currentMs: 25), .keep(currentMs: 25, reason: .alreadyClose))
        // Unstable trials never replace the previous value.
        let unstable = TapCalibration.trial(clicks: clicks(), taps: clicks(3).map { $0 + 10_000 })
        XCTAssertEqual(TapCalibration.suggestion(trials: [unstable, unstable], currentMs: 25), .keep(currentMs: 25, reason: .unstable))
        // Suggestions stay inside the setting's range.
        XCTAssertEqual(TapCalibration.suggestion(trials: [trial(280), trial(282)], currentMs: 0), .keep(currentMs: 0, reason: .outOfRange))
    }
}
