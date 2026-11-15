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
