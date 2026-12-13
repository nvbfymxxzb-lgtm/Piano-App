import Foundation

/// One opt-in set of In time runs. Consumes completed grades, never writes history or awards credit.
public struct HandsFreeSet: Equatable, Sendable {
    public enum End: Equatable, Sendable { case goal, fixNote, takeABreak, noInput, interrupted }
    public let initial: AttemptSpec
    public let goal: Int
    public private(set) var next: AttemptSpec
    public private(set) var takes = 0
    public private(set) var streak = 0
    public private(set) var end: End?
    private var atSpeed = 0

    public init?(start: AttemptSpec, goal: Int) {
        guard start.mode == .rhythm, start.firstMeasure >= 0, start.firstMeasure <= start.lastMeasure,
              (40...120).contains(start.tempoPercent), (start.tempoPercent...120).contains(goal) else { return nil }
        initial = start
        next = start
        self.goal = goal
    }

    /// Called once, after the normal release tail and save. Stop on silence so an unattended
    /// piano cannot accumulate failed attempts. A pass with a timing slip stays at this tempo.
    public mutating func record(_ report: AttemptReport, played: AttemptSpec, heardNotes: Bool, repeatedPitch: Bool) {
        guard end == nil else { return }
        guard played == next, report.mode == .rhythm, report.result.isGraded, !report.rewound else {
            end = .interrupted
            return
        }
        takes += 1
        atSpeed += 1
        guard report.scoredCount > 0 else { end = .interrupted; return }
        guard heardNotes else { end = .noInput; return }
        guard !repeatedPitch else { end = .fixNote; return }

        let clean = report.isErrorFree && report.allOnTime && report.matchedCount == report.scoredCount
        streak = clean ? streak + 1 : 0
        if streak == 2 {
            if next.tempoPercent == goal {
                end = .goal
            } else {
                next.tempoPercent = min(goal, next.tempoPercent + 5)
                streak = 0
                atSpeed = 0
            }
        } else if atSpeed >= 6 {
            end = .takeABreak
        }
    }

    public var message: String {
        let count = takes == 1 ? "1 run" : "\(takes) runs"
        let speed = "\(next.tempoPercent)%"
        switch end {
        case .goal:
            let progress = initial.tempoPercent == goal ? "\(count)" : "\(count) · \(initial.tempoPercent)% to \(goal)%"
            return "Goal reached · \(progress). Two clean runs at \(goal)%."
        case .fixNote: return "Same note twice · \(count). Try Help me fix this."
        case .noInput: return "No notes heard in that run, so hands-free practice stopped."
        case .takeABreak: return "Six tries at \(speed). Try fewer bars or a slower speed."
        case .interrupted: return "Hands-free practice ended. Start again when ready."
        case nil:
            if streak == 1 { return "One clean run · One more at \(speed)" }
            if atSpeed == 0 && takes > 0 { return "Two clean runs · Next up \(speed)" }
            return "Try again at \(speed) · Aim for two clean runs"
        }
    }
}

/// Monotonic time only. The count-in is still scheduled by the regular sequencer.
public struct HandsFreePause: Sendable {
    public enum Action: Equatable, Sendable { case wait, release, start, cancel }
    private let began: TimeInterval
    private var releasedSince: TimeInterval?

    public init(now: TimeInterval) { began = now }

    public mutating func check(now: TimeInterval, valid: Bool, released: Bool) -> Action {
        let elapsed = now - began
        guard valid, elapsed >= 0, elapsed < 20 else { return .cancel }
        guard released else { releasedSince = nil; return .release }
        if releasedSince == nil { releasedSince = now }
        guard elapsed >= 1.8, now - (releasedSince ?? now) >= 0.25 else { return .wait }
        return .start
    }
}
