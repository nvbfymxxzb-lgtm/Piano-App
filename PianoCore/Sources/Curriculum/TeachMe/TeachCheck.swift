import Foundation
import MusicModel
import PracticeEngine

/// A sentence that is not true of the notes, or that the checker cannot read.
public struct TeachFault: Hashable, Sendable, CustomStringConvertible {
    public var lesson: Int?
    public var text: String
    public var why: String
    public var description: String { "\(lesson.map { "lesson \($0)" } ?? "map"): “\(text)”: \(why)" }
}

/// Reads every sentence of a `TeachPlan` as the learner does, from its words alone, and holds it against the notes.
/// Written apart from `TeachFinder` and `TeachWords` and using nothing of theirs: a mistake there is not repeated here.
/// A sentence no rule below can read is a fault too, so a new way of saying something needs a rule.
public struct TeachCheck {
    // MARK: The notes, read again from the score

    struct Strike { var bar: Int; var onset: Rational; var notes: [ScoreNote]; var length: Rational
        var midis: [Int] { notes.map(\.midi) }
        var single: ScoreNote? { notes.count == 1 ? notes[0] : nil }
        var isLow: Bool { notes.count == 1 || notes.count == 2 && midis[1] - midis[0] == 12 }
    }
    let score: Score
    let struck: [Hand: [[Strike]]]
    let sounding: [Hand: [Set<String>]]

    /// The names over a song made from chords, in order.
    let printed: [(at: ScorePosition, name: String)]

    init(score: Score, printed: [ScorePosition: HarmonyLabel] = [:]) {
        self.score = score
        self.printed = printed.map { at, h in
            let bass = h.bassStep.map { "/" + $0.letter + SpelledPitch.accidentalText(h.bassAlter) } ?? ""
            return (at, h.rootStep.letter + SpelledPitch.accidentalText(h.rootAlter) + h.text + bass)
        }
            .sorted { ($0.at.measureIndex, $0.at.onset) < ($1.at.measureIndex, $1.at.onset) }
        var struck: [Hand: [[Strike]]] = [:], sounding: [Hand: [Set<String>]] = [:]
        for hand in [Hand.right, .left] {
            var bars: [[Strike]] = [], all: [Set<String>] = []
            for m in score.measures.indices {
                let notes = score.notes.filter { $0.measureIndex == m && $0.hand == hand && !$0.isGrace }
                all.append(Set(notes.map { "\($0.onset.n)/\($0.onset.d) \($0.midi) \($0.duration.n)/\($0.duration.d) \($0.isAttack)" }))
                let times = Set(notes.filter(\.isAttack).map(\.onset)).sorted()
                bars.append(times.map { t in
                    let here = notes.filter { $0.isAttack && $0.onset == t }
                    var one: [Int: ScoreNote] = [:]
                    for n in here where one[n.midi] == nil || one[n.midi]!.finger == nil && n.finger != nil { one[n.midi] = n }
                    return Strike(bar: m, onset: t, notes: one.values.sorted { $0.midi < $1.midi }, length: here.map(\.duration).max()!)
                })
            }
            struck[hand] = bars; sounding[hand] = all
        }
        self.struck = struck; self.sounding = sounding
    }

    static func place(_ n: ScoreNote) -> Int { n.pitch.octave * 7 + n.pitch.step.rawValue }
    static func isWhite(_ midi: Int) -> Bool { [0, 2, 4, 5, 7, 9, 11].contains((midi % 12 + 12) % 12) }
    static func pc(_ midi: Int) -> Int { (midi % 12 + 12) % 12 }

    func bars(_ h: Hand, _ r: ClosedRange<Int>) -> [Int] { r.filter { !struck[h]![$0].isEmpty } }
    func strikes(_ h: Hand, _ b: [Int]) -> [Strike] { b.flatMap { struck[h]![$0] } }
    func same(_ h: Hand?, _ a: Int, _ b: Int) -> Bool {
        guard let h else { return same(.right, a, b) && same(.left, a, b) }
        return moments(h, a) == moments(h, b)
    }
    /// What the hand does in a bar: which keys go down, and when.
    func moments(_ h: Hand, _ b: Int) -> [String] { struck[h]![b].map { "\($0.onset.n)/\($0.onset.d) \($0.midis)" } }

    // MARK: Is there an earlier bar like it?

    /// How this bar is like that one, in the checker's own words; nil when it is not.
    func likeness(_ h: Hand, _ a: Int, _ b: Int) -> String? {
        let p = struck[h]![a], q = struck[h]![b]
        if p.isEmpty || q.isEmpty { return nil }
        if same(h, a, b) { return "again" }
        guard p.map(\.onset) == q.map(\.onset), q.count > 2 else { return nil }
        let lows = q.map { $0.midis[0] }
        if Set(q.map(\.midis)).count > 1 {
            if let w = steps(p, q) { return w }
            let single = { (s: [Strike]) in s.allSatisfy { $0.single != nil } }, octave = { (s: [Strike]) in s.allSatisfy { $0.notes.count == 2 && $0.midis[1] - $0.midis[0] == 12 } }
            if octave(p), single(q) {
                if p.map({ $0.midis[0] }) == lows { return "with only the lower note of each octave" }
                if p.map({ $0.midis[1] }) == lows { return "with only the higher note of each octave" }
            }
            if single(p), octave(q), p.map({ $0.midis[0] }) == lows || p.map({ $0.midis[0] }) == q.map({ $0.midis[1] }) { return "now in octaves" }
        }
        let d = q.indices.filter { p[$0].midis != q[$0].midis }
        guard d.count == 1, p[d[0]].notes.count == q[d[0]].notes.count else { return nil }
        let gone = p[d[0]].notes.filter { !q[d[0]].midis.contains($0.midi) }, came = q[d[0]].notes.filter { !p[d[0]].midis.contains($0.midi) }
        guard gone.count == 1 else { return nil }
        if d[0] == q.count - 1 { return "but ends on \(came[0].pitch.name)" }
        guard q.count > 3 else { return nil }
        return gone[0].pitch.name == came[0].pitch.name ? "but with one note an octave \(came[0].midi > gone[0].midi ? "higher" : "lower")" : "but with \(came[0].pitch.name) in place of \(gone[0].pitch.name)"
    }
    /// "one step higher": every key as far from the other's, by white keys. An octave only when it is one exactly.
    func steps(_ p: [Strike], _ q: [Strike]) -> String? {
        guard p.count == q.count, zip(p, q).allSatisfy({ $0.onset == $1.onset && $0.notes.count == $1.notes.count }) else { return nil }
        let pairs = zip(p, q).flatMap { zip($0.notes, $1.notes) }
        let far = Set(pairs.map { TeachCheck.place($1) - TeachCheck.place($0) }), exact = Set(pairs.map { $1.midi - $0.midi })
        guard far.count == 1, let f = far.first, f != 0 else { return nil }
        let way = f > 0 ? "higher" : "lower"
        if abs(f) >= 7 { return exact == [12] || exact == [-12] ? "an octave \(way)" : exact == [24] || exact == [-24] ? "two octaves \(way)" : nil }
        return abs(f) == 1 ? "one step \(way)" : "\(["", "", "two", "three", "four", "five", "six"][abs(f)]) steps \(way)"
    }
    /// The bar begins with the notes that bar begins with, as they are ("") or moved: three or more and half of it at least.
    func startsLike(_ h: Hand, _ a: Int, _ b: Int) -> String? {
        let p = struck[h]![a], q = struck[h]![b]
        var found: String?
        for n in 3...max(3, min(p.count, q.count)) where n <= min(p.count, q.count) && 2 * n >= q.count {
            let x = Array(p.prefix(n)), y = Array(q.prefix(n))
            guard Set(y.map(\.midis)).count > 1 else { continue }
            if zip(x, y).allSatisfy({ $0.onset == $1.onset && $0.midis == $1.midis }) { found = "" } else if let s = steps(x, y) { found = s }
        }
        return found
    }
    func isLikeEarlier(_ h: Hand, _ b: Int) -> Bool { (0..<b).contains { likeness(h, $0, b) != nil } }
    /// The bars of a card like no earlier one.
    func newBars(_ h: Hand, _ r: ClosedRange<Int>) -> [Int] { bars(h, r).filter { !isLikeEarlier(h, $0) } }

    /// Something a teacher would point at, though the card says there is nothing. Nil when there is indeed nothing.
    func missed(_ h: Hand, _ r: ClosedRange<Int>) -> String? {
        for b in bars(h, r) {
            let name = score.measures[b].number, s = struck[h]![b], t = s.compactMap { $0.single?.midi }
            for a in 0..<b {
                if let l = likeness(h, a, b), s.count > 1 { return "bar \(name) is bar \(score.measures[a].number), \(l)" }
                if let l = startsLike(h, a, b), l.isEmpty || a == b - 1 { return "bar \(name) starts like bar \(score.measures[a].number)" }
            }
            guard t.count == s.count else { continue }
            if t.count > 3, t[0] != t[1], t.indices.allSatisfy({ t[$0] == t[$0 % 2] }) { return "bar \(name) goes back and forth" }
            if t.count == 2 || t.count == 3, abs(t[t.count - 1] - t[t.count - 2]) == 12 { return "bar \(name) ends with a note and its octave" }
        }
        return chordOfEachBar(h, bars(h, r), nil) ? "only notes of each bar's chord" : nil
    }
    /// Every bar's notes, both hands together, are one plain chord; `names`: these ones, in order, each once while it lasts.
    func chordOfEachBar(_ h: Hand, _ b: [Int], _ names: [String]?) -> Bool {
        let other: Hand = h == .right ? .left : .right
        guard b.count > 2, b.filter({ struck[h]![$0].count > 2 }).count * 2 >= b.count else { return false }
        var at: Set<Int> = [-1]
        for bar in b {
            let mine = struck[h]![bar], all = mine + struck[other]![bar]
            guard !struck[other]![bar].isEmpty, Set(mine.flatMap(\.midis)).count > 1, Set(all.flatMap(\.midis).map(TeachCheck.pc)).count > 2 else { return false }
            let is_ = { (n: String) in TeachCheck.isChord(all, n) }
            guard let names else {
                guard "C C♯ D E♭ E F F♯ G A♭ A B♭ B".split(separator: " ").contains(where: { r in ["", "m", "7", "dim"].contains { is_(r + $0) } }) else { return false }
                continue
            }
            at = Set(at.flatMap { i in [i, i + 1].filter { $0 >= 0 && $0 < names.count && is_(names[$0]) } })
            if at.isEmpty { return false }
        }
        return names == nil || at.contains(names!.count - 1)
    }

    // MARK: Reading words

    static let numbers = ["no": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12]
    static func number(_ w: String) -> Int { numbers[w.lowercased()] ?? Int(w) ?? -1 }
    static func times(_ w: String) -> Int { w == "once" ? 1 : w == "twice" ? 2 : number(w.replacingOccurrences(of: " times", with: "")) }
    static func finger(_ w: String) -> Int { w == "thumb" ? 1 : w == "little finger" ? 5 : Int(w.suffix(1)) ?? -1 }
    /// "A, F, C and G", "F, C and back to F", "G, then C" → the names in order.
    static func names(_ text: String) -> [String] {
        var t = text
        for (a, b) in [(" and back to ", ", "), (", then ", ", "), (" and ", ", ")] { t = t.replacingOccurrences(of: a, with: b) }
        return t.components(separatedBy: ", ").map { $0.trimmingCharacters(in: .whitespaces) }
    }
    /// "bars 2, 5 and 9–12", "the opening notes and bar 1" → places in the score. Empty when a bar is not there.
    func barList(_ text: String) -> [Int] {
        var t = text.prefix(1).lowercased() + text.dropFirst(), out: [Int] = []
        if t.hasPrefix("the opening notes") {
            guard score.measures.first?.isPickup == true else { return [] }
            out.append(0); t = String(t.dropFirst("the opening notes".count))
            if t.hasPrefix(" and ") { t = String(t.dropFirst(5)) } else { return t.isEmpty ? out : [] }
        }
        t = t.replacingOccurrences(of: "bars ", with: "").replacingOccurrences(of: "bar ", with: "").replacingOccurrences(of: " and ", with: ", ")
        for piece in t.components(separatedBy: ", ") {
            let ends = piece.components(separatedBy: "–").compactMap { n in score.measures.firstIndex { $0.number == n && !$0.isPickup } }
            guard let a = ends.first, let b = ends.last, a <= b, ends.count == piece.components(separatedBy: "–").count else { return [] }
            // In order, none twice.
            if let last = out.last, a <= last { return [] }
            out += Array(a...b)
        }
        return out
    }

    /// Every list of bars a sentence names is a real one, and the bars it is about (those it begins with) are among the
    /// card's own. "Bars 1–4 again, but bar 8 is new" begins with the earlier ones.
    func barsAreReal(_ text: String, _ about: ClosedRange<Int>) -> Bool {
        let one = "[0-9X][0-9A-Za-z]*", list = "[Bb]ars? \(one)(?:–\(one))?(?:(?:, | and )\(one)(?:–\(one))?)*"
        var at = text.startIndex
        while let r = text.range(of: list, options: .regularExpression, range: at..<text.endIndex) {
            let named = barList(String(text[r]))
            if named.isEmpty { return false }
            let begins = r.lowerBound == text.startIndex || text[..<r.lowerBound] == "In "
            if begins, !text[r.upperBound...].hasPrefix(" again"), !named.allSatisfy(about.contains) { return false }
            at = r.upperBound
        }
        return true
    }

    // MARK: Does a name fit what is played?

    static let chordTones: [String: [Int]] = [
        "": [0, 4, 7], "m": [0, 3, 7], "dim": [0, 3, 6], "aug": [0, 4, 8], "7": [0, 4, 7, 10], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "m7♭5": [0, 3, 6, 10],
        "dim7": [0, 3, 6, 9], "sus4": [0, 5, 7], "sus2": [0, 2, 7], "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "add9": [0, 2, 4, 7], "madd9": [0, 2, 3, 7], "9": [0, 2, 4, 7, 10],
        "7sus4": [0, 5, 7, 10], "maj9": [0, 2, 4, 7, 11], "m9": [0, 2, 3, 7, 10], "5": [0, 7], "+": [0, 4, 8]
    ]
    static func root(_ name: String) -> (Int, String)? {
        guard let f = name.first, let base = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11][String(f)] else { return nil }
        var alter = 0, rest = name.dropFirst()
        while let c = rest.first, c == "♯" || c == "♭" { alter += c == "♯" ? 1 : -1; rest = rest.dropFirst() }
        return (pc(base + alter), String(rest))
    }
    static func isChord(_ s: [Strike], _ name: String) -> Bool {
        let parts = name.components(separatedBy: "/")
        guard let (r, suffix) = root(parts[0]), let tones = chordTones[suffix] else { return false }
        var allowed = Set(tones.map { ($0 + r) % 12 })
        if parts.count == 2, let (b, _) = root(parts[1]) { allowed.insert(b) }
        let played = Set(s.flatMap(\.midis).map(pc))
        // The root and the note that makes it more than a plain chord have to be there: C, E and G are not C7.
        let needs = Set([r] + tones.filter { ![0, 2, 3, 4, 6, 7, 8].contains($0) || suffix.contains("9") && $0 == 2 || suffix.hasPrefix("sus") }.map { ($0 + r) % 12 })
        return played.count >= min(3, allowed.count) && played.isSubset(of: allowed) && needs.isSubset(of: played)
    }
    /// Two keys (or a chord without a name) called by the lowest.
    static func isPlace(_ s: [Strike], _ name: String) -> Bool {
        guard let low = s.flatMap(\.notes).min(by: { $0.midi < $1.midi }), low.pitch.name == name else { return false }
        return Set(s.flatMap(\.midis)).count <= 6
    }
    static func isKey(_ s: [Strike], _ name: String) -> Bool { !s.isEmpty && Set(s.flatMap(\.midis)).count == 1 && s[0].notes[0].pitch.name == name }
    func fits(_ s: [Strike], _ name: String, _ noun: String?) -> Bool {
        let isChord = { (s: [Strike], name: String) in self.named(s, name) ?? TeachCheck.isChord(s, name) }, isKey = TeachCheck.isKey, isPlace = TeachCheck.isPlace
        switch noun {
        case "chord": return isChord(s, name)
        case "note": return isKey(s, name)
        default: return isChord(s, name) || isPlace(s, name) || isKey(s, name)
        }
    }

    func over(_ s: Strike) -> String? { printed.last { $0.at.measureIndex < s.bar || $0.at.measureIndex == s.bar && $0.at.onset <= s.onset }?.name }
    /// In a song made from chords the name is the one printed over these notes, and the notes are only a part of it.
    func named(_ s: [Strike], _ name: String) -> Bool? {
        guard !printed.isEmpty, let first = s.first else { return nil }
        return over(first) == name && Set(s.flatMap(\.midis)).count >= 2
    }

    /// How far a bar has been cut into stretches, and the name (or names) it took.
    struct Cut<Last: Hashable>: Hashable { var to: Int; var last: Last }
    /// From each moment of a bar and for each name, where a stretch with that name may end. Looked up once: a bar with 64
    /// moments can be cut in four in 40,000 ways, and trying each took a minute.
    func stretches(_ s: [Strike], _ labels: [String], _ noun: String?) -> [[[Int]]] {
        s.indices.map { from in labels.map { l in ((from + 1)...s.count).filter { fits(Array(s[from..<$0]), l, noun) } } }
    }

    /// The bars can be cut into stretches, in order, that are these names and nothing else. `whole`: a name for each bar.
    func inOrder(_ h: Hand, _ b: [Int], _ labels: [String], noun: String? = nil, whole: Bool = false) -> Bool {
        if whole { return b.count == labels.count && zip(b, labels).allSatisfy { fits(struck[h]![$0], $1, noun) } }
        var at: Set<Int> = [-1]   // the name in force after the bars so far
        for bar in b {
            let s = struck[h]![bar]
            var next: Set<Int> = []
            // Up to four stretches in a bar: after each, where the bar has got to and the name in force there.
            let ends = stretches(s, labels, noun)
            var here = Set(at.map { Cut(to: 0, last: $0) })
            for part in 0...4 {
                next.formUnion(here.filter { $0.to == s.count }.map(\.last))
                guard part < 4 else { break }
                here = Set(here.filter { $0.to < s.count }.flatMap { c in
                    (part == 0 ? [c.last, c.last + 1] : [c.last + 1]).filter(labels.indices.contains).flatMap { l in ends[c.to][l].map { Cut(to: $0, last: l) } }
                })
            }
            at = next
        }
        return at.contains(labels.count - 1)
    }
    /// Every bar is made of these and no other, and each is used.
    func madeOf(_ h: Hand, _ b: [Int], _ labels: [String], noun: String?) -> Bool {
        // The names used so far, for every way of reading the bars.
        var used: Set<Set<String>> = [[]]
        for bar in b {
            let s = struck[h]![bar]
            var ways: Set<Set<String>> = []
            let ends = stretches(s, labels, noun)
            var here: Set<Cut<Set<String>>> = [Cut(to: 0, last: [])]
            for part in 0...4 {
                ways.formUnion(here.filter { $0.to == s.count }.map(\.last))
                guard part < 4 else { break }
                here = Set(here.filter { $0.to < s.count }.flatMap { c in
                    labels.indices.flatMap { l in ends[c.to][l].map { Cut(to: $0, last: c.last.union([labels[l]])) } }
                })
            }
            used = Set(used.flatMap { u in ways.map(u.union) })
        }
        return used.contains(Set(labels))
    }

    // MARK: Movements

    func moves(_ s: [Strike], _ words: String, length: Rational) -> Bool {
        let w = words.lowercased()
        if let g = TeachCheck.match("^(.+), (twice|\\w+ times) in a bar$", w), !w.hasPrefix("one key") {
            // So many equal parts of the bar, each the same movement at the same moments.
            let n = TeachCheck.times(g[2])
            // The same keys round and round.
            if s.count % n == 0, n > 1, s.indices.allSatisfy({ s[$0].midis == s[$0 % (s.count / n)].midis }), moves(Array(s.prefix(s.count / n)), g[1], length: .zero) { return true }
            let part = length * Rational(1, Int64(n))
            let parts = (0..<n).map { i in s.filter { $0.onset >= part * Rational(Int64(i)) && $0.onset < part * Rational(Int64(i + 1)) } }
            return parts.enumerated().allSatisfy { i, p in p.first?.onset == part * Rational(Int64(i)) && moves(p, g[1], length: part) && p.map { $0.onset - p[0].onset } == parts[0].map { $0.onset - parts[0][0].onset } }
        }
        let singles = s.compactMap { $0.single?.midi }, allSingle = singles.count == s.count
        if w == "two keys, back and forth" { return allSingle && s.count >= 4 && s.count % 2 == 0 && Set(singles).count == 2 && zip(singles, singles.dropFirst()).allSatisfy { $0 != $1 } }
        if w.hasPrefix("a low note, then ") {
            guard let low = s.first, low.isLow, s.count >= 2 else { return false }
            let chords = s.dropFirst()
            guard chords.allSatisfy({ $0.notes.count >= 2 && !$0.isLow && $0.midis == chords.first!.midis }), chords.first!.midis[0] >= low.midis[0], chords.first!.midis.last! > low.midis.last! else { return false }
            return w == "a low note, then a chord" ? chords.count == 1 : w.hasPrefix("a low note, then the chord ") && chords.count == TeachCheck.times(String(w.dropFirst("a low note, then the chord ".count)))
        }
        if let r = w.range(of: " keys, one after the other, ") {
            let up = w[r.upperBound...] == "upwards"
            return allSingle && s.count == TeachCheck.number(String(w[..<r.lowerBound])) && zip(singles, singles.dropFirst()).allSatisfy { up ? $1 > $0 : $1 < $0 }
        }
        if w.hasPrefix("each chord ") { return s.count == TeachCheck.times(String(w.dropFirst(11))) && s.allSatisfy { $0.notes.count >= 2 && $0.midis == s[0].midis } }
        if w.hasPrefix("one key, "), w.hasSuffix(" in a bar") { return allSingle && Set(singles).count == 1 && s.count == TeachCheck.times(String(w.dropFirst(9).dropLast(9))) }
        let heights = w.components(separatedBy: ", ").map { ["low": 0, "middle": 1, "high": 2][$0] ?? -1 }
        if !heights.contains(-1) {
            let keys = Set(singles).sorted()
            return allSingle && keys.count == 3 && singles.map { keys.firstIndex(of: $0)! } == heights
        }
        return false
    }
    static func isMove(_ t: String) -> Bool {
        let w = t.lowercased()
        return w.hasPrefix("two keys, back") || w.hasPrefix("a low note, then") || w.contains(" keys, one after the other, ") || w.hasPrefix("each chord ") || w.hasPrefix("one key, ")
            || ["low, ", "middle, ", "high, "].contains { w.hasPrefix($0) }
    }
    func moving(_ h: Hand, _ b: [Int], _ words: String) -> [Int] { b.filter { moves(struck[h]![$0], words, length: score.measures[$0].length) } }

    // MARK: Tunes

    func tune(_ h: Hand, _ b: [Int]) -> [(bar: Int, note: ScoreNote)]? {
        let s = strikes(h, b)
        return s.allSatisfy { $0.single != nil } && !s.isEmpty ? s.map { ($0.bar, $0.single!) } : nil
    }
    /// Notes in a row that go to the next key each time, five or more: where each starts, first and last key, how many.
    func walks(_ h: Hand, _ b: [Int]) -> [(bar: Int, from: ScoreNote, to: ScoreNote, count: Int)] {
        guard let t = tune(h, b) else { return [] }
        var out: [(bar: Int, from: ScoreNote, to: ScoreNote, count: Int)] = [], i = 0
        while i < t.count - 1 {
            let way = TeachCheck.place(t[i + 1].note) - TeachCheck.place(t[i].note)
            var j = i + 1
            if abs(way) == 1 { while j + 1 < t.count, TeachCheck.place(t[j + 1].note) - TeachCheck.place(t[j].note) == way { j += 1 } }
            if abs(way) == 1, j - i >= 4 { out.append((t[i].bar, t[i].note, t[j].note, j - i + 1)) }
            i = j
        }
        return out
    }
    /// The longest stretch of two keys in turn, by names.
    func rocking(_ h: Hand, _ b: [Int], _ x: String, _ y: String) -> Bool {
        guard let t = tune(h, b) else { return false }
        for i in t.indices {
            var j = i
            while j + 1 < t.count, t[j + 1].note.midi != t[j].note.midi, j == i || t[j + 1].note.midi == t[j - 1].note.midi { j += 1 }
            if j - i >= 3, Set([t[i].note.pitch.name, t[i + 1].note.pitch.name]) == [x, y], abs(TeachCheck.place(t[i].note) - TeachCheck.place(t[i + 1].note)) == 1,
               Set(t[i...j].map(\.bar)) == Set(b) { return true }
        }
        return false
    }
    func top(_ h: Hand, _ b: Int) -> ScoreNote { struck[h]![b].flatMap(\.notes).max { $0.midi < $1.midi }! }
    func beats(_ h: Hand, _ b: Int) -> [String] { struck[h]![b].map { "\($0.onset.n)/\($0.onset.d) \($0.length.n)/\($0.length.d)" } }
    func hasRhythm(_ h: Hand, _ b: [Int], _ words: String) -> Bool {
        // "a long note, a quick one, then two steady ones"
        var want: [String] = []
        for p in words.replacingOccurrences(of: ", then ", with: ", ").components(separatedBy: ", ") {
            let w = p.components(separatedBy: " ")
            guard w.count == 3, (w[0] == "a" ? ["one", "note"] : ["ones", "notes"]).contains(w[2]) else { return false }
            want += Array(repeating: w[1], count: w[0] == "a" ? 1 : TeachCheck.number(w[0]))
        }
        return b.allSatisfy { bar in
            let t = score.measures[bar].time, beat = t.beatType == 8 && t.beats % 3 == 0 && t.beats > 3 ? Rational(3, 8) : Rational(1, t.beatType)
            return struck[h]![bar].map { $0.length == beat ? "steady" : $0.length > beat ? "long" : "quick" } == want
        }
    }

    // MARK: The rules

    /// What a sentence is about.
    struct About {
        var hand: Hand?
        var bars: ClosedRange<Int>
        /// The boxes shown with it, themselves checked against the notes.
        var strip: [TeachCell] = []
        /// Everything else on the card: a title may leave the exceptions to it.
        var others: [String] = []
        var labels: [String] { strip.filter { !$0.isRest }.map(\.label).reduce(into: []) { if $0.last != $1 { $0.append($1) } } }
        var isShapes: Bool { !strip.isEmpty && strip.allSatisfy { $0.isRest || $0.shape != nil } }
    }

    typealias Rule = (pattern: NSRegularExpression, says: (TeachCheck, About, [String]) -> Bool)

    /// {B} bars, {K} a key, {C} a chord or place, {P} several of them, {N} a number, {T} so many times, {H} a hand, {W} so far away, {X} anything.
    static func rule(_ text: String, _ says: @escaping (TeachCheck, About, [String]) -> Bool) -> Rule {
        var p = NSRegularExpression.escapedPattern(for: text)
        let number = "one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|[0-9]+"
        let label = "[A-G][^ ,.;:]*"
        let run = "[0-9X][0-9A-Za-z]*(?:–[0-9X][0-9A-Za-z]*)?"
        let some: String = "\(run)(?:, \(run))*(?: and \(run))?"
        var parts: [(String, String)] = [("K", "([A-G][♯♭𝄪]*)"), ("C", "(\(label))"), ("H", "(right|left)"), ("X", "(.+?)"), ("N", "((?i:\(number)))")]
        parts.append(("B", "((?:[Tt]he opening notes(?: and )?)?(?:[Bb]ars? \(some))?)"))
        parts.append(("P", "(\(label)(?:(?:, then |, | and back to | and )\(label))*)"))
        parts.append(("T", "(once|twice|(?:\(number)) times)"))
        parts.append(("W", "((?:an octave|two octaves|one step|(?:\(number)) steps) (?:higher|lower))"))
        for (k, v) in parts { p = p.replacingOccurrences(of: "\\{\(k)\\}", with: v) }
        // [a|b] a choice, kept.
        p = p.replacingOccurrences(of: "\\<", with: "<").replacingOccurrences(of: "\\>", with: ">")
        p = p.replacingOccurrences(of: "<", with: "(").replacingOccurrences(of: ">", with: ")").replacingOccurrences(of: "\\|", with: "|").replacingOccurrences(of: ")\\?", with: ")?")
        return (try! NSRegularExpression(pattern: "^" + p + "$"), says)
    }

    static func hand(_ w: String) -> Hand { w == "right" ? .right : .left }
    static func noun(_ w: String) -> String { w.hasSuffix("s") ? String(w.dropLast()) : w }

    static let titles: [Rule] = titlesRules()
    static func titlesRules() -> [Rule] {
        var all: [Rule] = []
        all.append(rule("One note at a time<, step by step>?") { c, a, m in
            guard let h = a.hand else { return false }
            var s = c.strikes(h, c.bars(h, a.bars))
            if m[1].isEmpty { return s.allSatisfy { $0.single != nil } }
            if let f = s.first, f.notes.count >= 3 { s.removeFirst() }
            return s.count >= 4 && s.allSatisfy { $0.single != nil } && zip(s, s.dropFirst()).allSatisfy { abs(place($0.single!) - place($1.single!)) == 1 }
        })
        all.append(rule("One <chord|note> all the way") { c, a, m in
            guard let h = a.hand, let l = a.labels.first, a.labels.count == 1 else { return false }
            return c.bars(h, a.bars).allSatisfy { c.fits(c.struck[h]![$0], l, m[1]) }
        })
        // "Down three steps, up one, and again": from the first note on, always so far one way and so far the other.
        all.append(rule("<Down|Up> {N} <step|steps>, <up|down> {N}, <and again|{T}>") { c, a, m in
            guard let h = a.hand, let t = c.tune(h, c.bars(h, a.bars)), m[1].lowercased() != m[4] else { return false }
            let first = number(m[2]) * (m[1] == "Up" ? 1 : -1), second = number(m[5]) * (m[4] == "up" ? 1 : -1), rounds = m[6] == "and again" ? 2 : times(m[6])
            let by = zip(t, t.dropFirst()).map { place($1.note) - place($0.note) }
            guard rounds >= 2, by.count >= rounds * 2 else { return false }
            let more = by.count >= rounds * 2 + 2 && by[rounds * 2] == first && by[rounds * 2 + 1] == second
            return !more && (0..<(rounds * 2)).allSatisfy { by[$0] == ($0 % 2 == 0 ? first : second) } && (rounds * 2 + 1) * 5 >= t.count * 3
        })
        all.append(rule("The same keys all the way") { c, a, _ in
            guard let h = a.hand else { return false }
            return Set(c.bars(h, a.bars).map { Set(c.struck[h]![$0].flatMap(\.midis)) }).count == 1
        })
        all.append(rule("{N} <chords|notes|places><, back and forth|, there and back|, one in each bar>?") { c, a, m in
            guard let h = a.hand, a.isShapes else { return false }
            let boxes = a.strip.filter { !$0.isRest }, l = a.labels, n = number(m[1])
            guard Set(l).count == n, boxes.allSatisfy({ b in c.fits(c.struck[h]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }, b.label, m[2] == "places" ? nil : noun(m[2])) }) else { return false }
            switch m[3] {
            case ", back and forth": return n == 2 && l.count >= 4
            case ", there and back": return n == 2 && l.count == 3
            case ", one in each bar": return boxes.count == c.bars(h, a.bars).count && l.count == boxes.count
            default: return true
            }
        })
        all.append(rule("{K} and {K}, {T}") { c, a, m in
            let n = times(m[3]), unit = [m[1], m[2]]
            return a.labels.count >= 2 * n && (0..<(2 * n)).allSatisfy { a.labels[$0] == unit[$0 % 2] } && (a.labels.count < 2 * n + 2 || Array(a.labels[(2 * n)..<(2 * n + 2)]) != unit)
        })
        all.append(rule("{N} <chords|notes|places>, {T} round") { _, a, m in
            let n = times(m[3]), l = a.labels
            // A round may use a chord twice, so its length is tried.
            func comes(_ size: Int, _ rounds: Int) -> Bool {
                let all = size * rounds
                return l.count >= all && (0..<all).allSatisfy { i in l[i] == l[i % size] }
            }
            for size in 2...8 where comes(size, n) && !comes(size, n + 1) && Set(l.prefix(size)).count == number(m[1]) { return true }
            return false
        })
        all.append(rule("{N} keys, one finger each") { c, a, m in c.sideBySide(a, number(m[1]), fingers: true) })
        all.append(rule("{N} keys side by side") { c, a, m in c.sideBySide(a, number(m[1]), fingers: false) })
        all.append(rule("{N} bars, <played twice|then again with a new end>") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.bars(h, a.bars), n = number(m[1])
            guard b.count == 2 * n else { return false }
            let equal = (0..<n).map { c.same(h, b[$0], b[n + $0]) }
            return m[2] == "played twice" ? !equal.contains(false) : equal.dropLast().allSatisfy { $0 } && equal.last == false
        })
        all.append(rule("One bar, again and again") { c, a, _ in a.hand.map { h in let b = c.bars(h, a.bars); return b.count >= 2 && b.allSatisfy { c.same(h, $0, b[0]) } } ?? false })
        all.append(rule("<One bar|Two bars>, then the same, {W}") { c, a, m in
            guard let h = a.hand else { return false }
            let n = m[1] == "One bar" ? 1 : 2
            return a.bars.contains { s in s + 2 * n - 1 <= a.bars.upperBound && (s..<(s + n)).allSatisfy { x in c.steps(c.struck[h]![x], c.struck[h]![x + n]) == m[2] } }
        })
        all.append(rule("A walk <up|down> {N} keys") { c, a, m in
            let w = a.hand.map { c.walks($0, c.bars($0, a.bars)) } ?? []
            return w.count == 1 && w[0].count == number(m[2]) && (w[0].to.midi > w[0].from.midi) == (m[1] == "up")
        })
        all.append(rule("{N} walks< up| down>?<, >?<{N} keys each>?") { c, a, m in
            let w = a.hand.map { c.walks($0, c.bars($0, a.bars)) } ?? []
            guard w.count == number(m[1]) else { return false }
            if !m[2].isEmpty, !w.allSatisfy({ ($0.to.midi > $0.from.midi) == (m[2] == " up") }) { return false }
            return m[4].isEmpty || w.allSatisfy { $0.count == number(m[5]) }
        })
        all.append(rule("A tune that only steps") { c, a, _ in (a.hand.flatMap { c.tune($0, c.bars($0, a.bars)) }).map { t in zip(t, t.dropFirst()).allSatisfy { abs(place($0.note) - place($1.note)) <= 1 } } ?? false })
        all.append(rule("Nearly all steps") { c, a, _ in (a.hand.flatMap { c.tune($0, c.bars($0, a.bars)) }).map { t in zip(t, t.dropFirst()).filter { abs(place($0.note) - place($1.note)) > 1 }.count * 6 <= t.count } ?? false })
        all.append(rule("<Even notes|One rhythm> <all the way|in {B}>") { c, a, m in
            guard let h = a.hand else { return false }
            let all = m[2] == "all the way", b = all ? c.bars(h, a.bars) : c.barList(m[3])
            guard b.count >= 3, b.allSatisfy(a.bars.contains), b.allSatisfy({ c.beats(h, $0) == c.beats(h, b[0]) && !c.struck[h]![$0].isEmpty }) else { return false }
            return m[1] == "One rhythm" || Set(c.struck[h]![b[0]].map(\.length)).count == 1
        })
        all.append(rule("Three notes <up|down> at the end of {B}") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.barList(m[2])
            return !b.isEmpty && b.allSatisfy { bar in
                let n = c.struck[h]![bar].suffix(3).compactMap { $0.single?.midi }
                return n.count == 3 && (m[1] == "up" ? n[0] < n[1] && n[1] < n[2] : n[0] > n[1] && n[1] > n[2])
            }
        })
        all.append(rule("A tune that <climbs|comes down>") { c, a, m in
            guard let h = a.hand else { return false }
            let t = c.bars(h, a.bars).filter { !c.score.measures[$0].isPickup }.map { c.top(h, $0).midi }
            guard t.count >= 3, t.first != t.last else { return false }
            return zip(t, t.dropFirst()).allSatisfy { m[1] == "climbs" ? $1 >= $0 : $1 <= $0 }
        })
        all.append(rule("Octaves all the way") { c, a, _ in a.hand.map { h in c.strikes(h, c.bars(h, a.bars)).allSatisfy { $0.midis.last! - $0.midis[0] == 12 } } ?? false })
        all.append(rule("One key changes at a time") { c, a, _ in c.oneKey(a) })
        all.append(rule("The lowest note walks <up|down>") { c, a, m in
            guard let h = a.hand, a.isShapes else { return false }
            let low = a.strip.filter { !$0.isRest }.map { b in c.struck[h]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }.flatMap(\.midis).min()! }.reduce(into: [Int]()) { if $0.last != $1 { $0.append($1) } }
            return low.count >= 4 && zip(low, low.dropFirst()).allSatisfy { m[1] == "up" ? (1...2).contains($1 - $0) : (1...2).contains($0 - $1) }
        })
        all.append(rule("Only {N} <note|notes|chord|chords>") { c, a, m in
            guard let h = a.hand else { return false }
            let s = c.strikes(h, c.bars(h, a.bars))
            return s.count == number(m[1]) && (m[2].hasPrefix("note") ? s.allSatisfy { $0.single != nil } : s.contains { $0.notes.count > 1 })
        })
        all.append(rule("You know all of this") { c, a, _ in a.hand.map { h in c.bars(h, a.bars).allSatisfy { b in (0..<a.bars.lowerBound).contains { c.same(h, $0, b) } } } ?? false })
        all.append(rule("Only {B} <is|are> new") { c, a, m in
            guard let h = a.hand else { return false }
            let new = c.newBars(h, a.bars)
            return !new.isEmpty && c.barList(m[1]) == new
        })
        all.append(rule("Every bar here is like an earlier one") { c, a, _ in a.hand.map { c.newBars($0, a.bars).isEmpty } ?? false })
        all.append(rule("Only notes of each bar's chord") { c, a, _ in a.hand.map { c.chordOfEachBar($0, c.bars($0, a.bars), nil) } ?? false })
        all.append(rule("One shape, {T}") { c, a, m in
            // The line under it says which bars, when it is not all of them.
            guard let h = a.hand else { return false }
            var b: [Int] = []
            var way = ""
            for l in a.others { if let g = match("^(Bars .+) are one shape, each time (.+)\\.$", l) { b = c.barList(g[1]); way = g[2] } }
            return b.count > 2 && b.count == times(m[1]) && zip(b, b.dropFirst()).allSatisfy { c.steps(c.struck[h]![$0], c.struck[h]![$1]) == way }
        })
        // A sentence of its own can head a card too.
        all.append(rule("<Bar|Bars|In bar|In bars> {X}") { c, a, m in
            for r in ties { if let g = read(r, m[0] + "."), r.says(c, a, g) { return true } }
            return false
        })
        all.append(rule("{B} again, <but {B} <is|are> new|with a change in every bar>") { c, a, m in
            let there = c.barList(m[1])
            guard there.count == a.bars.count, there.last! < a.bars.lowerBound else { return false }
            let new = zip(there, a.bars).filter { !c.same(nil, $0, $1) }.map(\.1)
            return m[3].isEmpty ? new.count == a.bars.count : c.barList(m[3]) == new
        })
        // Nothing to say is a claim too.
        all.append(rule("No simple pattern here") { c, a, _ in
            if let h = a.hand { return c.missed(h, a.bars) == nil }
            return c.missed(.right, a.bars) == nil && c.missed(.left, a.bars) == nil
        })
        all.append(rule("<Two bars|One bar> at a time") { c, a, m in
            guard m[1] == "Two bars" ? a.bars.count > 2 : a.bars.count == 2 else { return false }
            if let h = a.hand { return c.missed(h, a.bars) == nil }
            return c.missed(.right, a.bars) == nil && c.missed(.left, a.bars) == nil
        })
        // A movement of some of the bars, which it names: all that have it.
        all.append(rule("{B}: {X}") { c, a, m in
            guard let h = a.hand else { return false }
            let first = String(m[2].prefix(1)).uppercased() + m[2].dropFirst()
            return isMove(first) && c.barList(m[1]).count >= 2 && c.moving(h, c.bars(h, a.bars), first) == c.barList(m[1])
        })
        // A movement heads the card when most bars have it, or when a line says which.
        all.append(rule("{X}") { c, a, m in
            guard isMove(m[1]), let h = a.hand else { return false }
            let b = c.bars(h, a.bars), n = c.moving(h, b, m[1]).count
            if n * 10 >= b.count * 7 { return true }
            if m[1] == "Two keys, back and forth", c.tune(h, b).map({ t in t.indices.contains { i in i + 3 < t.count && t[i].note.midi == t[i + 2].note.midi && t[i + 1].note.midi == t[i + 3].note.midi && t[i].note.midi != t[i + 1].note.midi } }) ?? false { return true }
            return n >= 2 && a.others.contains { $0.contains("ars ") && ($0.contains(" go ") || $0.hasPrefix("Low key, ") || $0.hasPrefix("High key, ")) }
        })
        return all
    }

    /// What a bar has to do with another, or is made of: a line, or a heading without its stop.
    static let ties: [Rule] = tiesRules()
    static func tiesRules() -> [Rule] {
        var all: [Rule] = []
        all.append(rule("{B} <is|are|are both|are all> {B} again<, and {B} <is|are|are both|are all> {B}>?.") { c, a, m in
            func ok(_ x: String, _ how: String, _ y: String) -> Bool {
                let p = c.barList(x), q = c.barList(y)
                if how == "are both" || how == "are all" { return p.count == (how == "are both" ? 2 : max(3, p.count)) && q.count == 1 && p.allSatisfy { q[0] < $0 && c.same(a.hand, q[0], $0) } }
                return !p.isEmpty && p.count == q.count && zip(p, q).allSatisfy { $1 < $0 && c.same(a.hand, $1, $0) }
            }
            return ok(m[1], m[2], m[3]) && (m[4].isEmpty || ok(m[5], m[6], m[7]))
        })
        all.append(rule("{B} <is|are> {B} again, {X}.") { c, a, m in
            let p = c.barList(m[1]), q = c.barList(m[3])
            guard let h = a.hand, !p.isEmpty, p.count == q.count else { return false }
            return zip(p, q).allSatisfy { $1 < $0 && c.likeness(h, $1, $0) == m[4] }
        })
        all.append(rule("{B} starts like {B}<, {W}>?.") { c, a, m in
            guard let h = a.hand, let p = c.barList(m[1]).first, let q = c.barList(m[2]).first else { return false }
            return q < p && c.startsLike(h, q, p) == m[4] && c.likeness(h, q, p) == nil
        })
        all.append(rule("{B} are one shape, each time {W}.") { c, a, m in
            let b = c.barList(m[1])
            guard let h = a.hand, b.count > 2 else { return false }
            return zip(b, b.dropFirst()).allSatisfy { $1 == $0 + 1 && c.steps(c.struck[h]![$0], c.struck[h]![$1]) == m[2] }
        })
        all.append(rule("{B} start alike<, each bar {W}>?.") { c, a, m in
            let b = c.barList(m[1])
            guard let h = a.hand, b.count > 2 else { return false }
            return zip(b, b.dropFirst()).allSatisfy { $1 == $0 + 1 && c.startsLike(h, $0, $1) == m[3] }
        })
        all.append(rule("{B}: {K} and {K}, back and forth.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.barList(m[1])
            return !b.isEmpty && b.allSatisfy { x in
                let s = c.struck[h]![x], n = s.compactMap { $0.single?.pitch.name }
                return n.count == s.count && n.count > 3 && n.indices.allSatisfy { n[$0] == m[2 + $0 % 2] } && Set(s.flatMap(\.midis)).count == 2
            }
        })
        all.append(rule("{B} <ends|end> with a note and its octave <above|below>: {P}.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.barList(m[1]), far = m[3] == "above" ? 12 : -12
            func last(_ x: Int) -> String? {
                let s = c.struck[h]![x]
                guard s.count == 2 || s.count == 3, let p = s[s.count - 2].single, let q = s[s.count - 1].single, s[0].single != nil, q.midi - p.midi == far else { return nil }
                return q.pitch.name
            }
            return !b.isEmpty && b.compactMap(last) == names(m[4]) && b.count == names(m[4]).count
        })
        all.append(rule("In {B}: two notes in each bar, <low, then higher|high, then lower>.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.barList(m[1]), up = m[2] == "low, then higher"
            func isPair(_ x: Int) -> Bool {
                let s = c.struck[h]![x]
                guard s.count == 2, let p = s[0].single, let q = s[1].single, p.midi != q.midi else { return false }
                return (q.midi > p.midi) == up
            }
            return b.count > 1 && b == a.bars.filter(isPair)
        })
        return all
    }

    static let lines: [Rule] = linesRules()
    static func linesRules() -> [Rule] {
        var all: [Rule] = ties
        all.append(rule("The chords: {P}.") { c, a, m in a.hand.map { c.chordOfEachBar($0, c.bars($0, a.bars), names(m[1])) } ?? false })
        all.append(rule("The chord is {C} all the way.") { c, a, m in a.hand.map { c.chordOfEachBar($0, c.bars($0, a.bars), [m[1]]) } ?? false })
        all.append(rule("Take these bars <one|two> at a time<, one hand and then the other>?.") { _, a, m in (a.hand == nil) == !m[2].isEmpty && (m[1] == "two" ? a.bars.count > 2 : a.bars.count == 2) })
        // Shapes in order.
        all.append(rule("It is {C} <in every bar|all the way>.") { c, a, m in a.hand.map { h in c.bars(h, a.bars).allSatisfy { c.fits(c.struck[h]![$0], m[1], nil) } } ?? false })
        all.append(rule("It is {K} in {B}<, held into {B}>?.") { c, a, m in
            guard let h = a.hand, let b = c.barList(m[2]).first else { return false }
            let s = c.strikes(h, c.bars(h, a.bars))
            guard s.count == 1, s[0].bar == b, s[0].single?.pitch.name == m[1] else { return false }
            guard !m[3].isEmpty else { return !(c.score.notes.contains { $0.hand == h && $0.measureIndex == b + 1 && a.bars.contains(b + 1) && !$0.isAttack && !$0.isGrace && $0.midi == s[0].midis[0] }) }
            return c.barList(m[4]).first.map { to in ((b + 1)...to).allSatisfy { x in c.score.notes.contains { $0.hand == h && $0.measureIndex == x && !$0.isAttack && $0.midi == s[0].midis[0] } } } ?? false
        })
        all.append(rule("<First |In order: |One or two in each bar: |The chords in order: |The notes in order: |The places in order: |Always in this order: |One chord in each bar: |One place in each bar: >{P}.") { c, a, m in
            guard let h = a.hand else { return false }
            let l = names(m[2]), b = c.bars(h, a.bars)
            let noun = m[1].contains("chord") ? "chord" : m[1].contains("notes") ? "note" : nil
            switch m[1] {
            case "Always in this order: ":
                return a.labels.count % l.count == 0 && a.labels.count >= 2 * l.count && a.labels.indices.allSatisfy { a.labels[$0] == l[$0 % l.count] } && c.inOrder(h, b, a.labels)
            case "One or two in each bar: ":
                let n = b.map { c.struck[h]![$0].map(\.midis).reduce(into: [[Int]]()) { if $0.last != $1 { $0.append($1) } }.count }
                return Set(n) == [1, 2] && c.inOrder(h, b, l, noun: "note")
            case "One chord in each bar: ", "One place in each bar: ": return c.inOrder(h, b, l, noun: noun, whole: true)
            default: return c.inOrder(h, b, l, noun: noun)
            }
        })
        all.append(rule("Always in this order: {P}; then, at the end, {P}.") { c, a, m in
            let unit = names(m[1]), rest = names(m[2]), n = (a.labels.count - rest.count) / unit.count
            guard let h = a.hand, n >= 2 else { return false }
            return c.inOrder(h, c.bars(h, a.bars), (0..<n).flatMap { _ in unit } + rest)
        })
        all.append(rule("At the end come {P}.") { c, a, m in let l = names(m[1]); return a.labels.count > l.count && Array(a.labels.suffix(l.count)) == l })
        all.append(rule("{C}, then {C}, one in each bar.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.bars(h, a.bars)
            return c.inOrder(h, b, b.indices.map { $0 % 2 == 0 ? m[1] : m[2] }, whole: true)
        })
        all.append(rule("{C}, {C} and back to {C}.") { c, a, m in a.hand.map { c.inOrder($0, c.bars($0, a.bars), Array(m[1...3])) } ?? false })
        all.append(rule("One in each bar, but both in {B}.") { c, a, m in
            guard let h = a.hand else { return false }
            let two = c.barList(m[1])
            return Set(a.labels).count == 2 && c.bars(h, a.bars).allSatisfy { b in Set(a.strip.filter { $0.bar == b }.map(\.label)).count == (two.contains(b) ? 2 : 1) }
        })
        all.append(rule("Both in every bar, {C} first<; only {B} starts with {C}>?.") { c, a, m in
            guard let h = a.hand else { return false }
            let other = m[2].isEmpty ? [] : c.barList(m[3])
            return Set(a.labels).count == 2 && c.bars(h, a.bars).allSatisfy { b in
                let l = a.strip.filter { $0.bar == b }.map(\.label)
                return Set(l).count == 2 && l[0] == (other.contains(b) ? m[4] : m[1])
            } && (m[2].isEmpty || other.count == 1)
        })
        all.append(rule("Two <chords|places>, back and forth: {C} and {C}.") { c, a, m in
            guard let h = a.hand else { return false }
            return a.labels.count >= 4 && a.labels.indices.allSatisfy { a.labels[$0] == m[2 + $0 % 2] } && c.inOrder(h, c.bars(h, a.bars), a.labels, noun: m[1] == "chords" ? "chord" : nil)
        })
        all.append(rule("Each one is played {T}.") { c, a, m in a.hand.map { h in c.bars(h, a.bars).allSatisfy { b in let s = c.struck[h]![b]; return s.count == times(m[1]) && s.allSatisfy { $0.midis == s[0].midis } } } ?? false })
        all.append(rule("<It is {C}, >?{X} in every bar.") { c, a, m in
            guard let h = a.hand, times(m[3].lowercased()) > 0 else { return false }
            let b = c.bars(h, a.bars), first = c.struck[h]![b[0]][0].midis
            return b.allSatisfy { bar in
                let s = c.struck[h]![bar]
                return s.count == times(m[3].lowercased()) && s.allSatisfy { $0.midis == s[0].midis } && (m[1].isEmpty ? s[0].midis == first : c.fits(s, m[2], nil))
            }
        })
        all.append(rule("<A|Two|Three|Four|Five|Six|Seven|Eight|Nine|Ten|Eleven|Twelve> <long|steady|quick> <note|notes>, {X}.") { c, a, m in
            // Under a title that says which bars.
            guard let h = a.hand, let title = a.others.first else { return false }
            let b = title.hasSuffix("all the way") ? c.bars(h, a.bars) : c.barList(title.components(separatedBy: " in ").last!)
            return !b.isEmpty && c.hasRhythm(h, b, "\(m[1].lowercased()) \(m[2]) \(m[3]), \(m[4])")
        })
        all.append(rule("{X}; then {X}.") { c, a, m in
            guard let h = a.hand, let g = match("^Three notes (up|down) at the end of (.+)$", a.others.first ?? "") else { return false }
            let b = c.barList(g[2]), said = (m[1] + "; then " + m[2]).components(separatedBy: "; then ").map { $0.components(separatedBy: ", ") }
            return b.count == said.count && zip(b, said).allSatisfy { bar, want in c.struck[h]![bar].suffix(3).compactMap { $0.single?.pitch.name } == want }
        })
        all.append(rule("The lowest note walks <up|down>.") { c, a, m in titles.contains { r in read(r, "The lowest note walks \(m[1])").map { r.says(c, a, $0) } ?? false } })
        // Movements.
        all.append(rule("<Low key, high key|High key, low key>, {T} in <every bar|{B}>.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = m[3] == "every bar" ? c.bars(h, a.bars) : c.barList(m[4])
            return !b.isEmpty && b.allSatisfy { bar in
                let s = c.struck[h]![bar].compactMap { $0.single?.midi }
                return s.count == 2 * times(m[2]) && s.count == c.struck[h]![bar].count && c.moves(c.struck[h]![bar], "two keys, back and forth", length: .zero) && (s[0] < s[1]) == (m[1] == "Low key, high key")
            }
        })
        all.append(rule("{B}< go|:> {X}.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.barList(m[1])
            guard !b.isEmpty, b.allSatisfy(a.bars.contains) else { return false }
            let words = m[3] == "like that" ? a.others[0] : m[3]
            // And no other bar here does, or the sentence hides it.
            return c.moving(h, c.bars(h, a.bars), words) == b
        })
        // Bars that come back.
        all.append(rule("{B} are {B} again, but {B} <is|are> new.") { c, a, m in
            let p = c.barList(m[1]), q = c.barList(m[2]), new = c.barList(m[3])
            return !p.isEmpty && p.count == q.count && zip(p, q).filter { !c.same(a.hand, $0, $1) }.map(\.0) == new
        })
        all.append(rule("{B} have the tune of {B}.") { c, _, m in let p = c.barList(m[1]), q = c.barList(m[2]); return !p.isEmpty && p.count == q.count && zip(p, q).allSatisfy { c.same(.right, $0, $1) } })
        all.append(rule("The {H} hand plays {B} again: nothing new.") { c, a, m in let q = c.barList(m[2]); return q.count == a.bars.count && zip(q, a.bars).allSatisfy { $0 < $1 && c.same(hand(m[1]), $0, $1) } })
        all.append(rule("Learn {B} and you know them all.") { c, a, m in a.hand.map { h in c.bars(h, a.bars).allSatisfy { c.same(h, $0, c.barList(m[1])[0]) } } ?? false })
        all.append(rule("The {H} hand ends on {K} this time, not {K}.") { c, a, m in
            // The bars the title compares with.
            guard let was = a.others.first.map({ c.barList(String($0.prefix { $0 != " " }) + " " + ($0.components(separatedBy: " ").dropFirst().first ?? "")) })?.last else { return false }
            let h = hand(m[1])
            return c.struck[h]![a.bars.upperBound].last?.notes.last?.pitch.name == m[2] && c.struck[h]![was].last?.notes.last?.pitch.name == m[3]
        })
        all.append(rule("In {B} the {H} hand rests.") { c, _, m in c.barList(m[1]).allSatisfy { c.struck[hand(m[2])]![$0].isEmpty } })
        all.append(rule("In {B} the {H} hand plays {P}: the other way round from {B}.") { c, _, m in
            let h = hand(m[2]), l = names(m[3])
            return c.inOrder(h, c.barList(m[1]), l) && c.inOrder(h, c.barList(m[4]), l.reversed())
        })
        all.append(rule("In {B} the {H} hand plays {P}, where {B} has {P}.") { c, _, m in c.inOrder(hand(m[2]), c.barList(m[1]), names(m[3])) && c.inOrder(hand(m[2]), c.barList(m[4]), names(m[5])) })
        // Tunes.
        all.append(rule("Thumb on {K}, little finger on {K}<; only {B} leaves them, for {X}>?.") { c, a, m in
            guard let h = a.hand, let t = c.tune(h, c.bars(h, a.bars)) else { return false }
            let out = m[3].isEmpty ? [] : c.barList(m[4])
            let inside = t.filter { !out.contains($0.bar) }
            guard Set(inside.filter { $0.note.finger == 1 }.map(\.note.pitch.name)) == [m[1]], Set(inside.filter { $0.note.finger == 5 }.map(\.note.pitch.name)) == [m[2]] else { return false }
            let ends = inside.filter { $0.note.finger == 1 || $0.note.finger == 5 }.map(\.note)
            return c.leaves(t, ends.min { $0.midi < $1.midi }!, ends.max { $0.midi < $1.midi }!, out, m[5])
        })
        all.append(rule("They go from {K} to {K}<; only {B} leaves them, for {X}>?.") { c, a, m in
            guard let h = a.hand, let t = c.tune(h, c.bars(h, a.bars)) else { return false }
            let out = m[3].isEmpty ? [] : c.barList(m[4])
            // The pair of keys of these names that the tune stays in.
            for low in t where low.note.pitch.name == m[1] { for high in t where high.note.pitch.name == m[2] && high.note.midi > low.note.midi && place(high.note) - place(low.note) <= 4 {
                if c.leaves(t, low.note, high.note, out, m[5]) { return true }
            } }
            return false
        })
        all.append(rule("It starts on {X}, {X}.") { c, a, m in a.hand.map { c.shape($0, a.bars, m[1], m[2]) } ?? false })
        all.append(rule("<It|A walk> starts in {B}, from {K} <up|down> to {K}.") { c, a, m in
            guard let h = a.hand, let b = c.barList(m[2]).first else { return false }
            let w = c.walks(h, c.bars(h, a.bars))
            return w.count == 1 && w[0].bar == b && w[0].from.pitch.name == m[3] && w[0].to.pitch.name == m[5] && (w[0].to.midi > w[0].from.midi) == (m[4] == "up")
        })
        all.append(rule("The first starts in {B}, from {K} <up|down> to {K}; the second in {B}, from {K} <up|down> to {K}.") { c, a, m in
            guard let h = a.hand else { return false }
            let w = c.walks(h, c.bars(h, a.bars))
            return w.count == 2 && [0, 1].allSatisfy { i in
                let g = Array(m[(1 + 4 * i)...(4 + 4 * i)])
                return c.barList(g[0]) == [w[i].bar] && w[i].from.pitch.name == g[1] && w[i].to.pitch.name == g[3] && (w[i].to.midi > w[i].from.midi) == (g[2] == "up")
            }
        })
        all.append(rule("{X} to {K}.") { c, a, m in
            // "G up to D, C up to G and E down to A."
            guard let h = a.hand else { return false }
            let all = (m[1] + " to " + m[2]).replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", ").map { $0.components(separatedBy: " ") }
            let w = c.walks(h, c.bars(h, a.bars))
            return all.count == w.count && zip(all, w).allSatisfy { t, r in t.count == 4 && t[0] == r.from.pitch.name && t[3] == r.to.pitch.name && (t[1] == "up") == (r.to.midi > r.from.midi) }
        })
        all.append(rule("<Every bar has|{B} have> the same rhythm<: {X}>?.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = m[1] == "Every bar has" ? c.bars(h, a.bars) : c.barList(m[2])
            return b.count >= 2 && b.allSatisfy { c.beats(h, $0) == c.beats(h, b[0]) && !c.struck[h]![$0].isEmpty } && (m[3].isEmpty || c.hasRhythm(h, b, m[4]))
        })
        all.append(rule("{N}< notes>? in <every bar|each of these bars>, all the same length.") { c, a, m in
            guard let h = a.hand else { return false }
            var b = c.bars(h, a.bars)
            if m[3] == "each of these bars" { b = a.others.first?.components(separatedBy: " in ").last.map { c.barList($0) } ?? [] }
            return !b.isEmpty && b.allSatisfy { c.struck[h]![$0].count == number(m[1]) } && Set(c.strikes(h, b).map(\.length)).count == 1
        })
        all.append(rule("{K} and {K}, side by side, in {B}.") { c, a, m in a.hand.map { c.rocking($0, c.barList(m[3]), m[1], m[2]) } ?? false })
        all.append(rule("In {B} it goes back and forth between {K} and {K}.") { c, a, m in a.hand.map { c.rocking($0, c.barList(m[1]), m[2], m[3]) } ?? false })
        all.append(rule("{B} end with three notes going <up|down>: {X}.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.barList(m[1]), g = m[3].components(separatedBy: "; then ").map { $0.components(separatedBy: ", ") }
            return b.count == g.count && !b.isEmpty && zip(b, g).allSatisfy { bar, want in
                let n = c.struck[h]![bar].suffix(3).compactMap(\.single)
                return n.map(\.pitch.name) == want && zip(n, n.dropFirst()).allSatisfy { ($1.midi > $0.midi) == (m[2] == "up") }
            }
        })
        all.append(rule("The highest note of each bar: {P}.") { c, a, m in a.hand.map { h in c.bars(h, a.bars).filter { !c.score.measures[$0].isPickup }.map { c.top(h, $0).pitch.name } == names(m[1]) } ?? false })
        all.append(rule("Every move is to the same key or the one beside it.") { c, a, _ in (a.hand.flatMap { c.tune($0, c.bars($0, a.bars)) }).map { t in zip(t, t.dropFirst()).allSatisfy { abs(place($0.note) - place($1.note)) <= 1 } } ?? false })
        all.append(rule("It skips keys only {T}: {X}.") { c, a, m in
            guard let t = a.hand.flatMap({ c.tune($0, c.bars($0, a.bars)) }) else { return false }
            let skips = zip(t, t.dropFirst()).filter { abs(place($0.note) - place($1.note)) > 1 }
            let said = m[2].components(separatedBy: " and from ").map { $0.replacingOccurrences(of: "from ", with: "").replacingOccurrences(of: "the opening notes", with: "the-opening-notes").replacingOccurrences(of: "in bar ", with: "in bar-").components(separatedBy: " ") }
            return skips.count == times(m[1]) && said.count == skips.count && zip(said, skips).allSatisfy { w, s in
                w.count == 6 && w[0] == s.0.note.pitch.name && w[3] == s.1.note.pitch.name && (w[1] == "up") == (s.1.note.midi > s.0.note.midi) && c.barList(w[5].replacingOccurrences(of: "-", with: " ")) == [s.1.bar]
            }
        })
        all.append(rule("One hand, and then the other.") { _, a, _ in a.hand == nil })
        all.append(rule("Where the music says {X}, it is this {X}, with {X} at the bottom.") { c, a, m in
            guard let h = a.hand, m[1] == "\(m[2])/\(m[3])" else { return false }
            return a.strip.contains { b in b.label == m[2] && c.struck[h]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }.flatMap(\.notes).min { $0.midi < $1.midi }?.pitch.name == m[3] }
        })
        all.append(rule("<After the first chord comes {X}. Then each note|Each one> is beside the last: {P}.") { c, a, m in
            guard let h = a.hand else { return false }
            var s = c.strikes(h, c.bars(h, a.bars)), said = names(m.last!)
            if m[1].hasPrefix("After") { guard s.count > 1, s[0].notes.count >= 3 else { return false }; s.removeFirst(); said.insert(m[2], at: 0) }
            let n = s.compactMap(\.single)
            return n.count == s.count && n.map(\.pitch.name) == said && zip(n, n.dropFirst()).allSatisfy { abs(place($0) - place($1)) == 1 }
        })
        // The notes of a line, by their names. What comes after them makes it the whole line; without it, the card's boxes do.
        all.append(rule("It goes {P}.< Then <come|comes> {P}.>?") { c, a, m in
            guard let h = a.hand, let t = c.tune(h, c.bars(h, a.bars)) else { return false }
            let said = m[1].components(separatedBy: ", ") + (m[2].isEmpty ? [] : names(m[4])), all = t.map(\.note.pitch.name)
            return m[2].isEmpty ? said.count >= 5 && Array(all.prefix(said.count)) == said && (said.count == all.count || said.count * 5 >= all.count * 3) : all == said
        })
        all.append(rule("Thumb and little finger always play the same note, an octave apart.") { c, a, _ in
            a.hand.map { h in c.strikes(h, c.bars(h, a.bars)).allSatisfy { s in s.midis.last! - s.midis[0] == 12 && Set([s.notes[0].finger, s.notes.last!.finger]) == [1, 5] } } ?? false
        })
        all.append(rule("From each chord to the next, only one key changes.") { c, a, _ in c.oneKey(a) })
        all.append(rule("The lowest note goes {P}.") { c, a, m in
            guard let h = a.hand else { return false }
            let low = a.strip.filter { !$0.isRest }.map { b in c.struck[h]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }.flatMap(\.notes).min { $0.midi < $1.midi }!.pitch.name }
            return low.reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } } == names(m[1])
        })
        // Both hands.
        all.append(rule("The left hand plays only on the first beat of each bar<, together with the right>?.") { c, a, m in
            a.bars.allSatisfy { b in c.struck[.left]![b].map(\.onset) == [.zero] || c.struck[.left]![b].isEmpty && c.struck[.right]![b].isEmpty } && (m[1].isEmpty || a.bars.allSatisfy { c.struck[.left]![$0].isEmpty || c.struck[.right]![$0].first?.onset == .zero })
        })
        all.append(rule("The left hand plays on the first beat of each bar, and once more in {B}.") { c, a, m in
            let more = c.barList(m[1])
            return !more.isEmpty && a.bars.allSatisfy { b in c.struck[.left]![b].first?.onset == .zero && c.struck[.left]![b].count == (more.contains(b) ? 2 : 1) }
        })
        all.append(rule("The left hand plays the note each chord is named after<, but not in {B}>?.") { c, a, m in
            let not = m[1].isEmpty ? [] : c.barList(m[2])
            return a.bars.allSatisfy { b in
                // A note played again is still the same note.
                let l = c.struck[.left]![b].reduce(into: [Strike]()) { if $0.last?.midis != $1.midis { $0.append($1) } }, r = c.struck[.right]![b]
                // Each low note with what the right hand plays until the next one.
                let ok = !l.isEmpty && l.allSatisfy { $0.single != nil } && l.indices.allSatisfy { i in
                    let from = l[i].onset, to = l[(i + 1)...].first?.onset ?? c.score.measures[b].length
                    if !c.printed.isEmpty { return c.over(l[i]).flatMap { TeachCheck.root($0) }?.0 == pc(l[i].midis[0]) }
                    let over = Set(r.filter { $0.onset >= from && $0.onset < to }.flatMap(\.midis).map(pc)), root = pc(l[i].midis[0])
                    return chordTones.values.contains { t in Set(t.map { ($0 + root) % 12 }) == over || over.count >= 3 && over.contains(root) && over.isSubset(of: Set(t.map { ($0 + root) % 12 })) }
                }
                return ok != not.contains(b)
            }
        })
        all.append(rule("Every right-hand note comes together with one in the left hand.") { c, a, _ in a.bars.allSatisfy { b in Set(c.struck[.right]![b].map(\.onset)).isSubset(of: c.struck[.left]![b].map(\.onset)) } })
        all.append(rule("Both hands always play at the same moment.") { c, a, _ in a.bars.allSatisfy { b in c.struck[.right]![b].map(\.onset) == c.struck[.left]![b].map(\.onset) } })
        all.append(rule("The hands take turns: left first, then right.") { c, a, _ in
            a.bars.allSatisfy { b in
                guard let l = c.struck[.left]![b].last, let r = c.struck[.right]![b].first(where: { $0.onset > .zero }) else { return false }
                return r.onset > l.onset
            }
        })
        all.append(rule("In {B} both hands play the same notes, an octave apart.") { c, _, m in
            let b = c.barList(m[1])
            return !b.isEmpty && b.allSatisfy { bar in
                let r = c.struck[.right]![bar], l = c.struck[.left]![bar]
                return !r.isEmpty && r.count == l.count && zip(r, l).allSatisfy { $0.onset == $1.onset && $0.midis == $1.midis.map { $0 + 12 } }
            }
        })
        return all
    }

    /// The first page: about the whole song.
    static let map: [Rule] = mapRules()
    static func mapRules() -> [Rule] {
        var all: [Rule] = []
        all.append(rule("Only one <chord|place|note>, {C}, all the way.") { c, a, m in a.hand.map { c.madeOf($0, c.bars($0, a.bars), [m[2]], noun: m[1] == "place" ? nil : m[1]) } ?? false })
        all.append(rule("Only {N} <chords|places|notes>, {P}.") { c, a, m in c.only(a, m[1], m[2], m[3]) })
        all.append(rule("Only two <chords|places|notes>, {C} and {C}, back and forth.") { c, a, m in c.only(a, "two", m[1], m[2] + " and " + m[3]) })
        all.append(rule("<Two keys, back and forth, in >?{N} <chords|places|notes>: {P}, {T} round<; then {P}>?.") { c, a, m in
            guard let h = a.hand else { return false }
            let b = c.bars(h, a.bars), unit = names(m[4])
            guard Set(unit).count == number(m[2]) else { return false }
            if !m[1].isEmpty, c.moving(h, b, "two keys, back and forth").count * 10 < b.count * 7 { return false }
            return c.inOrder(h, b, (0..<times(m[5])).flatMap { _ in unit } + (m[6].isEmpty ? [] : names(m[7])), noun: m[3] == "places" ? nil : noun(m[3]))
        })
        all.append(rule("{N} keys side by side, {K} to {K}<, one finger each>?<; only {B} leaves them>?.") { c, a, m in
            guard let h = a.hand, let t = c.tune(h, c.bars(h, a.bars)) else { return false }
            let out = m[5].isEmpty ? [] : c.barList(m[6])
            for low in t where low.note.pitch.name == m[2] {
                let inside = t.filter { place($0.note) >= place(low.note) && place($0.note) < place(low.note) + number(m[1]) }
                let outside = t.filter { n in !inside.contains { $0.bar == n.bar && $0.note.id == n.note.id } }
                guard Set(outside.map(\.bar)) == Set(out), let top = inside.max(by: { $0.note.midi < $1.note.midi }), top.note.pitch.name == m[3], place(top.note) - place(low.note) == number(m[1]) - 1,
                      Set(inside.map(\.note.midi)).count == number(m[1]) else { continue }
                if m[4].isEmpty { return true }
                let f = Dictionary(grouping: inside, by: \.note.midi).mapValues { Set($0.map(\.note.finger)) }
                return f.values.allSatisfy { $0.count == 1 && $0.first! != nil } && Set(f.values.map { $0.first! }).count == number(m[1])
            }
            return false
        })
        all.append(rule("Only notes of each bar's chord.") { c, a, _ in a.hand.map { c.chordOfEachBar($0, c.bars($0, a.bars), nil) } ?? false })
        all.append(rule("{B} come back<, as {B}| {T}>. Learn them once.") { c, _, m in
            let b = c.barList(m[1]), n = b.count
            guard n > 3 else { return false }
            if !m[3].isEmpty { let q = c.barList(m[3]); return q.count == n && q[0] > b.last! && zip(b, q).allSatisfy { c.same(nil, $0, $1) } }
            var at = b.last! + 1, times = 0
            while at + n <= c.score.measures.count { if (0..<n).allSatisfy({ c.same(nil, b[$0], at + $0) }) { times += 1; at += n } else { at += 1 } }
            return times == TeachCheck.times(m[4])
        })
        all.append(rule("Only {N} different bars; the rest come back.") { c, a, m in
            guard let h = a.hand else { return false }
            var seen: [Int] = []
            for b in c.bars(h, a.bars) where !c.score.measures[b].isPickup && !seen.contains(where: { c.same(h, $0, b) }) { seen.append(b) }
            return seen.count == number(m[1])
        })
        all.append(rule("{N} chords in all: {P}.") { c, _, m in
            let all = c.printed.map(\.name).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            return all == m[2].components(separatedBy: ", ") && all.count == number(m[1])
        })
        all.append(rule("It plays only in {B}.") { c, a, m in a.hand.map { c.bars($0, a.bars) == c.barList(m[1]) } ?? false })
        all.append(rule("{N} of its {N} parts come back or nearly come back.") { c, a, m in number(m[1]) < number(m[2]) })
        all.append(rule("{X} in <every bar|{N} of its {N} bars>.") { c, a, m in
            guard isMove(m[1]), let h = a.hand else { return false }
            let b = c.bars(h, a.bars), n = c.moving(h, b, m[1]).count
            return m[2] == "every bar" ? n == b.count : n == number(m[3]) && b.count == number(m[4])
        })
        return all
    }

    // MARK: Longer questions

    func only(_ a: About, _ n: String, _ noun: String, _ list: String) -> Bool {
        guard let h = a.hand else { return false }
        let l = TeachCheck.names(list)
        return l.count == TeachCheck.number(n) && madeOf(h, bars(h, a.bars), l, noun: noun == "places" ? nil : TeachCheck.noun(noun))
    }
    func oneKey(_ a: About) -> Bool {
        guard let h = a.hand else { return false }
        let s = strikes(h, bars(h, a.bars))
        return s.allSatisfy { $0.notes.count >= 3 } && zip(s, s.dropFirst()).allSatisfy { x, y in Set(x.midis) == Set(y.midis) || x.notes.count == y.notes.count && Set(x.midis).subtracting(y.midis).count == 1 }
    }
    /// So many keys side by side, all of them used; a note or two outside only when the card says so.
    func sideBySide(_ a: About, _ n: Int, fingers: Bool) -> Bool {
        guard let h = a.hand, let t = tune(h, bars(h, a.bars)) else { return false }
        let says = a.others.contains { $0.contains("; only ") }
        for low in Set(t.map { TeachCheck.place($0.note) }) {
            let inside = t.filter { (low..<(low + n)).contains(TeachCheck.place($0.note)) }
            guard Set(inside.map(\.note.midi)).count == n, inside.count == t.count || says && t.count - inside.count <= 2 else { continue }
            if !fingers { return true }
            let f = Dictionary(grouping: inside, by: \.note.midi).mapValues { Set($0.map(\.note.finger)) }
            if f.values.allSatisfy({ $0.count == 1 && $0.first! != nil }), Set(f.values.map { $0.first! }).count == n { return true }
        }
        return false
    }
    /// The tune stays between these keys, but in one bar, for exactly the notes named.
    func leaves(_ t: [(bar: Int, note: ScoreNote)], _ low: ScoreNote, _ high: ScoreNote, _ out: [Int], _ words: String) -> Bool {
        let outside = t.filter { TeachCheck.place($0.note) < TeachCheck.place(low) || TeachCheck.place($0.note) > TeachCheck.place(high) }
        guard Set(outside.map(\.bar)) == Set(out) else { return false }
        let said = words.isEmpty ? [] : words.components(separatedBy: " and ").flatMap { $0.components(separatedBy: ", ") }
        return said == outside.map { "a \($0.note.midi < low.midi ? "low" : "high") \($0.note.pitch.name)" }
    }
    /// "walks up to G, all the way down to C, up to E and ends on D".
    func shape(_ h: Hand, _ r: ClosedRange<Int>, _ first: String, _ words: String) -> Bool {
        guard let t = tune(h, bars(h, r)) else { return false }
        var line = t.map(\.note)
        line = line.enumerated().filter { $0.offset == 0 || line[$0.offset - 1].midi != $0.element.midi }.map(\.element)
        var turns = [line[0]]
        for i in 1..<line.count where i == line.count - 1 || (line[i].midi > line[i - 1].midi) != (line[i + 1].midi > line[i].midi) { turns.append(line[i]) }
        var w = words
        if w.hasPrefix("walks ") { guard zip(line, line.dropFirst()).allSatisfy({ abs(TeachCheck.place($0) - TeachCheck.place($1)) <= 1 }) else { return false } } else if !w.hasPrefix("goes ") { return false }
        w = String(w[w.index(after: w.firstIndex(of: " ")!)...]).replacingOccurrences(of: " and ", with: ", ")
        let legs = w.components(separatedBy: ", ")
        guard legs.count == turns.count - 1 else { return false }
        func named(_ n: ScoreNote, _ s: String) -> Bool {
            let twins = turns.filter { $0.pitch.name == n.pitch.name && $0.midi != n.midi }
            if twins.isEmpty { return s == n.pitch.name }
            return s == (twins.allSatisfy { $0.midi > n.midi } ? "the low " : "the high ") + n.pitch.name
        }
        guard named(turns[0], first) else { return false }
        let low = line.map(\.midi).min()!, high = line.map(\.midi).max()!
        for (i, leg) in legs.enumerated() {
            var l = leg
            let a = turns[i], b = turns[i + 1]
            if l.hasPrefix("ends on ") { guard i == legs.count - 1, named(b, String(l.dropFirst(8))) else { return false }; continue }
            if l.hasPrefix("all the way ") { guard Set([a.midi, b.midi]) == [low, high] else { return false }; l = String(l.dropFirst(12)) }
            let up = l.hasPrefix("up to ")
            guard up || l.hasPrefix("down to "), up == (b.midi > a.midi), named(b, String(l.dropFirst(up ? 6 : 8))) else { return false }
        }
        return true
    }

    // MARK: The trick

    /// The keys of a box with the finger each mostly has; of a low note and its chord, the chord alone if asked.
    func held(_ h: Hand, _ b: TeachCell, chordOnly: Bool) -> [Int: (finger: Int?, note: ScoreNote)] {
        var s = struck[h]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }
        if chordOnly { s = s.filter { !$0.isLow } }
        return Dictionary(grouping: s.flatMap(\.notes), by: \.midi).mapValues { all in
            let count = Dictionary(grouping: all.compactMap(\.finger)) { $0 }.mapValues(\.count)
            return (count.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key, all[0])
        }
    }

    func trick(_ text: String, _ a: About) -> Bool {
        guard let h = a.hand else { return false }
        let boxes = a.strip.filter { !$0.isRest }
        // Two changes in one breath are two tricks.
        if text.hasPrefix("From "), let r = text.range(of: ". From ") { return trick(String(text[..<r.lowerBound]) + ".", a) && trick("From " + text[r.upperBound...], a) }
        var t = text, from: String?, to: String?, chordOnly = false
        if let g = TeachCheck.match("^In the chord, (.*)$", t) { chordOnly = true; t = g[1] }
        if let g = TeachCheck.match("^[Ff]rom ([^ ]+) to ([^ ,]+), (.*)$", t) { from = g[1]; to = g[2]; t = g[3] }
        t = t.prefix(1).lowercased() + t.dropFirst()
        if let g = TeachCheck.match("^there (?:is|are) always (\\w+) white keys? between your two fingers\\. Keep the hand's shape and let it slide\\.$", t) {
            return boxes.allSatisfy { b in
                let k = held(h, b, chordOnly: chordOnly).keys.sorted()
                return k.count == 2 && ((k[0] + 1)..<k[1]).filter(TeachCheck.isWhite).count == TeachCheck.number(g[1])
            }
        }
        if let g = TeachCheck.match("^your (.+) stays on ([^ ]+) all the way\\.$", t) {
            let f = TeachCheck.finger(g[1])
            return boxes.allSatisfy { b in held(h, b, chordOnly: chordOnly).values.contains { $0.finger == f && $0.note.pitch.name == g[2] } }
        }
        let back = t.hasSuffix(", and then back.")
        if back { t = String(t.dropLast(16)) + "." }
        /// One change from these keys to those.
        func ok(_ x: [Int: (finger: Int?, note: ScoreNote)], _ y: [Int: (finger: Int?, note: ScoreNote)], turned: Bool) -> Bool {
            let (p, q) = turned ? (y, x) : (x, y)
            func by(_ k: [Int: (finger: Int?, note: ScoreNote)]) -> [Int: ScoreNote] { Dictionary(k.values.compactMap { v in v.finger.map { ($0, v.note) } }) { a, _ in a } }
            let old = by(p), new = by(q)
            func way(_ w: String, _ f: [Int]) -> Bool { f.allSatisfy { i in old[i] != nil && new[i] != nil && (new[i]!.midi > old[i]!.midi) == (w == "right" || w == "up") && new[i]!.midi != old[i]!.midi } }
            func far(_ f: [Int], _ n: Int) -> Bool { f.allSatisfy { abs(TeachCheck.place(new[$0]!) - TeachCheck.place(old[$0]!)) == n && TeachCheck.isWhite(new[$0]!.midi) && TeachCheck.isWhite(old[$0]!.midi) } }
            if let g = TeachCheck.match("^the whole hand moves (\\w+) keys? to the (right|left), with the same fingers\\.$", t) {
                let f = Array(old.keys)
                return old.count == p.count && new.count == q.count && Set(f) == Set(new.keys) && way(g[2], f) && far(f, TeachCheck.number(g[1]))
            }
            if let g = TeachCheck.match("^the (bottom|top) note stays, ([^ ]+)\\. The (?:other goes|(\\w+) (?:above|below) go) (up|down) to (.+)\\.$", t) {
                let a = p.keys.sorted(), b = q.keys.sorted(), bottom = g[1] == "bottom"
                guard a.count == b.count, (bottom ? a.first : a.last) == (bottom ? b.first : b.last), p[bottom ? a[0] : a.last!]!.note.pitch.name == g[2] else { return false }
                let o = bottom ? Array(a.dropFirst()) : Array(a.dropLast()), n = bottom ? Array(b.dropFirst()) : Array(b.dropLast())
                return n.map { q[$0]!.note.pitch.name } == TeachCheck.names(g[5]) && zip(o, n).allSatisfy { g[4] == "up" ? $1 > $0 : $1 < $0 } && (g[3].isEmpty ? n.count == 1 : n.count == TeachCheck.number(g[3]))
            }
            // "your thumb stays and the other two step to the left."
            if let g = TeachCheck.match("^your (thumb|little finger|finger \\d) stays and (?:the other two step|(thumb|little finger|finger \\d) steps) to the (right|left)\\.$", t) {
                let f = TeachCheck.finger(g[1])
                guard let k = old[f], new[f]?.midi == k.midi || q[k.midi] != nil, p.count == q.count, p.count == (g[2].isEmpty ? 3 : 2) || !g[2].isEmpty else { return false }
                let o = p.keys.filter { $0 != k.midi }.sorted(), n = q.keys.filter { $0 != k.midi }.sorted()
                return zip(o, n).allSatisfy { a, b in a == b && !g[2].isEmpty || a != b && (b > a) == (g[3] == "right") && abs(TeachCheck.place(q[b]!.note) - TeachCheck.place(p[a]!.note)) <= 2 } && o.count == n.count
            }
            // "your thumb stays on G. The other two fingers step one key to the left"
            guard let g = TeachCheck.match("^your (.+?) stays? on (.+?)\\. (The other \\w+ fingers|Your (?:thumb|little finger|finger \\d)) (.+)\\.$", t) else { return false }
            let stay = g[1].replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", ").map(TeachCheck.finger)
            guard zip(stay, TeachCheck.names(g[2])).allSatisfy({ f, n in old[f]?.pitch.name == n && old[f]?.midi == new[f]?.midi }), old.count == p.count, new.count == q.count, Set(old.keys) == Set(new.keys) else { return false }
            let move = old.keys.filter { old[$0]!.midi != new[$0]!.midi }.sorted()
            guard Set(stay).union(move) == Set(old.keys) else { return false }
            if g[3].hasPrefix("The other") { guard move.count == TeachCheck.number(g[3].components(separatedBy: " ")[2]) else { return false } } else { guard move == [TeachCheck.finger(String(g[3].dropFirst(5)))] else { return false } }
            if let s = TeachCheck.match("^steps? (\\w+) keys? to the (right|left)$", g[4]) { return way(s[2], move) && far(move, TeachCheck.number(s[1])) }
            func called(_ f: Int, _ n: String) -> Bool {
                let to = new[f]!
                if n == to.pitch.name { return true }
                // Low or high against the key of the same name that stays, or that another finger goes to.
                let others: [Int] = stay.map { old[$0]!.midi } + move.map { new[$0]!.midi }
                guard let twin = others.first(where: { $0 != to.midi && ($0 - to.midi) % 12 == 0 }) else { return false }
                return n == "the " + (to.midi < twin ? "low " : "high ") + to.pitch.name
            }
            if let s = TeachCheck.match("^move to the (right|left), to (.+)$", g[4]) {
                let to = s[2].replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", "), keys = move.sorted { new[$0]!.midi < new[$1]!.midi }
                return way(s[1], move) && to.count == keys.count && zip(keys, to).allSatisfy(called)
            }
            if let s = TeachCheck.match("^goes from ([^ ]+) (up|down) to (.+)$", g[4]) { return move.count == 1 && old[move[0]]!.pitch.name == s[1] && called(move[0], s[3]) && way(s[2], move) }
            return false
        }
        var forward = 0, backward = 0
        for (x, y) in zip(boxes, boxes.dropFirst()) where x.label != y.label {
            let a = held(h, x, chordOnly: chordOnly), b = held(h, y, chordOnly: chordOnly)
            if let from, let to {
                if x.label == from, y.label == to { guard ok(a, b, turned: false) else { return false }; forward += 1 }
                if back, x.label == to, y.label == from { guard ok(a, b, turned: true) else { return false }; backward += 1 }
            } else if forward == 0 || x.label == boxes[0].label { guard ok(a, b, turned: false) else { return false }; forward += 1 }
            else if back { guard ok(a, b, turned: true) else { return false }; backward += 1 }
        }
        return forward > 0 && (!back || backward > 0)
    }

    // MARK: Everything

    static func match(_ pattern: String, _ text: String) -> [String]? { read((try! NSRegularExpression(pattern: pattern), { _, _, _ in true }), text) }
    static func read(_ r: Rule, _ text: String) -> [String]? {
        guard let m = r.pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
    }
    /// Nil when it is true, else what is wrong.
    func judge(_ text: String, _ rules: [Rule], _ a: About) -> String? {
        var read = false
        if !barsAreReal(text, a.bars) { return "bars that are not there" }
        for r in rules { if let m = TeachCheck.read(r, text) { read = true; if r.says(self, a, m) { return nil } } }
        return read ? "not so" : "cannot be read"
    }

    /// A line of the map as the learner reads it: "Left hand: Only two chords, C and G, back and forth." One that names no
    /// hand is said of both, and is judged so.
    func shown(_ text: String, _ bars: ClosedRange<Int>) -> String? {
        let hand: Hand? = text.hasPrefix("Left hand: ") ? .left : text.hasPrefix("Right hand: ") ? .right : nil
        return judge(hand == nil ? text : String(text[text.range(of: ": ")!.upperBound...]), TeachCheck.map + TeachCheck.lines, About(hand: hand, bars: bars))
    }
    /// Where both hands are shown together, a sentence about one has to say which.
    static func unsaid(_ hand: Hand?, _ text: String) -> String? {
        guard let hand, !text.lowercased().contains(hand == .left ? "left" : "right") else { return nil }
        return "does not say which hand"
    }

    /// The boxes cover the bars once, in order, and each says what is played under it.
    func strip(_ cells: [TeachCell], _ hand: Hand, _ bars: ClosedRange<Int>) -> String? {
        var bar = bars.lowerBound, at = Rational.zero
        for b in cells {
            guard b.bar == bar, b.onset == at, b.end > b.onset else { return "the strip has a gap or an overlap in bar \(score.measures[min(b.bar, score.measures.count - 1)].number)" }
            at = b.end
            if at == score.measures[bar].length { bar += 1; at = .zero }
            let s = struck[hand]![b.bar].filter { $0.onset >= b.onset && $0.onset < b.end }
            let ok: Bool
            if s.isEmpty { ok = b.isRest && b.label == (sounding[hand]![b.bar].isEmpty ? "rest" : "held") }
            else if let shape = b.shape {
                ok = shape.label == b.label && Set(shape.keys.map(\.midi)) == Set(s.flatMap(\.midis)) && fits(s, b.label, shape.kind == .chord ? "chord" : shape.kind == .key ? "note" : nil)
            } else {
                let ends = [s.first!, s.last!].map { $0.notes.last!.pitch.name }
                // A tune by its ends; a bar that opens with a chord by that chord.
                let chord = (1...2).contains { n in s.count >= n && (n == 1 || s[0].isLow && s[1].notes.count > 1) && TeachCheck.isChord(Array(s.prefix(n)), b.label) }
                ok = chord || b.label == (ends[0] == ends[1] ? ends[0] : ends.joined(separator: " → "))
            }
            if !ok { return "the box “\(b.label)” in bar \(score.measures[b.bar].number)" }
        }
        return bar == bars.upperBound + 1 && at == .zero ? nil : "the strip stops early"
    }

    /// Every fault of a plan: sentences, strips, drills and steps.
    public static func faults(_ plan: TeachPlan, _ song: SongEntry, handSize: HandSize = .average) -> [TeachFault] {
        let c = TeachCheck(score: song.numberedScore(handSize: handSize), printed: song.printedNames), whole = 0...(song.score.measures.count - 1)
        var out: [TeachFault] = []
        // As the lessons' page and the song's page show them: the hand is read from the sentence, not from the plan.
        for l in plan.map + [plan.headline].compactMap({ $0 }) { if let why = c.shown(l.full, l.hand == nil ? whole : l.bars) { out.append(.init(lesson: nil, text: l.full, why: why)) } }
        let bars = song.score.measures.filter { !$0.isPickup }.count
        if ![ "It is \(bars) bars long.", "It is \(bars) bars long, but there is less to learn than that:"].contains(plan.intro) { out.append(.init(lesson: nil, text: plan.intro, why: "not so")) }
        let parts = [Hand.left, .right].flatMap { plan.ways[$0] ?? [] }
        for said in [parts.map(\.line), plan.lessons.flatMap { $0.steps.compactMap { $0.card?.move } }] {
            for l in said.filter({ $0.text.contains("the next keys are") }).dropFirst() { out.append(.init(lesson: nil, text: l.full, why: "said before")) }
        }
        // Of a song that was imported, the music shows no numbers the app has added, but the drawn hands use them.
        let moving = song.origin == .imported ? TeachCheck(score: ChordFingers.filled(song.score, size: handSize), printed: song.printedNames) : c
        for p in parts {
            if let why = moving.judgePart(p, plan) { out.append(.init(lesson: nil, text: p.line.full, why: why)) }
            if let r = p.route, !moving.marksAreReal(r, p.line.text) { out.append(.init(lesson: nil, text: p.line.full, why: "the picture is not so")) }
        }
        for lesson in plan.lessons {
            func bad(_ text: String, _ why: String) { out.append(.init(lesson: lesson.number, text: text, why: why)) }
            for step in lesson.steps {
                if let card = step.card {
                    let shown = card.hand ?? .left
                    if let why = c.strip(card.strip, shown, step.bars) { bad(card.title.text, why) }
                    let all = card.allLines.map(\.text)
                    if let r = card.route, !moving.marksAreReal(r, card.move?.text ?? "") { bad(card.move?.text ?? card.title.text, "the picture is not so") }
                    for l in card.allLines {
                        let about = About(hand: l.hand, bars: l.bars, strip: card.strip, others: [card.title.text] + all.filter { $0 != l.text && $0 != card.title.text })
                        if card.hand == nil, let why = TeachCheck.unsaid(l.hand, l.text) { bad(l.text, why) }
                        if l.kind == .move { if let why = moving.judgeMove(l.text, about) { bad(l.text, why) } }
                        else if l.kind == .trick { if !c.trick(l.text, about) { bad(l.text, "the trick is not so") } }
                        else if let why = c.judge(l.text, l.kind == .title ? titles : lines, about) { bad(l.text, why) }
                    }
                }
                if step.hand == .both, let l = step.line, let why = TeachCheck.unsaid(l.hand, l.text) { bad(l.text, why) }
                if let l = step.line, let why = c.judge(l.text, lines, About(hand: l.hand, bars: l.bars)) { bad(l.text, why) }
                if let id = step.songStep {
                    guard let s = song.steps.first(where: { $0.id == id }) else { bad(step.title, "no such step in the song"); continue }
                    if s.firstMeasure...s.lastMeasure != step.bars || s.hand != step.hand || s.mode != step.mode || s.tempoPercent != step.tempoPercent { bad(step.title, "not the song's step") }
                }
                if !step.drill.isEmpty {
                    let hand: Hand = step.hand == .right ? .right : .left
                    guard step.drill.count == step.drillBox.count, step.drillBox.allSatisfy(step.drillCells.indices.contains) else { bad(step.title, "keys without a box"); continue }
                    for (keys, i) in zip(step.drill, step.drillBox) {
                        let box = step.drillCells[i], k = (step.route == nil ? c : moving).held(hand, box, chordOnly: false)
                        if !keys.allSatisfy({ x in k[x.midi].map { $0.finger == x.finger } ?? false }) { bad(step.title, "a key or finger that is not in bar \(song.score.measures[box.bar].number)") }
                    }
                }
            }
            if let why = c.summary(lesson, plan) { bad(lesson.summary, why) }
            if let l = lesson.hardLine {
                // Its bars are in this lesson and on the hard parts' page.
                let b = match("^Hard spot: (.+)\\. The hard parts page takes it in small steps\\.$", l.text).map { c.barList($0[1]) } ?? []
                let part = HardParts.plan(for: song, handSize: handSize).parts.first { $0.id == lesson.hardPart }
                if b.isEmpty || !b.allSatisfy(lesson.bars.contains) || part.map({ Array($0.first...$0.last) }) != b { bad(l.text, "not so") }
            }
        }
        return out
    }

    /// The line under a lesson's name: made of its cards' own titles, which are checked, and of bars that come back.
    func summary(_ lesson: TeachLesson, _ plan: TeachPlan) -> String? {
        let fixed = ["What you know, put together.", "Everything joined up."]
        if fixed.contains(lesson.summary) || judge(lesson.summary, TeachCheck.lines, About(hand: nil, bars: lesson.bars)) == nil { return nil }
        let cards = lesson.steps.compactMap(\.card)
        func small(_ s: String) -> String { s.prefix(1).lowercased() + s.dropFirst() }
        if cards.contains(where: { $0.title.text + "." == lesson.summary }) { return nil }
        var hands: [Hand] = []
        for part in lesson.summary.components(separatedBy: ". ").map({ $0.hasSuffix(".") ? String($0.dropLast()) : $0 }) {
            if let g = TeachCheck.match("^(?:Then the (right|left)|(Right|Left) hand (?:first|only))(?:: (.+)|, in small pieces)$", part) {
                let h = TeachCheck.hand((g[1] + g[2]).lowercased())
                guard let card = cards.first(where: { $0.hand == h }) else { return "no card for that hand" }
                if g[3].isEmpty ? !card.isHonest : small(card.title.text) != small(g[3]) { return "not what the card says" }
                hands.append(h)
            } else if let g = TeachCheck.match("^Both hands: (.+)$", part) {
                guard cards.count == 2, cards.allSatisfy({ small($0.title.text) == small(g[1]) }) else { return "not what the cards say" }
            } else if let g = TeachCheck.match("^The (right|left) first$", part) { hands.append(TeachCheck.hand(g[1])) }
            else if let g = TeachCheck.match("^In small pieces, the (right|left) hand first$", part) {
                guard cards.allSatisfy(\.isHonest) else { return "not in small pieces" }
                hands.append(TeachCheck.hand(g[1]))
            } else if let g = TeachCheck.match("^The (right|left)(?: hand)? plays (bars? .+) again$", part) {
                let q = barList(g[2])
                guard q.count == lesson.bars.count, zip(q, lesson.bars).allSatisfy({ $0 < $1 && same(TeachCheck.hand(g[1]), $0, $1) }) else { return "not the same bars" }
            } else { return "cannot be read" }
        }
        // The hand it says comes first does.
        if let f = hands.first, let card = cards.first(where: { $0.hand != nil }), card.hand != f { return "the other hand comes first" }
        return nil
    }
}
