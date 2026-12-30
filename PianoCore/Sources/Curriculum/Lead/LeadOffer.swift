import Foundation
import MusicModel
import PracticeEngine

/// The big button that opens a lesson, on the song's page and the Songs page: what it says, and one line on what comes.
/// Taken from the session it would open, so that it promises what then happens.
public struct LeadOffer: Hashable, Sendable {
    public let lesson: LeadLesson
    /// "Start lesson 1", "Go on: lesson 2".
    public let title: String
    /// "First bars 1–4 again, to see what stayed."
    public let line: String
    /// "Lesson 2: bars 5–8", where the song's name stands beside it.
    public let short: String

    /// Nil when every lesson is done or skipped: then there is only the song to play.
    public init?(plan: LeadPlan, progress: LeadProgress, done: Set<String>, teachDone: Set<String> = [], today: String) {
        guard let session = LeadSession(plan: plan, progress: progress, done: done, teachDone: teachDone, today: today) else { return nil }
        let words = LeadWords(plan: plan), lesson = session.lesson
        self.lesson = lesson
        let isAtWork = progress.lesson == lesson.id && (progress.item != nil || !progress.right.isEmpty)
        let isFirst = progress.lesson == nil && plan.needs.settled(done).isEmpty
        // Every lesson is done: only what waited comes once more.
        let left = Set(session.state.isLookingBack ? session.state.ahead.filter { $0.kind == .left }.flatMap { Array($0.bars) } : []).sorted()
        let beat = session.state.isLookingBack ? session.state.ahead.filter { $0.kind == .beat }.map(\.bars) : []
        if session.isBackOnly {
            let what = left.isEmpty ? "the beat of \(words.bars(beat[0]))" : words.bars(left)
            title = "Once more: \(what)"; short = "Once more: \(what)"; line = "Left from last time."
            return
        }
        title = (isFirst ? "Start lesson " : "Go on: lesson ") + "\(lesson.number)"
        short = "Lesson \(lesson.number): \(lesson.isWhole ? "the whole song" : words.bars(lesson.bars))"
        let about = "\(words.capital(words.place(lesson.bars))): \(TeachWords.small(session.state.about(lesson, in: plan, settled: plan.needs.settled(done)))) About \(lesson.minutes) min."
        // A new day: what waited, then the last line again.
        let back = session.state.isLookingBack ? session.state.ahead : []
        let stayed = back.first { $0.kind == .stayed }.map { "\(words.bars($0.bars)) again, to see what stayed" }
        if !left.isEmpty {
            line = "First \(words.bars(left)), left from last time\(stayed.map { ". Then " + $0 } ?? "")."
        } else if let b = beat.first {
            line = "First the beat of \(words.bars(b)), left from last time\(stayed.map { ". Then " + $0 } ?? "")."
        } else if let stayed {
            line = "First \(stayed)."
        } else {
            line = isAtWork ? "It goes on where you stopped." : about
        }
    }

    /// "2 of 5 lessons", for the ring.
    public static func count(plan: LeadPlan, progress: LeadProgress, done: Set<String>) -> Int {
        let settled = plan.needs.settled(done)
        return plan.lessons.filter { progress.isDone($0, in: plan, settled: settled) }.count
    }
}

extension LeadSession {
    /// What stands over the lesson's screen: "Lesson 4 · Bars 13–16". While a new day looks back it is not in that lesson
    /// yet, so the bars that are asked for: "From last time · Bars 9–12".
    public var heading: String { bars.map { "\(shortHeading) \u{00B7} \(words.capital($0))" } ?? shortHeading }
    /// The same for a narrow window, without the bars: the line under it names those being played.
    public var shortHeading: String { isAlone ? lesson.title : isBack ? "From last time" : "Lesson \(lesson.number)" }

    private var isBack: Bool { state.isLookingBack || isBackOnly }
    private var bars: String? {
        if isAlone { return nil }
        if isBack { if case .turn(let t) = now { return words.bars(t.ask.bars) }; return nil }
        return lesson.isWhole ? "The whole song" : words.bars(lesson.bars)
    }
}
