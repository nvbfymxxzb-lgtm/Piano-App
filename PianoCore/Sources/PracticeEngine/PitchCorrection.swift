import MusicModel

/// The written note matters. A different C in the same bar does not prove this one improved.
public struct PitchCorrection: Equatable, Sendable {
    public let key: String
    public let bar: Int
    public let expected: Int
    public let played: Int?
    public let spec: AttemptSpec
    public let repeated: Bool

    public static func choose(_ report: AttemptReport, spec: AttemptSpec, previous: PitchCorrection?) -> Self? {
        guard report.result.isGraded, !report.rewound else { return nil }
        var choices: [Self] = []
        var seen: Set<String> = []
        func add(_ key: String, _ bar: Int, _ expected: Int, _ played: Int?) {
            guard bar >= spec.firstMeasure, bar <= spec.lastMeasure else { return }
            let again = !seen.insert(key).inserted || (previous?.spec == spec && previous?.key == key)
            choices.append(Self(key: key, bar: bar, expected: expected, played: played, spec: spec, repeated: again))
        }
        for slip in SlipMarks.make(report) {
            if let note = slip.expectedMidi { add(slip.matchKey, slip.measureIndex, note, slip.playedMidi) }
        }
        for e in report.evaluations where e.classification == .missed {
            if let key = e.matchKey, let bar = e.measureIndex, let note = e.expectedMidi { add(key, bar, note, nil) }
        }
        return choices.first { $0.repeated }
            ?? choices.first { $0.bar == report.troubleMeasures.first }
            ?? choices.first
    }

    public func fixed(in report: AttemptReport, playing retry: AttemptSpec) -> Bool {
        guard spec == retry, report.result.isGraded, !report.rewound,
              !SlipMarks.make(report).contains(where: { $0.matchKey == key }) else { return false }
        let notes = report.evaluations.filter { $0.matchKey == key && $0.expectedMidi == expected }
        return !notes.isEmpty && notes.allSatisfy { $0.classification == .hit || $0.classification == .onTime }
    }
}

/// Two consecutive accurate takes at the learner's pace. Never enters song or session history.
public struct PitchDrill: Sendable {
    public let timeline: PassageTimeline
    public let target: PitchCorrection
    public private(set) var clean = 0
    public private(set) var dirty = false
    public private(set) var waitingForRelease = false
    public private(set) var wrong: Int?
    private var session: WaitModeSession
    public var finished: Bool { clean == 2 && !waitingForRelease }
    public var due: Set<Int> { waitingForRelease || finished ? [] : session.keysToPlay }
    public var attacks: [ExpectedAttack] { timeline.attacks(for: target.spec.hand).filter { !$0.unscored } }

    public init?(score: Score, target: PitchCorrection, tolerances: Tolerances, kept: Set<String>? = nil) {
        guard score.measures.indices.contains(target.bar) else { return nil }
        // Use a supported speed at or below 70% of the original, bounded by the app's slowest speed.
        let limit = min(70, max(0, min(120, target.spec.tempoPercent)) * 7 / 10)
        let speed = Score.practicePercents.last { $0 <= limit } ?? 40
        let raw = score.timeline(passage: score.passage(measures: target.bar, target.bar), tempoPercent: speed)
        let bar = kept.map { raw.keeping(noteIds: $0) } ?? raw
        guard bar.measureIndexes == [target.bar],
              bar.attacks(for: target.spec.hand).contains(where: { !$0.unscored && $0.matchKey == target.key }) else { return nil }
        self.target = target
        timeline = bar
        session = WaitModeSession(timeline: bar, hand: target.spec.hand, tolerances: tolerances)
    }

    /// Throw away partial input on replay, backgrounding or disconnect. Preserve completed takes.
    public mutating func restart() {
        session = WaitModeSession(timeline: timeline, hand: target.spec.hand, tolerances: session.tolerances)
        dirty = false
        waitingForRelease = false
        wrong = nil
    }

    public mutating func release() {
        if waitingForRelease { restart() }
    }

    public mutating func play(_ pitch: Int, timeUs: Int64) {
        guard !finished, !waitingForRelease else { return }
        switch session.handle(.noteOn(pitch, at: timeUs)) {
        case .wrong, .chordTooSpread:
            clean = 0
            dirty = true
            wrong = pitch
        case .correct:
            wrong = nil
            if session.isFinished {
                if !dirty { clean += 1 }
                waitingForRelease = true
            }
        default: break
        }
    }
}
