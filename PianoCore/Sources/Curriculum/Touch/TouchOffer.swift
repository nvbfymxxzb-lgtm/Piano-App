import Foundation
import MusicModel
import PracticeEngine

/// What is kept of a touch lesson: that it was finished, the last day (`PracticeLog.dayKey`), and how many times.
public struct TouchProgress: Codable, Hashable, Sendable {
    public var times = 0
    public var day: String?
    public init(times: Int = 0, day: String? = nil) { self.times = times; self.day = day }
    enum CodingKeys: String, CodingKey { case times, day }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        times = max(0, (try? c.decodeIfPresent(Int.self, forKey: .times)) ?? 0)
        day = (try? c.decodeIfPresent(String.self, forKey: .day)) ?? nil
    }
}

extension AppProgress {
    /// Every goal of the lesson was met, twice in a row. Nothing else changes: no song, step, skill, grade or practice log.
    public mutating func finishTouchLesson(_ lesson: TouchLesson, day: String) {
        var p = touch[lesson.id] ?? TouchProgress()
        p.times += 1; p.day = day
        touch[lesson.id] = p
    }
}

extension TouchLesson {
    /// The lesson behind the hint after a clean run, or nil when the hint is about something else. The hint itself, and when it
    /// is given, are `TechniqueMetrics.cue`'s.
    public static func offered(after cue: MusicalCue?, technique: TechniqueReport?) -> Kind? {
        switch cue?.kind {
        case .evenPulse?: return .even
        case .handsTogether?: return .together
        case .melodyOnTop?: return .tune
        case .joinNotes?:
            // The same kind also says "Let the long notes ring for their full length": that is about counting, not joining.
            if let held = technique?.heldFullShare, held < 0.7 { return nil }
            return technique?.legatoShare == nil ? nil : .joined
        case nil: return nil
        }
    }

    /// The same for the lines about the pedal, when the hint itself offers no lesson. Changes only: not a pedal lifted where
    /// the music holds it down.
    public static func offered(after pedal: PedalReport?) -> Kind? {
        guard let p = pedal else { return nil }
        return p.blurredChanges + p.earlyChanges + p.lateRepress + p.noRepress > 0 ? .pedal : nil
    }

    /// "Joined notes, 3 min"
    public var offer: String { "\(title), \(minutes) min" }

    /// The song for the two bars at the end when the lesson was not opened from one: the one practised last that has bars for
    /// this touch. Nil when none has.
    public func song(from songs: [SongEntry], progress: AppProgress) -> SongEntry? {
        songs.compactMap { s in progress.songs[s.id]?.lastPracticed.map { (song: s, at: $0) } }
            .sorted { ($0.at, $0.song.id) > ($1.at, $1.song.id) }
            .first { TouchBars.find(kind, in: $0.song) != nil }?.song
    }
}

extension TouchBars {
    /// The two bars alone, to draw and to hear.
    public func excerpt(of score: Score) -> Score {
        var s = score
        s.measures = bars.enumerated().map { i, from in var m = score.measures[from]; m.index = i; m.repeatStart = false; m.repeatEnd = false; m.endings = []; return m }
        s.notes = score.notes.filter { bars.contains($0.measureIndex) && (hand == .both || $0.hand == (hand == .right ? .right : .left)) }
            .map { var n = $0; n.measureIndex -= bars.lowerBound; return n }
        return s
    }
    /// "bars 5–6", by the numbers printed in the score.
    public func names(in score: Score) -> String { "bars \(score.measures[bars.lowerBound].number)–\(score.measures[bars.upperBound].number)" }
}
