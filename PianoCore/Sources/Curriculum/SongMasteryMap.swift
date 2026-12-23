import MusicModel
import PracticeEngine

/// Song order and printed measure numbers come from the same phrases as the learning path.
/// Build on opening the page, never in the MIDI or score drawing path.
public struct SongMasteryMap: Sendable {
    public enum Status: String, Sendable {
        case mastered = "Mastered"
        case developing = "Developing"
        case needsWork = "Needs work"
        case unplayed = "No recorded run"
    }

    public struct Phrase: Identifiable, Sendable {
        public let id: Int
        public let bars: String
        public let status: Status
        public let record: PhraseRecord?
        public let step: LearningStep
    }

    public let phrases: [Phrase]
    public let hands: [HandSelection]
    public var mastered: Int { phrases.filter { $0.status == .mastered }.count }
    public var needsWork: Int { phrases.filter { $0.status == .needsWork }.count }

    public init(song: SongEntry, progress: SongProgress, hand: HandSelection = .both) {
        let notes = song.score.notes.filter(\.isAttack)
        let right = Set(notes.lazy.filter { $0.hand == .right }.map(\.measureIndex))
        let left = Set(notes.lazy.filter { $0.hand == .left }.map(\.measureIndex))
        hands = [.both] + (right.isEmpty ? [] : [.right]) + (left.isEmpty ? [] : [.left])
        let measures = song.score.measures
        let records = progress.phraseRecords(for: song.phrases, hand: hand)
        let steps = Dictionary(grouping: song.steps.filter { $0.kind == .phrase && $0.hand == hand }, by: \.firstMeasure)
        phrases = song.phrases.enumerated().compactMap { index, range in
            guard measures.indices.contains(range.lowerBound), measures.indices.contains(range.upperBound),
                  range.contains(where: { (hand != .left && right.contains($0)) || (hand != .right && left.contains($0)) })
            else { return nil }
            let a = measures[range.lowerBound].number, b = measures[range.upperBound].number
            let bars = a == b ? "Bar \(a)" : "Bars \(a)–\(b)"
            let matching = (steps[range.lowerBound] ?? []).filter { $0.lastMeasure == range.upperBound }
            let done = matching.contains { progress.completedSteps.contains($0.id) }
            let record = records[index]
            let status: Status
            if record?.needsWork == true { status = .needsWork }
            else if record?.mastered == true { status = .mastered }
            else if record != nil || done { status = .developing }
            else { status = .unplayed }

            // A completed step proves practice, never an error-free speed. Build up at the
            // familiar milestones, easing off after a failed run and reusing matching steps.
            let best = record?.bestCleanTempo ?? 0
            let mode: PracticeMode = done || record?.foundNotes == true ? .rhythm : .wait
            let speed: Int
            if mode == .wait { speed = 100 }
            else if status == .needsWork { speed = min(80, max(40, best == 0 ? 60 : best)) }
            else { speed = best < 60 ? 60 : (best < 80 ? 80 : 100) }
            let step = matching.first { $0.mode == mode && $0.tempoPercent == speed } ?? LearningStep(
                id: "map.\(index).\(hand.rawValue)", kind: .trouble, title: "Phrase \(index + 1) · \(bars)",
                detail: mode == .wait ? "Find the notes at your own pace." : "Play this phrase in time at \(speed)% speed.",
                firstMeasure: range.lowerBound, lastMeasure: range.upperBound, hand: hand, mode: mode, tempoPercent: speed)
            return Phrase(id: index, bars: bars, status: status, record: record, step: step)
        }
    }
}
