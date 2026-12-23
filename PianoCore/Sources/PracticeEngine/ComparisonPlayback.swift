import MusicModel

/// The sound of "Hear the difference": the learner's keys, the written notes, or one after the other, as timed cues for
/// the app's sequencer. The same speed and, In time, the same beat apply to both.
public enum ComparisonPlayback {
    public enum Part: String, Hashable, Sendable { case mine, example }
    public enum Choice: String, CaseIterable, Hashable, Sendable { case mine, example, compare }

    /// Listening speeds, as a share of the speed practised.
    public static let speeds = [50, 75, 100]

    public struct Cue: Hashable, Sendable {
        public enum Action: Hashable, Sendable {
            case begin(Part)
            /// Between the two parts of Compare.
            case pause
            case click(accent: Bool)
            case noteOn(pitch: Int, velocity: Int, wrong: Bool)
            case noteOff(pitch: Int)
            /// The notes to show on the music, as keys of the drawn page; none after a wrong key, so its mark is seen.
            case follow([String])
            case finish
        }
        public var timeUs: Int64
        public var action: Action
    }

    /// How long a note still sounding at the end of a shorter span may ring on, at the speed practised.
    static let ringUs: Int64 = 500_000
    /// Silence between the two parts of Compare, whatever the speed.
    public static let pauseUs: Int64 = 1_000_000
    /// Keys this close together move the marker on the music as one chord.
    static let chordUs: Int64 = 80_000

    /// `clicks`: In time only, two beats before the first and then every beat, so an early or late note is heard against
    /// something. Wait for me had no beat, so it never has clicks.
    public static func cues(_ comparison: PerformanceComparison, span: PerformanceComparison.Span, page: PerformanceComparison.Page,
                            choice: Choice, speed: Int, clicks: Bool) -> [Cue] {
        let parts: [Part] = choice == .compare ? [.mine, .example] : [choice == .mine ? .mine : .example]
        var out: [Cue] = []
        var clock: Int64 = 0
        for (i, part) in parts.enumerated() {
            if i > 0 {
                out.append(Cue(timeUs: clock, action: .pause))
                clock += pauseUs
            }
            let made = take(comparison, span: span, page: page, part: part, clicks: clicks && comparison.mode == .rhythm)
            func scaled(_ t: Int64) -> Int64 { clock + t * 100 / Int64(max(speed, 1)) }
            out.append(Cue(timeUs: clock, action: .begin(part)))
            out += made.cues.map { Cue(timeUs: scaled($0.timeUs), action: $0.action) }
            clock = scaled(made.lengthUs)
        }
        out.append(Cue(timeUs: clock + 300_000, action: .finish))
        return out
    }

    private struct Sound { var on: Int64; var off: Int64; var pitch: Int; var velocity: Int; var wrong: Bool }

    /// One part at the speed practised, its first cue at zero or later.
    private static func take(_ c: PerformanceComparison, span: PerformanceComparison.Span, page: PerformanceComparison.Page,
                             part: Part, clicks: Bool) -> (cues: [Cue], lengthUs: Int64) {
        let bars = c.bars(span), t = c.timeline
        let start = t.measureStartsUs[bars.lowerBound]
        let end = bars.upperBound + 1 < t.measureStartsUs.count ? t.measureStartsUs[bars.upperBound + 1] : t.totalUs
        let written = t.attacks(for: c.hand).filter { bars.contains($0.occurrenceIndex - t.passage.firstOccurrence) }
        let byId = Dictionary(written.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        var sounds: [Sound] = []
        var follows: [(Int64, [String])] = []
        switch part {
        case .mine:
            let presses = c.presses.filter { bars.contains($0.bar) }
            var chordStart = Int64.min, keys: [String] = []
            for p in presses {
                // A key reported twice at one moment: the first has no length and makes no sound.
                if p.endUs > p.timeUs { sounds.append(Sound(on: p.timeUs, off: p.endUs, pitch: p.pitch, velocity: p.velocity, wrong: p.verdict == .wrong)) }
                let shown = p.attackIds.compactMap { byId[$0].flatMap { page.key($0) } }
                if !shown.isEmpty {
                    if chordStart == .min || p.timeUs - chordStart > chordUs { chordStart = p.timeUs; keys = [] }
                    keys += shown
                    follows.append((p.timeUs, keys))
                } else if p.verdict == .wrong {
                    chordStart = .min
                    follows.append((p.timeUs, []))
                }
            }
        case .example:
            // As Listen plays it: written lengths, ties held, the left hand a little softer.
            var last: [Int: Int] = [:]
            for a in written {
                let off = a.timeUs + max(1, a.durationUs - min(30_000, a.durationUs / 4))
                if let i = last[a.midi], sounds[i].off >= a.timeUs {
                    // One key for both hands, or struck again while it sounds.
                    if sounds[i].on == a.timeUs { sounds[i].off = max(sounds[i].off, off); continue }
                    sounds[i].off = a.timeUs
                }
                last[a.midi] = sounds.count
                sounds.append(Sound(on: a.timeUs, off: off, pitch: a.midi, velocity: a.hand == .right ? 78 : 62, wrong: false))
            }
            follows = ExpectedAttack.groupedByTime(written).map { group in (group.key, group.value.compactMap { page.key($0) }) }
        }

        // A span that stops before the passage does: what is still held rings on briefly, the same in both parts.
        if bars.upperBound + 1 < t.measureStartsUs.count, let latest = sounds.map(\.on).max() {
            let cap = (c.mode == .wait && part == .mine ? latest : max(end, latest)) + ringUs
            for i in sounds.indices { sounds[i].off = min(sounds[i].off, cap) }
        }

        // Where the part starts. In time, the same place on the beat for both, so a late entrance is late.
        var beats: [Int64] = []
        var zero = sounds.map(\.on).min() ?? start
        if c.mode == .rhythm {
            zero = min(zero, start)
            if clicks {
                beats = t.beatTimesUs.filter { $0 >= start && $0 < end }
                let beat = beats.count > 1 ? beats[1] - beats[0]
                    : t.beatTimesUs.count > 1 ? t.beatTimesUs[1] - t.beatTimesUs[0] : 500_000
                let first = beats.first ?? start
                beats = [first - 2 * beat, first - beat] + beats
                zero = min(zero, beats[0])
            }
        }

        var cues: [Cue] = []
        for b in beats { cues.append(Cue(timeUs: b - zero, action: .click(accent: t.downbeatTimesUs.contains(b)))) }
        for f in follows { cues.append(Cue(timeUs: f.0 - zero, action: .follow(f.1))) }
        for s in sounds {
            cues.append(Cue(timeUs: s.on - zero, action: .noteOn(pitch: s.pitch, velocity: s.velocity, wrong: s.wrong)))
            cues.append(Cue(timeUs: s.off - zero, action: .noteOff(pitch: s.pitch)))
        }
        func order(_ a: Cue.Action) -> Int {
            switch a {
            case .noteOff: return 0
            case .click: return 1
            case .follow: return 2
            default: return 3
            }
        }
        cues = cues.enumerated().sorted {
            ($0.element.timeUs, order($0.element.action), $0.offset) < ($1.element.timeUs, order($1.element.action), $1.offset)
        }.map(\.element)
        var length = (sounds.map(\.off).max() ?? zero) - zero
        if c.mode == .rhythm { length = max(length, end - zero) }
        return (cues, length)
    }
}

/// What is sounding now. Each start gets a token; a cue left over from an older one is refused, so nothing sounds after
/// Stop, a new choice, leaving the screen or a disconnect.
public struct ComparisonTransport: Sendable {
    public enum State: Hashable, Sendable { case stopped, playing(ComparisonPlayback.Part), pausing }
    public private(set) var state: State = .stopped
    public private(set) var sounding: Set<Int> = []
    /// Sounding keys the grader counted wrong.
    public private(set) var wrong: Set<Int> = []
    private var token = 0

    public init() {}
    public var isPlaying: Bool { state != .stopped }

    /// Call after `stop`, whose notes must be let go first.
    public mutating func start(with part: ComparisonPlayback.Part) -> Int {
        token += 1
        state = .playing(part)
        return token
    }

    /// Takes a cue into account. False when it belongs to playback already stopped: then do nothing with it.
    public mutating func accept(_ action: ComparisonPlayback.Cue.Action, token: Int) -> Bool {
        guard token == self.token, isPlaying else { return false }
        switch action {
        case .begin(let part): state = .playing(part)
        case .pause: state = .pausing
        case .noteOn(let pitch, _, let isWrong):
            sounding.insert(pitch)
            if isWrong { wrong.insert(pitch) } else { wrong.remove(pitch) }
        case .noteOff(let pitch): sounding.remove(pitch); wrong.remove(pitch)
        case .finish: state = .stopped
        case .click, .follow: break
        }
        return true
    }

    /// Ends playback at once. Returns the keys to let go.
    public mutating func stop() -> [Int] {
        token += 1
        state = .stopped
        defer { sounding = []; wrong = [] }
        return sounding.sorted()
    }
}
