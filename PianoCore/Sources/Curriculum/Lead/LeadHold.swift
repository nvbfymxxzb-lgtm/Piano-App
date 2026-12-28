import MusicModel
import PracticeEngine

/// Shapes to find on the lesson's own keys, one after the other: "Find the chords", and a bar's shape as one chord. A
/// shape is found when all of its keys are down at once; other keys do no harm. Nothing is graded.
public struct LeadHold: Hashable, Sendable {
    public let shapes: [[TeachKey]]
    /// Which box of `cells` each shape is.
    public let cells: [TeachCell]
    public let boxes: [Int]
    public let hand: Hand
    /// The shape asked for; `shapes.count` when all are found.
    public private(set) var at = 0
    /// The last one is still down: the next may be the same keys again.
    private var mustLift = false

    public init(shapes: [[TeachKey]], cells: [TeachCell], boxes: [Int]? = nil, hand: Hand) {
        self.shapes = shapes; self.cells = cells; self.hand = hand
        self.boxes = boxes ?? Array(shapes.indices)
    }
    /// Teach me's "Find the chords".
    public init(_ step: TeachStep) {
        self.init(shapes: step.drill, cells: step.drillCells, boxes: step.drillBox, hand: step.hand == .left ? .left : .right)
    }

    public var isFinished: Bool { at >= shapes.count }
    public var wanted: [TeachKey] { isFinished ? [] : shapes[at] }
    /// The box asked for.
    public var box: Int? { isFinished ? nil : boxes.indices.contains(at) ? boxes[at] : nil }

    /// The keys held down now. True when that found the shape.
    public mutating func hear(_ held: Set<Int>) -> Bool {
        guard !isFinished else { return false }
        if mustLift, at > 0 {
            if held.isSuperset(of: shapes[at - 1].map(\.midi)) { return false }
            mustLift = false
        }
        guard !wanted.isEmpty, held.isSuperset(of: wanted.map(\.midi)) else { return false }
        let found = Set(wanted.map(\.midi))
        at += 1
        // Only where the next asks for no other key: G, then C with G, is found by adding the C.
        mustLift = Set(wanted.map(\.midi)).isSubset(of: found)
        return true
    }
}
