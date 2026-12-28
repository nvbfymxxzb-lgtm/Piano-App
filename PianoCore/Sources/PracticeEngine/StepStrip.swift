import Foundation
import MusicModel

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

    /// "Step 4 of 29 · Phrase 1, hands together": the place and the title on one line with one kind of separator
    /// (it read "Step 4 of 29: Phrase 1: hands together"). Nil when the step is not one of the song's steps.
    public static func line(of step: LearningStep?, in steps: [LearningStep]) -> String? {
        guard let step, let position = position(of: step.id, in: steps) else { return nil }
        return "\(position) · \(step.title.replacingOccurrences(of: ": ", with: ", "))"
    }
}

/// The hand, the mode and the speed in one line, on the button that opens their controls in a narrow window.
public enum PracticeChoiceWords {
    public static func hand(_ hand: HandSelection) -> String {
        switch hand { case .both: return "Both hands"; case .right: return "Right hand"; case .left: return "Left hand" }
    }
    public static func mode(_ mode: PracticeMode) -> String { mode == .wait ? "Wait for me" : "In time" }

    public static func full(hand h: HandSelection, mode m: PracticeMode, tempoPercent: Int) -> String {
        "\(hand(h)) · \(mode(m)) · Speed \(tempoPercent)%"
    }

    /// The same three in fewer words, "Both · Wait · 100%", for large text where the full line would be cut off.
    public static func short(hand h: HandSelection, mode m: PracticeMode, tempoPercent: Int) -> String {
        let hand: String
        switch h { case .both: hand = "Both"; case .right: hand = "Right"; case .left: hand = "Left" }
        return "\(hand) · \(m == .wait ? "Wait" : "In time") · \(tempoPercent)%"
    }
}

/// The short "well done" after a run (docs/UX-PLAN.md step 3.3): one line, or nothing.
public enum StepCelebration {
    public static let stepDone = "Step done"
    public static let songFinished = "Song finished: every step done"
    /// Some of its steps were not needed, so not every step is done.
    public static let songFinishedSome = "Song finished"

    /// - Parameters:
    ///   - stepId: the step the run was on.
    ///   - completedNow: this run completed that step: a credited pass, or for a mix the whole round of phrases.
    ///   - doneBefore, doneAfter: the song's finished steps before and after the run was saved.
    ///   - settled: those steps with the ones they made pointless (`StepNeeds.settled`).
    public static func message(stepId: String?, steps: [LearningStep], completedNow: Bool,
                               doneBefore: Set<String>, doneAfter: Set<String>, settled: (Set<String>) -> Set<String> = { $0 }) -> String? {
        guard completedNow, let stepId, steps.contains(where: { $0.id == stepId }) else { return nil }
        let after = settled(doneAfter), before = settled(doneBefore)
        guard steps.allSatisfy({ after.contains($0.id) }), !steps.allSatisfy({ before.contains($0.id) }) else { return stepDone }
        return steps.allSatisfy { doneAfter.contains($0.id) } ? songFinished : songFinishedSome
    }
}

/// The step strip's phrases (audit C6: Clair de Lune has 106 steps, and the strip showed about 8 at a time). Steps next
/// to each other with the same heading ("Phrase 2") form one group; a step without a heading ("Listen") is a group of
/// its own. The strip shows the steps of the group being practised and one chip for every other group.
public struct StepGroup: Equatable, Sendable {
    public let heading: String?
    public let steps: [LearningStep]

    public static func make(_ steps: [LearningStep]) -> [StepGroup] {
        var out: [StepGroup] = []
        for step in steps {
            let heading = StepStripLabel(step).heading
            if let last = out.last, heading != nil, last.heading == heading {
                out[out.count - 1] = StepGroup(heading: heading, steps: last.steps + [step])
            } else {
                out.append(StepGroup(heading: heading, steps: [step]))
            }
        }
        return out
    }

    /// "Phrase 2 · 3 of 6 done", for a folded group; "Phrase 2 · 3 of 6 done, 3 not needed".
    public func summary(done: Set<String>, notNeeded: Set<String> = []) -> String {
        let n = steps.filter { done.contains($0.id) }.count, more = steps.filter { notNeeded.contains($0.id) && !done.contains($0.id) }.count
        return "\(heading ?? steps.first?.title ?? "") · \(n) of \(steps.count) done" + (more > 0 ? ", \(more) not needed" : "")
    }

    /// The step a tap on the folded group opens: its first one not yet done, or its first. `done`: ticked or not needed.
    public func entry(done: Set<String>) -> LearningStep? { steps.first { !done.contains($0.id) } ?? steps.first }
}
