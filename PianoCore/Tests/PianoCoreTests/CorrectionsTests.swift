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
