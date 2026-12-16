import MusicModel
import PracticeEngine

/// One fingering tip per measure for the hint box: where the hand moves, where the thumb passes under or a finger
/// crosses over it, and the fingers for a chord. Worked out once per song from the score's suggested fingers and
/// `FingeringRules`; automated, like the finger numbers themselves (docs/FINGERING.md).
/// One fingering tip: its text, the hand it is about, and for a change of hand place the note it starts on, so the
/// practice screen can drop a change that is not one in the passage being practised (its first note, for one).
public struct FingeringTip: Equatable, Sendable {
    public var text: String
    public var hand: Hand
    public var moveNoteId: String?
    /// The same tip as a picture (finger numbers, an arrow), for the hint strip.
    public var picture: FingeringPicture?

    public init(text: String, hand: Hand, moveNoteId: String? = nil, picture: FingeringPicture? = nil) {
        self.text = text; self.hand = hand; self.moveNoteId = moveNoteId; self.picture = picture
    }
}

/// A fingering tip drawn rather than written: the practice screen shows finger numbers in discs in the hand's colour,
/// so it can be read at a glance from the bench. The sentence stays for VoiceOver.
public enum FingeringPicture: Equatable, Sendable {
    /// A hand's place or how it gets there (`HandCueLine`): "thumb (1) on G, 5 on C", a move with its arrow and
    /// distance, the thumb passing under, a finger crossing over.
    case hand(HandCueLine)
    /// A chord's notes, low to high, and the finger on each.
    case chord(notes: [String], fingers: [Int])
}

public enum FingeringTips {
    /// Tips by measure index. A measure with nothing to say about fingering has no entry. Chord fingers follow the
    /// hand size setting.
    public static func make(score: Score, handSize: HandSize = .average, level: Int? = nil) -> [Int: String] {
        all(score: score, handSize: handSize, level: level).compactMapValues { $0.first?.text }
    }

    /// Every tip for each measure, best first. The practice screen takes the first one that suits the passage and hand.
    /// `level`: the piece's level, for which hand changes are said as moves (`HandPlaces.Rules`).
    public static func all(score: Score, handSize: HandSize = .average, level: Int? = nil) -> [Int: [FingeringTip]] {
        let attacks = score.timeline(passage: score.wholePassage).attacks
        guard !attacks.isEmpty else { return [:] }
        var names: [String: String] = [:]
        for n in score.notes { names[n.id] = n.pitch.name }
        func name(_ a: ExpectedAttack) -> String { names[a.noteId] ?? MIDINote.name(a.midi) }
        // Every place change of each hand, worded as the practice screen's hand cue says it.
        var found: [Int: [(Int, Int, FingeringTip)]] = [:]
        let measureOf = Dictionary(attacks.map { ($0.id, $0.measureIndex) }, uniquingKeysWith: { a, _ in a })
        for place in HandPlaces(attacks: attacks, handSize: handSize, names: names, level: level, preferFlats: score.prefersFlats).all {
            guard place.change != .start, place.announced, let measure = measureOf[place.attackId] else { continue }
            let line = HandCueLine(place: place, kind: .now)
            found[measure, default: []].append((place.isCrossing ? 1 : 0, place.hand == .right ? 0 : 1, FingeringTip(
                text: line.text + ".", hand: place.hand, moveNoteId: place.noteId, picture: .hand(line))))
        }
        for (order, hand) in [Hand.right, .left].enumerated() {
            let who = hand == .right ? "Right hand" : "Left hand"
            let mine = attacks.filter { $0.hand == hand }
            var shownChords = Set<String>()
            // The same chord comes back often (a rag's left hand): its fingers are worked out once.
            var chordFingers: [[Int]: [Int]?] = [:]
            for (_, group) in ExpectedAttack.groupedByTime(mine) {
                // A single note has no chord fingers to give.
                guard group.count >= 2 else { continue }
                let midis = Array(Set(group.map(\.midi))).sorted()
                let measure = group[0].measureIndex
                if midis.count >= 2 {
                    guard group.allSatisfy({ $0.finger == nil }),
                          let fingers = chordFingers[midis] ?? {
                              let found = HandShape.suggestedChordFingers(midis, hand: hand, size: handSize)
                              chordFingers[midis] = .some(found)
                              return found
                          }() else { continue }
                    let notes = midis.map { m in group.first { $0.midi == m }.map(name) ?? MIDINote.name(m) }
                    var text = "\(who) chord \(notes.joined(separator: " ")): fingers \(fingers.map(String.init).joined(separator: " "))"
                    if let shape = triadShape(midis) { text += " (\(shape))" }
                    text += "."
                    // Each chord's fingers once per song: the first time it comes.
                    if shownChords.insert(text).inserted {
                        found[measure, default: []].append((2, order, FingeringTip(text: text, hand: hand, picture: .chord(notes: notes, fingers: fingers))))
                    }
                }
            }
        }
        var out: [Int: [FingeringTip]] = [:]
        for (measure, items) in found {
            // Ties keep the order the tips were found in, as the single-tip version did.
            // Sorted by position in `items`, with explicit comparisons (tuple comparisons are slow in a debug build).
            let order = items.indices.sorted { x, y in
                if items[x].0 != items[y].0 { return items[x].0 < items[y].0 }
                if items[x].1 != items[y].1 { return items[x].1 < items[y].1 }
                return x < y
            }
            var tips: [FingeringTip] = []
            tips.reserveCapacity(items.count)
            for i in order { tips.append(items[i].2) }
            out[measure] = tips
        }
        return out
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
