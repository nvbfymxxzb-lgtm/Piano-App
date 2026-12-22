/// A playable loop across a written bar line. The timelines preserve the IDs of the original notes.
public struct TransitionExcerpt: Sendable {
    public let short: PassageTimeline?
    public let twoBars: PassageTimeline
    public let countBeatUs: Int64

    public init?(score: Score, approach: Int, hand: HandSelection, tempoPercent: Int) {
        guard score.measures.indices.contains(approach), approach + 1 < score.measures.count else { return nil }
        let arrival = approach + 1
        let a = score.measures[approach], b = score.measures[arrival]
        guard a.time == b.time, score.tempo(atMeasure: approach) == score.tempo(atMeasure: arrival),
              !a.isPickup, !b.isPickup, !a.repeatEnd, !b.repeatStart, a.endings.isEmpty, b.endings.isEmpty,
              !score.unscoredMeasures.contains(approach), !score.unscoredMeasures.contains(arrival) else { return nil }

        let full = score.timeline(passage: score.passage(measures: approach, arrival), tempoPercent: tempoPercent)
        guard full.measureIndexes == [approach, arrival], let boundary = full.measureStartsUs.last else { return nil }
        let selected = full.attacks(for: hand)
        guard selected.contains(where: { $0.measureIndex == approach }),
              selected.contains(where: { $0.timeUs == boundary }),
              !score.notes.contains(where: {
                  $0.measureIndex == approach && $0.onset == .zero && !$0.isGrace && !$0.isAttack
                      && (hand == .both || $0.hand.rawValue == hand.rawValue)
              }) else { return nil }

        let beatsBefore = full.beatTimesUs.filter { $0 < boundary }
        guard let finalBeat = beatsBefore.last else { return nil }
        let end = full.beatTimesUs.first { $0 > boundary } ?? full.totalUs
        countBeatUs = boundary - finalBeat
        twoBars = full

        // Include the strike of any selected note still sounding at the start, including ties.
        var start = finalBeat
        var beatsBack = 1
        if selected.contains(where: { $0.timeUs < start && $0.timeUs + $0.durationUs > start }) {
            guard beatsBefore.count >= 2 else { short = nil; return }
            start = beatsBefore[beatsBefore.count - 2]
            beatsBack = 2
        }
        guard selected.contains(where: { $0.timeUs >= start && $0.timeUs < boundary }),
              !selected.contains(where: { $0.timeUs < start && $0.timeUs + $0.durationUs > start }) else {
            short = nil
            return
        }

        let position = a.length - a.time.beatLength * Rational(Int64(beatsBack))
        let attacks = full.attacks.compactMap { original -> ExpectedAttack? in
            guard (start..<end).contains(original.timeUs) else { return nil }
            var attack = original
            attack.durationUs = min(attack.durationUs, end - attack.timeUs)
            attack.timeUs -= start
            attack.position = attack.position - position
            return attack
        }
        short = PassageTimeline(passage: full.passage, tempoPercent: tempoPercent, attacks: attacks,
                                totalUs: end - start, measureStartsUs: [0, boundary - start],
                                measureIndexes: full.measureIndexes,
                                beatTimesUs: full.beatTimesUs.filter { (start..<end).contains($0) }.map { $0 - start },
                                downbeatTimesUs: Set(full.downbeatTimesUs.filter { (start..<end).contains($0) }.map { $0 - start }))
    }
}
