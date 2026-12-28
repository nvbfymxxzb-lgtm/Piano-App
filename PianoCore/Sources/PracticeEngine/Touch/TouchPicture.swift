import MusicModel

/// The picture of a try's sound, as shapes with no colours of their own: each note a block on a line, as long as its key was
/// down and as tall as it was loud, with its name below; a gap is a gap; the pedal has a line of its own. What stands out is
/// marked with a word and a shape as well, so nothing is said by colour alone. Drawn by the app and by `pianotool touch`.
public struct TouchPicture: Sendable, Equatable {
    public struct Block: Sendable, Equatable {
        /// `ringing`: the pedal held the sound after the key came up. `pedal`: the pedal was down.
        public enum Kind: String, Sendable { case key, ringing, pedal }
        public var kind: Kind
        public var hand: Hand
        public var x, y, width, height: Double
    }
    public struct Line: Sendable, Equatable {
        /// `floor`: what the blocks stand on. `level`: a loudness to compare with, dashed. `apart`: one hand's start beside the other's.
        public enum Kind: String, Sendable { case floor, level, apart }
        public var kind: Kind
        public var x1, y1, x2, y2: Double
    }
    public struct Word: Sendable, Equatable {
        /// `mark`: what stands out, drawn bold in a frame.
        public enum Kind: String, Sendable { case title, name, lane, mark }
        public var kind: Kind
        public var text: String
        /// The middle of the word; for a title or a lane, its left end.
        public var x, y: Double
    }
    /// A place that stands out, outlined and hatched: a gap, a key held too long, two chords sounding together.
    public struct Zone: Sendable, Equatable { public var x, y, width, height: Double }

    public private(set) var width: Double, height: Double
    public private(set) var blocks: [Block] = []
    public private(set) var lines: [Line] = []
    public private(set) var words: [Word] = []
    public private(set) var zones: [Zone] = []

    public static let mineTitle = "You", goalTitle = "The one to aim for"

    /// A try and the one to aim for, on the same scale and at the learner's own speed and loudness. Nil when the notes were
    /// not the ones asked for: then there is nothing to compare.
    public static func pair(_ goal: TouchGoal, task: TouchTask, events: [PerformanceEvent], width: Double = 440, height given: Double? = nil) -> (mine: TouchPicture, aim: TouchPicture)? {
        let height = given ?? (task.hands.count > 1 ? 330 : 230)
        let mine = TouchPlaying(task: task, events: events)
        guard mine.problem == nil else { return nil }
        let room = goal == .grow ? 30.0 : goal == .tune ? 20 : 18
        let version = TouchVersion(goal, task: task, good: true, beatUs: mine.beatUs, loudness: min(127 - room, max(room, mine.averageLoudness)))
        let aim = TouchPlaying(task: task, events: version.events)
        func length(_ p: TouchPlaying) -> Int64 { max(p.presses.map(\.offUs).max() ?? 0, p.pedal.last?.timeUs ?? 0) - (p.onsets.first ?? 0) }
        // A key kept down at the end does not squeeze everything else.
        let span = Double(min(max(length(mine), length(aim)), length(aim) * 5 / 4))
        // The loudest key of the two nearly fills its line.
        let top = Double((mine.presses + aim.presses).compactMap(\.velocity).max() ?? 100) * 1.05
        return (TouchPicture(goal, mine, title: mineTitle, marked: true, spanUs: span, top: top, width: width, height: height),
                TouchPicture(goal, aim, title: goalTitle, marked: false, spanUs: span, top: top, width: width, height: height))
    }

    init(_ goal: TouchGoal, _ p: TouchPlaying, title: String, marked: Bool, spanUs: Double, top: Double, width: Double, height: Double) {
        self.width = width; self.height = height
        let side = 14.0, start = Double(p.onsets.first ?? 0), scale = (width - 2 * side) / max(spanUs, 1)
        func x(_ us: Int64) -> Double { min(width - side, side + (Double(us) - start) * scale) }
        words.append(Word(kind: .title, text: title, x: side, y: 14))

        let hands = p.task.hands, withPedal = goal == .pedal
        let pedalRoom = withPedal ? 46.0 : 0, names = 18.0, over = 22.0, head = 26.0
        let lane = (height - head - pedalRoom) / Double(hands.count)
        let figures = TouchFigures(p)
        var floors: [Hand: Double] = [:]
        let tall = lane - names - over - (hands.count > 1 ? 14 : 0)
        func high(_ v: Double) -> Double { max(5, v / top * tall) }

        for (n, hand) in hands.enumerated() {
            let floor = head + Double(n + 1) * lane - names
            floors[hand] = floor
            lines.append(Line(kind: .floor, x1: side, y1: floor, x2: width - side, y2: floor))
            if hands.count > 1 {
                let name = hand == .right ? "Right hand" : "Left hand"
                words.append(Word(kind: .lane, text: goal == .tune && hand == .right ? "Right hand: the tune (dashes: as loud as the left hand)" : name, x: side + 5, y: floor - tall - over - 5))
            }
            for i in p.task.steps.indices {
                let here = p.presses(i, hand)
                guard let on = here.map(\.onUs).min(), let off = here.map(\.offUs).max() else { continue }
                let loud = here.compactMap(\.velocity).map(Double.init)
                let h = high(loud.isEmpty ? 64 : loud.reduce(0, +) / Double(loud.count))
                let left = x(on), right = max(left + 2, x(off))
                let ends = here.map(\.soundEndUs).max()!
                if withPedal && ends > off { blocks.append(Block(kind: .ringing, hand: hand, x: right, y: floor - h * 0.45, width: max(0, x(ends) - right), height: h * 0.45)) }
                blocks.append(Block(kind: .key, hand: hand, x: left, y: floor - h, width: right - left, height: h))
                let name = withPedal ? Self.chordName(p.task.steps[i].keys(hand)) : p.task.steps[i].keys(hand).map(Self.name).joined(separator: " ")
                words.append(Word(kind: .name, text: name, x: withPedal || p.task.steps[i].keys(hand).count > 1 ? left + 12 : left + min(12, (right - left) / 2 + 3), y: floor + 11))
            }
        }
        let main = floors[hands[0]]!
        func level(_ v: Double, _ floor: Double) { lines.append(Line(kind: .level, x1: side, y1: floor - high(v), x2: width - side, y2: floor - high(v))) }
        func mean(_ v: [Double]) -> Double { v.reduce(0, +) / Double(max(v.count, 1)) }
        func mark(_ text: String, _ x: Double, _ y: Double) { words.append(Word(kind: .mark, text: text, x: min(width - side - 28, max(side + 24, x)), y: y)) }
        func topOf(_ i: Int) -> Double { main - high(figures.loudness[i]) - 11 }
        let on = p.onsets
        guard on.count == p.task.steps.count else { return }

        switch goal {
        case .even:
            level(mean(figures.loudness), main)
        case .short:
            level(mean(Array(figures.loudness[..<TouchJudge.shortStart(p.task)])), main)
        case .grow, .lean:
            level(figures.loudness[0], main)
        case .tune:
            // The left hand's loudness, drawn across both: the tune should stand well above it.
            for h in hands { level(mean(p.presses.filter { $0.hand == .left }.compactMap(\.velocity).map(Double.init)), floors[h]!) }
        case .together:
            for i in on.indices {
                let r = p.presses(i, .right).map(\.onUs).min()!
                lines.append(Line(kind: .apart, x1: x(r), y1: main, x2: x(r), y2: floors[.left]!))
            }
        case .joined, .pedal: break
        }
        if withPedal {
            let floor = height - 6
            words.append(Word(kind: .lane, text: "Pedal down", x: side, y: floor - 26))
            lines.append(Line(kind: .floor, x1: side, y1: floor, x2: width - side, y2: floor))
            for (k, move) in p.pedal.enumerated() where move.down {
                let end = k + 1 < p.pedal.count ? p.pedal[k + 1].timeUs : p.presses.map(\.soundEndUs).max()!
                blocks.append(Block(kind: .pedal, hand: hands[0], x: x(move.timeUs), y: floor - 16, width: max(2, x(end) - x(move.timeUs)), height: 16))
            }
        }

        guard marked, case .notYet(let fault) = TouchJudge.verdict(goal, p) else { return }
        for i in fault.places {
            switch fault.kind {
            case .gap, .gaps:
                let off = x(p.presses(i).map(\.offUs).max()!), next = x(on[i + 1]), h = high(min(figures.loudness[i], figures.loudness[i + 1]))
                zones.append(Zone(x: off, y: main - h, width: next - off, height: h))
                mark("gap", (off + next) / 2, main - h - 11)
            case .blur:
                let next = x(on[i + 1]), off = x(p.presses(i).map(\.offUs).max()!), h = high(max(figures.loudness[i], figures.loudness[i + 1]))
                zones.append(Zone(x: next, y: main - h, width: off - next, height: h)); mark("both down", (off + next) / 2, main - h - 11)
            case .long, .longs: mark("long", x(on[i]) + 10, topOf(i))
            case .late:
                let even = x(on[i - 1] + p.beatUs), here = x(on[i])
                zones.append(Zone(x: min(even, here), y: main - high(figures.loudness[fault.kind == .late ? i - 1 : i]), width: abs(here - even), height: high(figures.loudness[fault.kind == .late ? i - 1 : i]))); mark("late", here, topOf(i))
            case .early:
                let even = x(on[i - 1] + p.beatUs), here = x(on[i])
                zones.append(Zone(x: min(even, here), y: main - high(figures.loudness[fault.kind == .late ? i - 1 : i]), width: abs(here - even), height: high(figures.loudness[fault.kind == .late ? i - 1 : i]))); mark("early", here, topOf(i))
            case .louder: mark("louder", x(on[i]) + 16, topOf(i))
            case .softer: mark("softer", x(on[i]) + 16, topOf(i))
            case .dip: mark("softer", x(on[i]) + 16, topOf(i))
            case .flat: mark("not much louder", x(on[i]) + 10, topOf(i))
            case .notSofter: mark("not much softer", x(on[i]) + 26, topOf(i))
            case .shortLouder: break
            case .under, .little: break
            case .apart, .aparts:
                let r = p.presses(i, .right).map(\.onUs).min()!, l = p.presses(i, .left).map(\.onUs).min()!
                zones.append(Zone(x: min(x(r), x(l)), y: floors[.left]! - tall - 11, width: abs(x(r) - x(l)), height: tall + 11))
                if i == fault.step { mark("\(r < l ? "right" : "left") first", (x(r) + x(l)) / 2 + 30, floors[.left]! - tall - 11) }
            case .pedalStayed:
                let h = high(figures.loudness[i - 1]) * 0.45, from = x(on[i])
                let to = i + 1 < on.count ? x(on[i + 1]) : x(p.presses(i).map(\.offUs).max()!)
                zones.append(Zone(x: from, y: main - h, width: to - from, height: h)); mark("two chords at once", from + 44, topOf(i))
            case .pedalEarly, .pedalLate, .pedalNotAgain, .pedalNotDown:
                let words: [TouchFault.Kind: String] = [.pedalEarly: "too soon", .pedalLate: "late", .pedalNotAgain: "stayed up", .pedalNotDown: "up already"]
                mark(words[fault.kind]!, x(on[i]) + 24, height - 32)
            case .silence:
                let ends = x(p.presses.filter { $0.step < i }.map(\.soundEndUs).max()!)
                zones.append(Zone(x: ends, y: main - 40, width: x(on[i]) - ends, height: 40)); mark("silence", (ends + x(on[i])) / 2, main - 51)
            }
        }
        if fault.kind == .shortLouder { mark("louder", x(on[TouchJudge.shortStart(p.task)]) + 20, topOf(TouchJudge.shortStart(p.task))) }
        if fault.kind == .under || fault.kind == .little { mark(fault.kind == .under ? "louder than the tune" : "nearly as loud", width - side - 70, floors[.left]! - tall - 11) }
    }

    static func name(_ midi: Int) -> String { ["C", "C♯", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"][((midi % 12) + 12) % 12] }
    /// The lessons' chords stand in root position: the lowest key names them.
    public static func chordName(_ keys: [Int]) -> String { keys.min().map(name) ?? "" }
}

extension TouchJudge {
    /// The fault of a try already read, for the picture. The pedal's rule reads events, so they are written out again.
    static func verdict(_ goal: TouchGoal, _ p: TouchPlaying) -> TouchOutcome {
        var events: [PerformanceEvent] = []
        for k in p.presses {
            events.append(.noteOn(k.pitch, at: k.onUs, velocity: k.velocity ?? 64)); events.append(.noteOff(k.pitch, at: k.offUs))
        }
        events += p.pedal.map { PerformanceEvent(seq: 0, type: .pedal, pedalValue: $0.down ? 127 : 0, timeUs: $0.timeUs) }
        return fault(goal, p, events: events).map(TouchOutcome.notYet) ?? .met
    }
}
