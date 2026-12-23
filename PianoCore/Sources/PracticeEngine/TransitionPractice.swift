import MusicModel

/// One observation of the notes immediately around a phrase boundary.
public struct TransitionObservation: Equatable, Sendable {
    public let arrivalBar: Int
    public let delayUs: Int64
}

public enum TransitionDetector {
    public static func inspect(report: AttemptReport, timeline: PassageTimeline, hand: HandSelection,
                               phrases: [ClosedRange<Int>], score: Score, tolerance: Tolerances)
        -> (late: [TransitionObservation], onTime: Set<Int>) {
        guard report.mode == .rhythm, report.result.isGraded, !report.rewound else { return ([], []) }
        let attacks = timeline.attacks(for: hand)
        let groups = ExpectedAttack.groupedByTime(attacks)
        let grades = Dictionary(report.evaluations.compactMap { e in e.expectedId.map { ($0, e) } },
                                uniquingKeysWith: { first, _ in first })
        let otherErrors = Set(report.evaluations.compactMap { e in e.classification == .extra ? e.measureIndex : nil })
        var late: [TransitionObservation] = []
        var onTime: Set<Int> = []
        for (before, after) in zip(phrases, phrases.dropFirst()) {
            let left = before.upperBound, right = after.lowerBound
            guard right == left + 1, score.measures.indices.contains(left), score.measures.indices.contains(right),
                  timeline.measureIndexes.filter({ $0 == left || $0 == right }) == [left, right],
                  let i = timeline.measureIndexes.firstIndex(of: right), i > 0, timeline.measureIndexes[i - 1] == left,
                  score.measures[left].time == score.measures[right].time,
                  score.tempo(atMeasure: left) == score.tempo(atMeasure: right),
                  !score.measures[left].repeatEnd, !score.measures[right].repeatStart,
                  score.measures[left].endings.isEmpty, score.measures[right].endings.isEmpty,
                  !otherErrors.contains(left), !otherErrors.contains(right) else { continue }
            let downbeat = timeline.measureStartsUs[i]
            guard let entry = groups.firstIndex(where: { $0.key == downbeat }), entry >= 2 else { continue }
            let lead = groups[(entry - 2)..<entry]
            let arrival = groups[entry].value
            guard lead.allSatisfy({ group in
                group.value.allSatisfy { $0.measureIndex == left && $0.phraseEnd != true && grades[$0.id]?.classification == .onTime }
            }), arrival.allSatisfy({ $0.measureIndex == right }) else { continue }
            if arrival.allSatisfy({ grades[$0.id]?.classification == .onTime }) {
                onTime.insert(right)
                continue
            }

            // All pitches in the chord must be correct and late. A single late key is a different problem.
            let arrivalErrors = arrival.compactMap { grades[$0.id]?.onsetErrorUs }
            guard arrivalErrors.count == arrival.count,
                  arrival.allSatisfy({ grades[$0.id]?.classification == .late }),
                  let delay = median(arrivalErrors),
                  let leadDelay = median(lead.compactMap { median($0.value.compactMap { grades[$0.id]?.onsetErrorUs }) }),
                  delay - leadDelay > tolerance.onTimeUs else { continue }
            let lastBeat = timeline.beatTimesUs.last(where: { $0 < downbeat }) ?? groups[entry - 1].key
            let nextBeat = timeline.beatTimesUs.first(where: { $0 > downbeat }) ?? timeline.totalUs
            let nearby = groups.filter { $0.key >= min(lastBeat, groups[entry - 2].key) && $0.key < nextBeat }
            guard nearby.allSatisfy({ group in group.value.allSatisfy { note in
                let grade = grades[note.id]?.classification
                return grade == .onTime || grade == .late || grade == .early
            } }) else { continue }
            let elsewhere = groups.filter { $0.key < nearby[0].key || $0.key >= nextBeat }
            guard elsewhere.count >= 4 else { continue }
            let steady = elsewhere.filter { $0.value.allSatisfy { grades[$0.id]?.classification == .onTime } }
            guard steady.count * 4 >= elsewhere.count * 3 else { continue }
            late.append(TransitionObservation(arrivalBar: right, delayUs: delay))
        }
        return (late, onTime)
    }

    private static func median(_ errors: [Int64]) -> Int64? {
        guard !errors.isEmpty else { return nil }
        let sorted = errors.sorted(), mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }
}

/// The last three comparable attempts on this screen. A clean run among them is recorded as an empty observation.
public struct TransitionHistory: Sendable {
    private var recent: [[TransitionObservation]] = []

    public init() {}

    public mutating func record(_ late: [TransitionObservation]) -> [Int] {
        recent.append(late)
        if recent.count > 3 { recent.removeFirst() }
        func votes(_ bar: Int) -> Int { recent.count { run in run.contains { $0.arrivalBar == bar } } }
        return late.filter { votes($0.arrivalBar) >= 2 }.sorted {
            let lhs = votes($0.arrivalBar), rhs = votes($1.arrivalBar)
            if lhs != rhs { return lhs > rhs }
            if $0.delayUs != $1.delayUs { return $0.delayUs > $1.delayUs }
            return $0.arrivalBar < $1.arrivalBar
        }.map(\.arrivalBar)
    }

    public mutating func clear(_ bar: Int) {
        recent = recent.map { $0.filter { $0.arrivalBar != bar } }
    }
}

public struct TransitionDrill: Sendable {
    public enum Stage: Equatable, Sendable { case short, twoBars, finished }
    public let excerpt: TransitionExcerpt
    public private(set) var stage: Stage
    public private(set) var clean = 0
    public private(set) var attempts = 0
    private let skipDuplicate: Bool

    public init(excerpt: TransitionExcerpt, skipDuplicate: Bool = false) {
        self.excerpt = excerpt
        self.skipDuplicate = skipDuplicate
        stage = excerpt.short == nil ? .twoBars : .short
    }

    public var timeline: PassageTimeline { stage == .short ? excerpt.short ?? excerpt.twoBars : excerpt.twoBars }
    public var needsBreak: Bool { attempts >= 6 }
    public var required: Int { stage == .short ? 3 : 1 }

    public mutating func record(clean take: Bool) {
        guard stage != .finished, !needsBreak else { return }
        attempts += 1
        clean = take ? clean + 1 : 0
        if clean == required {
            stage = stage == .short && !skipDuplicate ? .twoBars : .finished
            clean = 0
            attempts = 0
        }
    }

    public mutating func beginAnotherSet() { attempts = 0 }
}
