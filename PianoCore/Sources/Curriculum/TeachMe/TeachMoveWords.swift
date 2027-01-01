import MusicModel
import PracticeEngine

/// Says a hand's way along the keys: what there is to remember, and why this way here. One or two sentences.
/// Hands go to the right and to the left, as in the lines above the keys; only tunes go up and down.
extension TeachWords {
    static func side(_ right: Bool) -> String { right ? "to the right" : "to the left" }
    /// "three keys to the right", "to the right" where no count is clear.
    static func far(_ keys: Int?, _ right: Bool) -> String { (keys.map { "\($0 == 1 ? "one key" : "\(number($0)) keys") " } ?? "") + side(right) }

    func line(_ r: TeachRoute) -> String? {
        switch r.pattern {
        case .still: return "Your hand never has to move here: the keys are under your fingers already."
        case .onePlace(let thumb):
            let first = "Your hand stays in one place, with the thumb on \(thumb.name)."
            guard let d = r.stops[0].dips.first, Set(r.stops[0].dips.map(\.key.midi)).count == 1 else { return r.stops[0].dips.isEmpty ? first : nil }
            return "\(first) Only for \(d.key.name) in \(bars(Array(Set(r.stops[0].dips.map(\.bar))))), \(TeachWords.finger(d.key.finger!)) crosses over it."
        case .home(let at, let away, let out, let back):
            let keys = at.whites(to: away).map(abs)
            let first = "Home is the thumb on \(at.name)."
            return "\(first) In \(bars(out.map { r.stops[$0].bar })) it goes \(TeachWords.far(keys, away.midi > at.midi)), to \(away.name), and in \(bars(back.map { r.stops[$0].bar })) it is home again."
        case .leads(let path, let steps, let unit, let rounds, let isPart):
            let who = (isPart && rounds == 1 ? "From the \(path[0].name) on, your " : "Your ") + TeachWords.finger(path[0].finger!), names = path.map(\.name).joined(separator: ", ")
            if steps.allSatisfy({ abs($0) == 1 }) { return "\(who) moves only one key at a time: \(names)." }
            if rounds > 1 {
                if unit == 1 { return "\(who) goes \(TeachWords.far(abs(steps[0]), steps[0] > 0)) each time: \(names)." }
                return "\(who) goes \(TeachWords.far(abs(steps[0]), steps[0] > 0)), then \(TeachWords.number(abs(steps[1]))) \(TeachWords.side(steps[1] > 0)), \(TeachWords.times(rounds)): \(names)."
            }
            let home = path.first!.midi == path.last!.midi && !isPart
            var said = steps.enumerated().map { i, s in
                i == 0 ? TeachWords.far(abs(s), s > 0) : s == steps[i - 1] ? "\(TeachWords.number(abs(s))) more" : "\(TeachWords.number(abs(s))) \(TeachWords.side(s > 0))"
            }
            let last = said.removeLast()
            let first = "\(who) goes \(said.joined(separator: ", ")), then \(last)\(home ? ", and is home again" : ""): \(names)."
            guard let t = r.takesOver else { return first }
            return "\(first) In \(bars([t.bar])) your \(TeachWords.finger(t.key.finger!)) takes the \(t.key.name) your \(TeachWords.finger(t.before)) just had."
        case .jumps(let thumb):
            let far = "In every bar the hand jumps from the low note to the chord: look early, go early."
            return thumb.map { "\(far) Aim your thumb at \($0.name), every time." } ?? far
        case .stride(let tops, let b):
            return "The chords in \(bars(b)) hardly move: \(tops.count == 1 ? "\(tops[0].name) is always" : "\(tops[0].name) or \(tops[1].name) is") at the top. Only the low notes travel, so look down there early."
        case .afterRests(let all):
            return "After each rest \(all[0].key.finger == 1 ? "the thumb" : "your \(TeachWords.finger(all[0].key.finger!))") begins: on \(TeachWords.list(all.map { "\($0.key.name) in \(bars([$0.bar]))" })). Use the rest to move."
        case .passes(let all, let finger):
            let list = TeachWords.list(all.map { "to \($0.key.name) in \(bars([$0.bar]))" })
            return finger == 1 ? "The thumb passes under \(TeachWords.times(all.count)): \(list). The run goes on, and the thumb gives you new fingers."
                : "\(TeachWords.capital(TeachWords.finger(finger))) crosses over the thumb \(TeachWords.times(all.count)): \(list). The run goes on past the thumb, so a finger steps over."
        case .thumbBegins(let all): return "The thumb begins each new place: \(TeachWords.list(all.map { "\($0.key.name) in \(bars([$0.bar]))" }))."
        case .once(let i): return move(r.stops[i], after: r.stops[i - 1], r).map { "Only one move: \($0)" }
        case .main(let i): return move(r.stops[i], after: r.stops[i - 1], r).map(TeachWords.capital)
        case .none: return nil
        }
    }

    /// "in bar 2 finger 3 crosses over the thumb to C♯. The run goes on past the thumb, so a finger steps over."
    private func move(_ s: TeachStop, after: TeachStop, _ r: TeachRoute) -> String? {
        // Of a chord, the finger at the outside of the hand.
        guard let k = s.landing.count == 1 ? s.landing[0] : s.landing.first(where: { $0.finger == 5 }) ?? s.landing.first(where: { $0.finger == 1 }), let f = k.finger else { return nil }
        let at = "in \(bars([s.bar])) "
        let who = f == 1 ? "the thumb" : f == 5 ? "the little finger" : "finger \(f)"
        let time = s.time == .rest ? " There is a rest before it, so there is time: lift the hand and set it down."
            : s.time == .long ? " The note before it is longer, so there is time: lift the hand and set it down." : ""
        switch s.how {
        case .thumbUnder: return at + "the thumb passes under to \(k.name). The run goes on, and the thumb gives you new fingers."
        case .crossOver: return at + "\(who) crosses over the thumb to \(k.name). The run goes on past the thumb, so a finger steps over."
        case .moves(let keys, let right): return at + "the hand moves \(TeachWords.far(keys, right)), and \(who) lands on \(k.name)." + time
        // No move by the lines above the keys, but the thumb has another key.
        case .shifts(let right):
            guard let a = after.thumb, let b = s.thumb, b.bar(in: s) else { return nil }
            return at + "the thumb goes \(TeachWords.far(a.whites(to: b).map(abs), right)), from \(a.name) to \(b.name)." + time
        default: return nil
        }
    }
}

private extension TeachKey {
    /// It goes down first in this place.
    func bar(in s: TeachStop) -> Bool { s.landing.contains { $0.midi == midi } }
}
