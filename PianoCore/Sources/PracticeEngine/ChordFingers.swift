import MusicModel

/// Finger numbers for the notes of chords the score gives none: notes one hand strikes together (same measure and
/// onset, two or more different keys). This is the one place they are chosen. The music, the drawn hands, the keys,
/// the hints, the fingering tips and the hard-parts drills all read these numbers, worked out over the whole piece, so
/// they say the same whichever bars or hands are practised (docs/FINGERING.md, "One finger number everywhere").
///
/// A number the score writes on one of the chord's notes (another voice's line) stays, and the others are chosen
/// around it (`FingeringRules.fingers`). A note no hand can reach together with the rest gets no number: a question for
/// a teacher, not a guess.
public enum ChordFingers {
    /// Note id → suggested finger, for the notes of chords without a finger of their own. A key doubled in two voices
    /// gets the same finger on both notes.
    public static func suggested(for score: Score, size: HandSize = .average) -> [String: Int] {
        var byHand: [Hand: [ScorePosition: [Struck]]] = [:]
        for n in score.notes where n.isAttack {
            let at = ScorePosition(measureIndex: n.measureIndex, onset: n.onset)
            byHand[n.hand, default: [:]][at, default: []].append(Struck(id: n.id, midi: n.midi, finger: n.finger))
        }
        var out: [String: Int] = [:]
        for (hand, moments) in byHand {
            add(Array(moments.values), hand: hand, size: size, to: &out)
        }
        return out
    }

    /// The same for the notes of a passage, taken as the whole piece: for a guide built without its score.
    static func suggested(for attacks: [ExpectedAttack], size: HandSize) -> [String: Int] {
        var out: [String: Int] = [:]
        for hand in [Hand.right, .left] {
            let groups = ExpectedAttack.groupedByTime(attacks.filter { $0.hand == hand })
            add(groups.map { $0.value.map { Struck(id: $0.noteId, midi: $0.midi, finger: $0.finger) } }, hand: hand, size: size, to: &out)
        }
        return out
    }

    /// The score with those fingers filled in.
    public static func filled(_ score: Score, size: HandSize = .average) -> Score {
        let add = suggested(for: score, size: size)
        guard !add.isEmpty else { return score }
        var s = score
        s.notes = s.notes.map { n in var n = n; if n.finger == nil, let f = add[n.id] { n.finger = f }; return n }
        return s
    }

    private struct Struck { var id: String; var midi: Int; var finger: Int? }

    /// One hand's moments: each chord takes its best fingering around the fingers written on it, whatever is played
    /// before and after, so the same chord is fingered the same way each time it comes.
    private static func add(_ moments: [[Struck]], hand: Hand, size: HandSize, to out: inout [String: Int]) {
        var known: [[Int]: [Int: Int]] = [:]   // the same chord comes back often
        for notes in moments {
            let keys = Array(Set(notes.map(\.midi))).sorted()
            var given: [Int: Int] = [:]
            for n in notes { if let f = n.finger { given[n.midi] = f } }
            let fingers: [Int: Int]
            if given.count == keys.count {
                fingers = given
            } else {
                guard keys.count >= 2 else { continue }
                let cacheKey = keys + keys.map { given[$0] ?? 0 }
                fingers = known[cacheKey] ?? FingeringRules.fingers(keys, hand: hand, size: size, given: given)
                known[cacheKey] = fingers
            }
            for n in notes where n.finger == nil { out[n.id] = fingers[n.midi] }
        }
    }
}
