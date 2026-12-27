import MusicModel

/// A made-up playing of a task: the two versions to hear, the picture to aim for, and the tests' playing.
public struct TouchVersion: Sendable {
    public struct Key: Hashable, Sendable {
        public var step: Int, hand: Hand, pitch: Int
        public var onUs: Int64, offUs: Int64
        public var velocity: Int
    }
    public var keys: [Key]
    public var pedal: [(timeUs: Int64, down: Bool)] = []

    /// The version to aim for (`good`), or the other one, which differs only in what the lesson is about: the same notes at
    /// the same speed, and just as loud on average.
    public init(_ goal: TouchGoal, task: TouchTask, good: Bool, beatUs: Int64? = nil, loudness: Double = 70) {
        let beat = Double(beatUs ?? Int64(60_000_000 / max(task.bpm, 1)))
        let steps = task.steps, n = steps.count
        var at: [Double] = [0]
        for s in steps { at.append(at.last! + s.beats * beat) }
        // Nobody plays every key exactly alike.
        let wobble = [0, 2, -1, 1, -2]
        var loud = steps.indices.map { loudness + Double(wobble[$0 % 5]) }
        if goal == .even && !good {
            let unevenness = [0.0, -0.3, 0.12, -0.2, 0.0]
            for i in 0..<n { at[i] += unevenness[i % 5] * beat; loud[i] = loudness + [-2.0, 22, -20, 18, -18][i % 5] }
        }
        if goal == .grow && good { for i in 0..<n { loud[i] = loudness + (Double(i) - Double(n - 1) / 2) * 12 } }
        if goal == .lean && good { for i in 0..<n { loud[i] = loudness + (i == 0 ? 15 : -15) } }

        keys = []
        for hand in task.hands {
            let mine = steps.indices.filter { !steps[$0].keys(hand).isEmpty }
            for (k, i) in mine.enumerated() {
                let next = k + 1 < mine.count ? at[mine[k + 1]] : at[n]
                let room = next - at[i]
                var off = next + min(20_000, room * 0.03)
                switch goal {
                case .joined where !good: off = at[i] + room * 0.55
                case .short where good && i >= TouchJudge.shortStart(task): off = at[i] + min(130_000, room * 0.25)
                case .pedal: off = next - min(150_000, room * 0.15)      // the hands leave to find the next chord
                default: break
                }
                if i == n - 1 && goal != .short { off = at[i] + room * 0.95 }
                // The same key again: it has to come up first.
                if k + 1 < mine.count, !Set(steps[i].keys(hand)).isDisjoint(with: steps[mine[k + 1]].keys(hand)) { off = min(off, next - min(60_000, room * 0.1)) }
                var v = loud[i], shift = 0.0
                if goal == .tune { v += (hand == .right) == good ? 16 : -16 }
                if goal == .together && !good && hand == .left { shift = -min(140_000, room * 0.3) }
                for pitch in steps[i].keys(hand) {
                    keys.append(Key(step: i, hand: hand, pitch: pitch, onUs: Int64(at[i] + shift), offUs: Int64(off + shift), velocity: min(127, max(1, Int(v.rounded())))))
                }
            }
        }
        if goal == .pedal {
            pedal.append((Int64(at[0] + 0.25 * beat), true))
            if good { for i in 1..<n { pedal += [(Int64(at[i] + min(60_000, 0.08 * beat)), false), (Int64(at[i] + min(240_000, 0.3 * beat)), true)] } }
            pedal.append((Int64(at[n]), false))
        }
        let first = keys.map(\.onUs).min() ?? 0
        for i in keys.indices { keys[i].onUs -= first; keys[i].offUs -= first }
        pedal = pedal.map { ($0.timeUs - first, $0.down) }
        keys.sort { ($0.onUs, $0.pitch) < ($1.onUs, $1.pitch) }
    }

    /// As the piano would have sent it.
    public var events: [PerformanceEvent] {
        var out = keys.flatMap { [PerformanceEvent.noteOn($0.pitch, at: $0.onUs, velocity: $0.velocity), .noteOff($0.pitch, at: $0.offUs)] }
        out += pedal.map { PerformanceEvent(seq: 0, type: .pedal, pedalValue: $0.down ? 127 : 0, timeUs: $0.timeUs) }
        // A key comes up before one goes down at the same moment.
        func order(_ e: PerformanceEvent) -> Int { e.type == .noteOn ? 1 : 0 }
        out = out.enumerated().sorted { ($0.element.timeUs, order($0.element), $0.offset) < ($1.element.timeUs, order($1.element), $1.offset) }.map(\.element)
        for i in out.indices { out[i].seq = Int64(i + 1) }
        return out
    }

    /// For the player of "Hear the difference", which has no pedal: a note the pedal holds is held as long as it sounds.
    public func cues(as part: ComparisonPlayback.Part, task: TouchTask) -> [ComparisonPlayback.Cue] {
        var out = [ComparisonPlayback.Cue(timeUs: 0, action: .begin(part))]
        let presses = TouchPlaying(task: task, events: events).presses
        for p in presses {
            out.append(.init(timeUs: p.onUs, action: .noteOn(pitch: p.pitch, velocity: p.velocity ?? 64, wrong: false)))
            out.append(.init(timeUs: p.soundEndUs, action: .noteOff(pitch: p.pitch)))
        }
        func order(_ a: ComparisonPlayback.Cue.Action) -> Int { if case .begin = a { return 0 }; if case .noteOff = a { return 1 }; return 2 }
        out = out.enumerated().sorted { ($0.element.timeUs, order($0.element.action), $0.offset) < ($1.element.timeUs, order($1.element.action), $1.offset) }.map(\.element)
        out.append(.init(timeUs: (presses.map(\.soundEndUs).max() ?? 0) + 300_000, action: .finish))
        return out
    }

    /// Both versions, one after the other: the first as `.mine`, the second as `.example` (the player's names for its parts).
    public static func pair(_ goal: TouchGoal, task: TouchTask, goodFirst: Bool) -> [ComparisonPlayback.Cue] {
        let a = TouchVersion(goal, task: task, good: goodFirst).cues(as: .mine, task: task)
        let b = TouchVersion(goal, task: task, good: !goodFirst).cues(as: .example, task: task)
        let end = a.last?.timeUs ?? 0, start = end + ComparisonPlayback.pauseUs
        return a.dropLast() + [.init(timeUs: end, action: .pause)] + b.map { .init(timeUs: $0.timeUs + start, action: $0.action) }
    }
}
