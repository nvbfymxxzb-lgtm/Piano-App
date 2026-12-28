import XCTest
import Foundation
@testable import MusicModel
@testable import ScoreImport
@testable import PracticeEngine

func fixture(_ name: String) throws -> Data {
    let url = Bundle.module.resourceURL!.appendingPathComponent("Fixtures").appendingPathComponent(name)
    return try Data(contentsOf: url)
}

func tiny(_ rh: String, _ lh: String = "", time: String = "4/4", tempo: Int = 120, pickup: Bool = false,
          key: Int = 0, rh2: String? = nil) throws -> Score {
    let measures = rh.split(separator: "|").count
    let left = lh.isEmpty ? Array(repeating: "r:w", count: max(measures, 1)).joined(separator: " | ") : lh
    return try TinyNotation.parse(SongSource(title: "Test", keyFifths: key, time: time, tempo: tempo, pickup: pickup, rh: rh, lh: left, rh2: rh2))
}

/// A perfect performance of a passage, as events.
func play(_ timeline: PassageTimeline, hand: HandSelection = .both, velocity: Int = 80, legato: Bool = true) -> [PerformanceEvent] {
    var events: [PerformanceEvent] = []
    // A piano has one key per pitch, even where two voices enter on it together.
    var lastStart: [Int: Int64] = [:]
    for a in timeline.attacks(for: hand) {
        if lastStart[a.midi] == a.timeUs { continue }
        lastStart[a.midi] = a.timeUs
        events.append(PerformanceEvent(seq: 0, type: .noteOn, pitch: a.midi, velocity: velocity, timeUs: a.timeUs))
        events.append(PerformanceEvent(seq: 0, type: .noteOff, pitch: a.midi, velocity: 0, timeUs: a.timeUs + (legato ? a.durationUs - 1000 : a.durationUs / 2)))
    }
    return renumber(events)
}

func renumber(_ events: [PerformanceEvent]) -> [PerformanceEvent] {
    let sorted = events.enumerated().sorted { ($0.element.timeUs, $0.offset) < ($1.element.timeUs, $1.offset) }.map { $0.element }
    return sorted.enumerated().map { var e = $0.element; e.seq = Int64($0.offset + 1); return e }
}

let twoHandPiece = (rh: "C4:q D4 E4 F4 | G4 A4 B4 C5 | C5 B4 A4 G4 | F4 E4 D4 C4",
                    lh: "[C3 G3]:h [C3 G3] | [C3 E3]:h [F3 A3] | [C3 E3]:h [F3 A3] | [G2 G3]:h C3")

/// Processor time this thread spends on `work`, in seconds. Unlike time on the clock it does not grow while the machine
/// does something else.
func processorSeconds(_ work: () -> Void) -> Double {
    func now() -> Double {
        var t = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t)
        return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9
    }
    let start = now()
    work()
    return now() - start
}

/// A fixed piece of work of the kind the app's analyses do (strings as keys, grouping, sorting), and none of the app's own
/// code: how long it takes says how fast this machine and this build are. A time limit counted in yardsticks is the same
/// limit on a slow machine as on a fast one (audit finding 14 a). Never change it: every limit in yardsticks would move.
func yardstick() {
    struct Item { var id: String; var bar: Int; var midi: Int }
    var total = 0
    for round in 0..<10 {
        var x: UInt64 = 88_172_645_463_325_252 &+ UInt64(round)
        let items = (0..<2_000).map { i -> Item in
            x ^= x << 13; x ^= x >> 7; x ^= x << 17   // a fixed sequence, the same on every machine
            return Item(id: "m\(i / 8).e\(i % 8)", bar: i / 8, midi: 36 + Int(x % 48))
        }
        var groups: [String: [Item]] = [:]
        for item in items { groups["\(item.bar)|\(item.midi % 12)", default: []].append(item) }
        for (_, group) in groups.sorted(by: { $0.key < $1.key }) {
            total &+= group.sorted { ($0.midi, $0.id) < ($1.midi, $1.id) }.reduce(0) { $0 + $1.midi } + Set(group.map(\.midi)).count
        }
    }
    precondition(total != 0)
}

/// How many yardsticks `work` takes: the quickest of `times` goes of each, taking turns, so a pause in one of them does
/// not count.
func yardsticks(times: Int = 3, _ work: () -> Void) -> (count: Double, seconds: Double) {
    var best = Double.infinity, unit = Double.infinity
    for _ in 0..<times {
        unit = min(unit, processorSeconds(yardstick))
        best = min(best, processorSeconds(work))
    }
    return (best / unit, best)
}
