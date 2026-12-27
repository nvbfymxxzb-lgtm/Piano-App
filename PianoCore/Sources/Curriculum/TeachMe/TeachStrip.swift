import Foundation
import MusicModel
import PracticeEngine

/// The row of boxes over some bars, "C · G · C · C G", and which of them is being played.
public struct TeachStrip: Hashable, Sendable {
    public var cells: [TeachCell]
    /// The hand whose shapes they are.
    public var hand: Hand
    /// In the tiny piece: which box each of its strikes belongs to. Nil in the song itself.
    public var strikes: [Int]?

    public init(cells: [TeachCell], hand: Hand, strikes: [Int]? = nil) { self.cells = cells; self.hand = hand; self.strikes = strikes }

    /// The box the notes at this place belong to; nil outside the strip.
    public func index(measure: Int, onset: Rational) -> Int? {
        if let strikes {
            let n = TeachStep.strike(measure: measure, onset: onset)
            return strikes.indices.contains(n) ? strikes[n] : nil
        }
        return cells.firstIndex { $0.bar == measure && $0.onset <= onset && onset < $0.end }
    }

    /// The boxes of one bar.
    public struct Bar: Hashable, Sendable, Identifiable {
        public var bar: Int
        public var cells: Range<Int>
        public var id: Int { cells.lowerBound }
    }
    public var bars: [Bar] {
        var out: [Bar] = []
        for (i, c) in cells.enumerated() {
            // In the tiny piece the same bar's box can come again right after itself: still one bar.
            if let last = out.last, last.bar == c.bar { out[out.count - 1].cells = last.cells.lowerBound..<(i + 1) } else { out.append(Bar(bar: c.bar, cells: i..<(i + 1))) }
        }
        return out
    }

    /// The bars to show where not all fit: whole pages of them, so that the row changes seldom while playing.
    /// `width` says how wide a box is; a page has at least one bar.
    public func page(at index: Int?, room: Double, between: Double, width: (TeachCell) -> Double) -> [Bar] {
        var pages: [[Bar]] = [], used = 0.0
        for b in bars {
            let w = cells[b.cells].reduce(0) { $0 + width($1) }
            if pages.isEmpty || used + between + w > room { pages.append([b]); used = w } else { pages[pages.count - 1].append(b); used += between + w }
        }
        guard let index else { return pages.first ?? [] }
        return pages.first { $0.contains { $0.cells.contains(index) } } ?? pages.first ?? []
    }
}

extension TeachPlan {
    /// What stands over the keys while a step is played: this hand's boxes; with both hands, those of the hand the lesson
    /// began with. Nil in time, at a lesson's end: by then it is to be done without (first full, then blank, then gone). Nil too
    /// for a stretch longer than the lesson's bars (the song joined up).
    public func strip(for step: TeachStep, in lesson: TeachLesson) -> TeachStrip? {
        if !step.drillCells.isEmpty { return TeachStrip(cells: step.drillCells, hand: step.hand == .left ? .left : .right, strikes: step.drillBox) }
        guard step.mode == .wait, lesson.bars.contains(step.bars.lowerBound), lesson.bars.contains(step.bars.upperBound), step.bars.count <= 12 else { return nil }
        let hand: Hand = step.hand == .left ? .left : step.hand == .right ? .right : lesson.leads
        let own = (cells[hand] ?? []).filter { step.bars.contains($0.bar) }
        return own.contains { !$0.isRest } ? TeachStrip(cells: own, hand: hand) : nil
    }
}

/// "From memory": the pattern without its boxes. The app asks what comes next and the learner answers by playing it. Nothing is
/// marked or graded: after two wrong tries, or when asked, the answer is shown and played like the others.
public struct TeachTurn: Sendable {
    public enum Heard: Hashable, Sendable {
        /// Nothing new, or a chord on its way.
        case nothing
        case right, finished
        /// The first and only word about a wrong try; `shown` after the second.
        case wrong, shown
        /// The right notes an octave or more away.
        case elsewhere
    }

    public let step: TeachStep
    /// The strike asked for; `drill.count` when all are played.
    public private(set) var at = 0
    /// The answer on the keys.
    public private(set) var isShown = false
    private var misses = 0
    private var slipped = false
    /// Keys still down from the answer before.
    private var carried: Set<Int> = []

    public init(_ step: TeachStep) { self.step = step }

    public var isFinished: Bool { at >= step.drill.count }
    public var wanted: Set<Int> { isFinished ? [] : Set(step.drill[at].map(\.midi)) }
    /// The box asked for.
    public var box: Int? { isFinished ? nil : step.drillBox[at] }
    /// The boxes already filled in, and the one asked for once its answer is shown.
    public func isFilled(_ i: Int) -> Bool { box.map { i < $0 || i == $0 && (isShown || at > 0 && step.drillBox[at - 1] == i) } ?? true }

    /// "What comes after C?"
    public var question: String {
        guard let box else { return "" }
        if box == 0 { return at == 0 ? "What comes first?" : "And its chord?" }
        if step.drillBox[at - 1] == box { return "And its chord?" }
        return "What comes after \(step.drillCells[box - 1].label)?"
    }
    /// "It is G: B, D and G."
    public var answer: String {
        guard let box else { return "" }
        let names = step.drill[at].map(\.name), label = step.drillCells[box].label
        return names.count == 1 ? "It is \(names[0])." : "It is \(label): \(PieceOutline.joined(names))."
    }

    public mutating func show() { isShown = true }

    /// The keys held now, after each change.
    public mutating func hear(_ held: Set<Int>) -> Heard {
        guard !isFinished else { return .nothing }
        carried.formIntersection(held)
        let pressed = held.subtracting(carried)
        if pressed.isEmpty { slipped = false; return .nothing }
        let wanted = self.wanted
        if pressed.isSubset(of: wanted) {
            guard wanted.isSubset(of: held), !slipped else { return .nothing }
            at += 1; misses = 0; isShown = false; carried = held
            return isFinished ? .finished : .right
        }
        let names = Set(wanted.map { $0 % 12 })
        if pressed.allSatisfy({ names.contains($0 % 12) }) { return .elsewhere }
        guard !slipped else { return .nothing }
        slipped = true; misses += 1
        if misses >= 2, !isShown { isShown = true; return .shown }
        return .wrong
    }
}
