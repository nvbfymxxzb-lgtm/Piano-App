import MusicModel

/// Says findings in plain words. Short, exact, one idea to a sentence: a calm teacher to an adult beginner.
/// `TeachCheck` reads every sentence made here back against the notes, so a new way of saying something needs a rule there.
struct TeachWords: Sendable {
    let score: Score

    // MARK: Small words

    static let numbers = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
    static func number(_ n: Int) -> String { n < numbers.count ? numbers[n] : "\(n)" }
    static func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func times(_ n: Int) -> String { n == 1 ? "once" : n == 2 ? "twice" : "\(number(n)) times" }
    static func list(_ items: [String]) -> String { PieceOutline.joined(items) }
    static func handName(_ h: Hand) -> String { h == .right ? "right hand" : "left hand" }
    static func finger(_ f: Int) -> String { f == 1 ? "thumb" : f == 5 ? "little finger" : "finger \(f)" }
    /// "keys to the left" for one or more.
    static func keys(_ n: Int) -> String { n == 1 ? "one key" : "\(number(n)) keys" }

    /// "bar 4", "bars 3 and 4", "bars 5–8", "bars 2, 5 and 9–12". A pickup is "the opening notes".
    func bars(_ all: [Int]) -> String {
        var list = all.sorted(), parts: [String] = []
        if let first = list.first, score.measures[first].isPickup { list.removeFirst(); if list.isEmpty { return "the opening notes" } }
        var runs: [(Int, Int)] = []
        for b in list { if let last = runs.last, last.1 == b - 1 { runs[runs.count - 1].1 = b } else { runs.append((b, b)) } }
        for (a, b) in runs { parts += b - a >= 2 ? ["\(name(a))–\(name(b))"] : (a...b).map(name) }
        return "bar\(list.count == 1 ? "" : "s") \(TeachWords.list(parts))"
    }
    func bars(_ r: ClosedRange<Int>) -> String { bars(Array(r)) }
    func name(_ bar: Int) -> String { score.measures[bar].number }

    static func noun(_ n: TeachFinding.Noun, _ count: Int) -> String {
        let one: String
        switch n { case .chord: one = "chord"; case .key: one = "note"; case .place: one = "place" }
        return count == 1 ? one : one + "s"
    }

    /// "F, C, B♭ and back to F", "C, then G", "A, F, C, G".
    static func path(_ labels: [String]) -> String {
        if labels.count == 2 { return "\(labels[0]), then \(labels[1])" }
        if labels.count >= 3, labels.first == labels.last, !labels.dropFirst().dropLast().contains(labels[0]) { return labels.dropLast().joined(separator: ", ") + " and back to \(labels[0])" }
        return labels.joined(separator: ", ")
    }

    // MARK: Titles

    func title(_ f: TeachFinding) -> String? {
        switch f.what {
        case .order(let labels, let noun, let per, _, _):
            let n = Set(labels).count
            // A low note at a time is a line to follow; how many there are tells nothing.
            if noun == .key, n >= 3 { return "One note at a time" }
            if n == 1 { return noun == .place ? "The same keys all the way" : "One \(TeachWords.noun(noun, 1)) all the way" }
            let name = "\(TeachWords.capital(TeachWords.number(n))) \(TeachWords.noun(noun, n))"
            if n == 2 { return labels.count >= 4 ? name + ", back and forth" : labels.count == 3 ? name + ", there and back" : name }
            return per == 1 && labels.count == f.bars.count ? name + ", one in each bar" : name
        case .cycle(let unit, let noun, let rounds, _):
            let n = Set(unit).count
            if n == 2 { return "\(unit[0]) and \(unit[1]), \(TeachWords.times(rounds))" }
            return "\(TeachWords.capital(TeachWords.number(n))) \(TeachWords.noun(noun, n)), \(TeachWords.times(rounds)) round"
        case .movement(let m, _, _): return TeachWords.capital(TeachWords.move(m))
        case .neighbours(_, _, let count, let fingers, _): return "\(TeachWords.capital(TeachWords.keys(count)))\(fingers ? ", one finger each" : " side by side")"
        case .again(let b, _, let differs): return differs.isEmpty ? "\(TeachWords.capital(TeachWords.number(b.count))) bars, played twice" : "\(TeachWords.capital(TeachWords.number(b.count))) bars, then again with a new end"
        case .everyBarSame: return "One bar, again and again"
        case .moved(let b, _, let steps): return "\(b.count == 1 ? "One bar" : "Two bars"), then the same, \(TeachWords.away(steps))"
        case .runs(let runs):
            if runs.count == 1 { return "A walk \(runs[0].to.midi > runs[0].from.midi ? "up" : "down") \(TeachWords.keys(runs[0].count))" }
            let ways = Set(runs.map { $0.to.midi > $0.from.midi }), long = Set(runs.map(\.count))
            return "\(TeachWords.capital(TeachWords.number(runs.count))) walks\(ways.count == 1 ? (ways.first! ? " up" : " down") : "")\(long.count == 1 ? ", \(TeachWords.keys(long.first!)) each" : "")"
        case .contour(_, let steps): return steps ? "A tune that only steps" : nil
        case .sameRhythm(let all, let l, let even):
            if even { return "Even notes \(all ? "all the way" : "in \(bars(f.bars))")" }
            // A rhythm that cannot be said shortly is no help.
            guard TeachWords.rhythm(l) != nil else { return nil }
            return all ? "One rhythm all the way" : "One rhythm in \(bars(f.bars))"
        case .rocks: return "Two keys, back and forth"
        case .threeAtEnd(_, let up): return "Three notes \(up ? "up" : "down") at the end of \(bars(f.bars))"
        case .peaks(_, let up): return up ? "A tune that climbs" : "A tune that comes down"
        case .stepsBut(let skips): return skips.isEmpty ? "A tune that only steps" : "Nearly all steps"
        case .byStep: return "One note at a time, step by step"
        case .octaves: return "Octaves all the way"
        case .zigzag(_, let a, let b, let rounds, _):
            func one(_ n: Int, _ first: Bool) -> String { "\(n > 0 ? "up" : "down") \(TeachWords.number(abs(n)))\(first ? (abs(n) == 1 ? " step" : " steps") : "")" }
            return TeachWords.capital("\(one(a, true)), \(one(b, false)), \(rounds == 2 ? "and again" : TeachWords.times(rounds))")
        case .oneKeyChanges: return "One key changes at a time"
        case .bassWalks(_, let down): return "The lowest note walks \(down ? "down" : "up")"
        case .chain(_, true): return "One shape, \(TeachWords.times(f.bars.count))"
        case .chordTones: return "Only notes of each bar's chord"
        case .chain, .barsRock, .octavePairs, .pairs: return line(f).map { String($0.dropLast()) }
        default: return nil
        }
    }

    /// "Bar 18 is bar 17 again", "Bar 4 is bar 2 again, one step higher": without its stop, for a title too.
    func link(_ l: TeachLink) -> String {
        let one = l.here.count == 1, here = TeachWords.capital(bars(l.here)), there = bars(l.there), all = l.there.count < l.here.count ? (l.here.count == 2 ? " both" : " all") : ""
        let again = "\(here) \(one ? "is" : "are")\(all) \(there) again"
        switch l.kind {
        case .same: return again
        case .shifted(let d): return "\(again), \(TeachWords.away(d))"
        case .oneOfOctave(let lower): return "\(again), with only the \(lower ? "lower" : "higher") note of each octave"
        case .inOctaves: return "\(again), now in octaves"
        case .ending(let new, _): return "\(again), but \(one ? "ends" : "end") on \(new.name)"
        case .oneNote(let new, let old): return "\(again), but with \(new.name == old.name ? "one note an octave \(new.midi > old.midi ? "higher" : "lower")" : "\(new.name) in place of \(old.name)")"
        case .opens(let d): return "\(here) starts like \(there)\(d == 0 ? "" : ", \(TeachWords.away(d))")"
        }
    }

    static func away(_ steps: Int) -> String {
        let n = abs(steps), way = steps > 0 ? "higher" : "lower"
        return n == 7 ? "an octave \(way)" : n == 14 ? "two octaves \(way)" : n == 1 ? "one step \(way)" : "\(number(n)) steps \(way)"
    }

    static func move(_ m: TeachMove) -> String {
        func times2(_ r: Int) -> String { r >= 2 ? ", \(times(r)) in a bar" : "" }
        switch m {
        case .together(let n): return "each chord \(times(n))"
        case .sameKey(let n): return "one key, \(times(n)) in a bar"
        case .rocking: return "two keys, back and forth"
        case .lowThenChord(let c, let r): return (c == 1 ? "a low note, then a chord" : "a low note, then the chord \(times(c))") + times2(r)
        case .heights(let h, let r): return h.map { ["low", "middle", "high"][$0] }.joined(separator: ", ") + times2(r)
        case .upwards(let k, let r): return "\(number(k)) keys, one after the other, upwards" + times2(r)
        case .downwards(let k, let r): return "\(number(k)) keys, one after the other, downwards" + times2(r)
        }
    }

    /// The same finding when another one heads the card: it has to say itself what it is about.
    func second(_ f: TeachFinding) -> String? {
        switch f.what {
        case .runs(let runs) where runs.count == 1: return "A walk starts in \(bars([runs[0].bar])), from \(runs[0].from.name) \(runs[0].to.midi > runs[0].from.midi ? "up" : "down") to \(runs[0].to.name)."
        case .runs: return nil
        case .movement(let m, let n, let of) where n < of: return "\(TeachWords.capital(withPickup(f.bars))): \(TeachWords.move(m))."
        case .rocks(let a, let b, _): return "In \(withPickup(f.bars)) it goes back and forth between \(a.name) and \(b.name)."
        case .sameRhythm(let all, let l, true) where all: return "\(TeachWords.capital(TeachWords.number(l.count))) notes in every bar, all the same length."
        case .sameRhythm(_, _, true): return nil
        case .sameRhythm(let all, let l, _): return TeachWords.rhythm(l).map { "\(all ? "Every bar has" : "\(TeachWords.capital(bars(f.bars))) have") the same rhythm: \($0)." }
        case .threeAtEnd(let ends, let up): return "\(TeachWords.capital(bars(f.bars))) end with three notes going \(up ? "up" : "down"): \(ends.map { $0.map(\.name).joined(separator: ", ") }.joined(separator: "; then "))."
        // The way a tune turns is said by another line, or not at all.
        case .stepsBut, .peaks: return nil
        default: return line(f)
        }
    }

    /// Where the opening notes count too: "the opening notes and bar 1".
    func withPickup(_ b: [Int]) -> String {
        guard let first = b.first, score.measures[first].isPickup, b.count > 1 else { return bars(b) }
        return "the opening notes and \(bars(Array(b.dropFirst())))"
    }

    // MARK: Lines

    func line(_ f: TeachFinding) -> String? {
        switch f.what {
        case .order(let labels, let noun, let per, let busier, let turned):
            let n = Set(labels).count
            if n == 1 { return noun == .place ? nil : "It is \(labels[0]) in every bar." }
            if n == 2 {
                if labels.count == 2 { return "First \(labels[0]), then \(labels[1])." }
                if labels.count == 3 { return TeachWords.path(labels) + "." }
                if per == 1, labels.count == f.bars.count { return "\(labels[0]), then \(labels[1]), one in each bar." }
                if per == 2, turned.count <= 1 { return "Both in every bar, \(labels[0]) first\(turned.isEmpty ? "" : "; only \(bars(turned)) starts with \(labels[1])")." }
                if !busier.isEmpty, busier.count <= 2 { return "One in each bar, but both in \(bars(busier))." }
                return nil
            }
            guard labels.count <= 8 else { return nil }
            if noun == .key, per == nil, Set(f.bars.map { b in labels.isEmpty ? 0 : (busier.contains(b) ? 2 : 1) }).count == 2 { return "One or two in each bar: \(TeachWords.path(labels))." }
            return "In order: \(TeachWords.path(labels))."
        case .cycle(let unit, _, _, let rest):
            if unit.count == 2 { return rest.isEmpty ? nil : "At the end come \(TeachWords.list(rest))." }
            let first = "Always in this order: \(unit.joined(separator: ", "))"
            return rest.isEmpty ? "\(first)." : "\(first); then, at the end, \(TeachWords.path(rest))."
        case .movement(let m, let n, let of):
            if case .rocking(let low, let t) = m {
                let keys = low ? "Low key, high key" : "High key, low key"
                return "\(keys), \(TeachWords.times(t)) in \(n == of ? "every bar" : bars(f.bars))."
            }
            if n == of { return nil }
            return "\(TeachWords.capital(withPickup(f.bars))) go like that."
        case .trick(let t, let from, let to, let inChord): return trick(t, from, to, inChord)
        case .neighbours(let low, let high, let count, let fingers, let except):
            var s: String
            if fingers, count == 5 {
                let thumb = [low, high].first { $0.finger == 1 }, little = [low, high].first { $0.finger == 5 }
                if let thumb, let little { s = "Thumb on \(thumb.name), little finger on \(little.name)" } else { s = "\(low.name) to \(high.name)" }
            } else { s = "They go from \(low.name) to \(high.name)" }
            if let except { s += "; only \(bars([except.bar])) leaves them, for \(TeachWords.outside(except, low: low))" }
            return s + "."
        case .contour(let points, let steps): return contour(points, steps)
        case .runs(let runs):
            func one(_ r: TeachFinding.Run) -> String { "\(r.from.name) \(r.to.midi > r.from.midi ? "up" : "down") to \(r.to.name)" }
            if runs.count == 1 { return "It starts in \(bars([runs[0].bar])), from \(one(runs[0]))." }
            // Where each begins, unless two begin in one bar.
            guard runs.count == 2, runs[0].bar != runs[1].bar else { return "\(TeachWords.capital(TeachWords.list(runs.map(one))))." }
            return "The first starts in \(bars([runs[0].bar])), from \(one(runs[0])); the second in \(bars([runs[1].bar])), from \(one(runs[1]))."
        case .again(let b, let a, let differs):
            return differs.isEmpty ? "\(TeachWords.capital(bars(b))) \(b.count == 1 ? "is" : "are") \(bars(a)) again."
                : "\(TeachWords.capital(bars(b))) are \(bars(a)) again, but \(bars(differs)) is new."
        case .everyBarSame: return "Learn \(bars([f.bars[0]])) and you know them all."
        case .moved(let b, let a, let steps): return "\(TeachWords.capital(bars(b))) \(b.count == 1 ? "is" : "are") \(bars(a)) again, \(TeachWords.away(steps))."
        case .sameRhythm(let all, let lengths, let even):
            if even { return "\(TeachWords.capital(TeachWords.number(lengths.count))) in \(all ? "every bar" : "each of these bars"), all the same length." }
            return TeachWords.rhythm(lengths).map { TeachWords.capital($0) + "." }
        case .rocks(let a, let b, _): return "\(a.name) and \(b.name), side by side, in \(withPickup(f.bars))."
        case .threeAtEnd(let ends, _):
            return "\(ends.map { $0.map(\.name).joined(separator: ", ") }.joined(separator: "; then "))."
        case .peaks(let tops, _): return "The highest note of each bar: \(tops.map(\.name).joined(separator: ", "))."
        case .stepsBut(let skips):
            if skips.isEmpty { return "Every move is to the same key or the one beside it." }
            func one(_ s: TeachFinding.Skip) -> String { "from \(s.from.name) \(s.to.midi > s.from.midi ? "up" : "down") to \(s.to.name) in \(bars([s.bar]))" }
            return "It skips keys only \(TeachWords.times(skips.count)): \(TeachWords.list(skips.map(one)))."
        case .byStep(let keys, let chord):
            let names = keys.map(\.name)
            // The note after the chord is beside no note before it, and may have no box of its own.
            return chord && names.count > 1 ? "After the first chord comes \(names[0]). Then each note is beside the last: \(names.dropFirst().joined(separator: ", "))."
                : "Each one is beside the last: \(names.joined(separator: ", "))."
        case .chain(let by, let whole):
            let b = TeachWords.capital(bars(f.bars))
            if by == 0 { return "\(b) start alike." }
            return whole ? "\(b) are one shape, each time \(TeachWords.away(by))." : "\(b) start alike, each bar \(TeachWords.away(by))."
        case .chordTones(let names):
            return names.count == 1 ? "The chord is \(names[0]) all the way." : names.count <= 8 ? "The chords: \(names.joined(separator: ", "))." : nil
        case .barsRock(let a, let b): return "\(TeachWords.capital(bars(f.bars))): \(a.name) and \(b.name), back and forth."
        case .octavePairs(let keys, let up):
            return "\(TeachWords.capital(bars(f.bars))) \(keys.count == 1 ? "ends" : "end") with a note and its octave \(up ? "above" : "below"): \(TeachWords.path(keys.map(\.name)))."
        case .pairs(let low): return "In \(bars(f.bars)): two notes in each bar, \(low ? "low, then higher" : "high, then lower")."
        case .zigzag(let keys, _, _, _, let rest):
            let names = keys.map(\.name).joined(separator: ", ")
            return rest.isEmpty || rest.count > 4 ? "It goes \(names)." : "It goes \(names). Then \(rest.count == 1 ? "comes" : "come") \(TeachWords.list(rest.map(\.name)))."
        case .octaves(false): return nil
        case .octaves(true): return "Thumb and little finger always play the same note, an octave apart."
        case .oneKeyChanges: return "From each chord to the next, only one key changes."
        case .bassWalks(let names, _): return names.count <= 8 ? "The lowest note goes \(names.joined(separator: ", "))." : nil
        case .lowestStays(let k): return "The lowest note is always \(k.name)."
        case .differentBars(let n, _): return "Only \(TeachWords.number(n)) different bars; the rest come back."
        case .playsOnly: return "It plays only in \(bars(f.bars))."
        case .silent: return "It rests here."
        case .leftOnFirstBeat(let with, let more):
            let s = more.isEmpty ? "The left hand plays only on the first beat of each bar" : "The left hand plays on the first beat of each bar, and once more in \(bars(more))"
            return s + (with ? (more.isEmpty ? ", together with the right." : ".") : ".")
        case .leftNamesChord(let but): return "The left hand plays the note each chord is named after\(but.isEmpty ? "" : ", but not in \(bars(but))")."
        case .unison: return "In \(bars(f.bars)) both hands play the same notes, an octave apart."
        case .alwaysTogether: return "Both hands always play at the same moment."
        case .rightWithLeft: return "Every right-hand note comes together with one in the left hand."
        case .turns: return "The hands take turns: left first, then right."
        case .nothing: return "Take these bars two at a time."
        }
    }

    /// "a long note, a quick one, then two steady ones". Nil when it would be a list, not a help.
    static func rhythm(_ l: [TeachFinding.Length]) -> String? {
        var runs: [(TeachFinding.Length, Int)] = []
        for x in l { if runs.last?.0 == x { runs[runs.count - 1].1 += 1 } else { runs.append((x, 1)) } }
        guard runs.count <= 3, runs.count > 1 else { return nil }
        let said = runs.enumerated().map { i, r in
            r.1 == 1 ? "a \(r.0.rawValue) \(i == 0 ? "note" : "one")" : "\(number(r.1)) \(r.0.rawValue) \(i == 0 ? "notes" : "ones")"
        }
        return said.count == 1 ? said[0] : said.dropLast().joined(separator: ", ") + ", then " + said.last!
    }

    static func outside(_ o: TeachFinding.Outside, low: TeachKey) -> String {
        list(o.keys.map { ($0.midi < low.midi ? "a low " : "a high ") + $0.name })
    }

    func trick(_ t: TeachFinding.Trick, _ from: String?, _ to: String?, _ inChord: Bool) -> String {
        var lead = ""
        if inChord { lead = "in the chord, " }
        if let from, let to { lead += "from \(from) to \(to), " }
        func say(_ s: String) -> String { TeachWords.capital(lead + s) }
        switch t {
        case .fingersStay(let stay, let move, let keys, let right, let back):
            // One finger is called by name; two or more by which stay.
            let way = right ? "right" : "left"
            let who = stay.count == 1 ? "your \(TeachWords.finger(stay[0].finger!)) stays on \(stay[0].name)"
                : "your \(TeachWords.list(stay.map { "finger \($0.finger!)" }.map { $0 == "finger 1" ? "thumb" : $0 == "finger 5" ? "little finger" : $0 })) stay on \(TeachWords.list(stay.map(\.name)))"
            // Told apart from the key that stays.
            func name(_ m: TeachFinding.Trick.Move) -> String {
                let twin = (stay + move.map(\.to)).first { $0.name == m.to.name && $0.midi != m.to.midi }
                return twin.map { "the \(m.to.midi < $0.midi ? "low" : "high") \(m.to.name)" } ?? m.to.name
            }
            let movers = move.count == 1 ? "Your " + TeachWords.finger(move[0].finger) : "The other \(TeachWords.number(move.count)) fingers"
            let step: String
            if let keys { step = "\(move.count == 1 ? "steps" : "step") \(TeachWords.keys(keys)) to the \(way)" }
            else if move.count == 1 { step = "goes from \(move[0].from.name) \(right ? "up" : "down") to \(name(move[0]))" }
            else { step = "move to the \(way), to \(TeachWords.list(move.map(name)))" }
            return "\(say(who)). \(movers) \(step)\(back ? ", and then back" : "")."
        case .noteStays(let k, let bottom, let others, let right, let to):
            return "\(say("the \(bottom ? "bottom" : "top") note stays, \(k.name)")). The \(others == 1 ? "other goes" : "\(TeachWords.number(others)) \(bottom ? "above" : "below") go") \(right ? "up" : "down") to \(TeachWords.list(to.map(\.name)))."
        case .handMoves(let keys, let right): return say("the whole hand moves \(TeachWords.keys(keys)) to the \(right ? "right" : "left")") + ", with the same fingers."
        case .anchor(let k): return say("your \(TeachWords.finger(k.finger!)) stays on \(k.name) all the way") + "."
        case .sameGap(let n): return say("there \(n == 1 ? "is" : "are") always \(TeachWords.number(n)) white key\(n == 1 ? "" : "s") between your two fingers") + ". Keep the hand's shape and let it slide."
        }
    }

    func contour(_ p: [TeachFinding.Point], _ steps: Bool) -> String {
        // Two keys of one name are told apart.
        func name(_ k: TeachKey) -> String {
            let same = p.map(\.key).filter { $0.name == k.name && $0.midi != k.midi }
            return same.isEmpty ? k.name : (same.allSatisfy { $0.midi > k.midi } ? "the low " : "the high ") + k.name
        }
        let all = p.map(\.key.midi), low = all.min()!, high = all.max()!
        var legs: [String] = []
        for i in 1..<p.count {
            let far = Set([p[i - 1].key.midi, p[i].key.midi]) == [low, high] && p.count > 3
            // A last small step is where it ends.
            if i == p.count - 1, i > 1, abs(p[i].key.letter - p[i - 1].key.letter) == 1 { legs.append("ends on \(name(p[i].key))") }
            else { legs.append("\(far ? "all the way " : "")\(p[i].up ? "up" : "down") to \(name(p[i].key))") }
        }
        legs[0] = (steps ? "walks " : "goes ") + legs[0]
        return "It starts on \(name(p[0].key)), " + (legs.count == 1 ? legs[0] : legs.dropLast().joined(separator: ", ") + " and " + legs.last!) + "."
    }

    /// The tricks of two changes from the same chord, in one breath.
    func twoTricks(_ a: TeachFinding, _ b: TeachFinding) -> String? {
        func one(_ f: TeachFinding) -> (from: String, text: String)? {
            guard case .trick(let t, let from?, let to?, false) = f.what else { return nil }
            switch t {
            case .fingersStay(let stay, let move, _, let right, _) where stay.count == 1 && move.allSatisfy({ abs($0.to.letter - $0.from.letter) <= 2 }):
                return (from, "From \(from) to \(to), your \(TeachWords.finger(stay[0].finger!)) stays and \(move.count == 1 ? "\(TeachWords.finger(move[0].finger)) steps" : "the other two step") to the \(right ? "right" : "left").")
            case .noteStays(let k, _, 2, let right, _) where k.finger == 1 || k.finger == 5:
                return (from, "From \(from) to \(to), your \(TeachWords.finger(k.finger!)) stays and the other two step to the \(right ? "right" : "left").")
            default: return nil
            }
        }
        guard let x = one(a), let y = one(b), x.from == y.from else { return nil }
        return x.text + " " + y.text
    }

    // MARK: A lesson's line

    /// A title inside a sentence: "two chords, back and forth", "C and F, three times".
    static func small(_ title: String) -> String {
        let first = title.split(separator: " ")[0]
        let isNote = "ABCDEFG".contains(first.first!) && first.count <= 3 && (first.count > 1 || title.dropFirst().hasPrefix(" and "))
        return isNote && !title.hasPrefix("Bar") ? title : title.prefix(1).lowercased() + title.dropFirst()
    }
}
