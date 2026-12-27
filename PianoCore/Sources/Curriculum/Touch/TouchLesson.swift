import Foundation
import MusicModel
import PracticeEngine

/// The seven touch lessons (docs/TOUCH-LESSONS.md), read from `Content/touch/touch-lessons.json`, which
/// `tools/build_touch_lessons.py` writes. Drafts: no teacher has read them.
public struct TouchLesson: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Hashable, Sendable { case even, joined, short, louder, tune, together, pedal }

    /// Two versions to hear, and which one was asked for.
    public struct Listen: Codable, Hashable, Sendable {
        public var ask: String
        public var goodFirst: Bool
        /// After the tap: the version was found, or it was the other one.
        public var found, other: String
    }
    /// One thing to play. Most lessons have one; Louder and softer has two.
    public struct Turn: Codable, Hashable, Sendable {
        public var goal: TouchGoal
        public var task: TouchTask
        public var listen: Listen
        public var how: String
        /// Advice on moving: a draft, shown apart from the rest.
        public var move: String
        public var play: String
        /// Asked once, before the first picture: yes or no.
        public var ask: String
        public var met: String
        /// By `TouchFault.Kind`.
        public var notYet: [String: String]
    }
    public var kind: Kind
    public var title: String
    public var line: String
    public var minutes: Int
    public var turns: [Turn]
    /// Said with the two bars of the learner's song.
    public var bars: String
    public var id: String { "touch.\(kind.rawValue)" }
}

/// The words all the lessons share.
public struct TouchShared: Codable, Hashable, Sendable {
    public var first, second, yes, no, heardIt, heardOther, onceMore, again, listenAgain, goalMet, noBars, barsNotMarked, done, stopped, moveLabel: String
    /// By `TouchPlaying.Problem`.
    public var cannotTell: [String: String]
}

public struct TouchPack: Codable, Sendable {
    public var lessons: [TouchLesson]
    public var shared: TouchShared

    public static func load() throws -> TouchPack {
        guard let url = ContentPack.bundledURL?.appendingPathComponent("touch/touch-lessons.json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(TouchPack.self, from: Data(contentsOf: url))
    }
    public func lesson(_ kind: TouchLesson.Kind) -> TouchLesson? { lessons.first { $0.kind == kind } }
}

/// The sentence for a try: one, about the clearest thing.
public enum TouchWords {
    static let nth = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"]

    public static func sentence(_ outcome: TouchOutcome, turn: TouchLesson.Turn, shared: TouchShared) -> String {
        switch outcome {
        case .met: return turn.met
        case .cannotTell(let p): return shared.cannotTell[p.rawValue] ?? ""
        case .notYet(let f):
            var s = turn.notYet[f.kind.rawValue] ?? ""
            if let step = f.step, turn.task.steps.indices.contains(step) {
                let count = turn.goal == .short ? step - TouchJudge.shortStart(turn.task) : step
                let keys = turn.task.steps[step].right.isEmpty ? turn.task.steps[step].left : turn.task.steps[step].right
                s = s.replacingOccurrences(of: "{nth}", with: nth[min(max(count, 0), nth.count - 1)])
                s = s.replacingOccurrences(of: "{note}", with: TouchPicture.chordName(keys))
            }
            return s.replacingOccurrences(of: "{first}", with: f.hand == .left ? "left" : "right")
        }
    }
}
