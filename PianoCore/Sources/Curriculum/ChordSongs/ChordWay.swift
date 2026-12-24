import MusicModel

/// The ways to play a song from its chords, easiest first, named as lessons P5.2 and P5.4 name them where they teach one.
public enum ChordWay: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case held, rootAndFifth, steady, broken, rollingRight, rollingLeft, driving

    public var id: String { rawValue }

    /// The ways as the page lists them, easiest first. How hard they are against each other depends a little on the beats
    /// (measured over ten made-up songs, `ChordMusicTests.testWaysGetHarderInOrder`).
    public static func inOrder(_ beats: ChordSheet.Beats) -> [ChordWay] {
        switch beats {
        case .four: return allCases
        case .three: return [.held, .steady, .rootAndFifth, .broken, .rollingRight, .rollingLeft, .driving]
        case .six: return [.held, .rootAndFifth, .steady, .broken, .driving, .rollingLeft, .rollingRight]
        }
    }

    public var title: String {
        switch self {
        case .held: return "Held chords"
        case .rootAndFifth: return "Root and fifth"
        case .steady: return "Steady chords"
        case .broken: return "Broken chord"
        case .rollingRight: return "Rolling right hand"
        case .rollingLeft: return "Rolling left hand"
        case .driving: return "Driving"
        }
    }

    /// One line on what the hands do.
    public var line: String {
        switch self {
        case .held: return "One chord a bar, one low note."
        case .rootAndFifth: return "The low note, then the note a fifth above it."
        case .steady: return "The chord again on every beat."
        case .broken: return "The left hand plays the chord one note at a time."
        case .rollingRight: return "The right hand rolls the chord, over a held octave."
        case .rollingLeft: return "The left hand rolls, twice as fast."
        case .driving: return "Low notes all through, chords off the beat."
        }
    }

    /// The lesson that helps with it, or nil when none is about this pattern.
    public var lessonId: String? {
        switch self {
        case .held: return "p5.1"
        case .rootAndFifth, .broken: return "p5.2"
        case .rollingLeft: return "p5.5"
        case .steady, .rollingRight, .driving: return nil
        }
    }

    /// One note of the little picture of a bar.
    public struct Dash: Hashable, Sendable {
        public var isRight: Bool
        /// From the start of the bar, as shares of it.
        public var start: Double, length: Double
        /// 0 is the hand's lowest note, 2 its highest.
        public var height: Int
    }

    /// One bar of it as dashes, higher notes higher up: the picture on its card.
    public func picture(_ beats: ChordSheet.Beats) -> [Dash] {
        let bar = pattern(beats), full = beats == .four ? 8.0 : 6.0
        var out: [Dash] = []
        func add(_ isRight: Bool, _ at: Int, _ length: Int, _ heights: [Int]) {
            out += heights.map { Dash(isRight: isRight, start: Double(at) / full, length: Double(length) / full, height: $0) }
        }
        for hit in bar.right {
            switch hit.note {
            case .chord: add(true, hit.at, hit.length, [0, 1, 2])
            case .low: add(true, hit.at, hit.length, [0])
            case .middle: add(true, hit.at, hit.length, [1])
            case .high: add(true, hit.at, hit.length, [2])
            }
        }
        for hit in bar.left {
            switch hit.note {
            case .bass: add(false, hit.at, hit.length, [0])
            case .middle: add(false, hit.at, hit.length, [1])
            case .octave: add(false, hit.at, hit.length, [2])
            case .both: add(false, hit.at, hit.length, [0, 2])
            }
        }
        return out
    }

    enum Right { case chord, low, middle, high }
    enum Left { case bass, middle, octave, both }
    struct Hit<Note> { let at: Int, length: Int, note: Note }

    /// One bar of the pattern in eighth notes. A chord that does not last the bar plays it from the start and is cut off.
    func pattern(_ beats: ChordSheet.Beats) -> (right: [Hit<Right>], left: [Hit<Left>]) {
        let full = beats == .four ? 8 : 6
        func each<N>(_ length: Int, _ notes: [N]) -> [Hit<N>] { notes.enumerated().map { Hit(at: $0.offset * length, length: length, note: $0.element) } }
        func hits<N>(_ list: [(Int, N)]) -> [Hit<N>] {
            var at = 0
            return list.map { length, note in defer { at += length }; return Hit(at: at, length: length, note: note) }
        }
        func chords(_ lengths: [Int]) -> [Hit<Right>] { hits(lengths.map { ($0, .chord) }) }
        switch (self, beats) {
        case (.held, _): return (chords([full]), hits([(full, .bass)]))
        case (.rootAndFifth, .four): return (chords([4, 4]), hits([(4, .bass), (4, .middle)]))
        case (.rootAndFifth, .three): return (chords([6]), hits([(4, .bass), (2, .middle)]))
        case (.rootAndFifth, .six): return (chords([3, 3]), hits([(3, .bass), (3, .middle)]))
        case (.steady, .four): return (chords([2, 2, 2, 2]), hits([(4, .bass), (4, .bass)]))
        case (.steady, .three): return (chords([2, 2, 2]), hits([(6, .bass)]))
        case (.steady, .six): return (chords([1, 1, 1, 1, 1, 1]), hits([(3, .bass), (3, .bass)]))
        case (.broken, .four): return (chords([8]), each(2, [.bass, .middle, .octave, .middle]))
        case (.broken, .three): return (chords([6]), each(2, [.bass, .middle, .octave]))
        case (.broken, .six): return (chords([6]), hits([(2, .bass), (1, .middle), (3, .octave)]))
        case (.rollingRight, .four): return (each(1, [.low, .middle, .high, .middle, .low, .middle, .high, .middle]), hits([(8, .both)]))
        case (.rollingRight, .three): return (each(1, [.low, .middle, .high, .middle, .high, .middle]), hits([(6, .both)]))
        case (.rollingRight, .six): return (each(1, [.low, .middle, .high, .low, .middle, .high]), hits([(6, .both)]))
        case (.rollingLeft, .four): return (chords([4, 4]), each(1, [.bass, .middle, .octave, .middle, .bass, .middle, .octave, .middle]))
        case (.rollingLeft, .three): return (chords([6]), each(1, [.bass, .middle, .octave, .middle, .octave, .middle]))
        case (.rollingLeft, .six): return (chords([3, 3]), each(1, [.bass, .middle, .octave, .middle, .octave, .middle]))
        case (.driving, .four): return (chords([3, 3, 2]), each(1, Array(repeating: .bass, count: 8)))
        case (.driving, .three): return (chords([3, 3]), each(1, Array(repeating: .bass, count: 6)))
        case (.driving, .six): return (chords([2, 1, 2, 1]), each(1, Array(repeating: .bass, count: 6)))
        }
    }
}
