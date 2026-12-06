import MusicModel
import PracticeEngine

/// One fingering tip per measure for the hint box: where the hand moves, where the thumb passes under or a finger
/// crosses over it, and the fingers for a chord. Worked out once per song from the score's suggested fingers and
/// `FingeringRules`; automated, like the finger numbers themselves (docs/FINGERING.md).
public enum FingeringTips {
    /// Tips by measure index. A measure with nothing to say about fingering has no entry. Chord fingers follow the
    /// hand size setting.
    public static func make(score: Score, handSize: HandSize = .average) -> [Int: String] {
        let attacks = score.timeline(passage: score.wholePassage).attacks
        guard !attacks.isEmpty else { return [:] }
        var names: [String: String] = [:]
        for n in score.notes { names[n.id] = n.pitch.name }
        func name(_ a: ExpectedAttack) -> String { names[a.noteId] ?? MIDINote.name(a.midi) }
        let shifts = HandGuide.shiftIds(attacks)

        // Candidates per measure: (priority, hand order, text). Lower priority wins.
        var found: [Int: [(Int, Int, String)]] = [:]
        for (order, hand) in [Hand.right, .left].enumerated() {
            let who = hand == .right ? "Right hand" : "Left hand"
            let mine = attacks.filter { $0.hand == hand }
            var previous: ExpectedAttack?
            var shownChords = Set<String>()
            for (_, group) in Dictionary(grouping: mine, by: \.timeUs).sorted(by: { $0.key < $1.key }) {
                let midis = Array(Set(group.map(\.midi))).sorted()
                let measure = group[0].measureIndex
                if midis.count == 1, let a = group.first, let f = a.finger {
                    if shifts.contains(a.id) {
                        found[measure, default: []].append((0, order, "\(who) moves: finger \(f) to \(name(a)). Get there early, on the note before."))
                    } else if let p = previous, let e = p.finger, let text = crossing(from: e, p.midi, to: f, a, name: name(a), hand: hand) {
                        found[measure, default: []].append((1, order, "\(who): \(text)"))
                    }
                    previous = a
                } else if midis.count >= 2 {
                    previous = nil
                    guard group.allSatisfy({ $0.finger == nil }),
                          let fingers = HandShape.suggestedChordFingers(midis, hand: hand, size: handSize) else { continue }
                    let notes = midis.map { m in group.first { $0.midi == m }.map(name) ?? MIDINote.name(m) }
                    var text = "\(who) chord \(notes.joined(separator: " ")): fingers \(fingers.map(String.init).joined(separator: " "))"
                    if let shape = triadShape(midis) { text += " (\(shape))" }
                    text += "."
                    // Each chord's fingers once per song: the first time it comes.
                    if shownChords.insert(text).inserted { found[measure, default: []].append((2, order, text)) }
                }
            }
        }
        var out: [Int: String] = [:]
        for (measure, items) in found {
            out[measure] = items.min { ($0.0, $0.1) < ($1.0, $1.1) }?.2
        }
        return out
    }

    /// "the thumb passes under to F." or "finger 3 crosses over the thumb to B." Nil when the two notes do not cross.
    static func crossing(from e: Int, _ p: Int, to f: Int, _ a: ExpectedAttack, name: String, hand: Hand) -> String? {
        guard e != f, e == 1 || f == 1, p != a.midi,
              let iv = FingeringRules.span(finger: e, midi: p, finger: f, midi: a.midi, hand: hand), iv < 0 else { return nil }
        if f == 1 { return "the thumb passes under to \(name) after finger \(e)." }
        return "finger \(f) crosses over the thumb to \(name)."
    }

    /// The position of a close three-note major or minor chord, from the gaps between its notes.
    static func triadShape(_ midis: [Int]) -> String? {
        guard midis.count == 3 else { return nil }
        let low = midis[1] - midis[0], high = midis[2] - midis[1]
        let third: Set<Int> = [3, 4]
        if third.contains(low) && third.contains(high) && low + high == 7 { return "root position" }
        if third.contains(low) && high == 5 { return "first inversion" }
        if low == 5 && third.contains(high) { return "second inversion" }
        return nil
    }
}
