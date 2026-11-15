import Foundation
import MusicModel

/// Measurements of how a passage was played, taken from the key and pedal events.
/// These describe the sound that was produced. They say nothing about posture, hand shape or fingering.
public struct TechniqueReport: Codable, Hashable, Sendable {
    /// Spread of timing errors in milliseconds (standard deviation). Lower is more even.
    public var timingSpreadMs: Double?
    /// Spread of key velocities (standard deviation, MIDI units 1–127). Lower is more even.
    public var velocitySpread: Double?
    public var meanVelocity: Double?
    /// Mean overlap between one note's release and the next note's start, in milliseconds.
    /// Positive means the notes join (legato); negative means a gap.
    public var legatoOverlapMs: Double?
    /// Share of note-to-note joins with no gap.
    public var legatoShare: Double?
    /// Mean velocity of the right hand minus the left hand. Positive means the right hand sings out.
    public var handBalance: Double?
    /// Mean gap in milliseconds between the hands when they should play together.
    public var handSyncMs: Double?
    /// Share of long notes (a quarter note or longer) held for at least three quarters of their written length,
    /// counting the pedal as holding them. Nil when the passage has fewer than three long notes.
    public var heldFullShare: Double?
    /// Measures where a long note was let go too early, in playing order (at most three).
    public var shortNoteMeasures: [Int] = []
    /// Notes whose timing or loudness stands out, as match keys with a short reason.
    public var outliers: [Outlier]

    public struct Outlier: Codable, Hashable, Sendable {
        public var matchKey: String
        public var measureIndex: Int
        public var reason: String
    }
}

/// A single suggestion about the sound of the last run, worded as the musical result to aim for.
public struct MusicalCue: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case evenPulse, melodyOnTop, joinNotes, handsTogether }
    public var kind: Kind
    public var message: String
}

public struct PedalReport: Codable, Hashable, Sendable {
    public var cleanChanges: Int
    public var blurredChanges: Int
    public var earlyChanges: Int
    public var details: [String]
    /// Measures where a change was blurred or early, in playing order.
    public var problemMeasures: [Int] = []

    public var checkedChanges: Int { cleanChanges + blurredChanges + earlyChanges }
}

/// A moment the harmony changes, placed at the time the learner actually played the new chord.
public struct PedalChange: Hashable, Sendable {
    public var timeUs: Int64
    public var measureIndex: Int
    public init(timeUs: Int64, measureIndex: Int) { self.timeUs = timeUs; self.measureIndex = measureIndex }
}

public enum TechniqueMetrics {
    static func mean(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count) }
    static func stdev(_ v: [Double]) -> Double {
        guard v.count > 1 else { return 0 }
        let m = mean(v)
        return (v.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(v.count)).squareRoot()
    }

    /// Picks at most one thing to listen for next time, from a clean run's measurements.
    /// The wording describes the sound, not the body; thresholds are starting points to tune on a real piano.
    public static func cue(for t: TechniqueReport, melodyInRightHand: Bool = true) -> MusicalCue? {
        if let spread = t.timingSpreadMs, spread > 45 {
            return MusicalCue(kind: .evenPulse, message: "Aim for a steady pulse, like a clock ticking underneath the music. Some notes rushed and some dragged.")
        }
        if let sync = t.handSyncMs, sync > 40 {
            return MusicalCue(kind: .handsTogether, message: "Let the two hands land as one sound, so each chord and its bass note ring together.")
        }
        if melodyInRightHand, let balance = t.handBalance, balance < -3 {
            return MusicalCue(kind: .melodyOnTop, message: "Let the melody sing over the accompaniment, as if the left hand were a quiet band behind a singer.")
        }
        if let held = t.heldFullShare, held < 0.7 {
            return MusicalCue(kind: .joinNotes, message: "Let the long notes ring for their full length before moving on; the music needs that space.")
        }
        if let share = t.legatoShare, share < 0.6 {
            return MusicalCue(kind: .joinNotes, message: "Let each note flow into the next, the way a singer joins words in a phrase.")
        }
        return nil
    }

    /// In wait mode the music stops for you, so timing evenness only means something when you did not stop:
    /// no disconnect, and no gap between notes longer than three times the usual gap.
    static func flowedWithoutStopping(_ onsets: [Int64], events: [PerformanceEvent]) -> Bool {
        if events.contains(where: { $0.type == .disconnect }) { return false }
        let sorted = onsets.sorted()
        let gaps = zip(sorted, sorted.dropFirst()).map { $1 - $0 }.filter { $0 > 30_000 }   // ignore notes of one chord
        guard gaps.count >= 3 else { return false }
        let median = gaps.sorted()[gaps.count / 2]
        return gaps.allSatisfy { $0 <= median * 3 }
    }

    /// Measures a graded attempt. Only notes that were matched to the score are used.
    public static func measure(timeline: PassageTimeline, report: AttemptReport, events: [PerformanceEvent]) -> TechniqueReport {
        let attackById = Dictionary(uniqueKeysWithValues: timeline.attacks.map { ($0.id, $0) })
        let eventBySeq = Dictionary(events.map { ($0.seq, $0) }, uniquingKeysWith: { a, _ in a })
        struct Played { var attack: ExpectedAttack; var on: PerformanceEvent; var offUs: Int64? }
        var played: [Played] = []
        for e in report.evaluations where [.hit, .onTime, .early, .late].contains(e.classification) {
            guard let id = e.expectedId, let a = attackById[id], let seq = e.observedSeqs.first, let on = eventBySeq[seq] else { continue }
            let off = events.first(where: { $0.type == .noteOff && $0.pitch == a.midi && ($0.timeUs, $0.seq) > (on.timeUs, on.seq) })
            played.append(Played(attack: a, on: on, offUs: off?.timeUs))
        }
        played.sort { ($0.attack.timeUs, $0.attack.midi) < ($1.attack.timeUs, $1.attack.midi) }

        var result = TechniqueReport(outliers: [])
        guard played.count >= 2 else { return result }

        let velocities = played.compactMap { $0.on.velocity }.map(Double.init)
        if !velocities.isEmpty {
            result.meanVelocity = mean(velocities)
            result.velocitySpread = stdev(velocities)
        }

        var errorsMs: [Double] = []
        if report.mode == .rhythm {
            errorsMs = played.map { Double($0.on.timeUs - $0.attack.timeUs) / 1000 }
        } else if let first = played.first, let last = played.last, last.attack.timeUs > first.attack.timeUs, flowedWithoutStopping(played.map { $0.on.timeUs }, events: events) {
            // Wait mode has no fixed beat: compare against the learner's own average speed.
            let scale = Double(last.on.timeUs - first.on.timeUs) / Double(last.attack.timeUs - first.attack.timeUs)
            errorsMs = played.map {
                (Double($0.on.timeUs - first.on.timeUs) - Double($0.attack.timeUs - first.attack.timeUs) * scale) / 1000
            }
        }
        if !errorsMs.isEmpty {
            let spread = stdev(errorsMs)
            result.timingSpreadMs = spread
            let m = mean(errorsMs)
            for (p, err) in zip(played, errorsMs) where spread > 0 && abs(err - m) > max(2 * spread, 40) {
                result.outliers.append(.init(matchKey: p.attack.matchKey, measureIndex: p.attack.measureIndex,
                                             reason: err > m ? "late" : "early"))
            }
        }
        if let vs = result.velocitySpread, let vm = result.meanVelocity, vs > 0 {
            for p in played {
                guard let v = p.on.velocity else { continue }
                if Double(v) - vm > max(2 * vs, 20) {
                    result.outliers.append(.init(matchKey: p.attack.matchKey, measureIndex: p.attack.measureIndex, reason: "louder"))
                }
            }
        }

        // Legato: within each hand, from each single note to the next single note.
        var overlaps: [Double] = []
        for hand in [Hand.right, Hand.left] {
            let line = played.filter { $0.attack.hand == hand }
            var groups: [[Played]] = []
            for p in line {
                if let last = groups.last, last[0].attack.timeUs == p.attack.timeUs { groups[groups.count - 1].append(p) } else { groups.append([p]) }
            }
            for (a, b) in zip(groups, groups.dropFirst()) where a.count == 1 && b.count == 1 {
                // Only when the score has no rest between the two notes.
                guard a[0].attack.timeUs + a[0].attack.durationUs >= b[0].attack.timeUs, let off = a[0].offUs else { continue }
                overlaps.append(Double(off - b[0].on.timeUs) / 1000)
            }
        }
        if !overlaps.isEmpty {
            result.legatoOverlapMs = mean(overlaps)
            result.legatoShare = Double(overlaps.filter { $0 >= 0 }.count) / Double(overlaps.count)
        }

        // Note lengths: when was each long note released, by the key or by the pedal, whichever was later?
        let pedalTimeline: [(Int64, Bool)] = {
            var down = false
            var out: [(Int64, Bool)] = []
            for e in events.sorted(by: { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }) where e.type == .pedal {
                let now = (e.pedalValue ?? 0) >= 64
                if now != down { out.append((e.timeUs, now)); down = now }
            }
            return out
        }()
        // The recording's last moment. Nothing after it was observed, so nothing after it is assumed.
        let observationEnd = events.map { $0.timeUs }.max() ?? 0
        let releaseAll = events.filter { $0.type == .allNotesOff || $0.type == .disconnect }.map { $0.timeUs }.sorted()

        /// When did the note stop sounding? Nil when it was still sounding (key or pedal) when the recording ended:
        /// the length is then known only to be at least `observationEnd - onset`.
        enum SoundingEnd { case at(Int64); case stillSoundingAtEnd }
        func soundingEnd(onset: Int64, keyUp: Int64?) -> SoundingEnd {
            let releaseByReset = releaseAll.first { $0 > onset }
            guard let up = keyUp ?? releaseByReset else { return .stillSoundingAtEnd }
            let downAtRelease = pedalTimeline.last(where: { $0.0 <= up })?.1 ?? false
            guard downAtRelease else { return .at(up) }
            if let pedalUp = pedalTimeline.first(where: { $0.0 > up && !$0.1 })?.0 { return .at(pedalUp) }
            if let reset = releaseAll.first(where: { $0 > up }) { return .at(reset) }
            return .stillSoundingAtEnd
        }
        let quarterUs: Int64 = {
            guard timeline.beatTimesUs.count > 1 else { return 500_000 }
            return timeline.beatTimesUs[1] - timeline.beatTimesUs[0]
        }()
        var heldChecks = 0, heldOK = 0
        for p in played where p.attack.durationUs >= quarterUs * 9 / 10 {
            let needed = p.attack.durationUs / 4 * 3
            let held: Bool
            switch soundingEnd(onset: p.on.timeUs, keyUp: p.offUs) {
            case .at(let end):
                held = end >= p.on.timeUs && end - p.on.timeUs >= needed
            case .stillSoundingAtEnd:
                // Open-ended: count it only if the part we did observe already covers the length; otherwise it is unknown.
                guard observationEnd >= p.on.timeUs, observationEnd - p.on.timeUs >= needed else { continue }
                held = true
            }
            heldChecks += 1
            if held { heldOK += 1 }
            else if result.shortNoteMeasures.count < 3 && !result.shortNoteMeasures.contains(p.attack.measureIndex) {
                result.shortNoteMeasures.append(p.attack.measureIndex)
            }
        }
        if heldChecks >= 3 { result.heldFullShare = Double(heldOK) / Double(heldChecks) }

        let right = played.filter { $0.attack.hand == .right }.compactMap { $0.on.velocity }.map(Double.init)
        let left = played.filter { $0.attack.hand == .left }.compactMap { $0.on.velocity }.map(Double.init)
        if !right.isEmpty && !left.isEmpty { result.handBalance = mean(right) - mean(left) }

        var syncs: [Double] = []
        for (_, together) in Dictionary(grouping: played, by: { $0.attack.timeUs }) {
            let r = together.filter { $0.attack.hand == .right }.map { Double($0.on.timeUs) }
            let l = together.filter { $0.attack.hand == .left }.map { Double($0.on.timeUs) }
            if !r.isEmpty && !l.isEmpty { syncs.append(abs(mean(r) - mean(l)) / 1000) }
        }
        if !syncs.isEmpty { result.handSyncMs = mean(syncs) }
        return result
    }

    /// Finds when the learner actually played each chord change of the score.
    /// Changes with no correctly played note are skipped: there is nothing to time the pedal against.
    public static func pedalChanges(timeline: PassageTimeline, report: AttemptReport, events: [PerformanceEvent],
                                    changes: [ScorePosition]) -> [PedalChange] {
        guard !changes.isEmpty else { return [] }
        let wanted = Set(changes)
        let eventBySeq = Dictionary(events.map { ($0.seq, $0) }, uniquingKeysWith: { a, _ in a })
        let attackById = Dictionary(uniqueKeysWithValues: timeline.attacks.map { ($0.id, $0) })
        var earliest: [String: (Int64, Int)] = [:]   // "occurrence|position" -> (time, measure)
        for e in report.evaluations where [.hit, .onTime, .early, .late].contains(e.classification) {
            guard let id = e.expectedId, let a = attackById[id], wanted.contains(ScorePosition(measureIndex: a.measureIndex, onset: a.onsetInMeasure)),
                  let seq = e.observedSeqs.first, let on = eventBySeq[seq] else { continue }
            let key = "\(a.occurrenceIndex)|\(a.onsetInMeasure)"
            if let current = earliest[key], current.0 <= on.timeUs { continue }
            earliest[key] = (on.timeUs, a.measureIndex)
        }
        return earliest.values.sorted { $0.0 < $1.0 }.map { PedalChange(timeUs: $0.0, measureIndex: $0.1) }
    }

    /// Checks pedal changes against chord changes, naming the measures that went wrong.
    public static func pedal(changes: [PedalChange], events: [PerformanceEvent]) -> PedalReport {
        var report = pedal(changeTimesUs: changes.map { $0.timeUs }, events: events)
        report.details = []
        for change in changes {
            let single = pedal(changeTimesUs: [change.timeUs], events: events)
            if single.blurredChanges > 0 { report.problemMeasures.append(change.measureIndex); report.details.append("blur:\(change.measureIndex)") }
            else if single.earlyChanges > 0 { report.problemMeasures.append(change.measureIndex); report.details.append("early:\(change.measureIndex)") }
        }
        return report
    }

    /// True when the attempt contains any pedal movement at all.
    public static func usedPedal(_ events: [PerformanceEvent]) -> Bool {
        events.contains { $0.type == .pedal && ($0.pedalValue ?? 0) >= 64 }
    }

    /// Checks pedal changes against the moments the harmony changes.
    /// A clean change lifts the pedal at or just after the new chord and presses it again.
    public static func pedal(changeTimesUs: [Int64], events: [PerformanceEvent]) -> PedalReport {
        var transitions: [(Int64, Bool)] = []
        var down = false
        for e in events.sorted(by: { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }) where e.type == .pedal {
            let now = (e.pedalValue ?? 0) >= 64
            if now != down { transitions.append((e.timeUs, now)); down = now }
        }
        var report = PedalReport(cleanChanges: 0, blurredChanges: 0, earlyChanges: 0, details: [])
        for (i, t) in changeTimesUs.enumerated() {
            let lifts = transitions.filter { !$0.1 && $0.0 >= t - 150_000 && $0.0 <= t + 300_000 }
            guard let lift = lifts.first else {
                let heldThrough = transitions.last(where: { $0.0 < t - 150_000 })?.1 ?? false
                if heldThrough { report.blurredChanges += 1; report.details.append("Change \(i + 1): pedal held through, harmonies blur") }
                continue
            }
            let press = transitions.first(where: { $0.1 && $0.0 > lift.0 })
            if let press, press.0 < t - 20_000 {
                report.earlyChanges += 1
                report.details.append("Change \(i + 1): pedal back down before the new chord sounded")
            } else {
                report.cleanChanges += 1
            }
        }
        return report
    }
}
