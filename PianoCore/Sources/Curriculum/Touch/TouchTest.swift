import Foundation
import MusicModel
import PracticeEngine

/// The owner's ten minutes at the piano: one short piece in which every bar is one try, each touch as asked and the other
/// way, three times each. It is imported and played like any score, so today's app records it; `read` finds the tries again
/// in the recording, and their figures are what the limits (`TouchLimits`) will be set from.
public enum TouchTest {
    public struct Way: Sendable {
        /// Printed above its first bar; short, so that it stands over that bar alone. The steps for the owner say it in full.
        public var words: String
        /// Nil for the rise and fall, which no lesson checks yet.
        public var goal: TouchGoal?
        /// As the lesson asks, or on purpose not.
        public var asked: Bool
    }
    public static let title = "Touch test"
    public static let times = 3
    public static let ways: [Way] = [
        Way(words: "1 joined", goal: .joined, asked: true),
        Way(words: "2 gaps", goal: .joined, asked: false),
        Way(words: "3 short", goal: .short, asked: true),
        Way(words: "4 grow", goal: .grow, asked: true),
        Way(words: "5 heavy, light", goal: .lean, asked: true),
        Way(words: "6 right louder", goal: .tune, asked: true),
        Way(words: "7 both alike", goal: .tune, asked: false),
        Way(words: "8 together", goal: .together, asked: true),
        Way(words: "9 change pedal", goal: .pedal, asked: true),
        Way(words: "10 hold pedal", goal: .pedal, asked: false),
        Way(words: "11 rise, fall", goal: nil, asked: true),
    ]
    public static var bars: Int { ways.count * times }
    /// C D E D C: start softly, grow to the top note, fade again.
    static let riseAndFall = TouchTask(steps: [60, 62, 64, 62, 60].map { .init(right: [$0]) }, bpm: 72)

    /// The short notes stand alone here, without the five joined ones before them (those are way 1).
    static func task(_ way: Way, _ pack: TouchPack) -> TouchTask {
        guard let goal = way.goal else { return riseAndFall }
        let task = pack.lessons.flatMap(\.turns).first { $0.goal == goal }!.task
        return goal == .short ? TouchTask(steps: Array(task.steps.suffix(5)), bpm: task.bpm) : task
    }

    /// The piece as MusicXML, with each way's words above its first bar.
    public static func musicXML(_ pack: TouchPack) throws -> String {
        let names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
        func key(_ m: Int) -> String { names[m % 12] + "\(m / 12 - 1)" }
        func bar(_ way: Way, _ hand: Hand) -> String {
            let steps = task(way, pack).steps
            guard steps.contains(where: { !$0.keys(hand).isEmpty }) else { return "r:h. r:h." }
            var out: [String] = [], beats = 0
            for (i, s) in steps.enumerated() where !s.keys(hand).isEmpty {
                // Until this hand's next note; a chord counts one beat here whatever the lesson gives it.
                let next = steps[(i + 1)...].firstIndex { !$0.keys(hand).isEmpty } ?? steps.count
                let length = way.goal == .lean ? 2 : next - i
                let keys = s.keys(hand).map(key)
                out.append((keys.count == 1 ? keys[0] : "[\(keys.joined(separator: " "))]") + (length == 2 ? ":h" : ":q"))
                beats += length
            }
            if 6 - beats > 0 { out.append(6 - beats == 1 ? "r:q" : "r:h") }
            return out.joined(separator: " ")
        }
        let all = ways.flatMap { Array(repeating: $0, count: times) }
        let source = SongSource(title: title, time: "6/4", tempo: 72, rh: all.map { bar($0, .right) }.joined(separator: " | "), lh: all.map { bar($0, .left) }.joined(separator: " | "))
        var parts = MusicXMLWriter.write(try TinyNotation.parse(source)).components(separatedBy: "<note>")
        // The words go before the first note of a way's first bar.
        var seen = -1
        for i in parts.indices.dropLast() {
            seen += parts[i].components(separatedBy: "<measure ").count - 1
            if parts[i].contains("<measure "), seen % times == 0 {
                parts[i] += "<direction placement=\"above\"><direction-type><words font-weight=\"bold\">\(ways[seen / times].words)</words></direction-type></direction>"
            }
        }
        return parts.joined(separator: "<note>")
    }

    public struct Try: Sendable {
        public var way: Way
        public var task: TouchTask
        public var events: [PerformanceEvent]
    }

    /// Why a recording of the piece cannot be read, in a plain sentence: it is of an older or a changed piece.
    public static func refusal(_ trace: PerformanceTrace) -> String? {
        guard let score = trace.header.scoreSnapshot, score.title == title, score.measures.count != bars else { return nil }
        return "This recording is of a touch test with \(score.measures.count) bars. The touch test now has \(bars), so this one is not read. Import the new file and play that."
    }

    /// The tries in a recording of the piece: each bar's events, from its first right key to just before the next bar's.
    public static func read(_ trace: PerformanceTrace, pack: TouchPack) -> [Try] {
        guard trace.header.mode == .wait, let score = trace.header.scoreSnapshot, score.measures.count == bars else { return [] }
        var session = WaitModeSession(timeline: score.timeline(passage: trace.header.passage), hand: trace.header.hand, tolerances: trace.header.tolerances ?? Tolerances())
        for e in trace.events { _ = session.handle(e) }
        var start: [Int: Int64] = [:]
        for e in session.evaluations where e.classification == .hit {
            if let bar = e.measureIndex, let seq = e.observedSeqs.first { start[bar] = min(start[bar] ?? .max, seq) }
        }
        let events = trace.events.sorted { $0.seq < $1.seq }
        return (0..<score.measures.count).compactMap { bar in
            guard let from = start[bar] else { return nil }
            let until = start[bar + 1] ?? .max, way = ways[bar / times]
            var mine = events.filter { $0.seq >= from && $0.seq < until }
            // The pedal as it stood when the try began.
            if let before = events.last(where: { $0.seq < from && $0.type == .pedal }) { var b = before; b.timeUs = mine.first?.timeUs ?? 0; mine.insert(b, at: 0) }
            return Try(way: way, task: task(way, pack), events: mine)
        }
    }

    /// Every try's figures, for setting the limits by eye.
    public static func report(_ tries: [Try]) -> String {
        func list(_ v: [Double]) -> String { v.map { "\(Int($0.rounded()))" }.joined(separator: " ") }
        var out: [String] = [], last = ""
        for t in tries {
            if t.way.words != last { out.append("\n\(t.way.words)"); last = t.way.words }
            let p = TouchPlaying(task: t.task, events: t.events)
            if let problem = p.problem { out.append("  could not be read: \(problem.rawValue)"); continue }
            let f = TouchFigures(p)
            switch t.way.goal {
            case .joined, .even: out.append("  overlap ms \(list(f.overlap))   distance ms \(list(f.spacing))   loudness \(list(f.loudness))")
            case .short: out.append("  key down ms \(list(f.held))   distance ms \(list(f.spacing))   loudness \(list(f.loudness))")
            case .grow, .lean, nil: out.append("  loudness \(list(f.loudness))   overlap ms \(list(f.overlap))")
            case .tune: out.append("  right hand louder by \(Int((f.rightOver ?? 0).rounded()))   loudness right \(list(p.presses.filter { $0.hand == .right }.compactMap(\.velocity).map(Double.init))), left \(list(p.presses.filter { $0.hand == .left }.compactMap(\.velocity).map(Double.init)))")
            case .together: out.append("  left hand first by ms \(list(f.leftFirst.map(\.ms)))")
            case .pedal:
                let on = p.onsets
                let moves = p.pedal.map { m -> String in
                    let i = on.enumerated().min { abs($0.element - m.timeUs) < abs($1.element - m.timeUs) }!.offset
                    return "\(m.down ? "down" : "up") \((m.timeUs - on[i]) / 1000) ms from chord \(i + 1)"
                }
                out.append("  \(moves.isEmpty ? "no pedal" : moves.joined(separator: ", "))   silence ms \(list(f.silence))")
            }
        }
        let pedal = Set(tries.flatMap(\.events).filter { $0.type == .pedal }.compactMap(\.pedalValue)).sorted()
        out.append("\nPedal values that arrived: \(pedal.isEmpty ? "none" : pedal.map(String.init).joined(separator: " "))\(pedal.count > 2 ? " (a pedal with steps between up and down)" : "")")
        return out.joined(separator: "\n")
    }
}
