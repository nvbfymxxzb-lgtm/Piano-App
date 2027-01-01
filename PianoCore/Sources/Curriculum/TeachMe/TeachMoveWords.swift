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
        case .onePlace(nil): return "Your hand stays in one place."
        case .onePlace(let thumb?):
            let first = "Your hand stays in one place, with the thumb on \(thumb.name)."
            guard let d = r.stops[0].dips.first, Set(r.stops[0].dips.map(\.key.midi)).count == 1 else { return r.stops[0].dips.isEmpty ? first : nil }
            return "\(first) Only for \(d.key.name) in \(bars(Array(Set(r.stops[0].dips.map(\.bar))))), \(TeachWords.finger(d.key.finger!)) crosses over it."
        case .home(let at, let away, let out, let back, let isEasy):
            let keys = at.whites(to: away).map(abs)
            let first = "Home is the thumb on \(at.name)."
            return "\(first) In \(bars(out.map { r.stops[$0].bar })) it goes \(TeachWords.far(keys, away.midi > at.midi)), to \(away.name), and in \(bars(back.map { r.stops[$0].bar })) it is home again\(isEasy ? ": each time the next keys are under your fingers" : "")."
        case .rocks(let a, let b):
            return "Your \(TeachWords.finger(a.finger!)) goes back and forth between \(a.name) and \(b.name)."
        case .leads(let path, let steps, let unit, let rounds, let isPart, let isLow):
            if steps.count >= 3, Set(path.map(\.midi)).count == 2 {
                let one = isLow ? "the low note" : "your \(TeachWords.finger(path[0].finger!))"
                return "\(isPart && rounds == 1 ? "From the \(path[0].name) on, \(one)" : TeachWords.capital(one)) goes back and forth between \(path[0].name) and \(path[1].name)\(rounds > 1 ? ", \(TeachWords.times(rounds))" : "")."
            }
            let isList = rounds == 1 && !steps.allSatisfy { abs($0) == 1 }
            let one = isLow ? isList ? "the low notes are" : "the low note" : "your \(TeachWords.finger(path[0].finger!))\(isList ? " lands on" : "")"
            let who = isPart && rounds == 1 ? "From the \(path[0].name) on, \(one)" : TeachWords.capital(one), names = path.map(\.name).joined(separator: ", ")
            if steps.allSatisfy({ abs($0) == 1 }) { return "\(who) moves only one key at a time: \(names)." }
            if rounds > 1 {
                if unit == 1 { return "\(who) goes \(TeachWords.far(abs(steps[0]), steps[0] > 0)) each time: \(names)." }
                return "\(who) goes \(TeachWords.far(abs(steps[0]), steps[0] > 0)), then \(TeachWords.number(abs(steps[1]))) \(TeachWords.side(steps[1] > 0)), \(TeachWords.times(rounds)): \(names)."
            }
            let home = path.first!.midi == path.last!.midi && !isPart
            var said = steps.enumerated().map { i, s in
                i == 0 ? TeachWords.far(abs(s), s > 0) : (s > 0) == (steps[i - 1] > 0) ? "\(TeachWords.number(abs(s))) more" : "\(TeachWords.number(abs(s))) \(TeachWords.side(s > 0))"
            }
            let last = said.removeLast()
            // The keys first: they are easier to keep than how far each move goes.
            let first = "\(who) \(names): \(said.joined(separator: ", ")), then \(last)\(home ? ", and it is home again" : "")."
            guard let t = r.takesOver else { return first }
            return "\(first) In \(bars([t.bar])) your \(TeachWords.finger(t.key.finger!)) takes the \(t.key.name) your \(TeachWords.finger(t.before)) just had."
        case .jumps(let thumb):
            let far = "In every bar the hand jumps from the low note to the chord: look early, go early."
            return thumb.map { "\(far) Aim your thumb at \($0.name), every time." } ?? far
        case .stride(let tops, let b, let isThumb):
            let top = isThumb ? "your thumb plays \(tops.count == 1 ? "\(tops[0].name) in every chord" : "only two keys, \(tops[0].name) and \(tops[1].name)")"
                : "the top of each chord is \(tops.count == 1 ? "\(tops[0].name)" : "\(tops[0].name) or \(tops[1].name)")"
            return "In \(bars(b)) \(top). It is the low notes that travel, so look down there early."
        case .afterRests(let all, let each):
            let who = all[0].key.finger == 1 ? "the thumb" : "your \(TeachWords.finger(all[0].key.finger!))"
            return "\(each ? "After each rest \(who) begins" : "\(TeachWords.capital(TeachWords.times(all.count))) \(who) begins after a rest"): on \(TeachWords.list(all.map { "\($0.key.name) in \(bars([$0.bar]))" })). Use the rest to move."
        case .again(let b, let steps, let isWhite):
            let n = abs(steps), far = isWhite ? TeachWords.far(n, steps > 0) : "\(n == 1 ? "one step" : "\(TeachWords.number(n)) steps") \(TeachWords.side(steps > 0))"
            return b.count == 2 ? "\(TeachWords.capital(bars([b[1]]))) has the fingers of \(bars([b[0]])): only the place changes, \(far)."
                : "\(TeachWords.capital(bars(b))) have the same fingers: only the place changes, \(far) each time."
        case .passes(let all, let finger):
            let list = TeachWords.list(all.map { "to \($0.key.name) in \(bars([$0.bar]))" })
            let runs = all.allSatisfy { d in r.stops.contains { $0.bar == d.bar && $0.why == .runGoesOn } }
            return finger == 1 ? "The thumb passes under \(TeachWords.times(all.count)): \(list).\(runs ? " The run goes on, and the thumb gives you new fingers." : "")"
                : "\(TeachWords.capital(TeachWords.finger(finger))) crosses over the thumb \(TeachWords.times(all.count)): \(list).\(runs ? " The run goes on past the thumb, so a finger steps over." : "")"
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
        let time: String
        switch (s.time, s.why) {
        case (.rest?, _): time = " The rest before it gives you time: lift the hand and set it down."
        case (.long?, _): time = isSmall(s, after: after) ? " The long note before it gives you time." : " The long note before it gives you time: lift the hand and set it down."
        // "Three keys to the left … too far to reach": the little finger's key may be, but nobody reads it so.
        case (nil, .tooFar?): if case .moves(let keys?, _) = s.how, keys < 5 { time = "" } else { time = " That is too far to reach: look early, go early." }
        case (nil, .underFingers?): time = " There the next keys are all under your fingers."
        default: time = ""
        }
        switch s.how {
        case .thumbUnder: return at + "the thumb passes under to \(k.name)." + (s.why == .runGoesOn ? " The run goes on, and the thumb gives you new fingers." : "")
        case .crossOver: return at + "\(who) crosses over the thumb to \(k.name)." + (s.why == .runGoesOn ? " The run goes on past the thumb, so a finger steps over." : "")
        case .moves(let keys, let right): return at + "the hand moves \((keys ?? 0) > 7 ? "more than an octave \(TeachWords.side(right))" : TeachWords.far(keys, right)), and \(who) lands on \(k.name)." + time
        // No move by the lines above the keys, but the thumb has another key.
        case .shifts(let right):
            guard let a = after.thumb, let b = s.thumb, b.bar(in: s) else { return nil }
            return at + "the thumb goes \(TeachWords.far(a.whites(to: b).map(abs), right)), from \(a.name) to \(b.name)." + time
        default: return nil
        }
    }
}

extension TeachWords {
    /// A move of one or two keys: the hand slides there.
    private func isSmall(_ s: TeachStop, after: TeachStop) -> Bool {
        if case .moves(let keys?, _) = s.how { return keys <= 2 }
        if case .shifts = s.how, let a = after.thumb, let b = s.thumb { return a.whites(to: b).map { abs($0) <= 2 } ?? (abs(a.midi - b.midi) <= 4) }
        return abs(s.under - after.under) <= 5
    }

    static let nextKeys = [(" There the next keys are all under your fingers.", ""), (": each time the next keys are under your fingers.", ".")]
    /// That the next keys lie under the fingers is so after most moves. Said once, at the first, it is worth reading.
    static func sayOnce(_ text: String, _ isSaid: inout Bool) -> String {
        var out = text
        for (said, without) in nextKeys where out.hasSuffix(said) {
            if isSaid { out = out.dropLast(said.count) + without }
            isSaid = true
        }
        return out
    }
}

private extension TeachKey {
    /// It goes down first in this place.
    func bar(in s: TeachStop) -> Bool { s.landing.contains { $0.midi == midi } }
}

/// Names of bars for the screens and the command line.
public enum TeachMeWords {
    /// "bars 5–8", "the opening notes".
    public static func names(_ song: SongEntry) -> ([Int]) -> String { let w = TeachWords(score: song.score); return { w.bars($0) } }
}
