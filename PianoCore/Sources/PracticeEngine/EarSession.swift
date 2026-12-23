/// Match a single melody in order. Rhythm is checked independently in a counted take.
public struct EarSession: Sendable {
    public enum Result: Equatable, Sendable {
        case listening, correct, wrong(index: Int, high: Bool), chord
    }
    private let expected: [Int]
    private let start: Int64
    private var held: Set<Int> = []
    private var previous: Int64?
    public private(set) var matched = 0
    public private(set) var result = Result.listening

    public init(notes: [Int], startUs: Int64) { expected = notes; start = startUs }

    /// Keep watching for a simultaneous key even after the final correct note.
    public mutating func key(_ pitch: Int, down: Bool, at time: Int64) {
        guard time >= start else { return }
        if !down { held.remove(pitch); return }
        guard held.insert(pitch).inserted else { return }
        if let previous, time - previous < 35_000 { result = .chord; return }
        previous = time
        guard result == .listening, matched < expected.count else { return }
        guard pitch == expected[matched] else {
            result = .wrong(index: matched, high: pitch > expected[matched])
            return
        }
        matched += 1
        if matched == expected.count { result = .correct }
    }
}
