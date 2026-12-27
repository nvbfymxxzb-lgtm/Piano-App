import Foundation
import MusicModel
import PracticeEngine

/// How far a song's steps have got, with those nobody needs any more (docs/THE-APP-LEADS.md, "Steps nobody needed").
/// A step that is not needed is never called done: the words name the two apart.
public struct StepsFar: Hashable, Sendable {
    public let done: Int, notNeeded: Int, total: Int
    public init(done: Int, notNeeded: Int = 0, total: Int) { self.done = done; self.notNeeded = notNeeded; self.total = total }

    /// Ticked or not needed: nothing more to ask of these.
    public var settled: Int { done + notNeeded }
    public var isFinished: Bool { total > 0 && settled >= total }
    public var isAllDone: Bool { total > 0 && done >= total }
    public var fraction: Double { total == 0 ? 0 : Double(settled) / Double(total) }

    /// "12 of 35 steps done", "12 of 35 steps done, 20 not needed".
    public var line: String { "\(done) of \(total) step\(total == 1 ? "" : "s") done" + (notNeeded > 0 ? ", \(notNeeded) not needed" : "") }
}

extension StepNeeds {
    /// Working out which phrases come back reads all of a song's notes, and the Songs page asks for every song at once:
    /// kept by song while its steps and notes are the same.
    private final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [String: (steps: [LearningStep], notes: Int, needs: StepNeeds)] = [:]
        func needs(_ song: SongEntry) -> StepNeeds {
            lock.lock(); defer { lock.unlock() }
            if let k = all[song.id], k.notes == song.score.notes.count, k.steps == song.steps { return k.needs }
            let made = StepNeeds(song)
            all[song.id] = (song.steps, song.score.notes.count, made)
            return made
        }
    }
    private static let kept = Kept()
    public static func of(_ song: SongEntry) -> StepNeeds { kept.needs(song) }
}

extension SongProgress {
    /// The song's steps without a tick that a ticked one, or the same bars earlier on, made pointless.
    public func notNeeded(in song: SongEntry) -> Set<String> { completedSteps.isEmpty ? [] : StepNeeds.of(song).notNeeded(completedSteps) }
    /// Ticked or not needed.
    public func settled(in song: SongEntry) -> Set<String> { completedSteps.union(notNeeded(in: song)) }

    public func far(in song: SongEntry) -> StepsFar {
        StepsFar(done: stepsDone(in: song.steps), notNeeded: notNeeded(in: song).count, total: song.steps.count)
    }
    /// The first step that is neither ticked nor not needed.
    public func nextStep(in song: SongEntry) -> LearningStep? {
        let settled = settled(in: song)
        // A lesson starts a song without its Listen step: then that is not what comes next, as in the practice plan.
        let isStarted = song.steps.contains { $0.kind != .listen && completedSteps.contains($0.id) }
        return song.steps.first { !settled.contains($0.id) && !(isStarted && $0.kind == .listen) } ?? song.steps.first { !settled.contains($0.id) }
    }
}
