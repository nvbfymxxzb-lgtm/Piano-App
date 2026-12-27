import MusicModel
import PracticeEngine

/// Two bars of the learner's song where a touch fits. Which bars fit is a rule about the notes, a draft like the lessons.
public struct TouchBars: Hashable, Sendable {
    /// First and last bar, as places in the score.
    public var bars: ClosedRange<Int>
    /// The hand to play. Both for the tune on top, hands together and the pedal in a two-hand passage.
    public var hand: HandSelection
    /// The hand with the tune, for the words of the tune on top.
    public var tuneHand: Hand?

    /// The first two bars that fit, or nil when the song has none.
    public static func find(_ kind: TouchLesson.Kind, in song: SongEntry) -> TouchBars? {
        let score = song.score, count = score.measures.count
        guard count >= 2 else { return nil }
        // Neighbours on the page that are also played one after the other.
        let order = score.playbackOrder().map(\.measureIndex)
        var follows = Set<Int>()
        for (a, b) in zip(order, order.dropFirst()) where b == a + 1 { follows.insert(a) }
        var byBar = Array(repeating: [ScoreNote](), count: count)
        for n in score.notes where !n.isGrace && byBar.indices.contains(n.measureIndex) { byBar[n.measureIndex].append(n) }
        for first in 0..<(count - 1) where follows.contains(first) && !score.measures[first].isPickup {
            let two = [byBar[first], byBar[first + 1]]
            if let found = fit(kind, song, first, two) { return found }
        }
        return nil
    }

    private struct Moment { var bar: Int, onset: Rational, at: Rational, notes: [ScoreNote] }

    /// What one hand strikes, moment by moment.
    private static func moments(_ hand: Hand, _ two: [[ScoreNote]], _ length: Rational) -> [Moment] {
        var out: [Moment] = []
        for (bar, notes) in two.enumerated() {
            for (onset, here) in Dictionary(grouping: notes.filter { $0.hand == hand && $0.isAttack }, by: \.onset).sorted(by: { $0.key < $1.key }) {
                out.append(Moment(bar: bar, onset: onset, at: bar == 0 ? onset : length + onset, notes: here))
            }
        }
        return out
    }

    private static func fit(_ kind: TouchLesson.Kind, _ song: SongEntry, _ first: Int, _ two: [[ScoreNote]]) -> TouchBars? {
        let length = song.score.measures[first].length, range = first...(first + 1)
        let line = { (h: Hand) in moments(h, two, length) }
        func inBoth(_ m: [Moment]) -> Bool { Set(m.map(\.bar)).count == 2 }
        func single(_ m: Moment) -> ScoreNote? { m.notes.count == 1 ? m.notes[0] : nil }
        func hand(_ test: (Hand) -> Bool) -> TouchBars? {
            // The tune's hand first, else the right.
            let order: [Hand] = song.intent.melody == .left ? [.left, .right] : [.right, .left]
            return order.first(where: test).map { TouchBars(bars: range, hand: $0 == .right ? .right : .left) }
        }
        /// Two notes in a row with no rest between them, in one line.
        func meet(_ a: Moment, _ b: Moment) -> Bool {
            guard let x = single(a), single(b) != nil, x.tie == nil else { return false }
            return a.at + x.duration >= b.at
        }
        switch kind {
        case .even:
            // Six single notes or more in a row, all the same length: a run, where unevenness is heard.
            return hand { h in
                let m = line(h)
                guard m.count >= 6, inBoth(m), let d = m[0].notes.first?.duration, d <= Rational(1, 4) else { return false }
                return m.allSatisfy { single($0)?.duration == d && $0.notes[0].tie == nil } && zip(m, m.dropFirst()).allSatisfy { meet($0, $1) }
            }
        case .joined:
            // Four joins or more: slurred, or moving by step where the piece does not ask for something else.
            return hand { h in
                let m = line(h)
                guard inBoth(m), !m.contains(where: { $0.notes.contains { $0.staccato == true } }) else { return false }
                let joins = zip(m, m.dropFirst()).filter { a, b in
                    guard meet(a, b), a.notes[0].slur != .end, a.notes[0].phraseEnd != true, a.notes[0].midi != b.notes[0].midi else { return false }
                    if a.notes[0].slur != nil { return true }
                    return song.intent.touch != .mixed && abs(a.notes[0].midi - b.notes[0].midi) <= 2
                }
                return joins.count >= 4
            }
        case .short:
            return hand { h in line(h).filter { $0.notes.contains { $0.staccato == true } }.count >= 4 }
        case .louder:
            // The score's own swells are not kept, so this is a tune that climbs five notes or more without turning back.
            return hand { h in
                guard song.intent.melody == nil || song.intent.melody == MusicalIntent.Melody.none || (song.intent.melody == .right) == (h == .right) else { return false }
                let m = line(h)
                var run = 1
                for (a, b) in zip(m, m.dropFirst()) {
                    run = meet(a, b) && b.notes[0].midi > a.notes[0].midi ? run + 1 : 1
                    if run >= 5 { return true }
                }
                return false
            }
        case .tune:
            guard song.intent.melody == .right || song.intent.melody == .left else { return nil }
            let tune: Hand = song.intent.melody == .right ? .right : .left
            let top = line(tune), under = line(tune == .right ? .left : .right)
            guard top.count >= 4, under.count >= 2, inBoth(top), inBoth(under) else { return nil }
            return TouchBars(bars: range, hand: .both, tuneHand: tune)
        case .together:
            let l = Set(line(.left).map(\.at)), both = line(.right).filter { l.contains($0.at) }
            return both.count >= 4 && inBoth(both) ? TouchBars(bars: range, hand: .both) : nil
        case .pedal:
            let changes = zip(song.chordChanges, song.pedalTasks).filter { range.contains($0.0.measureIndex) }
            guard changes.count >= 2, changes.allSatisfy({ $0.1 == .clearAndRepedal }) else { return nil }
            let hands = Set(two.joined().filter(\.isAttack).map(\.hand))
            return TouchBars(bars: range, hand: hands.count > 1 ? .both : hands.contains(.left) ? .left : .right)
        }
    }
}
