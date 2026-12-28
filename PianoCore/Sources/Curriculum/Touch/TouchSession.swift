import MusicModel
import PracticeEngine

/// One touch lesson while its screen is open: this says what comes now, the screen obeys. Nothing is saved and nothing is
/// graded: it touches no step, tick or figure of a song.
public struct TouchSession: Sendable {
    public enum Now: Hashable, Sendable {
        /// Play the two versions and ask `turn.listen.ask`.
        case listen
        /// The tap is answered.
        case listened(found: Bool)
        /// One sentence on how, and the advice on moving apart from it.
        case how
        /// Waiting for the notes.
        case play
        /// Before the first picture of a turn: "Were they joined?"
        case ask
        /// The picture (when there is one), the sentence, and what comes next.
        case result
        case bars(TouchBars)
        case done
    }

    /// A finished try, in words.
    public struct Result: Sendable {
        public var outcome: TouchOutcome
        /// The one true sentence.
        public var line: String
        /// How the learner's own answer compares, the first time.
        public var heard: String?
        /// What comes next, in one line.
        public var next: String
        /// To draw the picture from (`TouchPicture.pair`).
        public var events: [PerformanceEvent]
    }

    public let lesson: TouchLesson
    public let shared: TouchShared
    /// The two bars of the song the learner came from. Nil: the lesson ends without them.
    public let bars: TouchBars?
    public private(set) var now: Now = .listen
    public private(set) var turnIndex = 0
    /// Times in a row the goal was met.
    public private(set) var inARow = 0
    public private(set) var result: Result?
    /// Something was skipped, so the lesson does not say that the goals were met.
    public private(set) var skipped = false
    private var misses = 0
    private var asked = false
    private let songGiven: Bool

    public init(lesson: TouchLesson, shared: TouchShared, song: SongEntry? = nil) {
        self.lesson = lesson; self.shared = shared
        songGiven = song != nil
        bars = song.flatMap { TouchBars.find(lesson.kind, in: $0) }
    }

    public var turn: TouchLesson.Turn { lesson.turns[turnIndex] }

    /// The next thing after this picture is another try, not the two versions again or the next part.
    public var nextIsATry: Bool { now == .result && inARow < TouchLimits.inARow && misses < TouchLimits.missesBeforeListening }
    /// Every goal of the lesson was met: what is saved.
    public var isFinished: Bool {
        if case .bars = now { return !skipped }
        return now == .done && !skipped
    }

    /// The two versions, ready to play.
    public var versions: [ComparisonPlayback.Cue] { TouchVersion.pair(turn.goal, task: turn.task, goodFirst: turn.listen.goodFirst) }

    /// The line that belongs to what comes now.
    public var line: String {
        switch now {
        case .listen: return turn.listen.ask
        case .listened(let found): return found ? turn.listen.found : turn.listen.other
        case .how: return turn.how
        case .play: return turn.play
        case .ask: return turn.ask
        case .result: return result?.line ?? ""
        case .bars(let b): return lesson.bars.replacingOccurrences(of: "{tune}", with: b.tuneHand == .left ? "left" : "right")
        case .done:
            if skipped { return shared.stopped }
            return songGiven && bars == nil ? shared.noBars : shared.done
        }
    }

    // MARK: What the learner does

    /// One tap: which of the two versions it was.
    public mutating func answer(first: Bool) {
        guard now == .listen else { return }
        now = .listened(found: first == turn.listen.goodFirst)
    }

    /// The try is over (`TouchPlaying.progress` says when).
    public mutating func played(_ events: [PerformanceEvent]) {
        guard now == .play else { return }
        let outcome = TouchJudge.judge(turn.goal, task: turn.task, events: events)
        var next = shared.again
        switch outcome {
        case .met:
            inARow += 1; misses = 0
            next = inARow >= TouchLimits.inARow ? shared.goalMet : shared.onceMore
        case .notYet:
            inARow = 0; misses += 1
            if misses >= TouchLimits.missesBeforeListening { next = shared.listenAgain }
        case .cannotTell: break      // neither met nor missed
        }
        result = Result(outcome: outcome, line: TouchWords.sentence(outcome, turn: turn, shared: shared), heard: nil, next: next, events: events)
        if case .cannotTell = outcome { now = .result } else { now = asked ? .result : .ask }
    }

    /// One tap, before the first picture: did it sound as asked?
    public mutating func judged(yes: Bool) {
        guard now == .ask else { return }
        asked = true
        let met = result?.outcome == .met
        result?.heard = yes == met ? shared.heardIt : shared.heardOther
        now = .result
    }

    /// The big button.
    public mutating func goOn() {
        switch now {
        case .listened: now = .how
        case .how: now = .play
        case .result:
            result = nil
            if inARow >= TouchLimits.inARow { nextTurn() }
            else if misses >= TouchLimits.missesBeforeListening { misses = 0; now = .listen }
            else { now = .play }
        case .bars: now = .done
        case .listen, .play, .ask, .done: break      // these wait for a tap, for notes, or for nothing
        }
    }

    /// Past what is on the screen now, whatever it is.
    public mutating func skip() {
        switch now {
        case .listen, .listened: now = .how
        case .how: now = .play
        case .play: skipped = true; nextTurn()
        case .ask: asked = true; now = .result
        case .result:
            result = nil
            if inARow < TouchLimits.inARow { skipped = true }
            nextTurn()
        case .bars: now = .done
        case .done: break
        }
    }

    /// Back to the two versions of this turn, at any time. What was met stays met.
    public mutating func listenAgain() { result = nil; misses = 0; now = .listen }
    /// The whole lesson from the start.
    public mutating func startAgain() {
        now = .listen; turnIndex = 0; inARow = 0; result = nil; skipped = false; misses = 0; asked = false
    }

    private mutating func nextTurn() {
        inARow = 0; misses = 0; asked = false; result = nil
        if turnIndex + 1 < lesson.turns.count { turnIndex += 1; now = .listen }
        else if let bars { now = .bars(bars) }
        else { now = .done }
    }
}
