import Foundation
import MusicModel

/// What an attempt is, frozen when Start is pressed (review R1, R6). Credit, recordings and progress are decided from
/// this, never from the controls as they are when the run ends.
public struct AttemptSpec: Codable, Hashable, Sendable {
    public var songId: String
    public var firstMeasure: Int
    public var lastMeasure: Int
    public var hand: HandSelection
    public var mode: PracticeMode
    /// The speed played at. Wait mode follows the learner, so it is recorded as 100.
    public var tempoPercent: Int
    public var helpLevel: String
    /// Note names were on screen by setting, whether or not a hint was triggered (review R8).
    public var noteNamesShown: Bool

    public init(songId: String, firstMeasure: Int, lastMeasure: Int, hand: HandSelection, mode: PracticeMode, tempoPercent: Int,
                helpLevel: String, noteNamesShown: Bool = false) {
        self.songId = songId; self.firstMeasure = firstMeasure; self.lastMeasure = lastMeasure; self.hand = hand; self.mode = mode
        self.tempoPercent = mode == .wait ? 100 : tempoPercent; self.helpLevel = helpLevel; self.noteNamesShown = noteNamesShown
    }

    public var runContext: RunContext {
        RunContext(firstMeasure: firstMeasure, lastMeasure: lastMeasure, hand: hand, mode: mode, tempoPercent: tempoPercent,
                   helpLevel: helpLevel, noteNamesShown: noteNamesShown)
    }
}

/// What a learning step or lesson task asks for. An attempt earns the task's credit only when it satisfies this.
public struct TaskAssignment: Codable, Hashable, Sendable {
    public var songId: String
    public var firstMeasure: Int
    public var lastMeasure: Int
    public var hand: HandSelection
    public var mode: PracticeMode
    /// For in-time tasks: the slowest speed that still counts.
    public var minTempoPercent: Int

    public init(songId: String, firstMeasure: Int, lastMeasure: Int, hand: HandSelection, mode: PracticeMode, minTempoPercent: Int) {
        self.songId = songId; self.firstMeasure = firstMeasure; self.lastMeasure = lastMeasure
        self.hand = hand; self.mode = mode; self.minTempoPercent = minTempoPercent
    }

    public init(songId: String, step: LearningStep) {
        self.init(songId: songId, firstMeasure: step.firstMeasure, lastMeasure: step.lastMeasure, hand: step.hand, mode: step.mode,
                  minTempoPercent: step.mode == .rhythm ? step.tempoPercent : 0)
    }

    /// Same song, same measures, same hand. In-time work satisfies a wait-mode task (it is at least as demanding);
    /// an in-time task needs in-time playing at its speed or faster. Anything else is free practice.
    public func isSatisfied(by spec: AttemptSpec) -> Bool {
        guard spec.songId == songId, spec.firstMeasure == firstMeasure, spec.lastMeasure == lastMeasure, spec.hand == hand else { return false }
        switch mode {
        case .wait: return true
        case .rhythm: return spec.mode == .rhythm && spec.tempoPercent >= minTempoPercent
        }
    }
}

/// The life of one attempt at a time, with a token per attempt (review R6).
///
/// Rules:
/// - `begin` starts a new attempt and makes every earlier token stale; callbacks holding a stale token do nothing.
/// - When scoring ends, a graded run may keep listening for a short tail (releases and pedal) before it completes.
/// - The tail ends at the first of: every key and the pedal released (`tailEnded`), or the deadline (`timerFired`).
///   It completes exactly once.
/// - `cancel` (Stop, Listen, leaving the screen, changing the passage or settings) discards the current attempt,
///   including one in its tail: it is not saved and no summary is shown. Scoring had ended, but the learner chose
///   to abandon the run before its result was shown.
public struct AttemptLifecycle: Sendable {
    public enum State: Equatable, Sendable {
        case idle
        case running(token: Int, spec: AttemptSpec)
        case observing(token: Int, spec: AttemptSpec, report: AttemptReport, deadline: TimeInterval)
    }

    public struct Completed: Equatable, Sendable {
        public var token: Int
        public var spec: AttemptSpec
        public var report: AttemptReport
    }

    public enum AfterScoring: Equatable, Sendable {
        case complete(Completed)
        case observe(until: TimeInterval)
        case stale
    }

    public static let tailSeconds: TimeInterval = 1.5

    public private(set) var state: State = .idle
    public private(set) var generation = 0

    public init() {}

    public var currentToken: Int? {
        switch state {
        case .idle: return nil
        case .running(let t, _), .observing(let t, _, _, _): return t
        }
    }

    public var spec: AttemptSpec? {
        switch state {
        case .idle: return nil
        case .running(_, let s), .observing(_, let s, _, _): return s
        }
    }

    public var isObserving: Bool { if case .observing = state { return true } else { return false } }

    public func isCurrent(_ token: Int) -> Bool { currentToken == token }

    @discardableResult
    public mutating func begin(_ spec: AttemptSpec) -> Int {
        generation &+= 1
        state = .running(token: generation, spec: spec)
        return generation
    }

    /// Key names came on in the middle of a run ("Show the dots" in a lesson): it is saved as one with names shown.
    public mutating func namesShown() {
        guard case .running(let token, var spec) = state else { return }
        spec.noteNamesShown = true
        state = .running(token: token, spec: spec)
    }

    public mutating func cancel() {
        generation &+= 1
        state = .idle
    }

    /// Scoring has ended for `token`. Ungraded runs, and runs with nothing still held, complete at once.
    public mutating func scoringFinished(_ token: Int, report: AttemptReport, stillSounding: Bool, now: TimeInterval) -> AfterScoring {
        guard case .running(let t, let spec) = state, t == token else { return .stale }
        if !report.result.isGraded || !stillSounding {
            state = .idle
            return .complete(Completed(token: token, spec: spec, report: report))
        }
        let deadline = now + AttemptLifecycle.tailSeconds
        state = .observing(token: token, spec: spec, report: report, deadline: deadline)
        return .observe(until: deadline)
    }

    /// Every key and the pedal are up (or the piano disconnected): the tail is over.
    public mutating func tailEnded(_ token: Int) -> Completed? {
        guard case .observing(let t, let spec, let report, _) = state, t == token else { return nil }
        state = .idle
        return Completed(token: token, spec: spec, report: report)
    }

    /// The tail's timer. Completes only the attempt it was set for, and only once its deadline has passed.
    public mutating func timerFired(_ token: Int, now: TimeInterval) -> Completed? {
        guard case .observing(let t, _, _, let deadline) = state, t == token, now >= deadline else { return nil }
        return tailEnded(token)
    }
}

/// One rhythm-only run (review R3), independent of the screen: the screen feeds it key presses and connection
/// changes, and it produces the report. A disconnect at any point (count-in, during, after the last tap) is
/// recorded, and the run is reported as interrupted: never graded, never a failed task.
public struct RhythmOnlySession: Sendable {
    public let timeline: PassageTimeline
    public let hand: HandSelection
    public let tolerances: Tolerances
    public private(set) var events: [PerformanceEvent] = []
    public private(set) var finished: AttemptReport?
    private var seq: Int64 = 0

    public init(timeline: PassageTimeline, hand: HandSelection, tolerances: Tolerances) {
        self.timeline = timeline; self.hand = hand; self.tolerances = tolerances
    }

    /// Key presses since the count-in ended: taps during the count-in, before the first tap's acceptance window, are not
    /// graded (eval-3), so they are not counted on screen either.
    public var taps: Int {
        events.filter { $0.type == .noteOn && $0.timeUs - tolerances.calibrationOffsetUs >= -tolerances.acceptUs }.count
    }
    public var wasInterrupted: Bool { events.contains { $0.type == .disconnect } }

    /// A key press at `timeUs` from the passage start (negative during the count-in).
    public mutating func keyDown(pitch: Int, velocity: Int, timeUs: Int64) {
        guard finished == nil else { return }
        seq += 1
        events.append(PerformanceEvent(seq: seq, type: .noteOn, pitch: pitch, velocity: velocity, timeUs: timeUs))
    }

    /// The piano disconnected: the run stops here and is reported as interrupted.
    public mutating func disconnected(timeUs: Int64) -> AttemptReport {
        if let finished { return finished }
        seq += 1
        events.append(PerformanceEvent(seq: seq, type: .disconnect, timeUs: timeUs))
        return finish()
    }

    /// The listening window is over. Finishing twice returns the first result.
    @discardableResult
    public mutating func finish() -> AttemptReport {
        if let finished { return finished }
        let report = RhythmOnly.evaluate(timeline: timeline, hand: hand, events: events, tolerances: tolerances)
        finished = report
        return report
    }
}
