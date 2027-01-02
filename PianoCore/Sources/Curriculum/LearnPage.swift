import Foundation

/// What the Learn page says (docs/UX-PLAN.md, "The Learn page"): what comes next to read, to feel and to warm up with,
/// and one line for each group of lessons. Pure rules; the page only draws them. Only suggestions: everything stays open.
public enum LearnPage {
    /// Said once, in the page's small print.
    public static let oldName = "Learn was called Theory until January 2027."

    /// Each is nil when there is nothing left of its kind.
    public struct Next: Hashable, Sendable {
        /// The first lesson not finished, those at the piano first.
        public var lesson: Lesson?
        /// The first touch lesson not finished. Not the one the warm-up already is.
        public var touch: TouchLesson?
        /// The warm-up that today's lesson would bring.
        public var warmUp: WarmUpRung?
        public var isEmpty: Bool { lesson == nil && touch == nil && warmUp == nil }
    }

    public static func next(pack: ContentPack, touch: [TouchLesson], progress: AppProgress) -> Next {
        let finished = { (id: String) in progress.lessons[id]?.completed == true }
        let warmUp = progress.wholeLesson.nextRung(touch: !touch.isEmpty)
        return Next(lesson: pack.nextLesson(in: .pianoTechnique, finished: finished) ?? pack.nextLesson(in: .musicTheory, finished: finished),
                    touch: touch.first { progress.touch[$0.id] == nil && $0.kind.rawValue != warmUp?.touchLesson },
                    warmUp: warmUp)
    }

    /// A group on one line: "8 lessons · first: C major and the thumb crossing", "5 of 8 finished · next: Stay, open, move or
    /// pass?", "All 3 finished". `next` is its first lesson not finished.
    public static func line(_ overview: UnitOverview, next: String?) -> String {
        guard overview.count > 0 else { return "No lessons" }
        guard let next, overview.finished < overview.count else { return overview.count == 1 ? "Finished" : "All \(overview.count) finished" }
        if overview.finished == 0 { return overview.count == 1 ? "1 lesson: \(next)" : "\(overview.count) lessons · first: \(next)" }
        return "\(overview.finished) of \(overview.count) finished · next: \(next)"
    }

    /// The warm-ups on one line. No number of them all: eighteen are numbered, and 6b came later.
    public static func line(_ warmUps: WholeLessonProgress, touch: Bool) -> String {
        let done = WarmUpRung.all.filter { warmUps.isDone($0) }.count
        guard let next = warmUps.nextRung(touch: touch) else { return "Any of them, to play again" }
        return (done == 0 ? "Next: " : "\(done) done · next: ") + next.title
    }

    /// Beside the name of a half of the page: "44 lessons", "44 lessons · 5 finished".
    public static func heading(_ overview: UnitOverview) -> String {
        overview.finished == 0 ? (overview.count == 1 ? "1 lesson" : "\(overview.count) lessons") : overview.line
    }
}

extension Unit {
    /// Its first lesson not finished, or nil.
    public func nextLesson(finished: (String) -> Bool) -> Lesson? { lessons.first { !finished($0.id) } }
}
