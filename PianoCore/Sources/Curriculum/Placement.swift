import Foundation
import PracticeEngine

/// A saved, reversible starting point (review T10).
///
/// Four areas, each from two self-report statements: note reading, rhythm, coordination between the hands and
/// chords. The starting song level follows the weakest area, because a piece is only as playable as its hardest part.
/// The pedal is asked about but never raises the level. A self-report suggests a start; it never marks anything as
/// learned, and the learner can move the start easier or harder at any time.
public enum PlacementArea: String, Codable, CaseIterable, Hashable, Sendable {
    case reading, rhythm, coordination, chords

    public var title: String {
        switch self {
        case .reading: return "Reading notes"
        case .rhythm: return "Rhythm"
        case .coordination: return "Hands together"
        case .chords: return "Chords"
        }
    }
}

public struct PlacementStatement: Hashable, Sendable {
    public var id: String
    public var area: PlacementArea?   // nil: asked, but does not affect the level (the pedal)
    public var text: String
    /// The second statement in an area counts only together with the first.
    public var step: Int
}

public struct PlacementProfile: Codable, Hashable, Sendable {
    /// Statement ids the learner said they can do.
    public var canDo: Set<String>
    /// The learner's own adjustment: -1 easier, +1 harder (and so on), applied to the song level.
    public var adjustment: Int
    public var savedAt: Date

    public init(canDo: Set<String> = [], adjustment: Int = 0, savedAt: Date = Date()) {
        self.canDo = canDo; self.adjustment = adjustment; self.savedAt = savedAt
    }

    public static let statements: [PlacementStatement] = [
        .init(id: "read.landmarks", area: .reading, text: "I can find middle C and name the notes on the treble staff.", step: 1),
        .init(id: "read.bothStaves", area: .reading, text: "I can read both staves slowly, working out each note.", step: 2),
        .init(id: "rhythm.basic", area: .rhythm, text: "I can count whole, half and quarter notes and keep a steady beat.", step: 1),
        .init(id: "rhythm.dotted", area: .rhythm, text: "I can play dotted rhythms and pieces in six-eight time.", step: 2),
        .init(id: "hands.held", area: .coordination, text: "I can play a tune in one hand while the other holds chords.", step: 1),
        .init(id: "hands.independent", area: .coordination, text: "I can play a piece where the two hands move in different rhythms.", step: 2),
        .init(id: "chords.triads", area: .chords, text: "I can play major and minor triads in root position.", step: 1),
        .init(id: "chords.inversions", area: .chords, text: "I can use inversions to move smoothly between chords.", step: 2),
        .init(id: "pedal.use", area: nil, text: "I use the right pedal and change it between chords.", step: 1),
    ]

    /// 0 (not yet), 1 (the basics) or 2 (both statements) for one area.
    public func score(_ area: PlacementArea) -> Int {
        let s = PlacementProfile.statements.filter { $0.area == area }.sorted { $0.step < $1.step }
        guard let first = s.first, canDo.contains(first.id) else { return s.contains { canDo.contains($0.id) } ? 1 : 0 }
        return s.dropFirst().allSatisfy { canDo.contains($0.id) } ? 2 : 1
    }

    /// The weakest area, in the order things are usually learned when several tie.
    public var weakestArea: PlacementArea? {
        let order: [PlacementArea] = [.reading, .rhythm, .chords, .coordination]
        let lowest = order.map(score).min() ?? 0
        return lowest >= 2 ? nil : order.first { score($0) == lowest }
    }

    /// Song level from the self-report alone: 1, 2 or 3 (a self-report does not place anyone above level 3).
    public var baseLevel: Int { 1 + (PlacementArea.allCases.map(score).min() ?? 0) }

    /// The song level to start from, after the learner's own adjustment, within the library's levels.
    public var startLevel: Int { min(max(baseLevel + adjustment, 1), 5) }

    /// The lesson that fills the gap in each area at each score.
    public static func bridgeLesson(for area: PlacementArea, score: Int) -> String {
        switch (area, score) {
        case (.reading, 0): return PlacementProfile.readingLesson
        case (.reading, _): return "b1.2"
        case (.rhythm, 0): return PlacementProfile.rhythmLesson
        case (.rhythm, _): return "m1.2"
        case (.chords, 0): return "p3.1"
        case (.chords, _): return "p3.2"
        case (.coordination, _): return "p3.4"
        }
    }

    public static let readingLesson = "b1.1"
    public static let rhythmLesson = "b1.3"

    public enum Action: Hashable, Sendable { case lesson(String), song(String) }

    public struct Recommendation: Hashable, Sendable {
        public var action: Action
        public var reason: String
    }

    /// One next action and why. `songs` must be in library order (easiest first); `started` tells which have progress.
    public func recommendation(songs: [SongEntry], started: (String) -> Bool) -> Recommendation {
        if let area = weakestArea {
            let s = score(area)
            let why: String
            switch area {
            case .reading: why = s == 0 ? "You said reading notes is new to you, so start by finding a few landmark notes on the staff." : "You can find notes on one staff; next, read both staves at a slow, steady pace."
            case .rhythm: why = s == 0 ? "You said counting beats is new to you, so start with a rhythm you can tap before adding notes." : "Your rhythm basics are in place; next, dotted rhythms and six-eight."
            case .chords: why = s == 0 ? "You said triads are new to you, so start with the three-note chord shapes the songs use." : "You know triad shapes; next, inversions, so chord changes need less movement."
            case .coordination: why = s == 0 ? "You said playing with both hands is new to you, so start with a tune over a held chord." : "You can hold chords under a tune; next, a left hand that moves on its own."
            }
            // Hands together is learned at the piano: the first step is an easy piece, not a lesson.
            if area == .coordination && s == 0, let first = songs.first(where: { $0.level == 1 && !started($0.id) }) ?? songs.first(where: { $0.level == 1 }) {
                return Recommendation(action: .song(first.id), reason: why)
            }
            return Recommendation(action: .lesson(PlacementProfile.bridgeLesson(for: area, score: s)), reason: why)
        }
        if let song = suggestedSong(songs: songs, started: started) {
            return Recommendation(action: .song(song.id), reason: "You said you are comfortable in every area, so start with a level \(song.level) piece.")
        }
        return Recommendation(action: .lesson("p4.4"), reason: "You have started every song at this level: the practice-method lesson helps finish them.")
    }

    /// The easiest not-yet-started song at or above the start level; else the easiest not-yet-started song.
    public func suggestedSong(songs: [SongEntry], started: (String) -> Bool) -> SongEntry? {
        songs.first { $0.level >= startLevel && !started($0.id) } ?? songs.first { !started($0.id) }
    }
}
