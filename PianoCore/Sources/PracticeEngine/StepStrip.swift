import Foundation

/// The practice screen's step strip: a short label for each step of a song.
/// A step title such as "Phrase 1: right hand" or "Whole piece, full speed" becomes a small heading
/// ("Phrase 1", "Whole piece") over the task ("Right hand", "Full speed"), so a long row of steps stays readable.
public struct StepStripLabel: Equatable, Sendable {
    /// The phrase or part, when the title names one. Nil for one-word steps such as "Listen".
    public let heading: String?
    /// The task, capitalised.
    public let title: String

    public init(heading: String?, title: String) {
        self.heading = heading
        self.title = title
    }

    public init(_ step: LearningStep) {
        let full = step.title
        // The first ": " wins, so "Phrase 1: in time, slowly" keeps "In time, slowly" together.
        if let split = full.range(of: ": ") ?? full.range(of: ", ") {
            let head = String(full[..<split.lowerBound])
            let rest = String(full[split.upperBound...])
            if !head.isEmpty, let first = rest.first {
                heading = head
                title = first.uppercased() + rest.dropFirst()
                return
            }
        }
        heading = nil
        title = full
    }

    /// "Step 3 of 9", the step's place in the song, or nil when it is not one of the song's steps.
    public static func position(of stepId: String?, in steps: [LearningStep]) -> String? {
        guard let stepId, let index = steps.firstIndex(where: { $0.id == stepId }) else { return nil }
        return "Step \(index + 1) of \(steps.count)"
    }
}
