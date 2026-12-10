import Foundation

/// Where a lesson sits on the Theory page, for the lesson page's heading (docs/UX-PLAN.md 6.3): its track, its unit,
/// and its place in that unit, counted in the order the Theory page lists them (not by id: m4.5 comes before m4.4).
public struct LessonPlace: Hashable, Sendable {
    public let track: Track
    public let unitTitle: String
    /// 1 for the unit's first lesson.
    public let number: Int
    public let count: Int

    public init(track: Track, unitTitle: String, number: Int, count: Int) {
        self.track = track
        self.unitTitle = unitTitle
        self.number = number
        self.count = count
    }

    /// "Lesson 2 of 3 in Reading and rhythm basics".
    public var line: String {
        count > 1 ? "Lesson \(number) of \(count) in \(unitTitle)" : "The one lesson in \(unitTitle)"
    }
}

extension Track {
    /// The track's name on the Theory page's switch: "At the piano" or "Music theory" (`title` is the longer name).
    public var tabTitle: String { self == .pianoTechnique ? "At the piano" : "Music theory" }
}

extension ContentPack {
    /// Where a lesson sits, or nil for a lesson in no unit. A short walk over the units (about 40 lessons in all).
    public func place(of lesson: Lesson) -> LessonPlace? {
        for unit in units {
            if let index = unit.lessons.firstIndex(where: { $0.id == lesson.id }) {
                return LessonPlace(track: unit.track, unitTitle: unit.title, number: index + 1, count: unit.lessons.count)
            }
        }
        return nil
    }
}
