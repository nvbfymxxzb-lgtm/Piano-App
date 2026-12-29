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
    /// The pedal stayed down through a change (or a release) it should have cleared.
    public var blurredChanges: Int
    /// The pedal went back down before the new chord sounded, catching the old harmony.
    public var earlyChanges: Int
    /// Lifted for the change but pressed again only well after the new chord.
    public var lateRepress: Int = 0
    /// Lifted for the change and not pressed again.
    public var noRepress: Int = 0
    /// Lifted where the music asks the pedal to stay down.
    public var liftedInHold: Int = 0
    /// Pressed again inside a release-only span, before the next pedal mark (review R11).
    public var repedalInRelease: Int = 0
    /// One code per problem, "kind:measureIndex" (kinds: blur, early, late, norepress, lifted), in playing order.
    public var details: [String]
    /// Measures where a change had a problem, in playing order.
    public var problemMeasures: [Int] = []

    public init(cleanChanges: Int = 0, blurredChanges: Int = 0, earlyChanges: Int = 0, details: [String] = []) {
        self.cleanChanges = cleanChanges; self.blurredChanges = blurredChanges; self.earlyChanges = earlyChanges; self.details = details
    }

    public var checkedChanges: Int { cleanChanges + blurredChanges + earlyChanges + lateRepress + noRepress + liftedInHold + repedalInRelease }
}

/// What the pedal should do at a marked moment (review T9). Unknown moments are not checked.
public enum PedalTask: String, Codable, Hashable, Sendable {
    /// Lift as the new harmony sounds and press again straight after: the usual legato pedal change.
    case clearAndRepedal
    /// Lift and stay up, as at a cadence or before a dry passage.
    case releaseOnly
    /// Keep the pedal down through this moment on purpose.
    case holdThrough
    case unknown
}

/// A moment the harmony changes, placed at the time the learner actually played the new chord.
public struct PedalChange: Hashable, Sendable {
    public var timeUs: Int64
    public var measureIndex: Int
    public var task: PedalTask
    public init(timeUs: Int64, measureIndex: Int, task: PedalTask = .clearAndRepedal) {
        self.timeUs = timeUs; self.measureIndex = measureIndex; self.task = task
    }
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
    /// The cue when nothing is known about the music's intent: no melody advice.
    public static func cue(for t: TechniqueReport) -> MusicalCue? { cue(for: t, intent: .unknown, bothHands: false) }

    /// Melody advice needs a known melody hand and both hands playing; legato advice needs a judged legato (see `measure`).
    public static func cue(for t: TechniqueReport, intent: MusicalIntent, bothHands: Bool) -> MusicalCue? {
        if let spread = t.timingSpreadMs, spread > 45 {
            return MusicalCue(kind: .evenPulse, message: "Aim for a steady pulse, like a clock ticking underneath the music. Some notes rushed and some dragged.")
        }
        if let sync = t.handSyncMs, sync > 40 {
            return MusicalCue(kind: .handsTogether, message: "Let the two hands land as one sound, so each chord and its bass note ring together.")
        }
        if bothHands, let balance = t.handBalance, let melody = intent.melody, melody != .none {
            // handBalance is right minus left; turn it into melody minus accompaniment.
            let melodyOver = melody == .right ? balance : -balance
            if melodyOver < -3 {
                let message = melody == .right
                    ? "Let the melody sing over the accompaniment, as if the left hand were a quiet band behind a singer."
                    : "The tune is in the left hand here: let it sing, with the right hand as a quiet band around it."
                return MusicalCue(kind: .melodyOnTop, message: message)
            }
        }
        if let held = t.heldFullShare, held < 0.7 {
            return MusicalCue(kind: .joinNotes, message: "Let the long notes ring for their full length before moving on; the music needs that space.")
        }
        if let share = t.legatoShare, share < 0.6 {
            return MusicalCue(kind: .joinNotes, message: "Let each note flow into the next, the way a singer joins words in a phrase.")
        }
        return nil
    }

    /// A written quarter note or longer, ties included, whatever the meter. Falls back to the click length
    /// only for attacks made without a written length.
    static func isLongNote(_ a: ExpectedAttack, timeline: PassageTimeline) -> Bool {
        if let written = a.writtenLength { return written >= Rational(1, 4) }
        guard timeline.beatTimesUs.count > 1 else { return a.durationUs >= 450_000 }
        return a.durationUs >= (timeline.beatTimesUs[1] - timeline.beatTimesUs[0]) * 9 / 10
    }

    /// Wait mode: for each played note (in score order), how much longer than written the music was taking around it.
    /// Nil for every note when the tempo was not steady enough to judge lengths: a stop, or neighbouring gaps that
    /// differ by more than half again from each other.
    static func waitModeScales(_ pairs: [(written: Int64, played: Int64)], events: [PerformanceEvent]) -> (Int) -> Double? {
        // One entry per distinct written onset (chords count once), with the earliest key of the chord.
        var onsets: [(written: Int64, played: Int64)] = []
        var groupOf: [Int] = []
        for pair in pairs {
            if let last = onsets.last, last.written == pair.written {
                onsets[onsets.count - 1].played = min(last.played, pair.played)
            } else { onsets.append(pair) }
            groupOf.append(onsets.count - 1)
        }
        guard flowedWithoutStopping(onsets.map { $0.played }, events: events) else { return { _ in nil } }
        var ratios: [Double] = []
        for (a, b) in zip(onsets, onsets.dropFirst()) {
            let written = b.written - a.written
            guard written > 0 else { ratios.append(.nan); continue }
            ratios.append(Double(b.played - a.played) / Double(written))
        }
        let valid = ratios.filter { $0.isFinite && $0 > 0 }
        guard valid.count >= 3 else { return { _ in nil } }
        let median = valid.sorted()[valid.count / 2]
        guard valid.allSatisfy({ $0 <= median * 1.5 && $0 >= median / 1.5 }) else { return { _ in nil } }
        let lastRatio = ratios.count - 1
        return { (index: Int) -> Double? in
            let g: Int = groupOf[index]
            // The gaps on either side of this note's onset, and one more each way.
            let lo: Int = max(0, g - 2), hi: Int = min(lastRatio, g + 1)
            var near: [Double] = []
            if lo <= hi { for k in lo...hi where ratios[k].isFinite && ratios[k] > 0 { near.append(ratios[k]) } }
            guard !near.isEmpty else { return median }
            return near.sorted()[near.count / 2]
        }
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
    ///
    /// Conservative by design (review T9): legato is judged only where the music asks for it (a slur, or a piece stated
    /// legato) and never across staccato, a slur end, a breath, a rest or a repeated key; "louder than the rest" is
    /// pointed out only when the piece is meant at one level; note lengths in wait mode are judged only against a
    /// steady local tempo, and "long note" means a written quarter or longer in any meter. Where the piece is stated
    /// `.mixed` (only slurred notes are joined), a slur's last note is left out of the lengths too: it is meant to end early.
    public static func measure(timeline: PassageTimeline, report: AttemptReport, events: [PerformanceEvent],
                               intent: MusicalIntent = .unknown) -> TechniqueReport {
        let attackById = Dictionary(uniqueKeysWithValues: timeline.attacks.map { ($0.id, $0) })
        let eventBySeq = Dictionary(events.map { ($0.seq, $0) }, uniquingKeysWith: { a, _ in a })
        struct Played { var attack: ExpectedAttack; var on: PerformanceEvent; var offUs: Int64? }
        /// Channels match when both are known and equal, or either is unknown (review R12).
        func sameChannel(_ a: Int?, _ b: Int?) -> Bool { a == nil || b == nil || a == b }
        var voices: [Played] = []
        for e in report.evaluations where [.hit, .onTime, .early, .late].contains(e.classification) {
            guard let id = e.expectedId, let a = attackById[id], let seq = e.observedSeqs.first, let on = eventBySeq[seq] else { continue }
            let off = events.first(where: { $0.type == .noteOff && $0.pitch == a.midi && sameChannel($0.channel, on.channel) && ($0.timeUs, $0.seq) > (on.timeUs, on.seq) })
            voices.append(Played(attack: a, on: on, offUs: off?.timeUs))
        }
        voices.sort { ($0.attack.timeUs, $0.attack.midi) < ($1.attack.timeUs, $1.attack.midi) }

        // Two voices can share a single key press. Measure its time and loudness once,
        // and its sound against the longer hold. MIDI cannot tell which hand played it.
        var played: [Played] = []
        played.reserveCapacity(voices.count)
        var shared: Set<Int64> = []
        for p in voices {
            if let last = played.last, last.on.seq == p.on.seq,
               last.attack.timeUs == p.attack.timeUs, last.attack.midi == p.attack.midi {
                if last.attack.hand != p.attack.hand { shared.insert(p.on.seq) }
                if p.attack.durationUs > last.attack.durationUs { played[played.count - 1] = p }
            } else {
                played.append(p)
            }
        }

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
        if intent.dynamics == .even, let vs = result.velocitySpread, let vm = result.meanVelocity, vs > 0 {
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
            // Keep both written lines intact so a shared note never creates a join across it.
            let line = voices.filter { $0.attack.hand == hand }
            var groups: [[Played]] = []
            for p in line {
                if let last = groups.last, last[0].attack.timeUs == p.attack.timeUs { groups[groups.count - 1].append(p) } else { groups.append([p]) }
            }
            for (a, b) in zip(groups, groups.dropFirst()) where a.count == 1 && b.count == 1 {
                guard !shared.contains(a[0].on.seq), !shared.contains(b[0].on.seq) else { continue }
                let first = a[0].attack
                // Only when the score has no rest between the two notes.
                guard first.timeUs + first.durationUs >= b[0].attack.timeUs, let off = a[0].offUs else { continue }
                // A repeated key must come up before it can sound again.
                guard first.midi != b[0].attack.midi else { continue }
                // Intended releases: staccato, the end of a slur, a breath.
                guard first.staccato != true, first.slur != .end, first.phraseEnd != true else { continue }
                // Joined only where asked: inside a slur, or a piece whose stated touch is legato.
                guard first.slur == .start || first.slur == .inside || intent.touch == .legato else { continue }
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
        let resets = events.filter { $0.type == .allNotesOff }.sorted { $0.timeUs < $1.timeUs }
        let disconnects = events.filter { $0.type == .disconnect }.map { $0.timeUs }.sorted()

        /// When did the note stop sounding (review R12)? The key lets go at the earliest of its key-up and an
        /// all-notes-off on its channel; a later key-up never extends it. If the sustain pedal is down then, the note
        /// sounds until the pedal lifts (all-notes-off honours sustain, as MIDI specifies). A disconnect ends what was
        /// observed: a note still sounding then is `.open(until:)`, its length known only to be at least that long.
        enum SoundingEnd { case at(Int64); case open(until: Int64) }
        func soundingEnd(onset: Int64, keyUp: Int64?, channel: Int?) -> SoundingEnd {
            let cut = disconnects.first { $0 > onset }
            let limit = cut ?? observationEnd
            let reset = resets.first { $0.timeUs > onset && sameChannel($0.channel, channel) }?.timeUs
            guard let up = [keyUp, reset].compactMap({ $0 }).filter({ $0 <= limit }).min() else { return .open(until: limit) }
            let downAtRelease = pedalTimeline.last(where: { $0.0 <= up })?.1 ?? false
            guard downAtRelease else { return .at(up) }
            if let pedalUp = pedalTimeline.first(where: { $0.0 > up && !$0.1 })?.0, pedalUp <= limit { return .at(pedalUp) }
            return .open(until: limit)
        }
        // How long each written length lasted as played. Rhythm mode follows the timeline (already at the practice tempo);
        // wait mode follows the learner, so it uses the local tempo around each note, and only when that tempo was steady.
        let localScale: (Int) -> Double? = report.mode == .rhythm ? { _ in 1 } : waitModeScales(played.map { ($0.attack.timeUs, $0.on.timeUs) }, events: events)
        var heldChecks = 0, heldOK = 0
        for (index, p) in played.enumerated() where p.attack.staccato != true && isLongNote(p.attack, timeline: timeline) {
            if intent.touch == .mixed && p.attack.slur == .end { continue }
            guard let scale = localScale(index) else { continue }
            let needed = Int64(Double(p.attack.durationUs) * scale) / 4 * 3
            let held: Bool
            switch soundingEnd(onset: p.on.timeUs, keyUp: p.offUs, channel: p.on.channel) {
            case .at(let end):
                held = end >= p.on.timeUs && end - p.on.timeUs >= needed
            case .open(let until):
                // Open-ended: count it only if the part we did observe already covers the length; otherwise it is unknown.
                guard until >= p.on.timeUs, until - p.on.timeUs >= needed else { continue }
                held = true
            }
            heldChecks += 1
            if held { heldOK += 1 }
            else if result.shortNoteMeasures.count < 3 && !result.shortNoteMeasures.contains(p.attack.measureIndex) {
                result.shortNoteMeasures.append(p.attack.measureIndex)
            }
        }
        if heldChecks >= 3 { result.heldFullShare = Double(heldOK) / Double(heldChecks) }

        let assigned = shared.isEmpty ? played : played.filter { !shared.contains($0.on.seq) }
        let right = assigned.filter { $0.attack.hand == .right }.compactMap { $0.on.velocity }.map(Double.init)
        let left = assigned.filter { $0.attack.hand == .left }.compactMap { $0.on.velocity }.map(Double.init)
        if !right.isEmpty && !left.isEmpty { result.handBalance = mean(right) - mean(left) }

        var syncs: [Double] = []
        for (_, together) in Dictionary(grouping: assigned, by: { $0.attack.timeUs }) {
            let r = together.filter { $0.attack.hand == .right }.map { Double($0.on.timeUs) }
            let l = together.filter { $0.attack.hand == .left }.map { Double($0.on.timeUs) }
            if !r.isEmpty && !l.isEmpty { syncs.append(abs(mean(r) - mean(l)) / 1000) }
        }
        if !syncs.isEmpty { result.handSyncMs = mean(syncs) }
        return result
    }

    /// Finds when the learner actually played each chord change of the score.
    /// Changes with no correctly played note are skipped: there is nothing to time the pedal against.
    /// `tasks` runs parallel to `changes`; missing entries mean `.clearAndRepedal`, the usual change on a new harmony.
    public static func pedalChanges(timeline: PassageTimeline, report: AttemptReport, events: [PerformanceEvent],
                                    changes: [ScorePosition], tasks: [PedalTask] = []) -> [PedalChange] {
        guard !changes.isEmpty else { return [] }
        var taskAt: [ScorePosition: PedalTask] = [:]
        for (i, c) in changes.enumerated() { taskAt[c] = i < tasks.count ? tasks[i] : .clearAndRepedal }
        let eventBySeq = Dictionary(events.map { ($0.seq, $0) }, uniquingKeysWith: { a, _ in a })
        let attackById = Dictionary(uniqueKeysWithValues: timeline.attacks.map { ($0.id, $0) })
        var earliest: [String: (Int64, Int, PedalTask)] = [:]   // "occurrence|position" -> (time, measure, task)
        for e in report.evaluations where [.hit, .onTime, .early, .late].contains(e.classification) {
            guard let id = e.expectedId, let a = attackById[id],
                  let task = taskAt[ScorePosition(measureIndex: a.measureIndex, onset: a.onsetInMeasure)],
                  let seq = e.observedSeqs.first, let on = eventBySeq[seq] else { continue }
            let key = "\(a.occurrenceIndex)|\(a.onsetInMeasure)"
            if let current = earliest[key], current.0 <= on.timeUs { continue }
            earliest[key] = (on.timeUs, a.measureIndex, task)
        }
        return earliest.values.sorted { $0.0 < $1.0 }.map { PedalChange(timeUs: $0.0, measureIndex: $0.1, task: $0.2) }
    }

    /// Pedal down/up moments. When the first pedal message is a lift, the pedal was already down when the
    /// recording started, so it counts as down from the beginning.
    static func pedalTransitions(_ events: [PerformanceEvent]) -> [(timeUs: Int64, down: Bool)] {
        let pedals = events.filter { $0.type == .pedal }.sorted { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }
        var down = false
        var out: [(timeUs: Int64, down: Bool)] = []
        if let first = pedals.first, (first.pedalValue ?? 0) < 64 { down = true; out.append((Int64.min, true)) }
        for e in pedals {
            let now = (e.pedalValue ?? 0) >= 64
            if now != down { out.append((e.timeUs, now)); down = now }
        }
        return out
    }

    /// The lift must come within this window around the new chord.
    static let liftBeforeUs: Int64 = 150_000, liftAfterUs: Int64 = 300_000
    /// A re-press this far before the chord catches the old harmony.
    static let earlyCatchUs: Int64 = 20_000

    /// Checks each marked moment against what the pedal did, naming the measures that went wrong.
    /// Moments with an unknown task, and moments where the pedal was already up with nothing to change, are not checked.
    /// `passageEndUs` bounds a release-only span when no later pedal mark does; without it, and without enough of the
    /// recording to see the span through, a release-only moment is unknown (review R11).
    public static func pedal(changes: [PedalChange], events: [PerformanceEvent], passageEndUs: Int64? = nil) -> PedalReport {
        let transitions = pedalTransitions(events)
        let observationEnd = events.map { $0.timeUs }.max() ?? Int64.min
        func isDown(at t: Int64) -> Bool { transitions.last(where: { $0.timeUs <= t })?.down ?? false }
        var report = PedalReport()
        let ordered = changes.sorted { $0.timeUs < $1.timeUs }
        for (i, c) in ordered.enumerated() {
            let t = c.timeUs
            let next = ordered[(i + 1)...].first { $0.timeUs > t }?.timeUs
            let lift = transitions.first { !$0.down && $0.timeUs >= t - liftBeforeUs && $0.timeUs <= t + liftAfterUs }
            let downBefore = isDown(at: t - liftBeforeUs)
            var problem: String?
            switch c.task {
            case .unknown:
                continue
            case .clearAndRepedal:
                guard let lift else {
                    guard downBefore else { continue }   // already up: nothing to time against
                    report.blurredChanges += 1; problem = "blur"; break
                }
                // A clean change presses again soon after the chord: within 0.8 s, or half way to the next change.
                let bound = max(250_000, min(800_000, ((next ?? t + 1_600_000) - t) / 2))
                let press = transitions.first { $0.down && $0.timeUs > lift.timeUs }
                if let press, press.timeUs < t - earlyCatchUs { report.earlyChanges += 1; problem = "early" }
                else if let press, press.timeUs <= t + bound { report.cleanChanges += 1 }
                else if let press, next.map({ press.timeUs < $0 }) ?? true { report.lateRepress += 1; problem = "late" }
                else { report.noRepress += 1; problem = "norepress" }
            case .releaseOnly:
                guard lift != nil || !downBefore else { report.blurredChanges += 1; problem = "blur"; break }
                // The pedal stays up until the next pedal mark (a re-press at that mark is fine) or the passage end.
                let upFrom = lift?.timeUs ?? t
                let spanEnd = next.map { $0 - liftBeforeUs } ?? passageEndUs
                if let press = transitions.first(where: { $0.down && $0.timeUs > upFrom }), spanEnd.map({ press.timeUs < $0 }) ?? true {
                    report.repedalInRelease += 1; problem = "repedal"
                } else if let spanEnd, observationEnd >= spanEnd {
                    report.cleanChanges += 1
                } else {
                    continue   // the recording stops before the span ends: unknown
                }
            case .holdThrough:
                if lift != nil { report.liftedInHold += 1; problem = "lifted" }
                else if downBefore { report.cleanChanges += 1 }
                else { continue }   // pedal not in use here: nothing to say
            }
            if let problem { report.problemMeasures.append(c.measureIndex); report.details.append("\(problem):\(c.measureIndex)") }
        }
        return report
    }

    /// The sentence for one kind of pedal problem. Worded as what can be heard, without claiming more than the keys show.
    public static func pedalAdvice(_ kind: String) -> String {
        switch kind {
        case "blur": return "the pedal stayed down through the change, so the two harmonies can run together."
        case "early": return "the pedal went back down before the new chord sounded, so the old harmony can carry into it."
        case "late": return "the pedal came back down late, so the new chord was dry for a moment."
        case "norepress": return "the pedal lifted for the change but did not go back down."
        case "lifted": return "the pedal lifted where the music asks it to stay down."
        case "repedal": return "the pedal went down again where the music asks it to stay up."
        default: return "the pedal change did not match the music."
        }
    }

    /// True when the attempt contains any pedal movement at all.
    public static func usedPedal(_ events: [PerformanceEvent]) -> Bool {
        events.contains { $0.type == .pedal && ($0.pedalValue ?? 0) >= 64 }
    }

    /// Checks clear-and-repedal changes at the given times (legacy entry point; see `pedal(changes:events:)`).
    public static func pedal(changeTimesUs: [Int64], events: [PerformanceEvent]) -> PedalReport {
        pedal(changes: changeTimesUs.enumerated().map { PedalChange(timeUs: $0.element, measureIndex: $0.offset) }, events: events)
    }
}
