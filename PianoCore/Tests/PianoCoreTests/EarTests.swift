import XCTest
import PianoCore

final class EarTests: XCTestCase {
    func testOriginalBank() {
        XCTAssertEqual(EarMelody.levels.count, 5)
        for bank in EarMelody.levels {
            XCTAssertEqual(bank.count, 8)
            XCTAssertEqual(Set(bank.map(\.notes)).count, 8)
            for m in bank {
                XCTAssertEqual(m.notes, m.names.compactMap { SpelledPitch($0)?.midi })
                XCTAssertTrue((3...7).contains(m.notes.count))
                XCTAssertTrue(m.notes.allSatisfy { (60...72).contains($0) })
                XCTAssertTrue(MusicXMLWriter.write(m.score, singleStaff: true).contains("<pitch>"))
                var session = EarSession(notes: m.notes, startUs: 0)
                var rhythm = RhythmOnlySession(timeline: m.timeline, hand: .right, tolerances: Tolerances())
                for a in m.timeline.attacks {
                    session.key(a.midi, down: true, at: a.timeUs)
                    session.key(a.midi, down: false, at: a.timeUs + 100000)
                    rhythm.keyDown(pitch: a.midi, velocity: 60, timeUs: a.timeUs)
                }
                XCTAssertEqual(session.result, .correct)
                XCTAssertEqual(rhythm.finish().result, .pass)
            }
        }
    }
    func testHeldKeyAndStaleEvents() {
        var s = EarSession(notes: [60,60], startUs: 100)
        s.key(71, down: true, at: 99)
        s.key(60, down: true, at: 100)
        s.key(60, down: true, at: 90000)
        XCTAssertEqual(s.matched,1)
        s.key(60, down: false, at: 95000)
        s.key(60, down: true, at: 100000)
        XCTAssertEqual(s.result,.correct)
        s.key(64, down: true, at: 101000)
        XCTAssertEqual(s.result,.chord)
    }
    func testWrongOctaveAndDirection() {
        for wrong in [48,72] {
            var s = EarSession(notes:[60], startUs:0)
            s.key(wrong, down:true, at:0)
            XCTAssertEqual(s.result,.wrong(index:0,high:wrong>60))
        }
    }
    func testPromotionAndCredit() {
        var p = EarProgress()
        p.answer(correct:false); p.answer(correct:true); p.answer(correct:true)
        XCTAssertEqual(p.retried,1)
        for _ in 0..<4 { p.next(); p.answer(correct:true) }
        XCTAssertTrue(p.promote)
        p.next(advance:true)
        XCTAssertEqual(p.level,1)
        p.hint(); p.answer(correct:true)
        XCTAssertEqual(p.assisted,1)
        p.next(); p.next()
        XCTAssertTrue(p.simplify)
        XCTAssertEqual(p.first,4)
    }
    func testRoundTripAndReset() throws {
        var p = AppProgress()
        p.ear.begin(day:"2026-01-01")
        p.ear.hint()
        p.ear.tick()
        p.ear.answer(correct:false)
        let saved = try JSONEncoder().encode(p)
        var copy = try JSONDecoder().decode(AppProgress.self, from:saved)
        copy.ear.begin(day:"2026-01-01")
        XCTAssertEqual(copy,p)
        copy.ear.begin(day:"2026-01-02")
        XCTAssertEqual(copy.ear.elapsed,0)
        XCTAssertFalse(copy.ear.helped)
        copy.resetKeepingSettings()
        XCTAssertEqual(copy.ear,EarProgress())
        for input in ["{}", "{\"ear\":123}"] {
            XCTAssertEqual(try JSONDecoder().decode(AppProgress.self,from:Data(input.utf8)).ear,EarProgress())
        }
    }
    func testFinishAndSkip() {
        var p = EarProgress()
        for _ in 0...310 { p.tick() }
        XCTAssertEqual(p.elapsed,300)
        XCTAssertTrue(p.finished)
        p.begin(day:"", freeLevel:9)
        XCTAssertEqual(p.level,4)
        p.next()
        XCTAssertEqual(p.skipped,1)
    }
}
