import MusicModel

/// Which bars to play, chosen by where to start and how many (docs/UX-PLAN.md, "Just play"). A tap on the music moves
/// the start and keeps the number of bars, so a tap never narrows the passage to one bar unasked.
/// Bars are measure indexes in the score. An opening pickup belongs to the first full bar and is not counted.
public struct BarChoice: Equatable, Sendable {
    public enum Length: Hashable, Sendable { case bars(Int), toEnd }
    /// The numbers of bars offered as one tap.
    public static let offered = [1, 2, 4, 8]

    /// Measures in the piece, a pickup included.
    public let measureCount: Int
    public let hasPickup: Bool
    public private(set) var first: Int
    public private(set) var last: Int
    /// What a new start keeps. After a tap near the end, `last` can come sooner than this.
    public private(set) var length: Length
    /// The start was just tapped, so a tap on a later bar sets the end.
    public private(set) var choosingEnd = false

    /// The choice that describes a passage already on screen.
    public init(first: Int, last: Int, measureCount: Int, hasPickup: Bool = false) {
        let end = max(measureCount - 1, 0)
        self.measureCount = max(measureCount, 1)
        self.hasPickup = hasPickup && measureCount > 1
        self.first = min(max(first, 0), end)
        self.last = min(max(last, self.first), end)
        length = .toEnd
        if !isWholePiece { length = .bars(barsChosen) }
    }

    private var end: Int { measureCount - 1 }
    public var isWholePiece: Bool { first == 0 && last == end }
    /// Full bars in the piece.
    public var barCount: Int { measureCount - (hasPickup ? 1 : 0) }
    /// Full bars in the passage; the pickup alone counts as one.
    public var barsChosen: Int { max(1, last - first + 1 - (hasPickup && first == 0 ? 1 : 0)) }
    /// The one-tap numbers that are shorter than the piece.
    public var lengths: [Int] { BarChoice.offered.filter { $0 < barCount } }

    private func end(from start: Int, bars: Int) -> Int { min(end, start + bars - 1 + (hasPickup && start == 0 ? 1 : 0)) }
    private func end(from start: Int) -> Int {
        switch length {
        case .bars(let n): return end(from: start, bars: n)
        case .toEnd: return end
        }
    }

    /// A tap on the music before playing: start there with the same number of bars. The next tap on a later bar ends
    /// the passage there; on the same bar, it is that bar alone; on an earlier one, a new start.
    public mutating func tap(_ bar: Int) {
        guard (0...end).contains(bar) else { return }
        if choosingEnd, bar > first {
            last = bar
            length = .bars(barsChosen)
            choosingEnd = false
        } else if choosingEnd, bar == first {
            length = .bars(1)
            last = end(from: first)
        } else {
            start(at: bar)
            choosingEnd = true
        }
    }

    /// Start at that bar and keep the number of bars, for a tap further on while playing.
    public mutating func start(at bar: Int) {
        guard (0...end).contains(bar) else { return }
        first = bar
        last = end(from: bar)
        choosingEnd = false
    }

    /// That many bars from the start chosen; near the end of the piece the start moves back, so they are always that many.
    public mutating func choose(bars: Int) {
        guard bars > 0 else { return }
        guard bars < barCount else { return chooseWholePiece() }
        length = .bars(bars)
        first = min(first, end - bars + 1)
        if hasPickup, first == 1 { first = 0 }
        last = end(from: first)
        choosingEnd = false
    }

    public mutating func chooseWholePiece() {
        first = 0; last = end; length = .toEnd; choosingEnd = false
    }

    /// Both ends set by hand (the Loop panel's steppers). The end just moved wins if they cross.
    public mutating func set(first newFirst: Int, last newLast: Int) {
        let movedFirst = newFirst != first
        first = min(max(newFirst, 0), end)
        last = min(max(newLast, 0), end)
        if last < first { if movedFirst { last = first } else { first = last } }
        length = isWholePiece ? .toEnd : .bars(barsChosen)
        choosingEnd = false
    }

    /// Playing has begun: the next tap is a new start, not the end of the old choice.
    public mutating func settle() { choosingEnd = false }

    private var count: Int? { if case .bars(let n) = length { return n }; return nil }
    public var canMoveOn: Bool { count != nil && last < end }
    public var canMoveBack: Bool { count != nil && first > 0 }

    /// The next bars, as many as now (fewer at the end of the piece).
    public mutating func moveOn() {
        guard canMoveOn else { return }
        start(at: last + 1)
    }

    /// The bars before, as many as now.
    public mutating func moveBack() {
        guard canMoveBack, let count else { return }
        var start = max(0, first - count)
        if hasPickup, start == 1 { start = 0 }
        self.start(at: start)
    }
}

/// Just play: the chosen bars go round until Stop with no result card in between. Every round is an ordinary run,
/// graded and saved like one started by hand; the card opens only when asked for.
public enum JustPlay {
    public enum End: Equatable, Sendable {
        /// Played to the last bar of the piece from a start that runs to the end: it stops there.
        case endOfPiece
        /// Nothing was played in an In time round, so it does not go on by itself.
        case noNotes
        /// The piano dropped out.
        case disconnected
    }
    public enum Next: Equatable, Sendable { case again, stop(End) }

    public static func next(after report: AttemptReport, length: BarChoice.Length, heardNotes: Bool) -> Next {
        if report.result == .interrupted { return .stop(.disconnected) }
        if !heardNotes { return .stop(.noNotes) }
        return length == .toEnd ? .stop(.endOfPiece) : .again
    }

    public static func line(_ end: End) -> String {
        switch end {
        case .endOfPiece: return "That is the end of the piece. Press Start to play it again."
        case .noNotes: return "No notes heard that time, so it stopped. Press Start to go on."
        case .disconnected: return "The piano disconnected, so it stopped. Reconnect, then press Start."
        }
    }

    /// Shown as the next round begins, in place of a result.
    public static func againLine(bar: String) -> String { "Again from bar \(bar). Press Stop when you have had enough." }

    /// After Stop. `rounds`: how many times the bars were played through.
    public static func stoppedLine(rounds: Int) -> String {
        let times = rounds == 1 ? "once" : (rounds == 2 ? "twice" : "\(rounds) times")
        return rounds == 0 ? "Stopped. Press Start when you are ready." : "Stopped. Played through \(times). Press Start to go on."
    }

    /// "Bars 5–8", "Bar 5", "Whole piece".
    public static func title(first: String, last: String, wholePiece: Bool) -> String {
        if wholePiece { return "Whole piece" }
        return first == last ? "Bar \(first)" : "Bars \(first)–\(last)"
    }
}
