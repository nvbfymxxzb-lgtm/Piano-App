/// What a unit's card on the Theory page says about it (docs/UX-PLAN.md 7.5): "3 lessons · 1 finished" and how far
/// the thin bar under it is filled.
public struct UnitOverview: Hashable, Sendable {
    public let count: Int
    public let finished: Int

    public init(count: Int, finished: Int) {
        self.count = max(0, count)
        self.finished = min(max(0, finished), max(0, count))
    }

    /// "3 lessons · 1 finished", "3 lessons · not started", "3 lessons · all finished", "1 lesson · finished".
    public var line: String {
        let lessons = count == 1 ? "1 lesson" : "\(count) lessons"
        if count == 0 { return lessons }
        if finished == 0 { return "\(lessons) · not started" }
        if finished == count { return count == 1 ? "\(lessons) · finished" : "\(lessons) · all finished" }
        return "\(lessons) · \(finished) finished"
    }

    /// From 0 to 1, for the progress bar.
    public var fraction: Double { count == 0 ? 0 : Double(finished) / Double(count) }
}

extension ContentPack {
    /// A unit's count of lessons and how many of them are finished.
    public func overview(of unit: Unit, finished: (String) -> Bool) -> UnitOverview {
        UnitOverview(count: unit.lessons.count, finished: unit.lessons.filter { finished($0.id) }.count)
    }

    /// The lesson marked "Next" on the Theory page: the first one not finished, in the order the page lists the
    /// track's units and lessons. Nil when every lesson in the track is finished. Only a suggestion: every lesson
    /// stays open.
    public func nextLesson(in track: Track, finished: (String) -> Bool) -> Lesson? {
        for unit in units(in: track) {
            if let lesson = unit.lessons.first(where: { !finished($0.id) }) { return lesson }
        }
        return nil
    }
}
