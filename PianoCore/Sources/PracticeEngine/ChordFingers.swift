import Foundation
import MusicModel

/// Finger numbers for chords the score gives none: notes one hand strikes together (same measure and onset, two or
/// more different keys, none with a finger number). The same suggestion the drawn hands use
/// (`HandShape.suggestedChordFingers`: the span rules of `FingeringRules.chordFingers`), so the numbers printed on
/// the music match the hand drawn over the keys.
public enum ChordFingers {
    /// Note id → suggested finger. A key doubled in two voices gets the same finger on both notes.
    public static func suggested(for score: Score, size: HandSize = .average) -> [String: Int] {
        var groups: [String: [ScoreNote]] = [:]
        for n in score.notes where n.isAttack {
            groups["\(n.measureIndex)|\(n.hand)|\(n.onset.n)/\(n.onset.d)", default: []].append(n)
        }
        var out: [String: Int] = [:]
        for (_, group) in groups {
            let keys = Set(group.map(\.midi)).sorted()
            guard keys.count >= 2, group.allSatisfy({ $0.finger == nil }),
                  let fingers = HandShape.suggestedChordFingers(keys, hand: group[0].hand, size: size), fingers.count == keys.count else { continue }
            let byKey = Dictionary(uniqueKeysWithValues: zip(keys, fingers))
            for n in group { out[n.id] = byKey[n.midi] }
        }
        return out
    }

    /// The score with those fingers filled in.
    public static func filled(_ score: Score, size: HandSize = .average) -> Score {
        let add = suggested(for: score, size: size)
        guard !add.isEmpty else { return score }
        var s = score
        s.notes = s.notes.map { n in var n = n; if let f = add[n.id] { n.finger = f }; return n }
        return s
    }
}
