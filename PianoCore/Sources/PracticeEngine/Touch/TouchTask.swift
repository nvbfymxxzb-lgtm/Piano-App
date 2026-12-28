import MusicModel

/// What a touch lesson listens for.
public enum TouchGoal: String, Codable, CaseIterable, Hashable, Sendable {
    case even, joined, short, grow, lean, tune, together, pedal

    /// Without loudness from the keys these cannot be judged.
    var needsLoudness: Bool { [.even, .short, .grow, .lean, .tune].contains(self) }
    /// A pedal held down hides what the keys do here.
    var needsNoPedal: Bool { [.joined, .short, .lean].contains(self) }
}

/// The few notes a lesson asks for: one moment after another, for one hand or both.
public struct TouchTask: Codable, Hashable, Sendable {
    public struct Step: Codable, Hashable, Sendable {
        public var right: [Int]
        public var left: [Int]
        public var beats: Double
        public init(right: [Int] = [], left: [Int] = [], beats: Double = 1) { self.right = right; self.left = left; self.beats = beats }
        public func keys(_ hand: Hand) -> [Int] { hand == .right ? right : left }
        enum CodingKeys: String, CodingKey { case right, left, beats }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            right = try c.decodeIfPresent([Int].self, forKey: .right) ?? []
            left = try c.decodeIfPresent([Int].self, forKey: .left) ?? []
            beats = try c.decodeIfPresent(Double.self, forKey: .beats) ?? 1
        }
    }
    public var steps: [Step]
    /// The speed of the two versions to hear. The learner's own speed is free.
    public var bpm: Int
    public init(steps: [Step], bpm: Int = 72) { self.steps = steps; self.bpm = bpm }

    public var hands: [Hand] { [Hand.right, .left].filter { h in steps.contains { !$0.keys(h).isEmpty } } }
}

/// A try, read from the keys and the pedal: which key was which note of the task, and when it sounded.
public struct TouchPlaying: Sendable {
    public struct Press: Hashable, Sendable {
        public var step: Int
        public var hand: Hand
        public var pitch: Int
        public var onUs: Int64
        /// When the key came up.
        public var offUs: Int64
        /// When its sound ended: later than `offUs` when the pedal held it.
        public var soundEndUs: Int64
        public var velocity: Int?
    }

    public enum Problem: String, Codable, CaseIterable, Hashable, Sendable {
        case wrongNotes, tooFew, noLoudness, noPedal, pedalDown, disconnected
    }

    /// How far a try has come, for the screen that listens.
    public enum Progress: Hashable, Sendable {
        case waiting(step: Int)
        /// Every note was played; keys or the pedal are still down.
        case lettingGo
        case over
        case wrongNote
    }

    public let task: TouchTask
    public private(set) var presses: [Press] = []
    /// The pedal's moves, from the first note on. A pedal already down then counts as down from that moment.
    public private(set) var pedal: [(timeUs: Int64, down: Bool)] = []
    public private(set) var problem: Problem?
    public private(set) var progress: Progress
    public private(set) var fromScreen = false

    public init(task: TouchTask, events: [PerformanceEvent]) {
        self.task = task
        let events = events.sorted { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }
        var left: [Hand: [(step: Int, keys: Set<Int>)]] = [:]
        for h in task.hands { left[h] = task.steps.enumerated().compactMap { $1.keys(h).isEmpty ? nil : ($0, Set($1.keys(h))) } }
        var taken: [(index: Int, step: Int, hand: Hand)] = []
        for (i, e) in events.enumerated() {
            if e.type == .disconnect { problem = .disconnected; break }
            guard e.type == .noteOn, let p = e.pitch else { continue }
            if left.values.allSatisfy(\.isEmpty) { break }
            guard let hand = task.hands.first(where: { left[$0]?.first?.keys.contains(p) == true }) else { problem = .wrongNotes; break }
            taken.append((i, left[hand]![0].step, hand))
            left[hand]![0].keys.remove(p)
            if left[hand]![0].keys.isEmpty { left[hand]!.removeFirst() }
        }
        let allPlayed = left.values.allSatisfy(\.isEmpty)
        if problem == nil, !allPlayed { problem = .tooFew }

        let end = events.last?.timeUs ?? 0
        let start = taken.first.map { events[$0.index].timeUs } ?? 0
        var down = false
        for e in events where e.type == .pedal {
            let now = (e.pedalValue ?? 0) >= 64
            if now != down { pedal.append((max(e.timeUs, start), now)); down = now }
        }
        // Moves before the first note only leave the pedal up or down.
        let before = pedal.filter { $0.timeUs <= start }.last
        pedal = (before?.down == true ? [(start, true)] : []) + pedal.filter { $0.timeUs > start }

        for t in taken {
            let on = events[t.index], p = on.pitch!
            let later = events[(t.index + 1)...]
            let up = later.first { $0.type == .noteOff && $0.pitch == p }?.timeUs ?? end
            var sound = up
            if pedal.last(where: { $0.timeUs <= up })?.down == true { sound = pedal.first { $0.timeUs > up && !$0.down }?.timeUs ?? end }
            // Struck again: the old sound ends there.
            if let again = later.first(where: { $0.type == .noteOn && $0.pitch == p })?.timeUs { sound = min(sound, again) }
            presses.append(Press(step: t.step, hand: t.hand, pitch: p, onUs: on.timeUs, offUs: up, soundEndUs: sound, velocity: on.velocity))
            if on.source == .screen { fromScreen = true }
        }

        var held = ActiveNotes()
        for e in events { held.apply(e) }
        if problem == .wrongNotes { progress = .wrongNote }
        else if allPlayed { progress = held.held.isEmpty && !held.pedalDown ? .over : .lettingGo }
        else { progress = .waiting(step: left.values.compactMap { $0.first?.step }.min() ?? 0) }
    }

    public func presses(_ step: Int, _ hand: Hand? = nil) -> [Press] { presses.filter { $0.step == step && (hand == nil || $0.hand == hand) } }
    public var averageLoudness: Double {
        let v = presses.compactMap(\.velocity)
        return v.isEmpty ? 64 : Double(v.reduce(0, +)) / Double(v.count)
    }
    /// When each step began: its first key.
    public var onsets: [Int64] { task.steps.indices.compactMap { s in presses(s).map(\.onUs).min() } }
    /// The usual length of a beat in this try.
    public var beatUs: Int64 {
        let o = onsets
        guard o.count == task.steps.count, o.count > 1, let first = o.first, let last = o.last, last > first else { return Int64(60_000_000 / max(task.bpm, 1)) }
        return max(1, Int64(Double(last - first) / task.steps.dropLast().map(\.beats).reduce(0, +)))
    }
}
