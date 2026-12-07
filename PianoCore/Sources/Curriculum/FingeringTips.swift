import MusicModel
import PracticeEngine

/// One fingering tip per measure for the hint box: where the hand moves, where the thumb passes under or a finger
/// crosses over it, and the fingers for a chord. Worked out once per song from the score's suggested fingers and
/// `FingeringRules`; automated, like the finger numbers themselves (docs/FINGERING.md).
/// One fingering tip: its text, the hand it is about, and for a hand move the note the hand moves to, so the
/// practice screen can drop a move that is not a move in the passage being practised (its first note, for one).
public struct FingeringTip: Equatable, Sendable {
    public var text: String
    public var hand: Hand
    public var moveNoteId: String?

    public init(text: String, hand: Hand, moveNoteId: String? = nil) {
        self.text = text; self.hand = hand; self.moveNoteId = moveNoteId
    }
}

public enum FingeringTips {
    /// Tips by measure index. A measure with nothing to say about fingering has no entry. Chord fingers follow the
    /// hand size setting.
    public static func make(score: Score, handSize: HandSize = .average) -> [Int: String] {
        all(score: score, handSize: handSize).compactMapValues { $0.first?.text }
    }

    /// Every tip for each measure, best first. The practice screen takes the first one that suits the passage and hand.
    public static func all(score: Score, handSize: HandSize = .average) -> [Int: [FingeringTip]] {
        let attacks = score.timeline(passage: score.wholePassage).attacks
        guard !attacks.isEmpty else { return [:] }
        var names: [String: String] = [:]
        for n in score.notes { names[n.id] = n.pitch.name }
        func name(_ a: ExpectedAttack) -> String { names[a.noteId] ?? MIDINote.name(a.midi) }
        let shifts = HandGuide.shiftIds(attacks)

        // Candidates per measure: (priority, hand order, text). Lower priority wins.
        var found: [Int: [(Int, Int, FingeringTip)]] = [:]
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
                        found[measure, default: []].append((0, order, FingeringTip(
                            text: moveText(hand: hand, finger: f, name: name(a)) + " Get there on the note before.",
                            hand: hand, moveNoteId: a.noteId)))
                    } else if let p = previous, let e = p.finger, let text = crossing(from: e, p.midi, to: f, a, name: name(a), hand: hand) {
                        found[measure, default: []].append((1, order, FingeringTip(text: "\(who): \(text)", hand: hand)))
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
                    if shownChords.insert(text).inserted { found[measure, default: []].append((2, order, FingeringTip(text: text, hand: hand))) }
                }
            }
        }
        var out: [Int: [FingeringTip]] = [:]
        for (measure, items) in found {
            // Ties keep the order the tips were found in, as the single-tip version did.
            out[measure] = items.enumerated().sorted { ($0.element.0, $0.element.1, $0.offset) < ($1.element.0, $1.element.1, $1.offset) }
                .map(\.element.2)
        }
        return out
    }

    /// The one sentence for a hand move, used by the hint strip and the cue line alike:
    /// "Left hand: move so finger 5 is on G."
    public static func moveText(hand: Hand, finger: Int, name: String) -> String {
        "\(hand == .right ? "Right" : "Left") hand: move so finger \(finger) is on \(name)."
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
