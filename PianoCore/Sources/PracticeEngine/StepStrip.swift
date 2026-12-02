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

/// The short "well done" after a run (docs/UX-PLAN.md step 3.3): one line, or nothing.
public enum StepCelebration {
    public static let stepDone = "Step done"
    public static let songFinished = "Song finished: every step done"

    /// - Parameters:
    ///   - stepId: the step the run was on.
    ///   - completedNow: this run completed that step: a credited pass, or for a mix the whole round of phrases.
    ///   - doneBefore, doneAfter: the song's finished steps before and after the run was saved.
    public static func message(stepId: String?, steps: [LearningStep], completedNow: Bool,
                               doneBefore: Set<String>, doneAfter: Set<String>) -> String? {
        guard completedNow, let stepId, steps.contains(where: { $0.id == stepId }) else { return nil }
        let allAfter = steps.allSatisfy { doneAfter.contains($0.id) }
        let allBefore = steps.allSatisfy { doneBefore.contains($0.id) }
        return allAfter && !allBefore ? songFinished : stepDone
    }
}
