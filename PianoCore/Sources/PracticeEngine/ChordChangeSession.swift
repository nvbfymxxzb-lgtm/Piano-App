import Foundation
import MusicModel

/// Host timestamps are relative to the first chord. Only completed rounds
/// produce results. Each strike belongs to one slot, even after a missed beat.
public struct ChordChangeSession: Sendable {
    public struct Landing: Equatable, Sendable {
        public let correct: Bool
        public let offsetUs: Int64?
        public let onBeat: Bool
        public let together: Bool
        public let detail: String
    }

    private let targets: [Set<Int>]
    private let interval: Int64
    private let tolerance: Tolerances
    private var events: [PerformanceEvent] = []
    public private(set) var interrupted = false

    public init(targets: [Set<Int>], intervalUs: Int64, tolerance: Tolerances) {
        self.targets = targets
        interval = max(1, intervalUs)
        self.tolerance = tolerance
    }

    public mutating func receive(_ event: PerformanceEvent) {
        if event.type == .disconnect || event.type == .allNotesOff ||
            (event.type == .pedal && (event.pedalValue ?? 0) >= 64) { interrupted = true }
        guard !interrupted, event.type == .noteOn || event.type == .noteOff else { return }
        var adjusted = event
        adjusted.timeUs -= tolerance.calibrationOffsetUs
        events.append(adjusted)
    }

    public func openingReady() -> Bool { evaluate(count: 1).first?.correct == true }

    public func results() -> [Landing]? {
        guard !interrupted, targets.count > 1 else { return nil }
        let all = evaluate(count: targets.count)
        guard all.first?.correct == true else { return nil }
        return Array(all.dropFirst())
    }

    private func evaluate(count: Int) -> [Landing] {
        var active = ActiveNotes()
        var remaining = events.sorted { $0.timeUs < $1.timeUs }[...]
        return targets.prefix(count).indices.map { i in
            let due = Int64(i) * interval
            let target = targets[i]
            let prior: Set<Int> = i == 0 ? [] : targets[i - 1]
            let newKeys = target.subtracting(prior)
            var strikes: [Int: Int64] = [:]
            var firstExtra: Int?
            var firstNew: Int64?
            var complete = false
            var overlap = false
            var bestHeld = Set<Int>()
            var spread: Int64 = 0
            while let e = remaining.first, e.timeUs < due + interval / 2 {
                remaining.removeFirst()
                guard let key = e.pitch else { continue }
                let fresh = e.type == .noteOn && !active.held.contains(key)
                active.apply(e)
                if i == 0 && e.timeUs < -tolerance.acceptUs { continue }
                if complete {
                    if fresh && !target.contains(key) { firstExtra = firstExtra ?? key }
                    continue
                }
                if fresh {
                    if !target.contains(key) { firstExtra = firstExtra ?? key }
                    else {
                        strikes[key] = e.timeUs
                        if newKeys.contains(key) && firstNew == nil { firstNew = e.timeUs }
                    }
                }
                if let firstNew, e.timeUs - firstNew > tolerance.chordSpreadUs,
                   !active.held.subtracting(target).isEmpty || (e.type == .noteOff && !target.contains(key)) {
                    overlap = true
                }
                let present = active.held.intersection(target)
                if present.count > bestHeld.count { bestHeld = present }
                if active.held == target, firstNew != nil, newKeys.isSubset(of: Set(strikes.keys)) {
                    complete = true
                    spread = (strikes.values.max() ?? 0) - (strikes.values.min() ?? 0)
                }
            }
            let offset = firstNew.map { $0 - due }
            let correct = complete && firstExtra == nil && !overlap
            let together = complete && spread <= tolerance.chordSpreadUs
            let onBeat = correct && abs(offset ?? Int64.max) <= tolerance.onTimeUs
            let detail: String
            if let firstExtra { detail = "Extra key · \(MIDINote.name(firstExtra))" }
            else if overlap { detail = "Lift the old keys sooner" }
            else if firstNew == nil { detail = "Missed change" }
            else if !complete, let key = target.subtracting(bestHeld).min() { detail = "Missing \(MIDINote.name(key))" }
            else if !complete { detail = "Release the old keys and play the new shape" }
            else if let offset, !onBeat {
                detail = abs(offset) > tolerance.acceptUs ? "Off beat" : (offset > 0 ? "Late" : "Early")
            } else if !together { detail = "Bring the notes closer together" }
            else { detail = "On the beat" }
            return Landing(correct: correct, offsetUs: offset, onBeat: onBeat, together: together, detail: detail)
        }
    }
}
