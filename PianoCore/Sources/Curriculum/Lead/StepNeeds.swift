import MusicModel
import PracticeEngine

/// Which of a song's steps nobody needs any more (docs/THE-APP-LEADS.md, "Steps nobody needed").
///
/// A step without a tick is *not needed* when a ticked one asks for at least as much: its bars include these bars, with
/// both hands or the same hand, in time if this one is, at this speed or faster. It is also not needed when its phrase is
/// note for note an earlier phrase whose same step is ticked or not needed. "Perform" is never covered.
///
/// Worked out when shown and never saved: a step is ticked by playing it, and by nothing else.
public struct StepNeeds: Sendable {
    private let steps: [LearningStep]
    /// A step of a phrase that comes back → the same step of the phrase it is note for note.
    private var twin: [Int: Int] = [:]

    public init(_ song: SongEntry) {
        steps = song.steps
        guard song.phrases.count > 1 else { return }
        // Steps by bars, hand, mode and speed: the song's own list decides which step is "the same".
        struct Key: Hashable { var first: Int, last: Int, hand: HandSelection, mode: PracticeMode, percent: Int }
        func key(_ s: LearningStep, _ r: ClosedRange<Int>) -> Key { Key(first: r.lowerBound, last: r.upperBound, hand: s.hand, mode: s.mode, percent: s.tempoPercent) }
        var place: [Key: Int] = [:]
        for (i, s) in steps.enumerated() where s.kind == .phrase { place[key(s, s.firstMeasure...s.lastMeasure)] = place[key(s, s.firstMeasure...s.lastMeasure)] ?? i }
        let music = SongMusic(song.score)
        for (i, s) in steps.enumerated() where s.kind == .phrase {
            let r = s.firstMeasure...s.lastMeasure
            for p in song.phrases where p.lowerBound < r.lowerBound && music.same(p, r) {
                if let j = place[key(s, p)], j != i { twin[i] = j; break }
            }
        }
    }

    /// Whether playing `t` asks for at least as much as `s`. A step that waits is covered by either mode.
    static func covers(_ t: LearningStep, _ s: LearningStep) -> Bool {
        guard s.kind != .perform, t.kind != .listen, s.id != t.id else { return false }
        guard t.hand == .both || t.hand == s.hand else { return false }
        if s.mode == .rhythm { guard t.mode == .rhythm, t.tempoPercent >= s.tempoPercent else { return false } }
        // A mixed step plays its phrases one at a time; to stand in for one, a run has to go through all of them.
        let first = s.segments?.map(\.lowerBound).min() ?? s.firstMeasure, last = s.segments?.map(\.upperBound).max() ?? s.lastMeasure
        if let parts = t.segments { return parts.contains { $0.lowerBound <= first && $0.upperBound >= last } }
        return t.firstMeasure <= first && t.lastMeasure >= last
    }

    /// The steps not needed by a learner who has ticked `done`. None of them is in `done`.
    public func notNeeded(_ done: Set<String>) -> Set<String> {
        guard !done.isEmpty else { return [] }
        let ticked = steps.filter { done.contains($0.id) && $0.kind != .listen }
        guard !ticked.isEmpty else { return [] }
        var out: Set<String> = []
        for (i, s) in steps.enumerated() where !done.contains(s.id) {
            // Phrases stand in the song's order, so an earlier one has been decided by now.
            if ticked.contains(where: { StepNeeds.covers($0, s) }) { out.insert(s.id) }
            else if let j = twin[i], done.contains(steps[j].id) || out.contains(steps[j].id) { out.insert(s.id) }
        }
        return out
    }

    /// Ticked or not needed: nothing more to ask of these.
    public func settled(_ done: Set<String>) -> Set<String> { done.union(notNeeded(done)) }
}

/// Which bars of a song are the same music, note for note in both hands.
struct SongMusic: Sendable {
    /// For each bar the first bar with the same music.
    let first: [Int]
    /// The hands that strike something in each bar.
    let hands: [Set<Hand>]
    /// For each bar the first bar where that hand has the same notes.
    let right: [Int], left: [Int]

    init(_ score: Score) {
        struct Sound: Hashable { var onset: Rational, midi: Int, duration: Rational, attack: Bool, hand: Hand }
        struct Bar: Hashable { var length: Rational; var sounds: Set<Sound> }
        let count = score.measures.count
        var sounds: [Set<Sound>] = Array(repeating: [], count: count), hands: [Set<Hand>] = Array(repeating: [], count: count)
        for n in score.notes where !n.isGrace && n.measureIndex >= 0 && n.measureIndex < count {
            sounds[n.measureIndex].insert(Sound(onset: n.onset, midi: n.midi, duration: n.duration, attack: n.isAttack, hand: n.hand))
            if n.isAttack { hands[n.measureIndex].insert(n.hand) }
        }
        func firsts(_ hand: Hand?) -> [Int] {
            var seen: [Bar: Int] = [:]
            return (0..<count).map { i in
                let bar = Bar(length: score.measures[i].length, sounds: hand.map { h in sounds[i].filter { $0.hand == h } } ?? sounds[i])
                if let earlier = seen[bar] { return earlier }
                seen[bar] = i
                return i
            }
        }
        first = firsts(nil); right = firsts(.right); left = firsts(.left)
        self.hands = hands
    }

    func same(_ a: ClosedRange<Int>, _ b: ClosedRange<Int>) -> Bool {
        a.count == b.count && a.upperBound < first.count && b.upperBound < first.count && zip(a, b).allSatisfy { first[$0] == first[$1] }
    }
}
