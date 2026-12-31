import Foundation

/// How long the learner has been at the piano without a pause (docs/technique/RESEARCH-ADDITIONS.md, part 2). It is kept in
/// memory only: nothing is saved, no time is shown running, and nothing is locked. After the app was closed it begins anew.
/// The two lengths come from advice for musicians, not from a study, and are our choice.
public struct TimeAtPiano: Hashable, Sendable {
    /// A pause as long as this begins the count again.
    public static let pause = 300.0
    /// After more than this, the last page of a lesson says that hands need a rest.
    public static let long = 1200.0
    /// The one sentence, on the last page only.
    public static let restLine = "More than twenty minutes at the piano without a break. Rest your hands for about five before you play more."

    private var from: Date?, last: Date?
    public init() {}

    /// Something was played.
    public mutating func played(at now: Date) {
        guard let last, now.timeIntervalSince(last) < TimeAtPiano.pause, now >= last else { from = now; self.last = now; return }
        self.last = now
    }

    /// More than twenty minutes since the first key after the last pause, and no pause since the last one.
    public func needsRest(at now: Date) -> Bool {
        guard let from, let last, now.timeIntervalSince(last) < TimeAtPiano.pause else { return false }
        return now.timeIntervalSince(from) > TimeAtPiano.long
    }
}
