import XCTest
import PianoCore

final class ChordChangeTests: XCTestCase {
    let drills = ChordChangeDrill.library(right: false)
    func testAllVoicingsAndSharedKeys() {
        let right = ChordChangeDrill.library(right: true)
        XCTAssertEqual(drills.count,9)
        XCTAssertEqual(drills[6].shapes.map { $0.keys.sorted() },[[48,52,55],[47,50,55],[45,48,52],[48,53,57]])
        for d in drills {
            for (i,shape) in d.shapes.enumerated() {
                XCTAssertEqual(Set(shape.keys.map { $0 % 12 }),shape.chord.pitchClasses)
                XCTAssertEqual(shape.keys.min()! % 12, shape.chord.bass.pitchClass)
                XCTAssertEqual(right[d.id].shapes[i].keys, Set(shape.keys.map { $0 + 12 }))
                XCTAssertLessThanOrEqual(shape.keys.max()! - shape.keys.min()!,9)
            }
            XCTAssertEqual(d.targets.first,d.targets.last)
            let results = round(d)
            XCTAssertEqual(results.count,d.changes)
            XCTAssertTrue(results.allSatisfy { $0.correct && $0.onBeat && $0.together })
        }
    }

    private func round(_ drill: ChordChangeDrill, late: Set<Int> = []) -> [ChordChangeSession.Landing] {
        var session = ChordChangeSession(targets: drill.targets, intervalUs: 2_000_000, tolerance: Tolerances())
        var held = Set<Int>()
        for (index,target) in drill.targets.enumerated() {
            let t = Int64(index) * 2_000_000 + (late.contains(index) ? 110_000 : 0)
            for key in held.subtracting(target) { session.receive(.noteOff(key,at:t)) }
            for key in target.subtracting(held) { session.receive(.noteOn(key,at:t)) }
            held = target
        }
        return session.results() ?? []
    }

    private func change(_ f: Int64, _ a: Int64, lift: Int64 = 0, calibration: Int64 = 0) -> ChordChangeSession.Landing {
        var tolerance = Tolerances()
        tolerance.calibrationOffsetUs = calibration
        var s = ChordChangeSession(targets:[[48,52,55],[48,53,57]],intervalUs:1_000_000,tolerance:tolerance)
        for k in [48,52,55] { s.receive(.noteOn(k,at:0)) }
        s.receive(.noteOff(52,at:1_000_000 + lift))
        s.receive(.noteOff(55,at:1_000_000))
        s.receive(.noteOn(53,at:1_000_000 + f))
        s.receive(.noteOn(53,at:1_000_001 + f))
        s.receive(.noteOn(57,at:1_000_000 + a))
        return s.results()![0]
    }

    func testBeatSpreadAndCalibration() {
        XCTAssertEqual(change(40_000,100_000), change(80_000,140_000,calibration:40_000))
        XCTAssertTrue(change(75_000,195_000).onBeat)
        XCTAssertTrue(change(75_000,195_000).together)
        XCTAssertFalse(change(75_001,195_002).together)
        XCTAssertFalse(change(75_001,195_002).onBeat)
        XCTAssertEqual(change(-90_000,-40_000).detail,"Early")
        XCTAssertEqual(change(200_000,210_000).detail,"Late")
        XCTAssertEqual(change(200_001,210_000).detail,"Off beat")
        XCTAssertTrue(change(0,10_000,lift:120_000).correct)
        XCTAssertFalse(change(0,10_000,lift:120_001).correct)
    }

    func testMissingRecoveryAndInterruption() {
        var s = ChordChangeSession(targets:[[48,52,55],[48,53,57],[48,52,55]],intervalUs:1_000_000,tolerance:Tolerances())
        XCTAssertNil(s.results())
        for k in [48,52,55] { s.receive(.noteOn(k,at:0)) }
        XCTAssertTrue(s.openingReady())
        XCTAssertEqual(s.results()?.map(\.correct),[false,false])
        for k in [52,55] { s.receive(.noteOff(k,at:1_900_000)); s.receive(.noteOn(k,at:2_000_000)) }
        XCTAssertEqual(s.results()?.map(\.correct),[false,true])
        var pedal = s
        pedal.receive(.init(seq:1,type:.pedal,pedalValue:64,timeUs:2_000_001))
        XCTAssertNil(pedal.results())
        s.receive(.init(seq:1,type:.disconnect,timeUs:2_001_000))
        XCTAssertNil(s.results())
    }

    func testDirectionAndProgress() throws {
        let d = drills[0]
        XCTAssertNil(d.repair(round(d,late:[1]),strict:true))
        XCTAssertEqual(d.repair(round(d,late:[2,4]),strict:true),1)
        var p = AppProgress()
        let good = round(d,late:[1])
        XCTAssertFalse(p.chordChanges.record(good,strict:true))
        XCTAssertTrue(p.chordChanges.record(good,strict:true))
        XCTAssertEqual(p.chordChanges.bestTempo(strict:true),60)
        XCTAssertNil(p.chordChanges.bestTempo(strict:false))
        p.chordChanges.options.guided = false
        XCTAssertNil(p.chordChanges.bestTempo(strict:true))
        for _ in 0..<34 { p.chordChanges.record(round(d,late:[2,4]),strict:true) }
        XCTAssertEqual(p.chordChanges.count,30)
        XCTAssertNil(p.chordChanges.bestTempo(strict:true))
        XCTAssertEqual(try ProgressStore.decodeBackup(ProgressStore.encodeBackup(p)),p)
        XCTAssertTrue(p.songs.isEmpty && p.lessons.isEmpty)
        p.resetKeepingSettings()
        XCTAssertEqual(p.chordChanges,ChordChangeProgress())
        for json in ["{}","{\"chordChanges\":42}"] {
            XCTAssertEqual(try JSONDecoder().decode(AppProgress.self,from:Data(json.utf8)).chordChanges,ChordChangeProgress())
        }
    }
}
