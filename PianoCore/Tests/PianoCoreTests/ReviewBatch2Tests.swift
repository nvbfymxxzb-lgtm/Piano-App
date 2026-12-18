import XCTest
import Foundation
@testable import MusicModel
@testable import ScoreImport
@testable import PracticeEngine
@testable import TheoryKit

/// Review batch 2, T5: written intervals keep their spelling.
final class T5WrittenIntervalTests: XCTestCase {
    /// Hand-written truth, independent of the app's helpers.
    static let truth: [(String, String, String)] = [
        ("C#4", "E#4", "major third"), ("C#4", "F4", "diminished fourth"), ("F4", "B4", "augmented fourth"),
        ("F4", "Cb5", "diminished fifth"), ("B#3", "C#4", "minor second"), ("C4", "E4", "major third"),
        ("C4", "Eb4", "minor third"), ("D4", "F#4", "major third"), ("E4", "G4", "minor third"), ("G4", "D5", "perfect fifth"),
        ("A3", "A4", "perfect octave"), ("Bb3", "F4", "perfect fifth"), ("Eb4", "Ab4", "perfect fourth"), ("E4", "C5", "minor sixth"),
        ("F#4", "D5", "minor sixth"), ("Ab3", "F4", "major sixth"), ("G4", "F5", "minor seventh"), ("Db4", "C5", "major seventh"),
    ]

    func testTruthTable() {
        for (a, b, name) in T5WrittenIntervalTests.truth {
            XCTAssertEqual(Theory.intervalName(from: SpelledPitch(a)!, to: SpelledPitch(b)!), name, "\(a)–\(b)")
        }
    }

    /// Independent check: count letters and semitones from the written pair, then look the quality up by hand.
    static func independentName(_ a: SpelledPitch, _ b: SpelledPitch) -> String {
        let letters = (b.octave * 7 + b.step.rawValue) - (a.octave * 7 + a.step.rawValue)
        let semis = b.midi - a.midi
        let table: [Int: [Int: String]] = [
            0: [0: "perfect unison", 1: "augmented unison"], 1: [0: "diminished second", 1: "minor second", 2: "major second", 3: "augmented second"],
            2: [2: "diminished third", 3: "minor third", 4: "major third", 5: "augmented third"],
            3: [4: "diminished fourth", 5: "perfect fourth", 6: "augmented fourth"], 4: [6: "diminished fifth", 7: "perfect fifth", 8: "augmented fifth"],
            5: [7: "diminished sixth", 8: "minor sixth", 9: "major sixth", 10: "augmented sixth"],
            6: [9: "diminished seventh", 10: "minor seventh", 11: "major seventh"], 7: [11: "diminished octave", 12: "perfect octave"],
        ]
        return table[letters]?[semis] ?? "?"
    }

    func testEveryGeneratedWrittenQuestionAgreesWithItsSpelling() throws {
        var checked = 0
        for seed in UInt64(0)..<400 {
            for kind in [GeneratorSpec.Kind.intervalName, .intervalPlay] {
                for e in ExerciseGenerator.make(GeneratorSpec(kind: kind, count: 6, semitones: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]), seed: seed) {
                    let root = try XCTUnwrap(e.rootSpelled.flatMap(SpelledPitch.init)), target = try XCTUnwrap(e.targetSpelled.flatMap(SpelledPitch.init))
                    let name = T5WrittenIntervalTests.independentName(root, target)
                    XCTAssertNotEqual(name, "?", "\(root)–\(target) is outside the supported intervals")
                    XCTAssertEqual(e.rootMidi, root.midi); XCTAssertEqual(e.semitones, target.midi - root.midi)
                    XCTAssertTrue(e.prompt.contains(root.description), e.prompt)
                    XCTAssertTrue(e.explanation?.contains(target.description) ?? false, e.explanation ?? "")
                    if kind == .intervalName {
                        XCTAssertTrue(e.prompt.contains(target.description), e.prompt)
                        XCTAssertEqual(e.options?[e.answer ?? -1], name, "\(root)–\(target)")
                    } else {
                        XCTAssertTrue(e.prompt.contains(name), "\(e.prompt) should ask for a \(name)")
                    }
                    XCTAssertTrue(e.explanation?.contains(name) ?? false, e.explanation ?? "")
                    checked += 1
                }
            }
        }
        XCTAssertGreaterThan(checked, 4000)
    }

    func testEarQuestionsMayGroupEnharmonicsButSaySo() {
        for e in ExerciseGenerator.make(GeneratorSpec(kind: .earInterval, count: 8, semitones: [6]), seed: 3) {
            XCTAssertEqual(e.options?[e.answer ?? -1], "tritone (augmented fourth or diminished fifth)")
        }
    }
}

/// Review batch 2, T6: metronome marks with dotted beat units.
final class T6MetronomeTests: XCTestCase {
    func score(_ time: String, _ measures: [String]) throws -> Score {
        let parts = time.split(separator: "/")
        var body = ""
        for (i, direction) in measures.enumerated() {
            let attrs = i == 0 ? "<attributes><divisions>4</divisions><time><beats>\(parts[0])</beats><beat-type>\(parts[1])</beat-type></time></attributes>" : ""
            let beats = Int(parts[0])!, type = Int(parts[1])!
            body += "<measure number=\"\(i + 1)\">\(attrs)\(direction)<note><pitch><step>C</step><octave>4</octave></pitch><duration>\(16 * beats / type)</duration><voice>1</voice></note></measure>"
        }
        let xml = "<score-partwise><part-list><score-part id=\"P1\"><part-name>P</part-name></score-part></part-list><part id=\"P1\">\(body)</part></score-partwise>"
        return try ScoreImporter.importXML(Data(xml.utf8)).score
    }
    func mark(_ unit: String, dots: Int = 0, _ perMinute: Int, sound: Int? = nil) -> String {
        "<direction><direction-type><metronome><beat-unit>\(unit)</beat-unit>" + String(repeating: "<beat-unit-dot/>", count: dots)
            + "<per-minute>\(perMinute)</per-minute></metronome></direction-type>" + (sound.map { "<sound tempo=\"\($0)\"/>" } ?? "") + "</direction>"
    }

    func testDottedAndOtherUnitsConvertToQuarterNotes() throws {
        XCTAssertEqual(try score("6/8", [mark("quarter", dots: 1, 60)]).baseTempo, 90)
        XCTAssertEqual(try score("3/4", [mark("half", dots: 1, 40)]).baseTempo, 120)
        XCTAssertEqual(try score("4/4", [mark("eighth", 120)]).baseTempo, 60)
        XCTAssertEqual(try score("4/4", [mark("quarter", dots: 2, 40)]).baseTempo, 70, "a double dot adds three quarters of the note")
    }

    func testEachMarkStartsFresh() throws {
        let s = try score("6/8", [mark("quarter", dots: 1, 60), mark("eighth", 180)])
        XCTAssertEqual(s.tempo(atMeasure: 0), 90)
        XCTAssertEqual(s.tempo(atMeasure: 1), 90, "eighth = 180 is quarter = 90: the dot from the first mark must not carry over")
    }

    func testSoundTempoWinsWhenBothArePresent() throws {
        // Some exports print a rounded mark and give the exact playback speed in <sound tempo>. The sound value is used.
        XCTAssertEqual(try score("6/8", [mark("quarter", dots: 1, 60, sound: 93)]).baseTempo, 93)
    }

    func testSixEightClicksAndShowsDottedQuarters() throws {
        let s = try score("6/8", [mark("quarter", dots: 1, 60), ""])
        let t = s.timeline(passage: s.wholePassage)
        XCTAssertEqual(t.beatTimesUs.count, 4, "two dotted-quarter clicks per bar")
        XCTAssertEqual(t.beatTimesUs[1] - t.beatTimesUs[0], 1_000_000, "dotted quarter = 60 means a click every second")
        let shown = s.tempoMark(atMeasure: 0)
        XCTAssertEqual(shown.unit, "♩.")
        XCTAssertEqual(shown.perMinute, 60)
        XCTAssertEqual(try score("4/4", [mark("quarter", 72)]).tempoMark(atMeasure: 0).unit, "♩")
    }

    func testWrittenScoresKeepTheirMarkThroughARoundTrip() throws {
        let s = try score("6/8", [mark("quarter", dots: 1, 60)])
        let back = try ScoreImporter.importXML(Data(MusicXMLWriter.write(s).utf8)).score
        XCTAssertEqual(back.baseTempo, 90)
        XCTAssertTrue(MusicXMLWriter.write(s).contains("<beat-unit-dot/>"), "a compound meter is written with a dotted beat unit")
    }
}

/// Review batch 2, T7: a recording freezes everything needed to grade it again the same way.
final class T7ReplayContractTests: XCTestCase {
    /// A wait-mode run with a slightly rolled chord: strict chords fail it, relaxed chords pass it.
    func recordRelaxed() throws -> (Score, PerformanceTrace, AttemptReport) {
        let s = try tiny("[C4 E4 G4]:w | D4:w")
        let t = s.timeline(passage: s.wholePassage)
        var tol = Tolerances(); tol.strictChords = false
        var w = WaitModeSession(timeline: t, hand: .right, tolerances: tol)
        let events = renumber([.noteOn(60, at: 0), .noteOn(64, at: 200_000), .noteOn(67, at: 400_000), .noteOn(62, at: 900_000)])
        for e in events { _ = w.handle(e) }
        let report = w.report()
        let trace = PerformanceTrace(header: TraceHeader(songId: "imported-xyz", passage: t.passage, hand: .right, mode: .wait, tempoPercent: 100,
                                                         tolerances: tol, helpLevel: "some", score: s, originalReport: report), events: events)
        return (s, trace, report)
    }

    func testReplayUsesTheRecordedSettingsNotTodays() throws {
        let (_, trace, original) = try recordRelaxed()
        XCTAssertEqual(original.result, .pass)
        // The learner later turns strict chords on; the export carries that new setting. The old run must still grade the same.
        let replay = try XCTUnwrap(Replay.run(try PerformanceTrace(jsonLines: trace.jsonLines()), fallbackScore: nil))
        XCTAssertEqual(replay.report, original)
        XCTAssertEqual(replay.matchesOriginal, true)
        XCTAssertTrue(replay.limitations.isEmpty, "\(replay.limitations)")
        XCTAssertFalse(replay.isExperiment)
    }

    func testOverridesAreLabelledExperiments() throws {
        let (_, trace, _) = try recordRelaxed()
        var strict = trace.header.tolerances!; strict.strictChords = true
        let experiment = try XCTUnwrap(Replay.run(trace, fallbackScore: nil, overrides: strict))
        XCTAssertTrue(experiment.isExperiment)
        XCTAssertNotEqual(experiment.report.result, .pass, "the rolled chord fails under strict chords")
        XCTAssertNil(experiment.matchesOriginal, "an experiment is not compared as if it were the original")
    }

    func testChangedArrangementStillReplaysFromTheSnapshot() throws {
        let (_, trace, original) = try recordRelaxed()
        let edited = try tiny("[C4 E4 G4]:w | E4:w")   // the bundled song changed after the recording
        let replay = try XCTUnwrap(Replay.run(trace, fallbackScore: edited))
        XCTAssertTrue(replay.usedRecordedScore)
        XCTAssertEqual(replay.report, original)
    }

    func testImportedSongsReplayWithoutTheLibrary() throws {
        let (_, trace, original) = try recordRelaxed()
        XCTAssertEqual(Replay.run(trace, fallbackScore: nil)?.report, original, "the snapshot is enough; the song need not be in the bundled pack")
    }

    func testOldRecordingsStateTheirLimits() throws {
        let (s, trace, _) = try recordRelaxed()
        // A version-1 recording: no settings, no snapshot.
        let old = PerformanceTrace(header: TraceHeader(songId: "x", passage: trace.header.passage, hand: .right, mode: .wait, tempoPercent: 100), events: trace.events)
        var text = try old.jsonLines()
        text = text.replacingOccurrences(of: "\"traceVersion\":\(TraceHeader.currentVersion)", with: "\"traceVersion\":1")
        XCTAssertTrue(text.contains("\"traceVersion\":1"))
        let decoded = try PerformanceTrace(jsonLines: text)
        XCTAssertNil(Replay.run(decoded, fallbackScore: nil), "no snapshot and no song: cannot replay, and says so by returning nothing")
        let replay = try XCTUnwrap(Replay.run(decoded, fallbackScore: s))
        XCTAssertFalse(replay.usedRecordedScore)
        XCTAssertTrue(replay.limitations.contains { $0.contains("settings") })
        XCTAssertTrue(replay.limitations.contains { $0.contains("current version of the song") })
        XCTAssertNil(replay.matchesOriginal, "no original result was recorded")
    }

    func testScoreIdentityHashIsStable() throws {
        let (s, trace, _) = try recordRelaxed()
        XCTAssertEqual(trace.header.scoreHash, Replay.hash(s))
        XCTAssertNotEqual(Replay.hash(s), Replay.hash(try tiny("[C4 E4 G4]:w | E4:w")))
    }
}

/// Review batch 2, T8: the app tracks the piano you chose, not "any MIDI device".
final class T8MIDIRoutingTests: XCTestCase {
    let pianoBLE = MIDIEndpointInfo(id: 101, name: "FRP-1", driver: "com.apple.AppleMIDIBluetoothDriver")
    let pianoUSB = MIDIEndpointInfo(id: 202, name: "FRP-1", driver: "com.apple.AppleMIDIUSBDriver")
    let keyboard = MIDIEndpointInfo(id: 303, name: "Session", driver: "")

    func testOneInputIsUsedWithoutAsking() {
        let r = MIDIRouting.choose(inputs: [pianoBLE], outputs: [pianoBLE], savedInput: nil, savedOutput: nil)
        XCTAssertEqual(r.input, 101); XCTAssertEqual(r.output, 101); XCTAssertFalse(r.needsChoice)
        XCTAssertEqual(r.route, .bleMidi)
    }

    func testSeveralInputsMeanTheLearnerChooses() {
        let r = MIDIRouting.choose(inputs: [pianoBLE, keyboard], outputs: [pianoBLE, keyboard], savedInput: nil, savedOutput: nil)
        XCTAssertNil(r.input, "never just the first in the list")
        XCTAssertTrue(r.needsChoice)
        XCTAssertNil(r.output, "no demonstrations go anywhere until a piano is chosen")
    }

    func testTheSamePianoOnTwoRoutesIsNotListenedToTwice() {
        let r = MIDIRouting.choose(inputs: [pianoBLE, pianoUSB], outputs: [pianoBLE, pianoUSB], savedInput: nil, savedOutput: nil)
        XCTAssertTrue(r.needsChoice, "USB and Bluetooth both present: choose one, so no note is counted twice")
        let chosen = MIDIRouting.choose(inputs: [pianoBLE, pianoUSB], outputs: [pianoBLE, pianoUSB], savedInput: 202, savedOutput: nil)
        XCTAssertEqual(chosen.input, 202); XCTAssertEqual(chosen.route, .usbMidi)
        XCTAssertEqual(chosen.output, 202, "the output defaults to the same device and route as the input")
    }

    func testRemovingTheChosenPianoIsADisconnectEvenIfAnotherInputRemains() {
        let before = MIDIRouting.choose(inputs: [pianoBLE, keyboard], outputs: [], savedInput: 101, savedOutput: nil)
        XCTAssertTrue(before.isConnected)
        let after = MIDIRouting.choose(inputs: [keyboard], outputs: [], savedInput: 101, savedOutput: nil)
        XCTAssertFalse(after.isConnected)
        XCTAssertNil(after.input, "the other input does not take over")
        XCTAssertFalse(after.needsChoice, "the choice is remembered; it is the piano that is missing")
    }

    func testIdentitySurvivesARename() {
        var renamed = pianoBLE; renamed.name = "Roland FRP-1"
        let r = MIDIRouting.choose(inputs: [renamed, keyboard], outputs: [], savedInput: 101, savedOutput: nil)
        XCTAssertEqual(r.input, 101); XCTAssertTrue(r.isConnected)
    }

    func testRouteIsReportedHonestly() {
        XCTAssertEqual(MIDIEndpointInfo(id: 1, name: "x", driver: "com.apple.AppleMIDIBluetoothDriver").route, .bleMidi)
        XCTAssertEqual(MIDIEndpointInfo(id: 1, name: "x", driver: "com.apple.AppleMIDIUSBDriver").route, .usbMidi)
        XCTAssertEqual(MIDIEndpointInfo(id: 1, name: "x", driver: "").route, .midi, "unknown driver: route not identified, not guessed")
    }
}
