import Foundation
import MusicModel

// Reads back what a card says about the way a hand gets along (`TeachMoveWords`), from its words alone, and holds it against
// the notes and their finger numbers. It knows nothing of `TeachMovesFinder`, of the drawn hand or of the lines above the
// keys: where a hand is, it works out from which finger strikes which key. A sentence it cannot read is a fault.

extension TeachCheck {
    /// One moment of a hand with its place in the whole song, in whole notes, and the silence before it.
    struct Touch { var bar: Int; var at: Rational; var notes: [ScoreNote]; var silence: Rational; var wait: Rational
        var single: ScoreNote? { notes.count == 1 ? notes[0] : nil }
    }

    func touches(_ h: Hand, _ r: ClosedRange<Int>) -> [Touch] {
        var starts: [Rational] = [.zero]
        for m in score.measures { starts.append(starts.last! + m.length) }
        // Ties and held notes too: the hand is not free while they sound.
        let sounds = score.notes.filter { $0.hand == h && !$0.isGrace }.map { (from: starts[$0.measureIndex] + $0.onset, to: starts[$0.measureIndex] + $0.onset + $0.duration) }
        return struck[h]![r].flatMap { $0 }.enumerated().map { i, s in
            let at = starts[s.bar] + s.onset, before = sounds.filter { $0.from < at }
            let end = before.map(\.to).max() ?? at, last = struck[h]!.prefix(s.bar + 1).flatMap { $0 }.last { starts[$0.bar] + $0.onset < at }.map { starts[$0.bar] + $0.onset }
            return Touch(bar: s.bar, at: at, notes: s.notes, silence: end < at ? at - end : .zero, wait: last.map { at - $0 } ?? .zero)
        }
    }

    /// Farther from the thumb is more, whichever hand it is.
    private static func out(_ n: ScoreNote, _ h: Hand) -> Int { (h == .right ? 1 : -1) * n.midi }

    /// The hand can have stayed where it is: a finger nearer the thumb has the key nearer the thumb, and none has gone more
    /// than two keys along.
    static func steady(_ t: [Touch], _ h: Hand) -> Bool {
        var far: [Int: (low: Int, high: Int, places: Set<Int>)] = [:]
        for n in t.flatMap(\.notes) {
            guard let f = n.finger else { return false }
            let k = out(n, h), was = far[f] ?? (k, k, [])
            far[f] = (min(was.low, k), max(was.high, k), was.places.union([place(n)]))
        }
        let fingers = far.keys.sorted()
        return zip(fingers, fingers.dropFirst()).allSatisfy { far[$0]!.high < far[$1]!.low } && far.values.allSatisfy { $0.places.max()! - $0.places.min()! <= 2 }
    }
    /// Every finger has one key, every key one finger.
    static func oneEach(_ t: [Touch]) -> Bool {
        let n = t.flatMap(\.notes)
        guard n.allSatisfy({ $0.finger != nil }) else { return false }
        return Set(n.map { "\($0.finger!) \($0.midi)" }).count == Set(n.map(\.finger)).count && Set(n.map(\.midi)).count == Set(n.map(\.finger)).count
    }

    /// Going from the touches before `i` to those from `i` on, some finger goes this way, by so many white keys if said.
    private func goes(_ t: [Touch], _ i: Int, _ h: Hand, keys: Int?, more: Bool = false, right: Bool) -> Bool {
        guard i > 0 else { return false }
        for f in 1...5 {
            guard let a = t[max(0, i - 12)..<i].last(where: { $0.notes.contains { $0.finger == f } })?.notes.first(where: { $0.finger == f }),
                  let b = t[i..<min(t.count, i + 12)].first(where: { $0.notes.contains { $0.finger == f } })?.notes.first(where: { $0.finger == f }) else { continue }
            let by = (TeachCheck.place(b) - TeachCheck.place(a)) * (right ? 1 : -1)
            if more { if by > 7 { return true } } else if let keys { if by == keys, TeachCheck.isWhite(a.midi), TeachCheck.isWhite(b.midi) { return true } } else if (b.midi > a.midi) == right, a.midi != b.midi { return true }
        }
        // By the order of the fingers: each has its key beside the next one's.
        let sign = h == .right ? 1 : -1
        func thumb(_ x: Touch) -> Int? { x.notes.compactMap { n in n.finger.map { TeachCheck.place(n) - sign * ($0 - 1) } }.first }
        guard let a = thumb(t[i - 1]), let b = thumb(t[i]) else { return false }
        let by = (b - a) * (right ? 1 : -1)
        return more ? by > 7 : keys.map { by == $0 } ?? (by > 0)
    }

    private static func fingerNumber(_ w: String) -> Int { finger(w.lowercased().replacingOccurrences(of: "the ", with: "").replacingOccurrences(of: "your ", with: "")) }
    static let sixteenth = Rational(1, 16)

    /// The pass at `i`: the thumb (1) goes under to this key, or this finger over the thumb.
    private func passes(_ t: [Touch], _ i: Int, _ h: Hand, _ finger: Int) -> Bool {
        guard i > 0, let b = t[i].single, b.finger == finger, let a = t[i - 1].notes.count == 1 ? t[i - 1].notes[0] : nil, let was = a.finger else { return false }
        let by = TeachCheck.out(b, h) - TeachCheck.out(a, h)
        return finger == 1 ? was > 1 && by > 0 : was == 1 && by < 0
    }
    /// Three notes or more the same way by steps or thirds, without a rest, and this is not the first of them.
    private func runs(_ t: [Touch], _ i: Int) -> Bool {
        func way(_ j: Int) -> Int {
            guard j > 0, j < t.count, let a = t[j - 1].single, let b = t[j].single, t[j].silence < TeachCheck.sixteenth else { return 0 }
            let by = TeachCheck.place(b) - TeachCheck.place(a)
            return abs(by) > 2 ? 0 : by.signum()
        }
        return way(i) != 0 && (way(i - 1) == way(i) || way(i + 1) == way(i))
    }

    /// Some finger, or the hand by the order of its fingers, goes three white keys or more.
    private func isFar(_ t: [Touch], _ i: Int, _ h: Hand) -> Bool {
        let sign = h == .right ? 1 : -1
        func thumb(_ x: Touch) -> Int? { x.notes.compactMap { n in n.finger.map { TeachCheck.place(n) - sign * ($0 - 1) } }.first }
        if i > 0, let a = thumb(t[i - 1]), let b = thumb(t[i]), abs(a - b) > 2 { return true }
        return t[i].notes.contains { n in t[..<i].last { $0.notes.contains { $0.finger == n.finger } }?.notes.contains { $0.finger == n.finger && abs(TeachCheck.place($0) - TeachCheck.place(n)) > 2 } ?? false }
    }

    /// Why there is time, or the move has to be made, as the card says it after the move.
    private func reason(_ text: String, _ t: [Touch], _ i: Int, _ h: Hand) -> Bool {
        switch text {
        case "": return true
        case " The rest before it gives you time: lift the hand and set it down.": return t[i].silence >= TeachCheck.sixteenth
        case " The long note before it gives you time: lift the hand and set it down.", " The long note before it gives you time.":
            var often: [Rational: Int] = [:]
            for x in t.dropFirst() { often[x.wait, default: 0] += 1 }
            let most = often.values.max() ?? 0, usual = often.filter { $0.value == most }.keys.min() ?? .zero
            // Nobody lifts the hand for a key or two.
            guard text.hasSuffix(" time.") || isFar(t, i, h) else { return false }
            return t[i].silence < TeachCheck.sixteenth && t[i].wait >= Rational(1, 4) && t[i].wait >= usual + usual
        case " That is too far to reach: look early, go early.":
            guard i > 0 else { return false }
            let a = t[i - 1].notes, b = t[i].notes, all = (a + b).map(\.midi)
            return all.max()! - all.min()! > 12 && a.allSatisfy { x in b.allSatisfy { abs(TeachCheck.place(x) - TeachCheck.place($0)) >= 4 } }
        case " There the next keys are all under your fingers.":
            var n = 1
            while i + n < t.count, TeachCheck.oneEach(Array(t[i...(i + n)])) { n += 1 }
            return TeachCheck.oneEach([t[i]]) && Set(t[i..<(i + n)].flatMap(\.notes).map(\.midi)).count >= 3
        case " The run goes on, and the thumb gives you new fingers.", " The run goes on past the thumb, so a finger steps over.": return runs(t, i)
        default: return false
        }
    }

    /// "to C♯ in bar 2", "C in bar 2", several with commas and "and" → key and bar.
    private func spots(_ text: String) -> [(key: String, bar: Int)]? {
        let parts = text.replacingOccurrences(of: ", and ", with: ", ").replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", ")
        var out: [(key: String, bar: Int)] = []
        for p in parts {
            guard let g = TeachCheck.match("^(?:to |on )?([A-G][♯♭𝄪]*) in (the opening notes|bar [0-9X][0-9A-Za-z]*)$", p), let b = barList(g[2]).first else { return nil }
            out.append((g[1], b))
        }
        return out
    }

    /// What "How the hands move" says of a part: a sentence about the moves, a trick, music that came before, or that there is
    /// nothing simple to say.
    func judgePart(_ p: TeachWayPart, _ plan: TeachPlan) -> String? {
        let l = p.line
        guard let h = l.hand, !p.bars.isEmpty, zip(p.bars, p.bars.dropFirst()).allSatisfy(<) else { return "no hand or no bars" }
        func part(_ b: [Int]) -> [Touch] { touches(h, b[0]...b.last!).filter { b.contains($0.bar) } }
        if l.text == "The music has too few finger numbers here to say how the hand moves." { return part(p.bars).contains { $0.notes.contains { $0.finger == nil } } ? nil : "it has them all" }
        // Not true of a hand that has one key for each finger.
        if l.text == "The moves have no simple pattern here. The lines above the keys show each one." { return TeachCheck.oneEach(part(p.bars)) ? "the hand does not move" : nil }
        if let g = TeachCheck.match("^The same notes as (.+)\\.$", l.text) {
            let there = barList(g[1])
            return there.count == p.bars.count && zip(there, p.bars).allSatisfy { $0 < $1 && same(h, $0, $1) } ? nil : "not the same"
        }
        // One place with the thumb on one key: so in every stretch of bars, and the same key in all.
        if l.text.range(of: "^Your hand stays in one place, with the thumb on [^.]+\\.$", options: .regularExpression) != nil {
            var runs: [ClosedRange<Int>] = []
            for b in p.bars { if let r = runs.last, r.upperBound + 1 == b { runs[runs.count - 1] = r.lowerBound...b } else { runs.append(b...b) } }
            guard Set(part(p.bars).flatMap(\.notes).filter { $0.finger == 1 }.map(\.midi)).count == 1, p.bars.contains(l.bars.lowerBound) else { return "another place" }
            return runs.lazy.compactMap { judgeMove(l.text, About(hand: h, bars: $0, strip: [])) }.first
        }
        // What is said of the first bars holds where they come back.
        let n = l.bars.count
        guard p.bars.count % n == 0, p.bars.prefix(n) == ArraySlice(l.bars), p.bars.indices.allSatisfy({ same(h, p.bars[$0], p.bars[$0 % n]) }) else { return "those bars do not come back there" }
        // A trick is the card's own, and checked there.
        if l.kind == .trick { return plan.lessons.contains { $0.steps.contains { $0.card?.trick == l } } ? nil : "no card has that trick" }
        return judgeMove(l.text, About(hand: h, bars: l.bars, strip: (plan.cells[h] ?? []).filter { l.bars.contains($0.bar) }))
    }

    /// The keys of the picture and of the exercise are played when it says, with that finger, one after the other.
    func marksAreReal(_ r: TeachRoute, _ text: String) -> Bool {
        // The one move of the sentence goes as far as it says, and that way.
        if r.marks.count == 2, let g = TeachCheck.match("^.*? (?:moves|goes) (?:(one|two|three|four|five|six|seven) keys? |more than an octave )?to the (right|left).*$", text) {
            let by = r.marks[1].key.letter - r.marks[0].key.letter
            if (r.marks[1].key.midi > r.marks[0].key.midi) != (g[2] == "right") || !g[1].isEmpty && abs(by) != TeachCheck.number(g[1]) { return false }
        }
        // And it ends on the key the sentence says a finger lands on.
        if r.marks.count == 2, let g = TeachCheck.match("lands on ([A-G][♯♭]?)\\.", text), r.marks[1].key.name != g[1] { return false }
        if r.marks.count == 2, let g = TeachCheck.match("the thumb goes .*, from ([A-G][♯♭]?) to ([A-G][♯♭]?)\\.", text), r.marks.map(\.key.name) != [g[1], g[2]] { return false }
        return zip(r.marks, r.marks.dropFirst()).allSatisfy { ($0.bar, $0.onset) < ($1.bar, $1.onset) } && r.marks.allSatisfy { m in
            r.bars.contains(m.bar) && struck[r.hand]![m.bar].contains { s in s.onset == m.onset && s.notes.contains { $0.midi == m.key.midi && $0.finger == m.key.finger } }
        }
    }

    /// Nil when the sentence is true of this hand in these bars, else what is wrong with it.
    func judgeMove(_ text: String, _ a: About) -> String? {
        guard let h = a.hand else { return "no hand" }
        guard barsAreReal(text, a.bars) else { return "bars that are not there" }
        let t = touches(h, a.bars), notes = t.flatMap(\.notes)
        guard t.count >= 3, notes.allSatisfy({ $0.finger != nil }) else { return "nothing to say it of" }
        func no(_ ok: Bool) -> String? { ok ? nil : "not so" }
        /// The same keys of one finger in a row are one.
        func path(_ f: Int) -> [(note: ScoreNote, bar: Int)] {
            t.reduce(into: [(note: ScoreNote, bar: Int)]()) { l, x in if let n = x.notes.first(where: { $0.finger == f }), l.last?.note.midi != n.midi { l.append((n, x.bar)) } }
        }
        let far = "(?:(one|two|three|four|five|six|seven) keys? )?to the (right|left)"

        if text == "Your hand never has to move here: the keys are under your fingers already." { return no(TeachCheck.oneEach(t) && Set(notes.map(\.midi)).count >= 2 && TeachCheck.steady(t, h)) }

        if let g = TeachCheck.match("^Your hand stays in one place, with the thumb on ([A-G][♯♭]*)\\.(?: Only for ([A-G][♯♭]*) in (.+), (finger [2-5]) crosses over it\\.)?$", text) {
            let thumbs = path(1)
            guard thumbs.count == 1, thumbs[0].note.pitch.name == g[1] else { return "not so" }
            let over = t.indices.filter { passes(t, $0, h, $0 > 0 ? t[$0].single?.finger ?? 0 : 0) && t[$0].single?.finger != 1 }
            if g[2].isEmpty { guard over.isEmpty else { return "a finger crosses over" } }
            else {
                // Every one of them is named, and the thumb is back at once.
                guard !over.isEmpty, over.allSatisfy({ t[$0].single!.pitch.name == g[2] && t[$0].single!.finger == TeachCheck.finger(g[4]) && $0 + 1 < t.count && t[$0 + 1].notes.contains { $0.finger == 1 } }),
                      Set(over.map { t[$0].bar }).sorted() == barList(g[3]) else { return "not so" }
            }
            let rest = t.indices.filter { !over.contains($0) }.map { t[$0] }, keys = rest.flatMap(\.notes).map { TeachCheck.out($0, h) - TeachCheck.out(thumbs[0].note, h) }
            return no(keys.min()! >= 0 && keys.max()! <= 12)
        }

        if text == "Your hand stays in one place." { return no(TeachCheck.steady(t, h) && notes.map(\.midi).max()! - notes.map(\.midi).min()! <= 12 && !notes.contains { $0.finger == 1 }) }

        if let g = TeachCheck.match("^Home is the thumb on ([A-G][♯♭]*)\\. In (.+) it goes \(far), to ([A-G][♯♭]*), and in (.+) it is home again(: each time the next keys are under your fingers)?\\.$", text) {
            let p = path(1), out = barList(g[2]), back = barList(g[6])
            guard p.count >= 3, p.count % 2 == 1, p.indices.allSatisfy({ p[$0].note.pitch.name == ($0 % 2 == 0 ? g[1] : g[5]) && p[$0].note.midi == p[$0 % 2].note.midi }) else { return "not so" }
            guard p.indices.filter({ $0 % 2 == 1 }).map({ p[$0].bar }) == out, p.indices.dropFirst().filter({ $0 % 2 == 0 }).map({ p[$0].bar }) == back else { return "not in those bars" }
            let by = TeachCheck.place(p[1].note) - TeachCheck.place(p[0].note)
            guard (by > 0) == (g[4] == "right"), g[3].isEmpty || abs(by) == TeachCheck.number(g[3]) && TeachCheck.isWhite(p[0].note.midi) && TeachCheck.isWhite(p[1].note.midi) else { return "not that far" }
            if g[7].isEmpty { return nil }
            // The notes can be cut into as many places, one finger to a key in each.
            var i = 0, cuts = 0, most = 0
            while i < t.count { var n = 1; while i + n < t.count, TeachCheck.oneEach(Array(t[i...(i + n)])) { n += 1 }; most = max(most, Set(t[i..<(i + n)].flatMap(\.notes).map(\.midi)).count); i += n; cuts += 1 }
            return no(cuts <= p.count && most >= 3)
        }

        /// The way of "your thumb", or of "the low note": the first of each bar or stretch of one shape, one key and the lowest there.
        func way(_ who: String) -> [(note: ScoreNote, bar: Int)]? {
            if who.lowercased() != "the low note" { return path(TeachCheck.fingerNumber(who)) }
            var out: [(note: ScoreNote, bar: Int)] = []
            for b in a.strip where !b.isRest {
                let s = struck[h]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }
                guard let n = s.first?.single, s.allSatisfy({ $0.midis[0] >= n.midi }) else { return nil }
                if out.last?.note.midi != n.midi { out.append((n, b.bar)) }
            }
            return out
        }
        if let g = TeachCheck.match("^Your (thumb|little finger|finger [2-4]) goes back and forth between ([A-G][♯♭]*) and ([A-G][♯♭]*)\\.$", text) {
            let p = path(TeachCheck.finger(g[1]))
            return no(p.count >= 4 && p.indices.allSatisfy { p[$0].note.midi == p[$0 % 2].note.midi && p[$0].note.pitch.name == g[2 + $0 % 2] })
        }
        // After a first key of another name, or so often and then something else.
        if let g = TeachCheck.match("^(?:From the ([A-G][♯♭]*) on, )?([Yy]our (?:thumb|little finger|finger [2-4])|[Tt]he low note) goes back and forth between ([A-G][♯♭]*) and ([A-G][♯♭]*)(?:, (twice|\\w+ times))?\\.$", text) {
            guard let p = way(g[2]), g[1].isEmpty || g[5].isEmpty, g[1].isEmpty || g[1] == g[3], let start = g[1].isEmpty ? 0 : p.firstIndex(where: { $0.note.pitch.name == g[1] }) else { return "not so" }
            let n = g[5].isEmpty ? p.count - start : TeachCheck.times(g[5]) * 2 + 1
            guard n >= 4, p.count >= start + n else { return "not so often" }
            return no((0..<n).allSatisfy { p[start + $0].note.midi == p[start + $0 % 2].note.midi && p[start + $0].note.pitch.name == g[3 + $0 % 2] })
        }
        let who = "([Yy]our (?:thumb|little finger|finger [2-4])|[Tt]he low note)"
        if let g = TeachCheck.match("^(?:From the ([A-G][♯♭]*) on, )?\(who) moves only one key at a time: (.+)\\.$", text) {
            guard let p = way(g[2]) else { return "no low note" }
            let names = g[3].components(separatedBy: ", ")
            guard g[1].isEmpty, p.map(\.note.pitch.name) == names, names.count >= 3 else { return "not so" }
            return no(zip(p, p.dropFirst()).allSatisfy { abs(TeachCheck.place($0.note) - TeachCheck.place($1.note)) == 1 && TeachCheck.isWhite($0.note.midi) && TeachCheck.isWhite($1.note.midi) })
        }

        // "Your thumb lands on E, C, G, D: two keys to the left, …" has the same parts as "Your thumb goes two keys …: E, C, G, D".
        let takes = "(?: In (bar [^ ]+) your (thumb|little finger|finger [2-4]) takes the ([A-G][♯♭]*) your (thumb|little finger|finger [2-4]) just had\\.)?$"
        let list = TeachCheck.match("^(?:From the ([A-G][♯♭]*) on, )?([Yy]our (?:thumb|little finger|finger [2-4]) lands on|[Tt]he low notes are) ([^:.]+): (.+?)\\." + takes, text)
            .map { g in [g[0], g[1], g[2].replacingOccurrences(of: " lands on", with: "").replacingOccurrences(of: "low notes are", with: "low note"), g[4].replacingOccurrences(of: ", and it is home again", with: ", and is home again"), g[3]] + g[5...] }
        if let g = list ?? TeachCheck.match("^(?:From the ([A-G][♯♭]*) on, )?\(who) goes (.+): ([^:.]+)\\." + takes, text) {
            // Three moves are as many as a sentence holds.
            guard list == nil || g[4].components(separatedBy: ", ").count <= 4 else { return "too long a list" }
            guard let p = way(g[2]) else { return "no low note" }
            let names = g[4].components(separatedBy: ", ")
            var words = g[3], rounds = 1, isHome = false
            if words.hasSuffix(", and is home again") { words = String(words.dropLast(", and is home again".count)); isHome = true }
            if words.hasSuffix(" each time") { words = String(words.dropLast(" each time".count)); rounds = names.count - 1 }
            else if let r = TeachCheck.match("^(.+), (twice|\\w+ times)$", words) { words = r[1]; rounds = TeachCheck.times(r[2]) }
            // "two keys to the left, three more, then four to the right" → −2, −3, +4.
            var steps: [Int] = []
            for w in words.replacingOccurrences(of: ", then ", with: ", ").components(separatedBy: ", ") {
                guard let s = TeachCheck.match("^(\\w+)(?: keys?)? (?:to the (right|left)|(more))$", w), TeachCheck.number(s[1]) > 0, !s[2].isEmpty || !steps.isEmpty else { return "cannot be read" }
                steps.append(TeachCheck.number(s[1]) * (s[2].isEmpty ? steps.last!.signum() : s[2] == "right" ? 1 : -1))
            }
            let all = Array(repeating: steps, count: max(rounds, 1)).flatMap { $0 }
            guard let start = g[1].isEmpty ? 0 : p.firstIndex(where: { $0.note.pitch.name == g[1] }), p.count >= start + names.count, all.count == names.count - 1 else { return "not so" }
            let mine = p[start..<(start + names.count)].map(\.note)
            // A list is the whole way; a pattern may leave off before the end, having said how often it goes round.
            guard rounds > 1 || start + names.count == p.count, mine.map(\.pitch.name) == names, mine.allSatisfy({ TeachCheck.isWhite($0.midi) }) else { return "not those keys" }
            guard zip(mine, mine.dropFirst()).map({ TeachCheck.place($1) - TeachCheck.place($0) }) == all else { return "not that far" }
            if isHome, mine.first!.midi != mine.last!.midi || start != 0 { return "not home" }
            if g[5].isEmpty { return nil }
            guard let bar = barList(g[5]).first, let i = t.firstIndex(where: { x in x.bar == bar && x.notes.contains { $0.finger == TeachCheck.finger(g[6]) && $0.pitch.name == g[7] } }), i > 0,
                  let n = t[i].notes.first(where: { $0.finger == TeachCheck.finger(g[6]) }) else { return "not that finger" }
            // The last time this key went down it was the other finger's, a bar ago at most.
            guard let was = t[..<i].last(where: { x in x.notes.contains { $0.midi == n.midi } }) else { return "nobody had it" }
            return no(was.bar >= bar - 1 && was.notes.contains { $0.midi == n.midi && $0.finger == TeachCheck.finger(g[8]) })
        }

        if let g = TeachCheck.match("^In every bar the hand jumps from the low note to the chord: look early, go early\\.(?: Aim your thumb at ([A-G][♯♭]*), every time\\.)?$", text) {
            let b = bars(h, a.bars)
            return no(b.count >= 2 && b.allSatisfy { bar in
                let s = struck[h]![bar]
                // A low note and its chord, once or more in the bar.
                guard s.count >= 2, s[0].isLow, !s.last!.isLow else { return false }
                var low = s[0]
                return s.dropFirst().allSatisfy { c in
                    if c.isLow { low = c; return true }
                    return c.midis[0] - low.midis[0] >= 7 && c.midis.last! - low.midis[0] > 12 && (g[1].isEmpty || c.notes.contains { $0.finger == 1 && $0.pitch.name == g[1] })
                }
            } && (g[1].isEmpty || Set(path(1).map(\.note.midi)).count == 1))
        }

        if let g = TeachCheck.match("^In (.+?) (?:your thumb plays (?:([A-G][♯♭]*) in every chord|only two keys, ([A-G][♯♭]*) and ([A-G][♯♭]*))|the top of each chord is ([A-G][♯♭]*)(?: or ([A-G][♯♭]*))?)\\. It is the low notes that travel, so look down there early\\.$", text) {
            let b = barList(g[1]), s = b.flatMap { struck[h]![$0] }
            guard b.count >= 2, b.allSatisfy({ struck[h]![$0].count >= 4 && struck[h]![$0].count % 2 == 0 }) else { return "not so" }
            let lows = s.indices.filter { $0 % 2 == 0 }.map { s[$0] }, chords = s.indices.filter { $0 % 2 == 1 }.map { s[$0] }
            guard lows.allSatisfy(\.isLow), chords.allSatisfy({ $0.notes.count >= 2 }), zip(lows, chords).allSatisfy({ $0.midis[0] < $1.midis[0] }) else { return "no low notes and chords in turn" }
            guard !g[5].isEmpty || chords.allSatisfy({ c in c.notes.contains { $0.finger == 1 } }) else { return "not the thumb" }
            let own = chords.map { c in g[5].isEmpty ? c.notes.first { $0.finger == 1 }! : c.notes.last! }, tops = Set(own.map(\.pitch.name)), heights = own.map(\.midi), places = lows.map { TeachCheck.place($0.notes[0]) }
            return no(tops == Set(g[2...6].filter { !$0.isEmpty }) && heights.max()! - heights.min()! <= 4 && places.max()! - places.min()! >= 4)
        }

        if let g = TeachCheck.match("^(After each rest|Twice|(?i:three|four) times) (the thumb|your little finger|your finger [2-4]) begins(?: after a rest)?: on (.+)\\. Use the rest to move\\.$", text) {
            let f = TeachCheck.fingerNumber(g[2])
            guard let said = spots(g[3]), g[1].hasPrefix("After") || TeachCheck.times(g[1].lowercased()) == said.count, text.contains("after a rest") != g[1].hasPrefix("After") else { return "cannot be read" }
            let after = t.indices.dropFirst().filter { t[$0].silence >= TeachCheck.sixteenth }
            guard Set(said.map(\.bar)).count == said.count else { return "a bar twice" }
            guard said.allSatisfy({ s in after.contains { t[$0].bar == s.bar && t[$0].single?.finger == f && t[$0].single?.pitch.name == s.key } }), Set(said.map(\.key)).count > 1 else { return "not so" }
            return no(after.filter { t[$0].single?.finger == f }.count == said.count && (!g[1].hasPrefix("After") || after.count == said.count))
        }

        // Bars with the same fingers.
        if let g = TeachCheck.match("^(.+) (?:has the fingers of (.+)|have the same fingers): only the place changes, (one|two|three|four|five|six) (key|step)s? to the (right|left)( each time)?\\.$", text) {
            let b = barList(g[2]) + barList(g[1]), by = TeachCheck.number(g[3]) * (g[5] == "right" ? 1 : -1)
            guard b.count >= 2, g[2].isEmpty ? b.count > 2 && !g[6].isEmpty : b.count == 2 && g[6].isEmpty, zip(b, b.dropFirst()).allSatisfy({ $1 == $0 + 1 }) else { return "not so" }
            return no(zip(b, b.dropFirst()).allSatisfy { x, y in
                let p = struck[h]![x], q = struck[h]![y]
                return p.count >= 3 && p.count == q.count && zip(p, q).allSatisfy { m, n in
                    m.onset == n.onset && m.notes.count == n.notes.count && zip(m.notes, n.notes).allSatisfy { $0.finger != nil && $0.finger == $1.finger && TeachCheck.place($1) - TeachCheck.place($0) == by && (g[4] == "step" || TeachCheck.isWhite($0.midi) && TeachCheck.isWhite($1.midi)) }
                }
            })
        }

        // Passes, one after another.
        if let g = TeachCheck.match("^(?:The (thumb) passes under|(Finger [2-5]) crosses over the thumb) (twice|\\w+ times): (to .+? in [^.]+)\\.( .+)?$", text) {
            let f = g[1].isEmpty ? TeachCheck.finger(g[2]) : 1
            guard let said = spots(g[4].replacingOccurrences(of: ", to ", with: ", ").replacingOccurrences(of: " and to ", with: ", ")), said.count == TeachCheck.times(g[3]) else { return "cannot be read" }
            let all = t.indices.filter { passes(t, $0, h, f) }, mine = said.compactMap { s in all.first { t[$0].bar == s.bar && t[$0].single!.pitch.name == s.key } }
            return no(mine.count == said.count && mine.allSatisfy { reason(g[5], t, $0, h) })
        }
        if let g = TeachCheck.match("^The thumb begins each new place: (.+)\\.$", text) {
            guard let said = spots(g[1]) else { return "cannot be read" }
            let at = said.compactMap { s in t.firstIndex { $0.bar == s.bar && $0.single?.finger == 1 && $0.single?.pitch.name == s.key } }
            guard at.count == said.count, at.count >= 2, zip(at, at.dropFirst()).allSatisfy(<) else { return "not so" }
            let ends = [0] + at + [t.count]
            return no(zip(ends, ends.dropFirst()).allSatisfy { $0 == $1 || TeachCheck.steady(Array(t[$0..<$1]), h) })
        }

        // One move, the only one or the one to know.
        var one = text, isOnly = false
        if one.hasPrefix("Only one move: ") { one = String(one.dropFirst("Only one move: ".count)); isOnly = true }
        func only(_ i: Int) -> Bool { !isOnly || TeachCheck.steady(Array(t[..<i]), h) && TeachCheck.steady(Array(t[i...]), h) }
        let place = "^[Ii]n (the opening notes|bar [0-9X][0-9A-Za-z]*) "
        if let g = TeachCheck.match(place + "(?:the (thumb) passes under|(finger [2-5]) crosses over the thumb) to ([A-G][♯♭]*)\\.( .+)?$", one) {
            guard let b = barList(g[1]).first else { return "not so" }
            let f = g[2].isEmpty ? TeachCheck.finger(g[3]) : 1
            return no(t.indices.contains { t[$0].bar == b && passes(t, $0, h, f) && t[$0].single!.pitch.name == g[4] && reason(g[5], t, $0, h) && only($0) })
        }
        if let g = TeachCheck.match(place + "the hand moves (more than an octave )?\(far), and (the thumb|the little finger|finger [2-4]) lands on ([A-G][♯♭]*)\\.( .+)?$", one) {
            guard let b = barList(g[1]).first else { return "not so" }
            return no(t.indices.contains { i in
                t[i].bar == b && t[i].notes.contains { $0.finger == TeachCheck.fingerNumber(g[5]) && $0.pitch.name == g[6] } && goes(t, i, h, keys: g[3].isEmpty ? nil : TeachCheck.number(g[3]), more: !g[2].isEmpty, right: g[4] == "right") && reason(g[7], t, i, h) && !(g[7].contains("too far") && TeachCheck.number(g[3]) < 5 && !g[3].isEmpty) && only(i)
            })
        }
        if let g = TeachCheck.match(place + "the thumb goes \(far), from ([A-G][♯♭]*) to ([A-G][♯♭]*)\\.( .+)?$", one) {
            guard let b = barList(g[1]).first, let i = t.firstIndex(where: { x in x.bar == b && x.notes.contains { $0.finger == 1 && $0.pitch.name == g[5] } }), i > 0,
                  let now = t[i].notes.first(where: { $0.finger == 1 }), let was = t[..<i].last(where: { x in x.notes.contains { $0.finger == 1 } })?.notes.first(where: { $0.finger == 1 }) else { return "not so" }
            let by = TeachCheck.place(now) - TeachCheck.place(was)
            return no(was.pitch.name == g[4] && (now.midi > was.midi) == (g[3] == "right") && (g[2].isEmpty || abs(by) == TeachCheck.number(g[2]) && TeachCheck.isWhite(was.midi) && TeachCheck.isWhite(now.midi)) && reason(g[6], t, i, h) && only(i))
        }
        return "cannot be read"
    }
}
