import Foundation
import MusicModel
import PracticeEngine

/// A touch lesson with a piano on it: collects the keys and the pedal of a try, says when it is over, and hands it to the
/// session. The screen passes on every message and the time; it decides nothing itself.
public struct TouchRun: Sendable {
    public private(set) var session: TouchSession
    /// The try being played: empty until its first key.
    public private(set) var events: [PerformanceEvent] = []
    public private(set) var pedalDown = false
    /// The pedal went down at least once since the lesson opened.
    public private(set) var pedalHeard = false
    private var lastKeyUs: Int64 = .min / 2
    private var lastUs: Int64 = .min / 2

    /// Notes are missing and nothing more comes: the try is over.
    static let givesUpUs: Int64 = 6_000_000
    /// Every note was played, but a key or the pedal stays down.
    static let heldUs: Int64 = 2_500_000
    /// After other notes than the ones asked for, whatever is still being played is not a new try.
    static let quietUs: Int64 = 700_000

    public init(_ session: TouchSession, pedalDown: Bool = false) { self.session = session; self.pedalDown = pedalDown; pedalHeard = pedalDown }

    /// The step to play now, for the dots on the keys. Nil when nothing is to be played.
    public var step: Int? {
        guard session.now == .play else { return nil }
        if case .waiting(let s) = TouchPlaying(task: session.turn.task, events: events).progress { return s }
        return nil
    }
    public var hasBegun: Bool { events.contains { $0.type == .noteOn } }

    /// A key, or the pedal. Playing the first note starts a try from the sentence on how and from the last picture too, so the
    /// hands can stay on the piano.
    public mutating func receive(_ e: PerformanceEvent) {
        defer { if e.type == .noteOn { lastKeyUs = e.timeUs }; lastUs = e.timeUs }
        if e.type == .noteOn, let p = e.pitch, startsATry(p, at: e.timeUs) { session.goOn(); events = [] }
        if session.now == .play {
            // A pedal already down counts from the start.
            if events.isEmpty, pedalDown { events.append(PerformanceEvent(seq: 0, type: .pedal, pedalValue: 127, timeUs: e.timeUs - 1)) }
            events.append(e)
        }
        switch e.type {
        case .pedal:
            pedalDown = (e.pedalValue ?? 0) >= 64
            if pedalDown { pedalHeard = true }
        case .disconnect: pedalDown = false
        default: break
        }
        guard session.now == .play else { return }
        if !hasBegun {
            // The pedal moved before the first note: only where it is now matters. Unplugged before a note: nothing was tried.
            events = []
            return
        }
        if e.type == .disconnect { return handIn() }
        switch TouchPlaying(task: session.turn.task, events: events).progress {
        case .over, .wrongNote: handIn()
        case .waiting, .lettingGo: break
        }
    }

    /// Now and then while the screen is open: ends a try that nothing more comes to.
    public mutating func tick(at nowUs: Int64) {
        guard session.now == .play, hasBegun else { return }
        switch TouchPlaying(task: session.turn.task, events: events).progress {
        case .waiting where nowUs - lastUs > Self.givesUpUs, .lettingGo where nowUs - lastUs > Self.heldUs: handIn()
        default: break
        }
    }

    private func startsATry(_ pitch: Int, at us: Int64) -> Bool {
        guard session.now == .how || session.nextIsATry, let first = session.turn.task.steps.first, (first.right + first.left).contains(pitch) else { return false }
        if case .cannotTell(.wrongNotes)? = session.result?.outcome { return us - lastKeyUs > Self.quietUs }
        return true
    }
    private mutating func handIn() { let done = events; events = []; session.played(done) }

    // MARK: Taps

    public mutating func answer(first: Bool) { session.answer(first: first) }
    public mutating func judged(yes: Bool) { session.judged(yes: yes) }
    public mutating func goOn() { events = []; session.goOn() }
    public mutating func skip() { events = []; session.skip() }
    public mutating func listenAgain() { events = []; session.listenAgain() }
    public mutating func startAgain() { events = []; session.startAgain() }
}
