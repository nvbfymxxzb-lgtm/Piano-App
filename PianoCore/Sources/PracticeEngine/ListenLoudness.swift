import MusicModel

/// How loud the Listen button plays a note. A lesson's exercise may write its own loudness; every other note keeps the
/// loudness of its hand.
public enum ListenLoudness {
    public static func velocity(_ a: ExpectedAttack, written: [String: Int] = [:]) -> Int { written[a.noteId] ?? (a.hand == .right ? 78 : 62) }

    /// One number for each moment a hand plays in the passage, in order, by the id of the note. Empty when the count does not fit.
    public static func written(_ loudness: [String: [Int]]?, score: Score, first: Int, last: Int) -> [String: Int] {
        guard let loudness else { return [:] }
        var out: [String: Int] = [:]
        for hand in [Hand.right, .left] {
            guard let numbers = loudness[hand.rawValue] else { continue }
            let moments = Dictionary(grouping: score.timeline(passage: score.passage(measures: first, last), tempoPercent: 100).attacks.filter { $0.hand == hand }, by: \.timeUs).sorted { $0.key < $1.key }
            guard moments.count == numbers.count else { return [:] }
            for (m, v) in zip(moments, numbers) { for a in m.value { out[a.noteId] = v } }
        }
        return out
    }
}
