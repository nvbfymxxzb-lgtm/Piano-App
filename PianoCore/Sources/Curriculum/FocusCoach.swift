import Foundation
import PracticeEngine

/// Streaks belong to one focus exercise. An easier detour is free practice
/// and can only lead back to the original assignment.
public struct FocusCoach {
    public enum Action: Equatable {
        case retry, pitch, rhythm, slower(Int), isolate(Int), restore, proceed, faster(Int), lessHelp
    }
    private var previous: AttemptSpec?
    private var failures = 0
    private var timing = 0
    private var clean = 0

    public init() {}

    public mutating func record(_ report: AttemptReport, spec: AttemptSpec, assigned: Bool,
                                repeatedPitch: Bool) -> Action? {
        guard report.result.isGraded, !report.rewound else { self = Self(); return nil }
        guard assigned else { self = Self(); return .restore }
        if previous != spec { self = Self() }
        previous = spec
        let inTime = spec.mode == .rhythm
        let steady = !inTime || report.onTimeCount == report.scoredCount
        clean = report.isErrorFree && report.scoredCount > 0 && steady && !spec.noteNamesShown ? clean + 1 : 0
        if report.result == .pass {
            failures = 0
            timing = 0
            if clean >= 2 {
                return inTime && spec.tempoPercent < 100 ? .faster(min(100, spec.tempoPercent + 5)) : .lessHelp
            }
            return .proceed
        }
        failures += 1
        let mostlyRight = report.scoredCount > 0 && report.matchedCount * 5 >= report.scoredCount * 4
            && report.mistakeCount * 5 <= report.scoredCount
        timing = inTime && mostlyRight && report.onTimeCount < report.matchedCount ? timing + 1 : 0
        if failures >= 3 {
            if inTime && spec.tempoPercent > 40 { return .slower(max(40, spec.tempoPercent - 10)) }
            if spec.lastMeasure > spec.firstMeasure {
                let bar = report.troubleMeasures.first ?? spec.firstMeasure
                return .isolate(min(spec.lastMeasure, max(spec.firstMeasure, bar)))
            }
        }
        if repeatedPitch { return .pitch }
        if timing >= 2 { return .rhythm }
        return .retry
    }
}
