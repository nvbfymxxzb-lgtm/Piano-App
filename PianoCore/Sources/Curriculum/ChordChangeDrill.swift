import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// Close-position voicings from P3.3 and P5.3. One octave higher on the right.
public struct ChordChangeDrill: Identifiable, Sendable {
    public struct Shape: Sendable {
        public let chord: ChordSpec
        public let pitches: [SpelledPitch]
        public var keys: Set<Int> { Set(pitches.map(\.midi)) }
        public var symbol: String { chord.symbol }
        public var names: String { pitches.map(\.description).joined(separator: "  ") }
        public var bassCue: String { "\(chord.bass) lowest" }
        public func advice(_ held: Set<Int>) -> String {
            switch ExerciseChecker.chord(held: held, spec: chord, requireInversion: true) {
            case .wrongInversion: return "Right chord. Put \(chord.bass) at the bottom."
            case .wrongNotes(let extra): return "Lift \(MIDINote.name(extra[0]))."
            case .correct where held != keys: return "Right chord. Use the keys shown in this octave."
            default:
                if let next = pitches.first(where: { !held.contains($0.midi) }) { return "Add \(next)." }
                return "Shape found."
            }
        }
    }

    public let id: Int
    public let shapes: [Shape]
    public var title: String { shapes.map(\.symbol).joined(separator: shapes.count == 2 ? " ↔ " : " → ") }
    public var changes: Int { shapes.count == 3 ? 9 : 8 }
    public var targets: [Set<Int>] { (0...changes).map { shapes[$0 % shapes.count].keys } }
    public func pair(_ index: Int) -> String {
        "\(shapes[index % shapes.count].symbol) → \(shapes[(index+1) % shapes.count].symbol)"
    }

    public static func library(right: Bool) -> [Self] {
        func shape(_ root: String, _ bass: Int, _ inversion: Int = 0, minor: Bool = false) -> Shape {
            let spec = ChordSpec(root: root, quality: minor ? .minor : .major, inversion: inversion)
            return Shape(chord: spec, pitches: spec.pitches(above: bass + (right ? 12 : 0)))
        }
        let c = shape("C",48), f = shape("F",48,2), g = shape("G",47,1), am = shape("A",45,minor:true)
        let routes: [[Shape]] = [
            [c,f], [c,g], [f,g], [g,am], [am,f], [c,f,g], [c,g,am,f],
            [shape("G",55),shape("D",54,1),shape("E",52,minor:true),shape("C",55,2)],
            [shape("F",53),shape("C",52,1),shape("D",50,minor:true),shape("Bb",53,2)]
        ]
        return routes.enumerated().map { Self(id: $0.offset, shapes: $0.element) }
    }

    /// Return the source index of the change to isolate. Require repeated evidence.
    public func repair(_ results: [ChordChangeSession.Landing], strict: Bool) -> Int? {
        for misses in [results.map { !$0.correct }, results.map { $0.correct && !$0.onBeat },
                       results.map { strict && $0.correct && !$0.together }] {
            let counts = shapes.indices.map { i in misses.indices.filter { $0 % shapes.count == i && misses[$0] }.count }
            if let worst = counts.max(), worst >= 2 { return counts.firstIndex(of: worst) }
        }
        return nil
    }
}

public struct ChordChangeProgress: Codable, Hashable, Sendable {
    public struct Options: Codable, Hashable, Sendable {
        public var drill = 0
        public var right = false
        public var bpm = 60
        public var beats = 4
        public var guided = true
        public init() {}
        public var valid: Bool {
            (0..<9).contains(drill) && (40...100).contains(bpm) && bpm % 5 == 0 && [2,4].contains(beats)
        }
        fileprivate func key(strict: Bool) -> String { "v1.\(drill).\(right).\(beats).\(guided).\(strict)" }
    }
    public var options = Options()
    private struct Round: Codable, Hashable, Sendable {
        let key: String
        let bpm: Int
        let steady: Bool
        let onBeat: [Bool]
        let correct: [Bool]
    }
    private var rounds: [Round] = []
    private var best: [String:Int] = [:]
    public init() {}
    public var valid: Bool { options.valid && rounds.count <= 30 && best.count <= 144 }
    public func bestTempo(strict: Bool) -> Int? { best[options.key(strict: strict)] }
    public var count: Int { rounds.count }

    @discardableResult
    public mutating func record(_ results: [ChordChangeSession.Landing], strict: Bool) -> Bool {
        guard options.valid, results.count == (options.drill == 5 ? 9 : 8) else { return false }
        let steady = results.allSatisfy { $0.correct && (!strict || $0.together) } &&
            results.filter { !$0.onBeat }.count <= 1
        let key = options.key(strict: strict)
        let twice = steady && rounds.last?.steady == true && rounds.last?.key == key && rounds.last?.bpm == options.bpm
        if twice { best[key] = max(best[key] ?? 0, options.bpm) }
        rounds.append(Round(key: key, bpm: options.bpm, steady: steady,
                            onBeat: results.map(\.onBeat), correct: results.map(\.correct)))
        if rounds.count > 30 { rounds.removeFirst() }
        return twice
    }
}
