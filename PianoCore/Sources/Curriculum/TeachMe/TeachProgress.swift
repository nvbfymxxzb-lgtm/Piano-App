import Foundation
import MusicModel
import PracticeEngine

/// What "Teach me this song" keeps for one song (docs/TEACH-ME.md). A step that plays the song's own bars is the song's
/// own step and is ticked there; only what the song has no step for is here.
public struct TeachProgress: Codable, Hashable, Sendable {
    /// The look, find, piece and turn steps done (`TeachStep.id`).
    public var done: Set<String> = []
    /// The lesson last opened, and the day (`PracticeLog.dayKey`).
    public var lesson: String?
    public var day: String?

    public init() {}

    enum CodingKeys: String, CodingKey { case done, lesson, day }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        done = try c.decodeIfPresent(Set<String>.self, forKey: .done) ?? []
        lesson = try c.decodeIfPresent(String.self, forKey: .lesson)
        day = try c.decodeIfPresent(String.self, forKey: .day)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(done.sorted(), forKey: .done)
        try c.encodeIfPresent(lesson, forKey: .lesson)
        try c.encodeIfPresent(day, forKey: .day)
    }
}

/// Where a learner is in a song's lessons: its own ticks and the song's, read together.
public struct TeachPlace: Sendable {
    public let plan: TeachPlan
    public var progress: TeachProgress
    /// The song's steps ticked or not needed (`SongProgress.settled`).
    public var songSteps: Set<String>

    public init(plan: TeachPlan, progress: TeachProgress, songSteps: Set<String>) { self.plan = plan; self.progress = progress; self.songSteps = songSteps }

    public func isDone(_ step: TeachStep) -> Bool { step.songStep.map(songSteps.contains) ?? progress.done.contains(step.id) }

    /// A lesson is learned when the song's own steps in it are: they are what was played, wherever they were played from.
    public func isDone(_ lesson: TeachLesson) -> Bool {
        let own = lesson.steps.filter { $0.songStep != nil }
        return (own.isEmpty ? lesson.steps : own).allSatisfy(isDone)
    }

    /// The first lesson still to learn; nil when all are.
    public var next: TeachLesson? { plan.lessons.first { !isDone($0) } }
    public var lessonsDone: Int { plan.lessons.filter(isDone).count }
    public var hasBegun: Bool { progress.lesson != nil }

    /// Where a lesson opens: at the first step not done after the last one that is; at its start when all are, or none.
    public func opensAt(_ lesson: TeachLesson) -> Int {
        guard !isDone(lesson), let last = lesson.steps.lastIndex(where: isDone) else { return 0 }
        return last + 1 < lesson.steps.count ? last + 1 : lesson.steps.firstIndex { !isDone($0) } ?? 0
    }

    /// On a new day, before a lesson: the last lesson's pattern once more from memory, about a minute.
    /// Nil on the day it was learned, before the first lesson, and when that lesson had nothing to remember.
    public func lookBack(today: String) -> (lesson: TeachLesson, step: TeachStep)? {
        guard let day = progress.day, day != today, let lesson = plan.lessons.first(where: { $0.id == progress.lesson }) else { return nil }
        // A lesson split in two asks at the end of its second half.
        return (lesson.steps.last { $0.kind == .turn } ?? plan.lessons.last { $0.bars == lesson.bars && $0.steps.contains { $0.kind == .turn } }?.steps.last { $0.kind == .turn })
            .flatMap { step in progress.done.contains(step.id) ? (lesson, step) : nil }
    }

    public mutating func open(_ lesson: TeachLesson, today: String) { progress.lesson = lesson.id; progress.day = today }
    /// Only what the song has no step for: the song's own steps are ticked by their own rules.
    public mutating func finish(_ step: TeachStep) { if step.songStep == nil { progress.done.insert(step.id) } }
}

extension TeachStep {
    /// The tiny piece "Find" and "From memory" play: each shape as one chord, half a bar long, in the pattern's order.
    /// Its place `n` is the box `drillBox[n]` of `drillCells`.
    public func drillEntry(in song: SongEntry) -> SongEntry? {
        guard !drill.isEmpty else { return nil }
        return HardParts.littlePiece(id: "teach-\(song.id)-\(id)", title: "\(song.title): \(title)", strikes: drill.map { $0.map { DrillKey(pitch: $0.pitch, finger: $0.finger) } },
                                     hand: hand == .left ? .left : .right, from: bars.lowerBound, of: song)
    }

    /// Which strike of the drill the notes at this place are.
    public static func strike(measure: Int, onset: Rational) -> Int { measure * 2 + (onset == .zero ? 0 : 1) }
}

extension TeachStep {
    /// What to do in this step, in a line; its card's own words say what to look for.
    public func how(in song: SongEntry) -> String {
        if let songStep, let own = song.steps.first(where: { $0.id == songStep }) {
            return own.mode == .wait ? "The notes as they are written. The app waits for you." : own.detail
        }
        switch kind {
        case .look: return ""
        case .find where route != nil: return "Say or think the finger and the key, then play it: one key for each place your hand goes to, in order. The app waits for you."
        case .find: return "Each one as a single chord, in the order they come in the song. The app waits for you."
        case .turn: return "The same order, from memory. Play each one; nothing is marked."
        case .piece, .play: return "Only \(bars.count == 1 ? "this bar" : "these bars"), as slowly as you like. The app waits for you."
        }
    }

    /// The button that leads to it: "Next: find the chords".
    public var nextTitle: String {
        switch kind {
        case .look: return "Next: look at the \(hand == .left ? "left hand" : hand == .right ? "right hand" : "bars")"
        case .turn: return "Next: from memory"
        default: return "Next: " + title.prefix(1).lowercased() + title.dropFirst()
        }
    }
}
