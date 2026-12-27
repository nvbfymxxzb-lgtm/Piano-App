import MusicModel

/// What stopped a try from meeting its goal: the clearest thing, and where. Worded in `Curriculum/Touch`.
public struct TouchFault: Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Hashable, Sendable {
        case louder, softer, late, early          // even
        case gap, gaps, blur                      // joined, lean
        case long, longs, shortLouder                    // short
        case flat, dip                            // grow
        case notSofter                            // lean
        case under, little                        // tune
        case apart, aparts                                // together
        case pedalStayed, pedalEarly, pedalLate, pedalNotAgain, pedalNotDown, silence   // pedal
    }
    public var kind: Kind
    /// The note, pair or chord it is about, counted from 0. For a gap: the note before it.
    public var step: Int?
    /// Hands together: the hand that came first.
    public var hand: Hand?
    /// Every place with the same fault, in order.
    public var places: [Int]
    public init(_ kind: Kind, step: Int? = nil, hand: Hand? = nil, places: [Int]? = nil) {
        self.kind = kind; self.step = step; self.hand = hand; self.places = places ?? step.map { [$0] } ?? []
    }
}

public enum TouchOutcome: Hashable, Sendable {
    case met
    case notYet(TouchFault)
    /// Never the same as "not yet": the app could not hear what it needs.
    case cannotTell(TouchPlaying.Problem)
}

/// The figures of one try. Loudness is only ever compared inside the same try.
public struct TouchFigures: Sendable {
    /// From each step to the next, in milliseconds.
    public var spacing: [Double] = []
    /// Average loudness of each step.
    public var loudness: [Double] = []
    /// From each step to the next: how long both keys were down together; below zero, the silence between them.
    public var overlap: [Double] = []
    /// How long each step's key was down.
    public var held: [Double] = []
    /// Right hand minus left hand where both play: above zero, the left hand came first.
    public var leftFirst: [(step: Int, ms: Double)] = []
    /// Average loudness of the right hand minus the left.
    public var rightOver: Double?
    /// Silence before each step from the second on, with the pedal counted.
    public var silence: [Double] = []

    public init(_ p: TouchPlaying) {
        func mean(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count) }
        let steps = p.task.steps.indices.map { p.presses($0) }
        guard steps.allSatisfy({ !$0.isEmpty }) else { return }
        let on = steps.map { $0.map(\.onUs).min()! }
        spacing = zip(on, on.dropFirst()).map { Double($1 - $0) / 1000 }
        loudness = steps.map { mean($0.compactMap(\.velocity).map(Double.init)) }
        held = steps.map { s in mean(s.map { Double($0.offUs - $0.onUs) / 1000 }) }
        overlap = steps.indices.dropLast().map { i in Double(steps[i].map(\.offUs).max()! - on[i + 1]) / 1000 }
        silence = steps.indices.dropLast().map { i in max(0, Double(on[i + 1] - steps[...i].joined().map(\.soundEndUs).max()!) / 1000) }
        for i in steps.indices {
            let r = steps[i].filter { $0.hand == .right }.map { Double($0.onUs) }, l = steps[i].filter { $0.hand == .left }.map { Double($0.onUs) }
            if !r.isEmpty && !l.isEmpty { leftFirst.append((i, (mean(r) - mean(l)) / 1000)) }
        }
        let r = p.presses.filter { $0.hand == .right }.compactMap(\.velocity), l = p.presses.filter { $0.hand == .left }.compactMap(\.velocity)
        if !r.isEmpty && !l.isEmpty { rightOver = mean(r.map(Double.init)) - mean(l.map(Double.init)) }
    }
}

public enum TouchJudge {
    /// Notes of the short lesson played joined before the short ones begin.
    public static func shortStart(_ task: TouchTask) -> Int { task.steps.count / 2 }

    public static func judge(_ goal: TouchGoal, task: TouchTask, events: [PerformanceEvent]) -> TouchOutcome {
        let p = TouchPlaying(task: task, events: events)
        if let problem = p.problem { return .cannotTell(problem) }
        if goal.needsLoudness {
            let v = p.presses.compactMap(\.velocity)
            // The iPad's own keys, or a piano that sends one loudness for every key.
            if p.fromScreen || v.count < p.presses.count || (v.count >= 5 && Set(v).count == 1) { return .cannotTell(.noLoudness) }
        }
        if goal.needsNoPedal, p.presses.contains(where: { $0.soundEndUs > $0.offUs }) { return .cannotTell(.pedalDown) }
        if goal == .pedal, !p.pedal.contains(where: \.down) { return .cannotTell(.noPedal) }
        return fault(goal, p, events: events).map(TouchOutcome.notYet) ?? .met
    }

    static func fault(_ goal: TouchGoal, _ p: TouchPlaying, events: [PerformanceEvent]) -> TouchFault? {
        let f = TouchFigures(p), last = p.task.steps.count - 1
        switch goal {
        case .even:
            let gap = f.spacing.reduce(0, +) / Double(f.spacing.count), loud = f.loudness.reduce(0, +) / Double(f.loudness.count)
            // Each as a share of its own limit, so the plainest one is named.
            let times = f.spacing.enumerated().map { ($0 + 1, ($1 / gap - 1) * 100 / TouchLimits.spacing.value) }
            let louds = f.loudness.enumerated().map { ($0, ($1 - loud) / TouchLimits.loudness.value) }
            let t = times.max { abs($0.1) < abs($1.1) }!, l = louds.max { abs($0.1) < abs($1.1) }!
            guard max(abs(t.1), abs(l.1)) > 1 else { return nil }
            return abs(t.1) >= abs(l.1) ? TouchFault(t.1 > 0 ? .late : .early, step: t.0) : TouchFault(l.1 > 0 ? .louder : .softer, step: l.0)
        case .joined:
            return joins(f)
        case .lean:
            if f.loudness[0] - f.loudness[last] < TouchLimits.lean.value { return TouchFault(.notSofter, step: last) }
            return joins(f)
        case .short:
            let from = shortStart(p.task)
            let over = (from...last).map { i -> (Int, Double) in
                let room = f.spacing[min(i, f.spacing.count - 1)]
                return (i, f.held[i] / min(TouchLimits.shortMs.value, room * TouchLimits.shortShare.value / 100))
            }
            if let worst = over.max(by: { $0.1 < $1.1 }), worst.1 > 1 { 
                let places = over.filter { $0.1 > 1 }.map(\.0)
                return TouchFault(places.count > 1 ? .longs : .long, step: worst.0, places: places)
            }
            let before = f.loudness[..<from].reduce(0, +) / Double(from), after = f.loudness[from...].reduce(0, +) / Double(last - from + 1)
            return after - before > TouchLimits.shortLouder.value ? TouchFault(.shortLouder) : nil
        case .grow:
            if f.loudness[last] - f.loudness[0] < TouchLimits.grows.value { return TouchFault(.flat, step: last) }
            let falls = (1...last).map { ($0, f.loudness[$0 - 1] - f.loudness[$0]) }.filter { $0.1 > TouchLimits.dip.value }
            return falls.max { $0.1 < $1.1 }.map { TouchFault(.dip, step: $0.0, places: falls.map(\.0)) }
        case .tune:
            guard let over = f.rightOver, over < TouchLimits.tune.value else { return nil }
            return TouchFault(over < 0 ? .under : .little)
        case .together:
            let far = f.leftFirst.filter { abs($0.ms) > TouchLimits.together.value }
            return far.max { abs($0.ms) < abs($1.ms) }.map { TouchFault(far.count > 1 ? .aparts : .apart, step: $0.step, hand: $0.ms > 0 ? .left : .right, places: far.map(\.step)) }
        case .pedal:
            let on = p.onsets
            for i in 1...last {
                // The app's own rule for pedal changes in songs, one chord at a time.
                let changes = [i, i + 1].filter { $0 <= last }.map { PedalChange(timeUs: on[$0], measureIndex: $0) }
                let report = TechniqueMetrics.pedal(changes: changes, events: events)
                if let problem = report.details.first(where: { $0.hasSuffix(":\(i)") }) {
                    switch problem.prefix(while: { $0 != ":" }) {
                    case "blur": return TouchFault(.pedalStayed, step: i)
                    case "early": return TouchFault(.pedalEarly, step: i)
                    case "late": return TouchFault(.pedalLate, step: i)
                    default: return TouchFault(.pedalNotAgain, step: i)
                    }
                }
                // Not checked by that rule: the pedal was up already.
                let alone = TechniqueMetrics.pedal(changes: [changes[0]], events: events)
                if alone.checkedChanges == 0 {
                    return TouchFault(p.pedal.last { $0.timeUs <= on[i] }?.down == true ? .pedalEarly : .pedalNotDown, step: i)
                }
                if f.silence[i - 1] > TouchLimits.silence.value { return TouchFault(.silence, step: i) }
            }
            return nil
        }
    }

    private static func joins(_ f: TouchFigures) -> TouchFault? {
        let gaps = f.overlap.enumerated().filter { -$0.element > TouchLimits.gap.value }
        if let worst = gaps.min(by: { $0.element < $1.element }) {
            return TouchFault(gaps.count > 1 ? .gaps : .gap, step: worst.offset, places: gaps.map(\.offset))
        }
        let blurs = f.overlap.enumerated().filter { $0.element > TouchLimits.blur.value }
        return blurs.max { $0.element < $1.element }.map { TouchFault(.blur, step: $0.offset, places: blurs.map(\.offset)) }
    }
}
