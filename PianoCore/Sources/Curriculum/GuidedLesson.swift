import Foundation
import PracticeEngine

/// A snapshot of the chosen plan. Changes to song progress during a run must not reorder the lesson.
public struct GuidedLesson {
    public let plan: SessionPlan
    public let steps: [SessionPlan.Item]
    public private(set) var skipped: Set<String> = []
    public private(set) var outcomes: [String: SessionPlan.Item.Outcome] = [:]
    private var passages: [SessionPlan.Kind: LearningStep] = [:]

    public init(plan: SessionPlan) {
        self.plan = plan
        steps = plan.items.filter { $0.kind != .reflect && $0.songId != nil }
    }

    public func completed(_ item: SessionPlan.Item) -> Bool {
        outcomes[item.id] == .passed || outcomes[item.id] == .notYet
    }

    public var completedCount: Int { steps.filter(completed).count }
    public var next: SessionPlan.Item? { steps.first { !completed($0) && !skipped.contains($0.id) } }
    public var canReflect: Bool { next == nil && completedCount > 0 }

    /// Scheduled minutes, never a cutoff. Repeating a completed step adds its own allowance back.
    public func minutesIncluding(_ current: SessionPlan.Item) -> Int {
        steps.reduce(0) { sum, item in
            sum + (item.id == current.id || (!completed(item) && !skipped.contains(item.id)) ? item.minutes : 0)
        }
    }

    public mutating func skip(_ item: SessionPlan.Item) {
        guard steps.contains(item), !completed(item) else { return }
        skipped.insert(item.id)
    }

    /// Keep the last graded result across disconnects or off-task repeats. A failed grade is still practice.
    @discardableResult
    public mutating func record(_ item: SessionPlan.Item, report: AttemptReport, spec: AttemptSpec) -> SessionPlan.Item.Outcome {
        guard steps.contains(item) else { return .differentTask }
        let outcome: SessionPlan.Item.Outcome
        if item.kind == .warmUp {
            // The generated exercise is never recorded as a performance of the goal song.
            outcome = report.result.isGraded ? (report.result == .pass ? .passed : .notYet) : .notGraded
        } else {
            outcome = item.outcome(of: report, playing: spec)
        }
        if outcome == .passed || outcome == .notYet {
            outcomes[item.id] = outcome
            skipped.remove(item.id)
            if item.kind == .focus || item.kind == .check {
                passages[item.kind] = SessionRecord.passage(played: spec)
            }
        } else if !completed(item) {
            outcomes[item.id] = outcome
        }
        return outcome
    }

    public func recordForHistory(reflection: SessionReflection? = nil, now: Date = Date()) -> SessionRecord? {
        let done = steps.filter(completed)
        guard !done.isEmpty, reflection == nil || canReflect else { return nil }
        func passed(_ kind: SessionPlan.Kind) -> Bool? {
            done.first { $0.kind == kind }.map { outcomes[$0.id] == .passed }
        }
        return SessionRecord(date: now, minutes: plan.length.rawValue, goalSongId: plan.goalSongId,
                             done: done.map(\.kind), reflection: reflection, checkPassed: passed(.check),
                             lastPassage: passages[.check] ?? passages[.focus], focusPassed: passed(.focus))
    }
}
