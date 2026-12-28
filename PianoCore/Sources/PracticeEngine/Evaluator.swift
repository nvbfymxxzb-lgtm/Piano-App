import Foundation
import MusicModel

/// Time windows used for grading. All values are starting points to tune on a real piano.
public struct Tolerances: Codable, Hashable, Sendable {
    public static let version = "tol-1"
    /// Longest gap between the first and last note of a chord in strict mode.
    public var chordSpreadUs: Int64 = 120_000
    /// A note further than this from its expected time does not count as that note.
    public var acceptUs: Int64 = 200_000
    /// A note within this distance counts as on time.
    public var onTimeUs: Int64 = 75_000
    public var strictChords = true
    /// Measured delay of the input, subtracted from every played note in rhythm mode.
    public var calibrationOffsetUs: Int64 = 0
    /// Wrong notes on one chord before the app shows a hint.
    public var hintAfterWrongNotes = 3

    public init() {}
}

public enum Classification: String, Codable, Sendable {
    case hit          // wait mode: right note
    case onTime, early, late
    case missed, extra, wrongPitch, excluded
}

public enum ExclusionReason: String, Codable, Sendable {
    case unsupportedSpan, inputDisconnected, otherHand
    /// The learner tapped the music and went back past this note, so it is not scored.
    case rewound
    /// A key played for a note an easier version leaves out (greyed on the music): neither a mistake nor credit.
    case leftOut
}

public struct Evaluation: Codable, Hashable, Sendable {
    public var expectedId: String?
    public var observedSeqs: [Int64]
    public var classification: Classification
    public var onsetErrorUs: Int64?
    public var expectedMidi: Int?
    public var playedMidi: Int?
    public var octaveError: Bool
    public var measureIndex: Int?
    public var matchKey: String?
    public var excludedReason: ExclusionReason?
    public var note: String?

    public init(expectedId: String? = nil, observedSeqs: [Int64] = [], classification: Classification, onsetErrorUs: Int64? = nil,
                expectedMidi: Int? = nil, playedMidi: Int? = nil, octaveError: Bool = false, measureIndex: Int? = nil,
                matchKey: String? = nil, excludedReason: ExclusionReason? = nil, note: String? = nil) {
        self.expectedId = expectedId; self.observedSeqs = observedSeqs; self.classification = classification
        self.onsetErrorUs = onsetErrorUs; self.expectedMidi = expectedMidi; self.playedMidi = playedMidi
        self.octaveError = octaveError; self.measureIndex = measureIndex; self.matchKey = matchKey
        self.excludedReason = excludedReason; self.note = note
    }
}

/// The outcome of one attempt.
/// - `pass` / `fail`: graded.
/// - `interrupted`: the piano disconnected during an in-time run, or a wait-mode run is still disconnected. Never graded,
///   never counted in progress, reviews or mastery; the recording keeps every note played before the drop.
/// - `inconclusive`: too little of the passage could be graded (for example unsupported notation). Never counted either.
/// Stopping a run with the Stop button records nothing at all.
public enum AttemptResult: String, Codable, Sendable {
    case pass, fail, inconclusive, interrupted
    /// Pass or fail. Only graded runs count in progress, reviews and mastery.
    public var isGraded: Bool { self == .pass || self == .fail }
}

/// The words every screen uses for a result, so the summary, progress and lessons never disagree.
public struct RunLabel: Equatable, Sendable {
    public let title: String
    /// Short separate facts: notes, timing, hints.
    public let facts: [String]

    public init(_ r: AttemptReport) {
        switch r.result {
        case .interrupted: title = "Stopped: the piano disconnected"
        case .inconclusive: title = r.rewound ? "Practice only: you went back" : "Could not grade this run"
        case .fail: title = "Not yet"
        case .pass:
            if r.isErrorFree { title = "No mistakes" }
            else if r.mistakeCount == 0 { title = "Passed, with hints" }
            else { title = "Passed, with \(r.mistakeCount) slip\(r.mistakeCount == 1 ? "" : "s")" }
        }
        var f: [String] = []
        if r.result.isGraded {
            f.append("\(r.matchedCount) of \(r.scoredCount) notes right")
            if r.mistakeCount > 0 { f.append("\(r.mistakeCount) mistake\(r.mistakeCount == 1 ? "" : "s") (missed, wrong or extra notes)") }
            if r.mode == .rhythm { f.append("\(r.onTimeCount) of \(r.matchedCount) on the beat") }
            if r.assisted { f.append("Used hints") }
        }
        facts = f
    }
}

/// The grade for one run through a passage.
public struct AttemptReport: Codable, Hashable, Sendable {
    public var mode: PracticeMode
    public var evaluations: [Evaluation]
    public var scoredCount: Int
    public var matchedCount: Int
    public var missedCount: Int
    public var extraCount: Int
    public var wrongCount: Int
    public var onTimeCount: Int
    public var excludedCount: Int
    public var assisted: Bool
    public var result: AttemptResult
    /// Measures with the most mistakes, worst first.
    public var troubleMeasures: [Int]
    public var meanOnsetErrorUs: Int64?
    /// The learner tapped the music and resumed earlier. The run is practice only: not graded, not a clean play-through.
    /// Omitted from saved JSON when false, so recordings made before this existed still match.
    public var rewound: Bool

    public init(mode: PracticeMode, evaluations: [Evaluation], scoredCount: Int, matchedCount: Int, missedCount: Int, extraCount: Int,
                wrongCount: Int, onTimeCount: Int, excludedCount: Int, assisted: Bool, result: AttemptResult, troubleMeasures: [Int],
                meanOnsetErrorUs: Int64?, rewound: Bool = false) {
        self.mode = mode; self.evaluations = evaluations; self.scoredCount = scoredCount; self.matchedCount = matchedCount
        self.missedCount = missedCount; self.extraCount = extraCount; self.wrongCount = wrongCount; self.onTimeCount = onTimeCount
        self.excludedCount = excludedCount; self.assisted = assisted; self.result = result; self.troubleMeasures = troubleMeasures
        self.meanOnsetErrorUs = meanOnsetErrorUs; self.rewound = rewound
    }

    enum CodingKeys: String, CodingKey {
        case mode, evaluations, scoredCount, matchedCount, missedCount, extraCount, wrongCount, onTimeCount
        case excludedCount, assisted, result, troubleMeasures, meanOnsetErrorUs, rewound
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decode(PracticeMode.self, forKey: .mode)
        evaluations = try c.decode([Evaluation].self, forKey: .evaluations)
        scoredCount = try c.decode(Int.self, forKey: .scoredCount)
        matchedCount = try c.decode(Int.self, forKey: .matchedCount)
        missedCount = try c.decode(Int.self, forKey: .missedCount)
        extraCount = try c.decode(Int.self, forKey: .extraCount)
        wrongCount = try c.decode(Int.self, forKey: .wrongCount)
        onTimeCount = try c.decode(Int.self, forKey: .onTimeCount)
        excludedCount = try c.decode(Int.self, forKey: .excludedCount)
        assisted = try c.decode(Bool.self, forKey: .assisted)
        result = try c.decode(AttemptResult.self, forKey: .result)
        troubleMeasures = try c.decode([Int].self, forKey: .troubleMeasures)
        meanOnsetErrorUs = try c.decodeIfPresent(Int64.self, forKey: .meanOnsetErrorUs)
        rewound = try c.decodeIfPresent(Bool.self, forKey: .rewound) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(mode, forKey: .mode)
        try c.encode(evaluations, forKey: .evaluations)
        try c.encode(scoredCount, forKey: .scoredCount)
        try c.encode(matchedCount, forKey: .matchedCount)
        try c.encode(missedCount, forKey: .missedCount)
        try c.encode(extraCount, forKey: .extraCount)
        try c.encode(wrongCount, forKey: .wrongCount)
        try c.encode(onTimeCount, forKey: .onTimeCount)
        try c.encode(excludedCount, forKey: .excludedCount)
        try c.encode(assisted, forKey: .assisted)
        try c.encode(result, forKey: .result)
        try c.encode(troubleMeasures, forKey: .troubleMeasures)
        try c.encodeIfPresent(meanOnsetErrorUs, forKey: .meanOnsetErrorUs)
        if rewound { try c.encode(true, forKey: .rewound) }
    }

    public var accuracy: Double { scoredCount == 0 ? 0 : Double(matchedCount) / Double(scoredCount) }

    /// Missed, wrong and extra notes. Timing is reported separately.
    public var mistakeCount: Int { missedCount + wrongCount + extraCount }
    /// Graded and passed with no missed, wrong or extra notes and no hints. A forgiving pass with a slip is not error-free.
    public var isErrorFree: Bool { result == .pass && mistakeCount == 0 && !assisted }
    /// In rhythm mode: every played note landed inside the on-time window. Always true in wait mode.
    public var allOnTime: Bool { mode == .wait || onTimeCount == matchedCount }
    public var onTimeShare: Double { matchedCount == 0 ? 0 : Double(onTimeCount) / Double(matchedCount) }
}

public enum Evaluator {
    /// eval-2 (December 8, 2026): a slip or two passes in In time too (`slipAllowance`), and Wait for me allows two
    /// stray keys from 20 notes up (was one). eval-1 recordings replay with the eval-1 rule, so they keep their grade.
    /// eval-3 (December 16, 2026, audit finding 1): keys pressed during an In time count-in, before the first notes'
    /// acceptance window, are not graded, as they already were not after a tap back to an earlier bar. Before, a chord
    /// found during the count-in made a perfect run "Not yet". eval-1 and eval-2 recordings replay with their own rule.
    /// eval-4: grade one strike per physical key and set aside played notes of ungraded bars.
    public static let version = "eval-4"

    static func gradesPhysicalKeys(_ grader: String) -> Bool {
        grader != "eval-1" && grader != "eval-2" && grader != "eval-3"
    }

    /// Whether keys pressed during the count-in at the start of an In time run are left out (eval-3 and later). The
    /// recordings of earlier graders counted them as extra notes, and replay that way, so they keep their grade.
    public static func ignoresCountIn(grader: String) -> Bool { grader != "eval-1" && grader != "eval-2" }

    /// Missed or wrong notes an In time run may have and still pass, and the least stray keys a Wait for me run may
    /// have: one for a passage under 20 notes, else two, or one per 100 notes in a long piece. A pass with slips is
    /// never "No mistakes", and a review passed with slips does not move further out (`SongProgress.recordFullRun`).
    public static func slipAllowance(scoredNotes n: Int) -> Int { n < 20 ? 1 : max(2, n / 100) }

    /// Applies the pass rule to a set of evaluations.
    /// `rewound`: the learner tapped the music and resumed earlier. The notes after the jump are still listed,
    /// but the run is not graded. A straight play-through is the only run that can pass.
    /// `grader`: the version whose pass rule applies; a recording replays with the version it was made with.
    static func report(mode: PracticeMode, evaluations: [Evaluation], assisted: Bool, interrupted: Bool = false, rewound: Bool = false,
                       grader: String = Evaluator.version, secondaryIDs: Set<String> = []) -> AttemptReport {
        // Keep per-voice hits for the music, but count timing, slips and pass thresholds once per key.
        let physical = secondaryIDs.isEmpty ? evaluations : evaluations.filter {
            guard let id = $0.expectedId else { return true }
            return !secondaryIDs.contains(id)
        }
        let expected = physical.filter { $0.expectedId != nil }
        let excluded = expected.filter { $0.classification == .excluded }.count
        let scored = expected.count - excluded
        let matched = expected.filter { [.hit, .onTime, .early, .late].contains($0.classification) }.count
        let missed = expected.filter { $0.classification == .missed }.count
        let wrong = physical.filter { $0.classification == .wrongPitch }.count
        let extra = physical.filter { $0.classification == .extra }.count
        let onTime = expected.filter { $0.classification == .onTime || $0.classification == .hit }.count
        let errors = physical.compactMap { e -> Int64? in
            [.onTime, .early, .late].contains(e.classification) ? e.onsetErrorUs : nil
        }
        let mean = errors.isEmpty ? nil : errors.reduce(0, +) / Int64(errors.count)

        var result: AttemptResult
        if interrupted {
            result = .interrupted
        } else if rewound {
            // Even a short jump leaves most of a long piece inside the graded window, so the usual
            // "too much excluded" rule would still let it pass. Any jump means it is not a full run.
            result = .inconclusive
        } else if expected.isEmpty || Double(excluded) > 0.10 * Double(expected.count) {
            result = .inconclusive
        } else {
            let fivePercent = Int((0.05 * Double(scored)).rounded(.down))
            let ok: Bool
            if grader == "eval-1" {
                // The rule recordings before eval-2 were graded with: In time allowed no missed or wrong note.
                let extraLimit = max(1, fivePercent)
                let stray = mode == .wait ? extra + wrong : extra
                ok = matched == scored && stray <= extraLimit
                    && (mode == .wait || (wrong == 0 && Double(onTime) >= 0.8 * Double(max(matched, 1))))
            } else if mode == .wait {
                // Wrong notes never advance the music, so they count with the extra keys.
                ok = matched == scored && extra + wrong <= max(slipAllowance(scoredNotes: scored), fivePercent)
            } else {
                // In time: a slip or two (missed or wrong notes) still passes; extra keys keep their own 5% allowance.
                ok = missed + wrong <= slipAllowance(scoredNotes: scored) && extra <= max(1, fivePercent)
                    && Double(onTime) >= 0.8 * Double(max(matched, 1))
            }
            result = ok ? .pass : .fail
        }

        var tally: [Int: Int] = [:]
        for e in physical where [.missed, .wrongPitch, .extra, .early, .late].contains(e.classification) {
            if let m = e.measureIndex { tally[m, default: 0] += (e.classification == .early || e.classification == .late) ? 1 : 2 }
        }
        let trouble = tally.sorted { ($0.value, -$0.key) > ($1.value, -$1.key) }.map { $0.key }

        return AttemptReport(mode: mode, evaluations: evaluations, scoredCount: scored, matchedCount: matched, missedCount: missed,
                             extraCount: extra, wrongCount: wrong, onTimeCount: onTime, excludedCount: excluded,
                             assisted: assisted, result: result, troubleMeasures: trouble, meanOnsetErrorUs: mean, rewound: rewound)
    }
}

/// Notes that begin at the same moment and must be played together.
public struct OnsetGroup: Hashable, Sendable {
    public var index: Int
    public var timeUs: Int64
    public var attacks: [ExpectedAttack]
    public var pitches: Set<Int> { Set(attacks.map { $0.midi }) }
    public var measureIndex: Int { attacks.first?.measureIndex ?? 0 }
}

public enum WaitFeedback: Equatable, Sendable {
    case ignored
    case correct(midi: Int, groupComplete: Bool)
    case wrong(midi: Int, octaveError: Bool)
    case otherHand(midi: Int)
    /// A note the easier version leaves out, played near where it is written: set aside, not a mistake.
    case leftOut(midi: Int)
    case chordTooSpread(midi: Int)
    case paused
    case finished
}

/// Wait mode: the music stands still until the right notes are played.
public struct WaitModeSession: Sendable {
    public let groups: [OnsetGroup]
    public let tolerances: Tolerances
    let otherHand: [ExpectedAttack]
    let skipped: [ExpectedAttack]
    /// Notes an easier version leaves out. Empty for an ordinary passage.
    let leftOut: [ExpectedAttack]

    public private(set) var index = 0
    public private(set) var satisfied: Set<Int> = []
    public private(set) var wrongOnCurrent = 0
    public private(set) var assisted = false
    public private(set) var paused = false
    public private(set) var evaluations: [Evaluation] = []
    /// Passage time the learner jumped back to. Nil when the run has not gone back.
    public private(set) var resumeAtUs: Int64?
    var firstSatisfiedUs: Int64?
    var satisfiedSeqs: [Int: Int64] = [:]

    private let grader: String
    private let secondaryIDs: Set<String>

    public init(timeline: PassageTimeline, hand: HandSelection, tolerances: Tolerances = Tolerances(),
                grader: String = Evaluator.version) {
        self.grader = grader
        self.tolerances = tolerances
        let mine = timeline.attacks(for: hand)
        skipped = mine.filter { $0.unscored }
        secondaryIDs = Evaluator.gradesPhysicalKeys(grader) ? PhysicalKeys(mine.filter { !$0.unscored }).secondaryIDs : []
        otherHand = timeline.otherHandAttacks(for: hand)
        leftOut = timeline.droppedAttacks
        var built: [OnsetGroup] = []
        for a in mine where !a.unscored {
            if let last = built.last, last.timeUs == a.timeUs { built[built.count - 1].attacks.append(a) }
            else { built.append(OnsetGroup(index: built.count, timeUs: a.timeUs, attacks: [a])) }
        }
        groups = built
        for a in skipped {
            evaluations.append(Evaluation(expectedId: a.id, classification: .excluded, expectedMidi: a.midi,
                                          measureIndex: a.measureIndex, matchKey: a.matchKey, excludedReason: .unsupportedSpan))
        }
    }

    public var isFinished: Bool { index >= groups.count }
    public var currentGroup: OnsetGroup? { isFinished ? nil : groups[index] }
    /// True once the learner has struggled enough on this chord that the note names should be shown.
    public var needsHint: Bool { wrongOnCurrent >= tolerances.hintAfterWrongNotes }
    public var remainingPitches: Set<Int> { (currentGroup?.pitches ?? []).subtracting(satisfied) }
    /// The keys to show with a dot. With strict chords the whole chord must sound at once, so every key of it is shown,
    /// including keys already pressed: after "play the notes of the chord together" the learner sees the full chord.
    /// Without strict chords, only the keys still to play.
    public var keysToPlay: Set<Int> { tolerances.strictChords ? (currentGroup?.pitches ?? []) : remainingPitches }

    public mutating func resume() { paused = false }

    /// Move back to the first note at or after `time` (the start of a measure). Notes already passed are dropped
    /// from this take: the report marks the run as gone-back, so it cannot count as a straight play-through.
    /// Returns false when the cursor is already there.
    @discardableResult
    public mutating func rewind(toTimeUs time: Int64) -> Bool {
        guard let newIndex = groups.firstIndex(where: { $0.timeUs >= time }) else { return false }
        let moved = newIndex < index || (newIndex == index && !satisfied.isEmpty)
        guard moved else { return false }
        index = newIndex
        optionalChord = nil
        satisfied = []
        satisfiedSeqs = [:]
        firstSatisfiedUs = nil
        wrongOnCurrent = 0
        // Hints from the abandoned take are dropped with it. A hint after the jump is recorded again.
        assisted = false
        resumeAtUs = time
        evaluations.removeAll { $0.excludedReason != .unsupportedSpan || $0.expectedId == nil }
        return true
    }

    public mutating func handle(_ e: PerformanceEvent) -> WaitFeedback {
        if e.type == .disconnect { optionalChord = nil; paused = true; satisfied = []; firstSatisfiedUs = nil; satisfiedSeqs = [:]; return .paused }
        if e.type == .reconnect { paused = false; return .ignored }
        if e.type == .seek { _ = rewind(toTimeUs: e.timeUs); return .ignored }
        guard e.type == .noteOn, let midi = e.pitch else { return .ignored }
        guard !paused else { return .paused }
        guard let group = currentGroup else { return .finished }

        // Wait has no beat clock. Only a skipped passage between the last and the current
        // graded chord is optional here. A learner can also go straight to the current keys.
        if !skipped.isEmpty, Evaluator.gradesPhysicalKeys(grader),
           let ignored = optionalNote(midi, at: e.timeUs, before: group) {
            evaluations.append(Evaluation(observedSeqs: [e.seq], classification: .excluded, playedMidi: midi,
                                          measureIndex: ignored.measureIndex, excludedReason: .unsupportedSpan))
            return .ignored
        }

        if group.pitches.contains(midi) && satisfied.contains(midi) {
            // A key of this chord that already counted, struck again: never a mistake. With strict chords, once the
            // chord has spread too long this starts it again from this key (the learner is replaying the whole chord).
            if tolerances.strictChords, let first = firstSatisfiedUs, e.timeUs - first > tolerances.chordSpreadUs {
                satisfied = [midi]; satisfiedSeqs = [midi: e.seq]; firstSatisfiedUs = e.timeUs
            }
            return .correct(midi: midi, groupComplete: false)
        }
        if group.pitches.contains(midi) && !satisfied.contains(midi) {
            if tolerances.strictChords, let first = firstSatisfiedUs, e.timeUs - first > tolerances.chordSpreadUs {
                // Too slow to count as one chord: start the chord again from this note.
                satisfied = [midi]; satisfiedSeqs = [midi: e.seq]; firstSatisfiedUs = e.timeUs
                return .chordTooSpread(midi: midi)
            }
            satisfied.insert(midi); satisfiedSeqs[midi] = e.seq
            if firstSatisfiedUs == nil { firstSatisfiedUs = e.timeUs }
            if satisfied == group.pitches {
                for a in group.attacks {
                    evaluations.append(Evaluation(expectedId: a.id, observedSeqs: [satisfiedSeqs[a.midi] ?? e.seq], classification: .hit,
                                                  expectedMidi: a.midi, playedMidi: a.midi, measureIndex: a.measureIndex, matchKey: a.matchKey))
                }
                index += 1; satisfied = []; satisfiedSeqs = [:]; firstSatisfiedUs = nil; wrongOnCurrent = 0
                return .correct(midi: midi, groupComplete: true)
            }
            return .correct(midi: midi, groupComplete: false)
        }

        // A note that belongs to the hand not being practised, near the current place, is not a mistake.
        let lower = index > 0 ? groups[index - 1].timeUs : Int64.min
        let upper = index + 1 < groups.count ? groups[index + 1].timeUs : Int64.max
        if otherHand.contains(where: { $0.midi == midi && $0.timeUs >= lower && $0.timeUs <= upper }) {
            evaluations.append(Evaluation(observedSeqs: [e.seq], classification: .excluded, playedMidi: midi,
                                          measureIndex: group.measureIndex, excludedReason: .otherHand))
            return .otherHand(midi: midi)
        }
        // A greyed note of an easier version, near the current place, is not a mistake either. Never for an ordinary passage.
        if !leftOut.isEmpty && leftOut.contains(where: { $0.midi == midi && $0.timeUs >= lower && $0.timeUs <= upper }) {
            evaluations.append(Evaluation(observedSeqs: [e.seq], classification: .excluded, playedMidi: midi,
                                          measureIndex: group.measureIndex, excludedReason: .leftOut))
            return .leftOut(midi: midi)
        }

        let octave = group.pitches.contains { abs($0 - midi) % 12 == 0 }
        wrongOnCurrent += 1
        if needsHint { assisted = true }
        let nearest = WaitModeSession.nearestDue(to: midi, in: group.attacks.lazy.map { $0.midi })
        evaluations.append(Evaluation(observedSeqs: [e.seq], classification: .wrongPitch, expectedMidi: nearest, playedMidi: midi,
                                      octaveError: octave, measureIndex: group.measureIndex))
        return .wrong(midi: midi, octaveError: octave)
    }

    /// What Wait for me says of a wrong key, in the words of what the learner sees: the keys with a dot (`keysToPlay`),
    /// named as they are on the keys (`name`: "F♯", without an octave). After a few wrong keys (`needsHint`) it names
    /// them all.
    /// `dots` false: the keys show none here (a lesson, once the bar is known), so the line sends the eyes to the music.
    public func wrongKeyLine(_ midi: Int, octave: Bool, dots: Bool = true, name: (Int) -> String) -> String {
        let keys = keysToPlay.sorted()
        if octave { return "Right note, wrong octave." + (dots ? " Look for the key with a dot." : "") }
        if !dots, !needsHint { return "Not \(name(midi)). Look at the music again." }
        guard needsHint else { return "Not \(name(midi)). Find the key\(keys.count == 1 ? "" : "s") with a dot." }
        var names: [String] = []
        for key in keys where !names.contains(name(key)) { names.append(name(key)) }
        guard let last = names.last else { return "Not \(name(midi))." }
        if names.count == 1 { return "Not \(name(midi)). The note is \(last)." }
        return "Not \(name(midi)). The notes are \(names.dropLast().joined(separator: ", ")) and \(last)."
    }

    /// The chord key a wrong key is pinned on: the nearest one, and of two equally near, the lower (audit 17). Before,
    /// a key exactly between two chord keys went to whichever a `Set` listed first, which changed from launch to launch,
    /// so the × on the music, the slip line and Help me fix this could name either note, and a replay could differ.
    /// One pass over the chord's keys, as before; the order they come in does not matter.
    static func nearestDue<C: Sequence>(to midi: Int, in pitches: C) -> Int? where C.Element == Int {
        pitches.min { a, b in
            let da = abs(a - midi), db = abs(b - midi)
            return da != db ? da < db : a < b
        }
    }

    /// If a chord in the gap shares keys with the next graded chord, hearing a key unique
    /// to that skipped chord identifies its other simultaneous pitches. Never require the gap.
    private var optionalChord: (index: Int, timeUs: Int64, writtenUs: Int64)?

    private mutating func optionalNote(_ midi: Int, at time: Int64, before group: OnsetGroup) -> ExpectedAttack? {
        let previous = index == 0 ? Int64.min : groups[index - 1].timeUs
        let floor = resumeAtUs ?? Int64.min
        if group.pitches.contains(midi) {
            guard let chord = optionalChord, chord.index == index, time >= chord.timeUs,
                  time - chord.timeUs <= tolerances.chordSpreadUs else { return nil }
            return skipped.first { $0.timeUs == chord.writtenUs && $0.midi == midi }
        }
        guard let note = skipped.first(where: {
            $0.midi == midi && $0.timeUs > previous && $0.timeUs >= floor && $0.timeUs < group.timeUs
        }) else { return nil }
        // The shared pitches may have arrived first. They must not start the next
        // chord's spread timer when the rest of the skipped chord arrives.
        if let first = firstSatisfiedUs, time >= first, time - first <= tolerances.chordSpreadUs,
           satisfied.allSatisfy({ pitch in skipped.contains { $0.timeUs == note.timeUs && $0.midi == pitch } }) {
            satisfied.removeAll()
            satisfiedSeqs.removeAll()
            firstSatisfiedUs = nil
        }
        optionalChord = (index, time, note.timeUs)
        return note
    }

    /// The grade so far. Notes not yet reached count as missed. Notes before a jump back are set aside.
    public func report(grader override: String? = nil) -> AttemptReport {
        var all = evaluations
        if let resume = resumeAtUs {
            all.removeAll { ev in
                guard let id = ev.expectedId else { return false }
                return groups.contains { g in g.timeUs < resume && g.attacks.contains { $0.id == id } }
            }
            for g in groups where g.timeUs < resume {
                for a in g.attacks {
                    all.append(Evaluation(expectedId: a.id, classification: .excluded, expectedMidi: a.midi,
                                          measureIndex: a.measureIndex, matchKey: a.matchKey, excludedReason: .rewound))
                }
            }
        }
        if !isFinished {
            for g in groups[index...] {
                for a in g.attacks {
                    all.append(Evaluation(expectedId: a.id, classification: paused ? .excluded : .missed, expectedMidi: a.midi,
                                          measureIndex: a.measureIndex, matchKey: a.matchKey,
                                          excludedReason: paused ? .inputDisconnected : nil))
                }
            }
        }
        return Evaluator.report(mode: .wait, evaluations: all, assisted: assisted, interrupted: paused, rewound: resumeAtUs != nil && !paused,
                                grader: override ?? grader, secondaryIDs: secondaryIDs)
    }
}

/// Rhythm mode: the music keeps time and every note is checked against when it should have sounded.
public enum RhythmEvaluator {
    struct Observed { var seq: Int64; var midi: Int; var timeUs: Int64; var used = false }

    /// Order-preserving matching of expected and played times for one pitch.
    /// Finds the most matches, then the smallest total error, then prefers earlier played notes.
    static func match(expected: [Int64], observed: [Int64], window: Int64) -> [(Int, Int)] {
        let n = expected.count, m = observed.count
        guard n > 0, m > 0 else { return [] }
        var count = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
        var cost = [[Int64]](repeating: [Int64](repeating: 0, count: m + 1), count: n + 1)
        func better(_ c1: Int, _ k1: Int64, _ c2: Int, _ k2: Int64) -> Bool { c1 > c2 || (c1 == c2 && k1 < k2) }
        for i in 1...n {
            for j in 1...m {
                var bc = count[i - 1][j], bk = cost[i - 1][j]
                if better(count[i][j - 1], cost[i][j - 1], bc, bk) { bc = count[i][j - 1]; bk = cost[i][j - 1] }
                let delta = abs(observed[j - 1] - expected[i - 1])
                if delta <= window {
                    let c = count[i - 1][j - 1] + 1, k = cost[i - 1][j - 1] + delta
                    if better(c, k, bc, bk) { bc = c; bk = k }
                }
                count[i][j] = bc; cost[i][j] = bk
            }
        }
        var pairs: [(Int, Int)] = []
        var i = n, j = m
        while i > 0 && j > 0 {
            if count[i][j] == count[i][j - 1] && cost[i][j] == cost[i][j - 1] { j -= 1; continue }
            if count[i][j] == count[i - 1][j] && cost[i][j] == cost[i - 1][j] { i -= 1; continue }
            pairs.append((i - 1, j - 1)); i -= 1; j -= 1
        }
        return pairs.reversed()
    }

    public static func evaluate(timeline: PassageTimeline, hand: HandSelection, events: [PerformanceEvent],
                                tolerances: Tolerances = Tolerances(), grader: String = Evaluator.version) -> AttemptReport {
        let mine = timeline.attacks(for: hand)
        var evaluations: [Evaluation] = []

        // The last tap on the music wins. Its time is the measure start the run resumed from.
        // Sequence order matters: a later jump has a higher seq even though its time is earlier.
        let seek = events.filter { $0.type == .seek }.max(by: { $0.seq < $1.seq })
        let resumeAt = seek?.timeUs
        let seekSeq = seek?.seq

        // After a disconnect nothing is graded: a dropped connection must never add mistakes.
        var cutoff = Int64.max
        if let drop = events.first(where: { $0.type == .disconnect }) {
            cutoff = events.last(where: { $0.seq < drop.seq && $0.type != .disconnect && $0.type != .seek })?.timeUs ?? drop.timeUs
            cutoff = min(cutoff, drop.timeUs) - tolerances.calibrationOffsetUs
        }

        // Where the notes start to count: the start of the bar tapped back to, or (eval-3) the start of the passage, so
        // keys pressed during a count-in are not graded. A note a little early on that downbeat still counts.
        let countFrom: Int64? = resumeAt ?? (Evaluator.ignoresCountIn(grader: grader) ? 0 : nil)

        var observed: [Observed] = events.filter { event in
            guard event.type == .noteOn, event.pitch != nil else { return false }
            if let seekSeq, event.seq <= seekSeq { return false }
            return true
        }
            .map { Observed(seq: $0.seq, midi: $0.pitch!, timeUs: $0.timeUs - tolerances.calibrationOffsetUs) }
            .filter { note in
                guard note.timeUs <= cutoff else { return false }
                // `note.timeUs` is already shifted by the calibration.
                if let countFrom, note.timeUs < countFrom - tolerances.acceptUs { return false }
                return true
            }
            .sorted { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }

        let current = Evaluator.gradesPhysicalKeys(grader)
        var open: [ExpectedAttack] = []
        for a in mine {
            if a.unscored {
                // Include optional keys in the same time match. A fast repeat on the other
                // side of a bar line should match the closest onset, even across a grading boundary.
                if current && a.timeUs <= cutoff && a.timeUs >= (resumeAt ?? Int64.min) { open.append(a) }
                evaluations.append(Evaluation(expectedId: a.id, classification: .excluded, expectedMidi: a.midi,
                                              measureIndex: a.measureIndex, matchKey: a.matchKey, excludedReason: .unsupportedSpan))
            } else if a.timeUs > cutoff {
                evaluations.append(Evaluation(expectedId: a.id, classification: .excluded, expectedMidi: a.midi,
                                              measureIndex: a.measureIndex, matchKey: a.matchKey, excludedReason: .inputDisconnected))
            } else if let resumeAt, a.timeUs < resumeAt {
                evaluations.append(Evaluation(expectedId: a.id, classification: .excluded, expectedMidi: a.midi,
                                              measureIndex: a.measureIndex, matchKey: a.matchKey, excludedReason: .rewound))
            } else { open.append(a) }
        }

        let physical = current ? PhysicalKeys(open) : nil
        if let physical { open = physical.attacks }

        // 1. Same-pitch matching.
        var matchedExpected: Set<String> = []
        for pitch in Set(open.map { $0.midi }).sorted() {
            let exp = open.filter { $0.midi == pitch }
            let obsIdx = observed.indices.filter { observed[$0].midi == pitch }
            for (ei, oj) in match(expected: exp.map { $0.timeUs }, observed: obsIdx.map { observed[$0].timeUs }, window: tolerances.acceptUs) {
                let a = exp[ei], oi = obsIdx[oj]
                observed[oi].used = true
                if a.unscored {
                    evaluations.append(Evaluation(observedSeqs: [observed[oi].seq], classification: .excluded,
                                                  playedMidi: pitch, measureIndex: a.measureIndex, excludedReason: .unsupportedSpan))
                    continue
                }
                matchedExpected.insert(a.id)
                let err = observed[oi].timeUs - a.timeUs
                let cls: Classification = abs(err) <= tolerances.onTimeUs ? .onTime : (err < 0 ? .early : .late)
                let hit = Evaluation(expectedId: a.id, observedSeqs: [observed[oi].seq], classification: cls, onsetErrorUs: err,
                                     expectedMidi: a.midi, playedMidi: pitch, measureIndex: a.measureIndex, matchKey: a.matchKey)
                evaluations.append(hit)
                if let voices = physical?.voices[a.id] {
                    for voice in voices {
                        var copy = hit
                        copy.expectedId = voice.id
                        copy.matchKey = voice.matchKey
                        evaluations.append(copy)
                    }
                }
            }
        }

        // 2. Notes that belong to the hand not being practised are set aside.
        let other = timeline.otherHandAttacks(for: hand)
        for pitch in Set(other.map { $0.midi }).sorted() {
            let exp = other.filter { $0.midi == pitch }
            let obsIdx = observed.indices.filter { observed[$0].midi == pitch && !observed[$0].used }
            for (ei, oj) in match(expected: exp.map { $0.timeUs }, observed: obsIdx.map { observed[$0].timeUs }, window: tolerances.acceptUs) {
                observed[obsIdx[oj]].used = true
                evaluations.append(Evaluation(observedSeqs: [observed[obsIdx[oj]].seq], classification: .excluded, playedMidi: pitch,
                                              measureIndex: exp[ei].measureIndex, excludedReason: .otherHand))
            }
        }

        // 2b. Notes an easier version leaves out (greyed) are set aside the same way. None for an ordinary passage.
        let leftOut = timeline.droppedAttacks
        for pitch in Set(leftOut.map { $0.midi }).sorted() {
            let exp = leftOut.filter { $0.midi == pitch }
            let obsIdx = observed.indices.filter { observed[$0].midi == pitch && !observed[$0].used }
            for (ei, oj) in match(expected: exp.map { $0.timeUs }, observed: obsIdx.map { observed[$0].timeUs }, window: tolerances.acceptUs) {
                observed[obsIdx[oj]].used = true
                evaluations.append(Evaluation(observedSeqs: [observed[obsIdx[oj]].seq], classification: .excluded, playedMidi: pitch,
                                              measureIndex: exp[ei].measureIndex, excludedReason: .leftOut))
            }
        }

        // 3. A stray note close in time to a missing note is a wrong pitch.
        var unmatched = open.filter { !$0.unscored && !matchedExpected.contains($0.id) }
        var candidates: [(Int64, String, Int64, Int, Int)] = []
        for (ei, a) in unmatched.enumerated() {
            for oi in observed.indices where !observed[oi].used {
                let dt = abs(observed[oi].timeUs - a.timeUs)
                if dt <= tolerances.acceptUs && abs(observed[oi].midi - a.midi) <= 12 {
                    candidates.append((dt, a.id, observed[oi].seq, ei, oi))
                }
            }
        }
        candidates.sort { ($0.0, $0.1, $0.2) < ($1.0, $1.1, $1.2) }
        var pairedExpected: Set<Int> = []
        for c in candidates where !pairedExpected.contains(c.3) && !observed[c.4].used {
            let a = unmatched[c.3]
            observed[c.4].used = true
            pairedExpected.insert(c.3)
            evaluations.append(Evaluation(expectedId: a.id, observedSeqs: [observed[c.4].seq], classification: .wrongPitch,
                                          onsetErrorUs: observed[c.4].timeUs - a.timeUs, expectedMidi: a.midi, playedMidi: observed[c.4].midi,
                                          octaveError: abs(observed[c.4].midi - a.midi) == 12, measureIndex: a.measureIndex, matchKey: a.matchKey))
        }
        unmatched = unmatched.enumerated().filter { !pairedExpected.contains($0.offset) }.map { $0.element }

        // 4. What is left was missed or extra.
        for a in unmatched {
            evaluations.append(Evaluation(expectedId: a.id, classification: .missed, expectedMidi: a.midi,
                                          measureIndex: a.measureIndex, matchKey: a.matchKey))
        }
        for o in observed where !o.used {
            let measure = timeline.measureIndex(atUs: o.timeUs)
            evaluations.append(Evaluation(observedSeqs: [o.seq], classification: .extra, playedMidi: o.midi, measureIndex: measure))
        }

        evaluations.sort { a, b in
            let ka = (a.expectedId == nil ? 1 : 0, a.expectedId ?? "", a.observedSeqs.first ?? -1)
            let kb = (b.expectedId == nil ? 1 : 0, b.expectedId ?? "", b.observedSeqs.first ?? -1)
            return ka < kb
        }
        let interrupted = events.contains { $0.type == .disconnect }
        return Evaluator.report(mode: .rhythm, evaluations: evaluations, assisted: false,
                                interrupted: interrupted, rewound: seek != nil && !interrupted, grader: grader,
                                secondaryIDs: physical?.secondaryIDs ?? [])
    }
}
