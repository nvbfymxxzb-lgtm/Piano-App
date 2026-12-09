import Foundation
import MusicModel

/// The live colouring of keys during an In time run: which expected note a key press is closest to, and whether a key
/// belongs to notes that are set aside (the other hand, or the grey notes of an easier version).
///
/// Built once per run and indexed by pitch, so the work per key press no longer grows with the length of the piece
/// (pre-audit S3: The Entertainer has 2,621 notes and every key used to scan them all, twice). The final grade still
/// comes from `RhythmEvaluator`; this only drives what the screen shows while playing.
public struct LiveMatch: Sendable {
    private let mine: [Int: [ExpectedAttack]]
    private let mineTimes: [Int: [Int64]]
    private let setAside: [Int: [Int64]]

    public init(timeline: PassageTimeline, hand: HandSelection) {
        mine = Dictionary(grouping: timeline.attacks(for: hand), by: { $0.midi }).mapValues { $0.sorted { $0.timeUs < $1.timeUs } }
        mineTimes = mine.mapValues { $0.map(\.timeUs) }
        let aside = timeline.otherHandAttacks(for: hand) + timeline.droppedAttacks
        setAside = Dictionary(grouping: aside, by: { $0.midi }).mapValues { $0.map { $0.timeUs }.sorted() }
    }

    /// The expected note of this pitch nearest to `timeUs` within `windowUs`, skipping ids already used.
    public func nearest(pitch: Int, timeUs: Int64, windowUs: Int64, excluding used: Set<String>) -> ExpectedAttack? {
        guard let list = mine[pitch], let times = mineTimes[pitch] else { return nil }
        var best: ExpectedAttack?
        var i = Self.firstIndex(in: times, atLeast: timeUs - windowUs)
        while i < list.count, list[i].timeUs <= timeUs + windowUs {
            let a = list[i]
            if !used.contains(a.id), best.map({ abs(a.timeUs - timeUs) < abs($0.timeUs - timeUs) }) ?? true { best = a }
            i += 1
        }
        return best
    }

    /// A set-aside note (other hand, or grey) of this pitch lies within `windowUs` of `timeUs`.
    public func isSetAside(pitch: Int, timeUs: Int64, windowUs: Int64) -> Bool {
        guard let times = setAside[pitch] else { return false }
        let i = Self.firstIndex(in: times, atLeast: timeUs - windowUs)
        return i < times.count && times[i] <= timeUs + windowUs
    }

    private static func firstIndex(in sorted: [Int64], atLeast t: Int64) -> Int {
        var lo = 0, hi = sorted.count
        while lo < hi { let mid = (lo + hi) / 2; if sorted[mid] < t { lo = mid + 1 } else { hi = mid } }
        return lo
    }
}
