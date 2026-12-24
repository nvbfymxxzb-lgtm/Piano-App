import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// The notes made from a sheet, saved with it, so a later change to the rules never alters a song someone is learning.
/// Each part is kept once, in the app's compact notation, with the order they are played in.
public struct ChordNotes: Codable, Hashable, Sendable {
    /// One bar, each hand on its own: "[E4 G4 C5]:h [E4 G4 C5]" and "C2:h/5 G2/1".
    struct Bar: Hashable, Sendable { var right: String, left: String }
    /// A chord name and where it is printed, in eighth notes from the start of the bar. Nil is N.C.
    struct Name: Hashable, Sendable { var bar: Int, eighth: Int, chord: TypedChord? }
    struct Part: Hashable, Sendable { var name: String, bars: [Bar], names: [Name] }

    public var way: ChordWay
    public var beats: ChordSheet.Beats
    public var key: ChordKey
    /// Quarter notes a minute, as the score has it.
    public var tempo: Int
    var parts: [Part]
    var order: [Int]
    /// The song's last bar, held, when that is not what the pattern plays there.
    var ending: Bar?

    /// Every bar as played: which part it is from, and its notes.
    private var bars: [(part: Int, index: Int, bar: Bar)] {
        var out = order.flatMap { p in parts[p].bars.enumerated().map { (part: p, index: $0.offset, bar: $0.element) } }
        if let ending, !out.isEmpty { out[out.count - 1].bar = ending }
        return out
    }

    /// Where each part comes in the song: its name and bars.
    public var sections: [(name: String, bars: ClosedRange<Int>)] {
        var at = 0
        return order.compactMap { p in
            guard !parts[p].bars.isEmpty else { return nil }
            defer { at += parts[p].bars.count }
            return (parts[p].name, at...(at + parts[p].bars.count - 1))
        }
    }

    /// Tells one version of a song from another: the same notes at the same speed always give the same mark.
    var mark: String { ChordNotes.mark(bars.map { $0.bar.right + "|" + $0.bar.left } + ["\(tempo)", beats.rawValue]) }

    /// Eight letters that stand for a list of texts (FNV-1a, the same on every device and in every version).
    static func mark(_ texts: [String]) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for t in texts { for b in t.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }; h = (h ^ 10) &* 0x100_0000_01b3 }
        let s = String(UInt32(truncatingIfNeeded: h ^ (h >> 32)), radix: 16)
        return String(repeating: "0", count: 8 - s.count) + s
    }

    /// The song's first bars on their own.
    func opening(_ count: Int) -> ChordNotes? {
        var out = self
        let some = Array(bars.prefix(count))
        guard let first = order.first(where: { !parts[$0].bars.isEmpty }), !some.isEmpty else { return nil }
        // More than the first part has: the next one follows it.
        var names: [Name] = [], at = 0
        for p in order where at < count {
            names += parts[p].names.filter { at + $0.bar < count }.map { Name(bar: at + $0.bar, eighth: $0.eighth, chord: $0.chord) }
            at += parts[p].bars.count
        }
        out.parts = [Part(name: parts[first].name, bars: some.map(\.bar), names: names)]
        out.order = [0]; out.ending = nil
        return out
    }

    // MARK: As a song

    func score(title: String) throws -> Score {
        let all = bars
        func hand(_ of: (Bar) -> String) -> String { all.map { of($0.bar) }.joined(separator: " | ") }
        return try TinyNotation.parse(SongSource(title: title, keyFifths: key.fifths, minor: key.minor, time: beats.rawValue, tempo: tempo,
                                                 rh: hand(\.right), lh: hand(\.left)))
    }

    /// The song as the library holds it, with its own steps. Nil when the saved notes cannot be read.
    func entry(id: String, title: String) -> SongEntry? {
        guard let score = try? score(title: title) else { return nil }
        var printed: [ScorePosition: HarmonyLabel] = [:], known: [(position: ScorePosition, chord: ChordSpec)] = []
        // The hints tell of a line of four bars at a time. A line with a chord they have no words for (Gsus4) gets only
        // its key, as a line told without one of its chords would be wrong.
        var untold: Set<Int> = []
        var at = 0
        for p in order {
            for n in parts[p].names {
                let place = ScorePosition(measureIndex: at + n.bar, onset: Rational(n.eighth, 8))
                printed[place] = n.chord?.harmonyLabel ?? HarmonyLabel(rootStep: .c, rootAlter: 0, kind: "none", text: "N.C.")
                if let spec = n.chord?.spec { known.append((place, spec)) } else { untold.insert(place.measureIndex / HarmonyHints.lineLength) }
            }
            at += parts[p].bars.count
        }
        known.removeAll { untold.contains($0.position.measureIndex / HarmonyHints.lineLength) }
        let plan = plan
        let first = order.lazy.flatMap { parts[$0].names }.compactMap(\.chord).first
        return SongEntry(id: id, coverName: first?.symbol ?? "", score: score, printedNames: printed, chordNames: known, phrases: plan.phrases, steps: plan.steps, twins: plan.twins)
    }

    // MARK: The way to learn it

    struct Plan { var phrases: [ClosedRange<Int>]; var steps: [LearningStep]; var twins: [Int: Int] }

    /// Phrases of about four bars, each different one taught once, where it first comes. A bar in a phrase that comes
    /// back points to the same bar the first time (`twins`), so that practice there counts for the one phrase.
    ///
    /// Step ids are made from the notes they teach, not from their place, so a tick stays true when the song is
    /// changed around it: the verse is still learned after a bridge is put in.
    var plan: Plan {
        let all = bars
        guard !all.isEmpty else { return Plan(phrases: [], steps: [], twins: [:]) }
        let last = all.count - 1
        func text(_ r: ClosedRange<Int>) -> [String] { r.map { all[$0].bar.right + "|" + all[$0].bar.left } }
        func number(_ r: ClosedRange<Int>) -> String { r.count == 1 ? "bar \(r.lowerBound + 1)" : "bars \(r.lowerBound + 1)–\(r.upperBound + 1)" }
        let speed = "\(tempo)"
        // Compared as the pattern has them: the held last bar is taught at the end, not as a chorus of its own.
        func asWritten(_ r: ClosedRange<Int>) -> [Bar] { r.map { parts[all[$0].part].bars[all[$0].index] } }

        struct Phrase { var part: Int; var bars: ClosedRange<Int>; var title: String }
        var phrases: [Phrase] = [], firstPlace: [[Bar]: Int] = [:], twins: [Int: Int] = [:]
        // The parts in the order they first come, each with its bars there.
        var firsts: [(part: Int, bars: ClosedRange<Int>, phrases: Int)] = []
        var at = 0
        for p in order {
            let part = parts[p]
            guard !part.bars.isEmpty else { continue }
            let own = ChordNotes.phrases(of: part.bars.count)
            // The number is given only where the part has different phrases to tell apart.
            let different = Set(own.map { Array(part.bars[$0]) }).count > 1
            for (i, r) in own.enumerated() {
                let here = (at + r.lowerBound)...(at + r.upperBound)
                let written = asWritten(here)
                if let first = firstPlace[written] {
                    for k in here where all[k].bar == all[first + k - here.lowerBound].bar { twins[k] = first + k - here.lowerBound }
                } else {
                    firstPlace[written] = here.lowerBound
                    phrases.append(Phrase(part: p, bars: here, title: different ? "\(part.name), phrase \(i + 1)" : part.name))
                }
            }
            if !firsts.contains(where: { $0.part == p }) { firsts.append((p, at...(at + part.bars.count - 1), own.count)) }
            at += part.bars.count
        }

        var steps: [LearningStep] = []
        func step(_ id: String, _ kind: LearningStep.Kind, _ title: String, _ detail: String, _ r: ClosedRange<Int>, _ hand: HandSelection = .both,
                  _ mode: PracticeMode = .rhythm, _ percent: Int = 100) {
            steps.append(LearningStep(id: id, kind: kind, title: title, detail: detail, firstMeasure: r.lowerBound, lastMeasure: r.upperBound,
                                      hand: hand, mode: mode, tempoPercent: percent))
        }
        var joined: Set<String> = []
        /// Adds the step once for each different stretch of music.
        func join(_ title: String, _ detail: String, _ r: ClosedRange<Int>) {
            let id = "j." + ChordNotes.mark(text(r) + [speed])
            guard joined.insert(id).inserted else { return }
            step(id, .join, title, detail, r, .both, .rhythm, 70)
        }

        step("listen", .listen, "Listen", "Hear the whole song and follow the notes.", 0...last, .both, .wait)
        for first in firsts {
            for ph in phrases where ph.part == first.part {
                let r = ph.bars, at = number(r)
                let notes = "p." + ChordNotes.mark(text(r)), timed = "p." + ChordNotes.mark(text(r) + [speed])
                step(notes + ".rh", .phrase, "\(ph.title): right hand", "Find the notes of \(at). The music waits for you.", r, .right, .wait)
                step(notes + ".lh", .phrase, "\(ph.title): left hand", "Now the left hand of \(at).", r, .left, .wait)
                step(notes + ".both.wait", .phrase, "\(ph.title): hands together", "Play \(at) at your own pace.", r, .both, .wait)
                step(timed + ".both.60", .phrase, "\(ph.title): in time, slowly", "Play \(at) with the beat at 60% speed.", r, .both, .rhythm, 60)
                step(timed + ".both.80", .phrase, "\(ph.title): nearly full speed", "Play \(at) with the beat at 80% speed.", r, .both, .rhythm, 80)
            }
            if first.phrases > 1 {
                join("\(parts[first.part].name): all of it", "Play \(number(first.bars)) without stopping, at 70% speed.", first.bars)
            }
        }
        // From the end of each part into the start of the next.
        at = 0
        for (a, b) in zip(order, order.dropFirst()) {
            at += parts[a].bars.count
            guard at > 0, at <= last, !parts[a].bars.isEmpty, !parts[b].bars.isEmpty else { continue }
            let r = max(at - 2, 0)...min(at + 1, last)
            join(a == b ? "\(parts[a].name), and round again" : "\(parts[a].name) into \(parts[b].name)", "Play across the join, \(number(r)), at 70% speed.", r)
        }
        if ending != nil, last > 0 {
            let r = max(last - 3, 0)...last
            if !phrases.contains(where: { $0.bars.contains(last) }) { join("The ending", "The last bar is held. Play \(number(r)) at 70% speed.", r) }
        }
        step("whole.70", .wholeSlow, "Whole song, slowly", "Everything joined up at 70% speed.", 0...last, .both, .rhythm, 70)
        step("whole.100", .wholeFull, "Whole song, full speed", "The whole song at its own speed.", 0...last)
        step("perform", .perform, "Perform", "Play it through once more, for the music. Then try it with the recording.", 0...last)
        return Plan(phrases: phrases.map(\.bars), steps: steps, twins: twins)
    }

    /// Phrases of four bars; a bar left over joins the phrase before it.
    static func phrases(of bars: Int) -> [ClosedRange<Int>] {
        var out: [ClosedRange<Int>] = []
        var at = 0
        while at < bars {
            let end = bars - at <= 5 ? bars - 1 : at + 3
            out.append(at...end)
            at = end + 1
        }
        return out
    }

    // MARK: Saving

    enum CodingKeys: String, CodingKey { case way, beats, key, tempo, parts, order, ending }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        way = try c.decode(ChordWay.self, forKey: .way)
        beats = try c.decode(ChordSheet.Beats.self, forKey: .beats)
        key = try c.decode(ChordKey.self, forKey: .key)
        tempo = min(max(try c.decode(Int.self, forKey: .tempo), 20), 400)
        parts = try c.decode([Part].self, forKey: .parts)
        order = try c.decode([Int].self, forKey: .order)
        ending = try c.decodeIfPresent([String].self, forKey: .ending).flatMap { $0.count == 2 ? Bar(right: $0[0], left: $0[1]) : nil }
        guard order.allSatisfy(parts.indices.contains), order.reduce(0, { $0 + parts[$1].bars.count }) <= ChordSheet.mostBars * 2 else {
            throw DecodingError.dataCorruptedError(forKey: .order, in: c, debugDescription: "the order names a part that is not there")
        }
    }

    init(way: ChordWay, beats: ChordSheet.Beats, key: ChordKey, tempo: Int, parts: [Part], order: [Int], ending: Bar?) {
        self.way = way; self.beats = beats; self.key = key; self.tempo = tempo; self.parts = parts; self.order = order; self.ending = ending
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(way, forKey: .way)
        try c.encode(beats, forKey: .beats)
        try c.encode(key, forKey: .key)
        try c.encode(tempo, forKey: .tempo)
        try c.encode(parts, forKey: .parts)
        try c.encode(order, forKey: .order)
        try c.encodeIfPresent(ending.map { [$0.right, $0.left] }, forKey: .ending)
    }
}

extension ChordNotes.Part: Codable {
    enum CodingKeys: String, CodingKey { case name, right, left, names }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        let right = try c.decode(String.self, forKey: .right).components(separatedBy: "|")
        let left = try c.decode(String.self, forKey: .left).components(separatedBy: "|")
        guard right.count == left.count else { throw DecodingError.dataCorruptedError(forKey: .left, in: c, debugDescription: "the hands have different bars") }
        bars = zip(right, left).map { ChordNotes.Bar(right: $0, left: $1) }
        // "0=C 1.4=Am7 2=N.C.": bar, then the eighth note it starts on.
        names = try c.decode(String.self, forKey: .names).split(separator: " ").compactMap { word in
            let halves = word.split(separator: "=", maxSplits: 1)
            guard halves.count == 2 else { return nil }
            let place = halves[0].split(separator: ".").compactMap { Int($0) }
            guard let bar = place.first, bar >= 0 else { return nil }
            return ChordNotes.Name(bar: bar, eighth: place.count > 1 ? min(max(place[1], 0), 7) : 0, chord: ChordReading.read(String(halves[1])).chord)
        }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(bars.map(\.right).joined(separator: "|"), forKey: .right)
        try c.encode(bars.map(\.left).joined(separator: "|"), forKey: .left)
        try c.encode(names.map { "\($0.bar)\($0.eighth == 0 ? "" : ".\($0.eighth)")=\($0.chord?.ascii ?? "N.C.")" }.joined(separator: " "), forKey: .names)
    }
}
