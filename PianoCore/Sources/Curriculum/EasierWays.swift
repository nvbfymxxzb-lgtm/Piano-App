import Foundation
import MusicModel
import PracticeEngine
import Difficulty

/// One easier step of a song: "Melody only" or "Melody + bass", taken from the song's own score.
public struct EasierStep: Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable { case melody, melodyBass }

    public var kind: Kind
    /// "easy.melody" or "easy.bass". Saved in `AppProgress.easierStepsDone`, never in a song's own steps.
    public var id: String
    /// 1 or 2, as shown on the song page (3 is the full version, the song's own steps).
    public var number: Int
    public var title: String
    public var part: Simplifier.Part
    /// The app's own difficulty estimate for the notes this step keeps (1–6). An estimate, not a graded level.
    public var estimatedLevel: Int
    /// The practice step that opens this version: the whole piece, at your own pace.
    public var learningStep: LearningStep
    /// The kept notes, sorted, as a run's recording stores them.
    public var keptNoteIds: [String]

    /// "Left out: 212 notes (left hand and inner chord notes)".
    public var leftOutText: String
    /// "About level 2, the app's estimate".
    public var estimateText: String { "About level \(estimatedLevel), the app's estimate" }
    /// Said when some left-out notes share a chord shape with kept notes, so the music may draw them black. Nil otherwise.
    public var blackText: String? {
        let n = part.droppedSharingChord
        guard n > 0 else { return nil }
        return n == 1 ? "1 left-out note shares a chord with kept notes and may stay black; it is not graded."
                      : "\(n) left-out notes share a chord with kept notes and may stay black; they are not graded."
    }
    /// The honest limit of step 2. Nil for step 1.
    public var note: String? {
        kind == .melodyBass ? "One bass note per bar; the real left hand moves more." : nil
    }
}

/// The easier ways into one song. Built once per song (the app caches it) and only for eligible songs.
public struct EasierVersions: Sendable {
    /// The pieces considered for easier versions. Each must also pass `MelodyCheck` and stay gradable.
    public static let candidateIds = ["fur-elise", "the-entertainer", "minuet-in-g-complete", "grieg-mountain-king",
                                      "greensleeves", "hava-nagila", "brahms-lullaby", "gymnopedie-1"]
    /// An easier step must leave at most this share of its notes in measures the app does not grade (the evaluator
    /// calls a run with more than 10% ungraded notes inconclusive), or every run would be "Could not grade".
    public static let ungradedLimit = 0.10

    public var songId: String
    public var melodyHand: Hand
    public var steps: [EasierStep]
    public var melodyCheck: MelodyCheck.Report

    public func step(_ id: String) -> EasierStep? { steps.first { $0.id == id } }

    /// Why a song cannot have easier versions; empty when it can.
    public static func problems(for song: SongEntry) -> [String] { analyse(song).problems }

    /// The melody check and both easier parts, worked out once.
    static func analyse(_ song: SongEntry) -> (problems: [String], check: MelodyCheck.Report?, parts: (melody: Simplifier.Part, bass: Simplifier.Part)?) {
        guard candidateIds.contains(song.id) else { return (["Not one of the songs chosen for easier versions."], nil, nil) }
        let ties = Simplifier.tieRoots(song.score)
        let line = song.intent.melody == .right ? Simplifier.melodyLine(song.score, hand: .right) : nil
        let check = MelodyCheck.run(song.score, intent: song.intent, line: line, ties: ties)
        if !check.passed { return (check.problems, check, nil) }
        let parts = Simplifier.both(song.score, melodyHand: .right, line: line, ties: ties)
        var out: [String] = []
        for part in [parts.melody, parts.bass] {
            let kept = song.score.notes.filter { part.keptNoteIds.contains($0.id) && $0.isAttack }
            let ungraded = kept.filter { song.score.unscoredMeasures.contains($0.measureIndex) }.count
            if kept.isEmpty || Double(ungraded) > ungradedLimit * Double(kept.count) {
                out.append("\(ungraded) of \(kept.count) kept notes are in measures the app does not grade.")
            }
        }
        return (out, check, parts)
    }

    /// The easier versions of `song`, or nil when it is not eligible (see `problems(for:)`).
    public static func make(for song: SongEntry) -> EasierVersions? {
        let analysis = analyse(song)
        guard analysis.problems.isEmpty, let check = analysis.check, let parts = analysis.parts else { return nil }
        let hand = Hand.right
        let last = max(song.score.measures.count - 1, 0)
        func build(_ kind: EasierStep.Kind, _ part: Simplifier.Part) -> EasierStep {
            let reduced = Score(title: song.score.title, composer: song.score.composer, measures: song.score.measures,
                                notes: song.score.notes.filter { part.keptNoteIds.contains($0.id) },
                                warnings: song.score.warnings, unscoredMeasures: song.score.unscoredMeasures)
            let level = DifficultyAnalyzer.analyze(reduced).estimatedLevel
            let melody = kind == .melody
            let id = melody ? "easy.melody" : "easy.bass"
            let title = melody ? "Melody only" : "Melody + bass"
            let grey = "Grey notes are left out: they are shown but not graded, and playing one is neither a mistake nor credit."
            let detail = melody
                ? "The tune alone: the right hand's top note at each moment, at your own pace. \(grey)"
                : "The tune with one bass note per bar from the left hand, at your own pace. \(grey)"
            let step = LearningStep(id: id, kind: .easier, title: "Easier way in: \(title)", detail: detail, firstMeasure: 0, lastMeasure: last,
                                    hand: melody ? (hand == .right ? HandSelection.right : .left) : .both, mode: .wait, tempoPercent: 100)
            let n = part.droppedCount
            let what = part.droppedDescription(melodyHand: hand, bassKept: !melody)
            return EasierStep(kind: kind, id: id, number: melody ? 1 : 2, title: title, part: part, estimatedLevel: level,
                              learningStep: step, keptNoteIds: part.keptNoteIds.sorted(),
                              leftOutText: "Left out: \(n) note\(n == 1 ? "" : "s") (\(what))")
        }
        return EasierVersions(songId: song.id, melodyHand: hand,
                              steps: [build(.melody, parts.melody), build(.melodyBass, parts.bass)],
                              melodyCheck: check)
    }
}
