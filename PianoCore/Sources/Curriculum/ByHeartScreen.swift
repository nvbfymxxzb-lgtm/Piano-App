import MusicModel
import PracticeEngine

// What the practice screen shows and says while a piece is learned by heart (docs/BY-HEART.md). Kept here, not in the
// view model, so that it can be tested without an iPad: no line may name a hidden note.

/// Where a time through stands: which bar the notes due are in, and which bars are still to come. A bar that comes twice
/// (a repeat sign) is still to come until it has been played for the last time.
public struct ByHeartPlace: Sendable, Equatable {
    /// The bars in the order they are played, and when each begins.
    private let bars: [Int], starts: [Int64]

    public init(_ timeline: PassageTimeline) { bars = timeline.measureIndexes; starts = timeline.measureStartsUs }

    /// The place, in the order played, of the notes due at this time. `bar`: the bar the score has them in, for a grace
    /// note played just before its bar begins.
    public func occurrence(atUs time: Int64, bar: Int? = nil) -> Int? {
        guard !starts.isEmpty, starts.count == bars.count else { return nil }
        var low = 0, high = starts.count
        while low < high { let mid = (low + high) / 2; if starts[mid] <= time { low = mid + 1 } else { high = mid } }
        let at = max(0, low - 1)
        guard let bar, bars[at] != bar else { return at }
        return [at + 1, at - 1].first { bars.indices.contains($0) && bars[$0] == bar } ?? at
    }
    public func bar(_ occurrence: Int) -> Int { bars[occurrence] }
    /// The bars still to be played, this one among them.
    public func ahead(from occurrence: Int) -> Set<Int> { Set(bars[occurrence...]) }
}

extension ByHeartSession {
    private func inPart(_ bars: Set<Int>) -> String { let s = plan.name(bars); return s.prefix(1).lowercased() + s.dropFirst() }
    private var titleInside: String { title.prefix(1).lowercased() + title.dropFirst() }

    /// The chosen hand has something to play in this part.
    public func hasNotes(in score: Score) -> Bool {
        let bars = Set(part.bars)
        return score.notes.contains { $0.isAttack && bars.contains($0.measureIndex) && (hand == .both || ($0.hand == .right) == (hand == .right)) }
    }
    /// Said instead of starting when it has not.
    public var restsLine: String { "Your \(hand == .left ? "left" : "right") hand rests in \(titleInside). Choose the other hand, or both." }

    /// The line under the music before Start is pressed.
    public var openingLine: String {
        if musicShown { return "All the music shows, and none of it fades. Press Hide it again to go on by heart." }
        let away = hidden.subtracting(shown)
        if case .check(let part, let n) = goal, away.count == part.bars.count {
            let known = plan.isLongWhole(part) || plan.phrases.count == 1 ? "the whole piece" : n == 1 ? "phrase 1" : "phrases 1–\(n)"
            return "You knew \(known). See if it is still there: press Start and play from memory."
        }
        if away.isEmpty { return "Press Start and play \(titleInside). Each time you play it right, a little more of the music fades." }
        if away.count == part.bars.count { return "\(title), all from memory. Press Start. If you get stuck, tap a bar to see it." }
        return "Press Start. You play \(inPart(away)) from memory. If you get stuck, tap a bar to see it."
    }

    /// The line while playing, on coming into a bar. Nil: the screen's usual line.
    public func line(entering bar: Int, hidden: Bool, afterHidden: Bool) -> String? {
        if shown.contains(bar), !musicShown {
            let name = inPart([bar]), many = name.hasSuffix("notes")
            return "Here \(many ? "are" : "is") \(name). \(many ? "They fade" : "It fades") again once you have \(many ? "them" : "it")."
        }
        if hidden { return "\(plan.name([bar])), from memory." }
        return afterHidden ? "\(plan.name([bar])), with the music." : nil
    }
    /// A second, quieter line beside it.
    public static let stuckLine = "Stuck? Tap the bar, or press Show this bar."
    public static let wrongKeyLine = "Not that key. Try again."
    /// After this many wrong keys on the same notes, a hidden bar shows by itself.
    public static let wrongKeysToShow = 3
}
