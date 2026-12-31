import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// Reads every sentence of the whole lesson back against what happened (docs/WHOLE-LESSON.md, "How it is checked"). It
/// knows only the log and the songs, and shares no code with `WholeLessonSession` or its words: a sentence in new words,
/// or one that is not true, is a fault. The song's own turns are read by `LeadCheck`.
public struct WholeLessonCheck {
    typealias Day = WholeTrial.Day
    private let songs: [SongEntry]
    private let plans: WholeTrial.Plans
    private let byTitle: [String: [SongEntry]]
    private let patterns: [(regex: NSRegularExpression, isTrue: (Facts, [String]) -> Bool)]

    public init(songs: [SongEntry], plans: WholeTrial.Plans) {
        self.songs = songs; self.plans = plans
        byTitle = Dictionary(grouping: songs, by: \.title)
        let titles = Set(songs.map(\.title)).sorted { ($0.count, $0) > ($1.count, $1) }.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        patterns = WholeLessonCheck.sentences.map { text, isTrue in
            let filled = text.replacingOccurrences(of: "<T>", with: "(\(titles))")
                .replacingOccurrences(of: "<N>", with: "([a-z]+|[0-9]+)").replacingOccurrences(of: "<K>", with: "([A-G][♭♯]? (?:major|minor))")
                .replacingOccurrences(of: "<B>", with: "([Tt]he opening notes and bars? [^:.]+?|[Tt]he opening notes|[Bb]ars? [0-9][0-9–, and]*|[Aa]ll|[Tt]he whole song)")
                .replacingOccurrences(of: "<H>", with: "(both hands|left hand|right hand), (at your own speed|in time at (?:full|[0-9]+%) speed)")
            return (try! NSRegularExpression(pattern: "^(?:\(filled))(?: |$)"), isTrue)
        }
    }

    /// What a sentence can be held against.
    struct Facts {
        let check: WholeLessonCheck
        let day: Day
        let before: [Day]
        /// Which entry of the day it stands on; the end stands after all of them.
        let at: Int
        let moment: WholeMoment
        var last: WholeEntry? { at > 0 ? day.entries[at - 1] : nil }
        var past: ArraySlice<WholeEntry> { day.entries[..<at] }
        var goal: SongEntry? { check.songs.first { $0.id == day.goal } }
        func isGoal(_ title: String) -> Bool { goal?.title == title }
        var isWarmUp: WholeWarmUp? { if case .warmUp(let w) = moment.now { return w }; return nil }
        var lastWarmUp: WholeWarmUp? { if case .warmUp(let w)? = last?.moment.now { return w }; return nil }
        /// The days this warm-up had gone from memory before this moment.
        func days(_ rung: String) -> Int {
            func went(_ e: WholeEntry) -> Bool { if case .warmUp(let w) = e.moment.now, w.rung.id == rung, w.fromMemory, case .played(true, _, true) = e.did { return true }; return false }
            return before.filter { $0.entries.contains(where: went) }.count + (past.contains(where: went) ? 1 : 0)
        }
        var isReading: SongEntry? { if case .reading(let p) = moment.now { return p.entry }; return nil }
        /// How often the bars to read stood there and were played, up to now without a break.
        var reads: Int {
            past.reversed().prefix { if case .reading = $0.moment.now { return true }; return false }
                .filter { if case .played(_, _, true) = $0.did { return true }; return false }.count
        }
        var slips: Int? { if case .played(_, let n, true)? = last?.did { return n }; return nil }
        var passed: Bool? { if case .played(let p, _, true)? = last?.did { return p }; return nil }
        /// The passage and hands asked at a moment outside the lead.
        var asked: (song: SongEntry, step: LearningStep)? {
            switch moment.now {
            case .review(let r), .spot(let r): return (r.song, r.step)
            case .passage(let i): if let g = goal, let s = i.step { return (g, s) }; return nil
            default: return nil
            }
        }
    }

    // MARK: Words

    private static let words = ["no": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12]
    private static func number(_ s: String) -> Int? { words[s] ?? Int(s) }

    /// The bars a phrase names, by their printed numbers.
    static func bars(_ phrase: String, _ song: SongEntry) -> Set<Int>? {
        let all = song.score.measures, s = phrase.lowercased()
        if s == "all" || s == "the whole song" { return Set(all.indices) }
        var out: Set<Int> = [], rest = s
        if s.hasPrefix("the opening notes") {
            guard all.first?.isPickup == true else { return nil }
            out.insert(0); rest = s.replacingOccurrences(of: "the opening notes and ", with: "").replacingOccurrences(of: "the opening notes", with: "")
        }
        for word in rest.replacingOccurrences(of: "bars", with: "").replacingOccurrences(of: "bar", with: "").replacingOccurrences(of: "and", with: ",").components(separatedBy: ",") {
            let w = word.trimmingCharacters(in: .whitespaces)
            if w.isEmpty { continue }
            let ends = w.components(separatedBy: "–")
            guard let a = all.firstIndex(where: { !$0.isPickup && $0.number == ends[0] }), let b = all.firstIndex(where: { !$0.isPickup && $0.number == ends[ends.count - 1] }), a <= b else { return nil }
            out.formUnion(a...b)
        }
        return out.isEmpty ? nil : out
    }
    /// The opening notes belong to the bars after them, and are not always named.
    static func names(_ phrase: String, _ r: ClosedRange<Int>, _ song: SongEntry) -> Bool {
        guard let said = bars(phrase, song) else { return false }
        return said == Set(r) || song.score.measures.first?.isPickup == true && said.union([0]) == Set(r)
    }
    private static func isHow(_ hand: String, _ speed: String, _ h: HandSelection, _ mode: PracticeMode, _ percent: Int) -> Bool {
        hand == (h == .both ? "both hands" : h == .left ? "left hand" : "right hand")
            && speed == (mode == .wait ? "at your own speed" : "in time at \(percent == 100 ? "full" : "\(percent)%") speed")
    }
    private static func said(_ f: Facts, _ g: [String]) -> Bool {
        guard let a = f.asked, a.song.title == g[1], names(g[0], a.step.firstMeasure...a.step.lastMeasure, a.song) else { return false }
        return isHow(g[2], g[3], a.step.hand, a.step.mode, a.step.tempoPercent)
    }

    // MARK: What the notes of a warm-up do

    /// Where a note begins, in bars from the start.
    static func place(_ n: ScoreNote) -> Double { Double(n.measureIndex) + n.onset.doubleValue / 4 }
    private struct Shape {
        var hands: [Hand: [(tick: Double, keys: [Int])]] = [:]
        init(_ s: SongEntry) {
            for h in [Hand.left, .right] {
                let own = Dictionary(grouping: s.score.notes.filter { $0.isAttack && $0.hand == h }, by: WholeLessonCheck.place)
                hands[h] = own.keys.sorted().map { t in (t, own[t]!.map(\.midi).sorted()) }
            }
        }
        var right: [(tick: Double, keys: [Int])] { hands[.right] ?? [] }
        var left: [(tick: Double, keys: [Int])] { hands[.left] ?? [] }
        /// First the right hand alone, then the left alone.
        var isEach: Bool { (right.last?.tick ?? .infinity) < (left.first?.tick ?? -1) }
        var isTogether: Bool { !right.isEmpty && right.map(\.tick) == left.map(\.tick) }
        /// Two keys to a beat, one after the other, the whole way: an eighth of a bar of four beats from each to the next.
        var isTwoABeat: Bool { [right, left].allSatisfy { n in n.count > 1 && zip(n, n.dropFirst()).allSatisfy { abs(eighths($1.tick) - eighths($0.tick) - 1) < 0.001 } } }
        /// `place` keeps the order of the notes; inside the bar it counts in quarters of its true distance.
        private func eighths(_ tick: Double) -> Double { let bar = tick.rounded(.down); return bar * 8 + (tick - bar) * 32 }
        /// Semitones from the first key, up or down.
        func line(_ h: Hand) -> [Int] { let n = hands[h] ?? []; return n.map { $0.keys[0] - n[0].keys[0] } }
    }
    private static func there(_ up: [Int]) -> [Int] { up + up.dropLast().reversed() }
    private static func scale(_ key: String, octaves: Int) -> [[Int]] {
        let forms = key.hasSuffix("major") ? [[0, 2, 4, 5, 7, 9, 11]] : [[0, 2, 3, 5, 7, 8, 11], [0, 2, 3, 5, 7, 8, 10]]
        return forms.map { f in (0..<octaves).flatMap { o in f.map { $0 + 12 * o } } + [12 * octaves] }
    }
    private static func tonic(_ key: String) -> Int? {
        guard let letter = key.first, let n: Int = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11][String(letter)] else { return nil }
        return (n + (key.contains("♭") ? 11 : key.contains("♯") ? 1 : 0)) % 12
    }
    private static func warm(_ f: Facts, _ key: String?, _ test: (Shape) -> Bool) -> Bool {
        guard let w = f.isWarmUp else { return false }
        let s = Shape(w.piece)
        // It begins and ends on the key's own note, wherever the key is named.
        if let key { guard let t = tonic(key), [s.right, s.left].allSatisfy({ ($0.first.map { $0.keys[0] % 12 }) == t }) else { return false } }
        return test(s)
    }

    // MARK: Every sentence the lesson can say

    /// Every note right from memory, and not in time.
    private static func isSure(_ e: WholeEntry, _ rung: String) -> Bool {
        if case .warmUp(let w) = e.moment.now, w.rung.id == rung, w.fromMemory, case .played(false, 0, true) = e.did { return true }
        return false
    }
    /// That, four times at least, and right from memory on the days the warm-up asks for.
    private static func isSure(_ f: Facts, _ r: WarmUpRung) -> Bool {
        let all = f.before.map { ArraySlice($0.entries) } + [f.past]
        func right(_ e: WholeEntry) -> Bool { if isSure(e, r.id) { return true }; if case .warmUp(let w) = e.moment.now, w.rung == r, w.fromMemory, case .played(true, _, true) = e.did { return true }; return false }
        return all.reduce(0) { $0 + $1.filter { isSure($0, r.id) }.count } >= 4 && all.filter { $0.contains(where: right) }.count >= r.days
    }
    /// The bars asked for now, and their share of the last run's slips.
    private static func share(_ f: Facts) -> (here: Int, all: Int)? {
        guard case .spot(let v) = f.moment.now, let slips = f.last?.slips else { return nil }
        return (slips.filter { (v.step.firstMeasure...v.step.lastMeasure).contains($0.key) }.values.reduce(0, +), slips.values.reduce(0, +))
    }

    /// <T> a title, <N> a number, <K> a key, <B> bars, <H> hands and speed (two groups).
    private static let sentences: [(String, (Facts, [String]) -> Bool)] = [
        // Warm up
        (#"To warm up, number ([0-9]+b?)(?: of <N>)?: ([^.]+)\."#, { f, g in
            let r: WarmUpRung?
            switch f.moment.now { case .warmUp(let w): r = w.rung; case .touch(let t): r = t; default: r = nil }
            return r.map { g[0] == "\($0.number)" && g[1] == (g[0] == "6b" ? "" : "18") && g[2].lowercased() == $0.title.lowercased() } ?? false
        }),
        (#"To warm up, the key of <T>\."#, { f, g in if case .ownWarmUp = f.moment.now { return f.isGoal(g[0]) }; return false }),
        (#"The <K> scale, then the song's chords, for yourself\. Nothing is marked\."#, { f, g in
            guard case .ownWarmUp(let p) = f.moment.now, let t = tonic(g[0]) else { return false }
            return Shape(p).right.first?.keys[0] ?? -1 >= 0 && Shape(p).right[0].keys[0] % 12 == t
        }),
        (#"Five keys up and down in <K>, joined: first the right hand, then the left\."#, { f, g in
            warm(f, g[0]) { s in s.isEach && [Hand.right, .left].allSatisfy { s.line($0) == there(Array(scale(g[0], octaves: 1)[0].prefix(5))) } }
        }),
        (#"Five keys up and down in <K>, then their chord: first the right hand, then the left\."#, { f, g in
            warm(f, g[0]) { s in s.isEach && [s.right, s.left].allSatisfy { n in
                let third = g[0].hasSuffix("major") ? 4 : 3
                return n.dropLast().map { $0.keys[0] - n[0].keys[0] } == Array(there(Array(scale(g[0], octaves: 1)[0].prefix(5))).dropLast()) && n.last!.keys.map { $0 - n[0].keys[0] } == [0, third, 7]
            } }
        }),
        (#"The <K> scale, up and down: first the right hand, then the left\."#, { f, g in
            warm(f, g[0]) { s in s.isEach && scale(g[0], octaves: 1).contains { up in s.line(.right) == there(up) && s.line(.left) == there(up) } }
        }),
        (#"The <K> scale over two octaves, up and down: first the right hand, then the left\."#, { f, g in
            warm(f, g[0]) { s in s.isEach && scale(g[0], octaves: 2).contains { up in s.line(.right) == there(up) && s.line(.left) == there(up) } }
        }),
        (#"The <K> scale(| over two octaves), both hands: away from each other, and back\."#, { f, g in
            let n = g[1].isEmpty ? 1 : 2
            return warm(f, g[0]) { s in s.isTogether && scale(g[0], octaves: n).contains { up in
                s.line(.right) == there(up) && s.line(.left) == there(up.reversed().map { $0 - 12 * n })
            } }
        }),
        (#"The <K> scale over two octaves, (two keys to a beat|a little faster): first the right hand, then the left\."#, { f, g in
            guard let w = f.isWarmUp, let before = WarmUpRung.of("twoOctavesFlowing") else { return false }
            // Faster than the warm-up that brought two keys to a beat.
            guard g[1] == "two keys to a beat" || w.rung.number > before.number && w.piece.score.barSeconds(0) < 240 / Double(before.bpm) - 0.1 else { return false }
            return warm(f, g[0]) { s in s.isEach && s.isTwoABeat && scale(g[0], octaves: 2).contains { up in s.line(.right) == there(up) && s.line(.left) == there(up) } }
        }),
        (#"The <K> scale, both hands, two keys to a beat: away from each other, and back\."#, { f, g in
            warm(f, g[0]) { s in s.isTogether && s.isTwoABeat && scale(g[0], octaves: 1).contains { up in s.line(.right) == there(up) && s.line(.left) == there(up.reversed().map { $0 - 12 }) } }
        }),
        (#"The <K> scale over two octaves, both hands the same way, two keys to a beat\."#, { f, g in
            warm(f, g[0]) { s in s.isTogether && s.isTwoABeat && scale(g[0], octaves: 2).contains { up in s.line(.right) == there(up) && s.line(.left) == there(up) } }
        }),
        (#"The <K> chord, one key at a time over (one octave|two octaves), up and down: first the right hand, then the left\."#, { f, g in
            warm(f, g[0]) { s in
                let t = g[0].hasSuffix("major") ? 4 : 3, up = g[1] == "one octave" ? [0, t, 7, 12] : [0, t, 7, 12, 12 + t, 19, 24]
                return s.isEach && (s.right + s.left).allSatisfy { $0.keys.count == 1 } && s.line(.right) == there(up) && s.line(.left) == there(up)
            }
        }),
        (#"The <K> scale over two octaves, both hands the same way\."#, { f, g in
            warm(f, g[0]) { s in s.isTogether && scale(g[0], octaves: 2).contains { up in s.line(.right) == there(up) && s.line(.left) == there(up) } }
        }),
        (#"The <K> chord in three places, up and down: first the right hand, then the left\."#, { f, g in
            guard let t = tonic(g[0]) else { return false }
            return warm(f, nil) { s in s.isEach && [s.right, s.left].allSatisfy { n in
                let own = Set([0, g[0].hasSuffix("major") ? 4 : 3, 7].map { ($0 + t) % 12 })
                return n.allSatisfy { $0.keys.count == 3 && Set($0.keys.map { $0 % 12 }) == own } && Set(n.map(\.keys)).count == 3 && n.map(\.keys) == n.map(\.keys).reversed() && n[0].keys[0] % 12 == t
            } }
        }),
        (#"Every key from C to C, up and down: first the right hand, then the left\."#, { f, _ in
            warm(f, nil) { s in s.isEach && [Hand.right, .left].allSatisfy { s.line($0) == there(Array(0...12)) } && s.right[0].keys[0] % 12 == 0 && s.left[0].keys[0] % 12 == 0 }
        }),
        (#"From memory, slowly: <N> beats a minute\."#, { f, g in
            guard let w = f.isWarmUp, w.fromMemory, let bpm = Int(g[0]), (40...80).contains(bpm) else { return false }
            let bars = w.piece.score.measures.count
            return abs((0..<bars).reduce(0) { $0 + w.piece.score.barSeconds($1) } - Double(bars * 4 * 60) / Double(bpm)) < 0.5
        }),
        (#"With the music, as slowly as you like\."#, { f, _ in f.isWarmUp?.fromMemory == false }),
        (#"It went from memory on (one day|two days) already\."#, { f, g in f.isWarmUp.map { f.days($0.rung.id) == (g[0] == "one day" ? 1 : 2) } ?? false }),
        (#"Now without the music\."#, { f, _ in f.isWarmUp?.fromMemory == true && f.lastWarmUp?.fromMemory == false && f.passed == true }),
        (#"Once more from memory\."#, { f, _ in f.isWarmUp?.fromMemory == true && f.lastWarmUp?.fromMemory == true && f.passed == false }),
        (#"Once more with the music\."#, { f, _ in f.isWarmUp?.fromMemory == false && f.lastWarmUp?.rung == f.isWarmUp?.rung && f.passed == false }),
        (#"The notes came right from memory last time\. Now with the beat\."#, { f, _ in f.isWarmUp.map { w in w.fromMemory && f.before.contains { $0.entries.contains { isSure($0, w.rung.id) } } } ?? false }),
        (#"The notes are sure\. The beat can come later\."#, { f, _ in f.lastWarmUp.map { isSure(f, $0.rung) } ?? false }),
        (#"Warm-up ([0-9]+b?): the notes are sure\. The beat can come later\."#, { f, g in WarmUpRung.all.first { "\($0.number)" == g[0] }.map { isSure(f, $0) } ?? false }),
        (#"That warm-up is done\."#, { f, _ in f.lastWarmUp.map { f.days($0.rung.id) == $0.rung.days } ?? false }),
        (#"Once more from memory on another day, and it is done\."#, { f, _ in f.lastWarmUp.map { f.days($0.rung.id) == $0.rung.days - 1 } ?? false }),
        (#"From memory on <N> more days, and it is done\."#, { f, g in f.lastWarmUp.map { f.days($0.rung.id) + (number(g[0]) ?? 99) == $0.rung.days } ?? false }),
        // Held against the next days in `faults`.
        (#"It comes again next time\."#, { f, _ in f.lastWarmUp != nil }),
        (#"Next time another one has its turn\."#, { f, _ in f.lastWarmUp != nil }),

        // How the last thing went
        (#"No slips\."#, { f, _ in f.slips == 0 && f.passed == true }),
        (#"It went, with <N> slips?\."#, { f, g in f.passed == true && f.slips == number(g[0]) && f.slips != 0 }),
        (#"There was one slip\."#, { f, _ in f.passed == false && f.slips == 1 }),
        (#"There were <N> slips\."#, { f, g in f.passed == false && f.slips == number(g[0]) && f.slips! > 1 }),
        (#"Every note was there, but not yet on the beat\."#, { f, _ in
            guard f.passed == false, f.slips == 0, let last = f.last else { return false }
            switch last.moment.now {
            case .warmUp(let w): return w.fromMemory
            case .review(let r), .spot(let r): return r.step.mode == .rhythm
            case .passage(let i): return i.step?.mode == .rhythm
            case .reading: return true
            default: return false
            }
        }),
        (#"That time does not count\. The same again, when you are ready\."#, { f, _ in if case .played(_, _, false)? = f.last?.did { return true }; return false }),

        // What stayed
        (#"(?:Before any practice: w|W)hat stayed of <T>\?"#, { f, g in
            guard f.moment.part == .stayed, f.moment.intro.hasPrefix("What") == f.past.contains(where: { $0.moment.part == .song }) else { return false }
            if let a = f.asked { return a.song.title == g[0] }
            return f.isGoal(g[0])
        }),
        (#"<B> of <T>, <H>, without help\."#, { f, g in
            if case .passage(let i) = f.moment.now, !i.unassisted { return false }
            return said(f, g)
        }),
        (#"<B> of <T>, <H>\."#, { f, g in if case .passage(let i) = f.moment.now { return !i.unassisted && said(f, g) }; return false }),
        // Played or gone through on an earlier day, or before the first one (songs known from the start).
        (#"It is due for a look back\."#, { f, _ in
            guard case .review(let r) = f.moment.now else { return false }
            return !f.past.contains { $0.song == r.song.id && $0.moment.part == .song }
        }),
        (#"It stayed: <B>, no slips\."#, { f, g in
            guard case .review(let r)? = f.last?.moment.now, f.slips == 0, f.passed == true else { return false }
            return names(g[0], r.step.firstMeasure...r.step.lastMeasure, r.song)
        }),

        // Its weakest place
        (#"One thing first, from <T>\."#, { f, g in if case .spot(let v) = f.moment.now { return v.song.title == g[0] }; return false }),
        (#"Only <B>, once without a slip\."#, { f, g in
            guard case .spot(let v) = f.moment.now, v.step.lastMeasure - v.step.firstMeasure < 2 else { return false }
            return names(g[0], v.step.firstMeasure...v.step.lastMeasure, v.song)
        }),
        (#"It was here\."#, { f, _ in share(f).map { $0.here == 1 && $0.all == 1 } ?? false }),
        (#"They were all here\."#, { f, _ in share(f).map { $0.here == $0.all && $0.all > 1 } ?? false }),
        (#"Most of them were here\."#, { f, _ in share(f).map { $0.here * 2 > $0.all } ?? false }),
        (#"Some of them were here\."#, { f, _ in share(f).map { $0.here > 0 && $0.here < $0.all } ?? false }),
        (#"Once more, slowly\."#, { f, _ in if case .spot = f.moment.now, case .spot? = f.last?.moment.now { return true }; return false }),

        // The song
        (#"Now <T>, lesson ([0-9]+): <B>\."#, { f, g in
            guard f.moment.part == .song, f.isGoal(g[0]), let goal = f.goal, let plan = f.check.plans.of(goal), let l = plan.lessons.first(where: { $0.number == Int(g[1]) }) else { return false }
            if case .lead(.turn(let t)) = f.moment.now, t.ask.kind == .route, !l.bars.overlaps(t.ask.bars), l.number == 1 { return false }
            return names(g[2], l.bars, goal)
        }),
        (#"Now <T>\."#, { f, g in f.moment.part == .song && f.isGoal(g[0]) }),
        (#"The next turn takes about <N> minutes\."#, { f, g in number(g[0]).map { abs(Double($0) * 60 - f.moment.seconds) <= 60 } ?? false }),
        (#"That is the time for <T> today\. The lesson keeps its place\."#, { f, g in
            guard f.last?.moment.part == .song, f.isGoal(g[0]) else { return false }
            // Truly the time: the next turn of half a minute or more would not have fitted beside what comes after it.
            return f.last!.at + f.last!.took > Double(f.day.length.rawValue) * 60 * 0.25
        }),
        (#"Now without help\."#, { f, _ in if case .passage(let i) = f.moment.now { return i.unassisted }; return false }),

        // Reading: four bars that no earlier moment has had on the stand and played, in the key their music is in
        (#"Now a minute of reading\."#, { f, _ in f.isReading != nil && f.moment.part == .reading }),
        (#"Four new bars, in <K>\."#, { f, g in
            guard let p = f.isReading, p.score.measures.count == 4, let m = p.score.measures.first, let t = tonic(g[0]) else { return false }
            // The last note of the right hand and the lowest of the left are the home note; a minor key has its flat third.
            let right = p.score.notes.filter { $0.hand == .right }, left = p.score.notes.filter { $0.hand == .left && $0.measureIndex == 3 }
            guard right.last(where: { $0.isAttack })?.midi ?? -1 >= 0, right.max(by: { place($0) < place($1) })!.midi % 12 == t, left.min(by: { $0.midi < $1.midi })!.midi % 12 == t else { return false }
            guard g[0].hasSuffix("minor") == m.minor else { return false }
            return !(f.before.flatMap(\.entries) + f.past).contains { e in
                guard case .reading(let q) = e.moment.now, case .played(_, _, true) = e.did else { return false }
                return q.entry.score.notes.map(\.midi) == p.score.notes.map(\.midi) && q.entry.score.notes.map(\.onset) == p.score.notes.map(\.onset)
            }
        }),
        (#"Look them over first, then play them slowly\."#, { f, _ in f.isReading != nil && f.reads == 0 }),
        (#"After a slip, keep going\."#, { f, _ in f.isReading != nil }),
        (#"The same four bars once more, slowly\."#, { f, _ in
            guard let p = f.isReading, case .reading(let q)? = f.last?.moment.now, case .played(let passed, let slips, true)? = f.last?.did else { return false }
            return p.score.measures.count == 4 && p.score.notes == q.entry.score.notes && !(passed && slips == 0) && f.reads == 1
        }),
        (#"Read once through, without a slip\."#, { f, _ in f.reads == 1 && f.slips == 0 && f.passed == true }),
        (#"Read twice through, the second time without a slip\."#, { f, _ in f.reads == 2 && f.slips == 0 && f.passed == true }),
        (#"Read (once|twice) through: that is all reading asks for\."#, { f, g in f.reads == (g[0] == "once" ? 1 : 2) && !(f.slips == 0 && f.passed == true) }),

        // The minute
        (#"Now a minute of rhythm\."#, { f, _ in if case .rhythm = f.moment.now { return true }; return false }),
        (#"<X>: tap it on any key, at <N> beats a minute\. (.+)"#.replacingOccurrences(of: "<X>", with: "([^:]+)"), { f, g in
            guard case .rhythm(let e, let bpm) = f.moment.now else { return false }
            return g[0] == e.song.title && Int(g[1]) == bpm && g[2] == e.instruction
        }),
        (#"Every tap in time\."#, { f, _ in f.last?.taps.map { $0.onTime == $0.all && $0.extra == 0 } ?? false }),
        (#"([0-9]+) of ([0-9]+) on time(?:, ([0-9]+) extra taps?)?\."#, { f, g in
            guard let t = f.last?.taps, Int(g[0]) == t.onTime, Int(g[1]) == t.all else { return false }
            return g[2].isEmpty ? t.onTime < t.all : Int(g[2]) == t.extra
        }),
        (#"Once more\."#, { f, _ in
            if case .passage(let a) = f.moment.now, case .passage(let b)? = f.last?.moment.now { return a.step?.id == b.step?.id }
            if case .rhythm(let a, let x) = f.moment.now, case .rhythm(let b, let y)? = f.last?.moment.now { return a.id == b.id && x == y }
            return false
        }),
        (#"Now a minute of playing by ear\."#, { f, _ in if case .ear = f.moment.now { return true }; return false }),
        (#"Listen to <N> notes, then play them with your right hand\. The first is ([A-G][♭♯#b]?[0-9])\."#, { f, g in
            guard case .ear(let level, let index) = f.moment.now else { return false }
            let m = EarMelody.levels[level][index], attacks = m.score.notes.filter { $0.isAttack }.sorted { place($0) < place($1) }
            return number(g[0]) == attacks.count && attacks.first?.pitch.step.letter == String(g[1].prefix(1)) && attacks.first?.pitch.octave == Int(g[1].suffix(1)) && attacks.allSatisfy { $0.hand == .right }
        }),
        (#"Those were the notes\."#, { f, _ in f.last?.did == .heard(true) }),
        (#"Those were not the notes\."#, { f, _ in f.last?.did == .heard(false) }),
        (#"Now another\."#, { f, _ in if case .ear(let l, let i) = f.moment.now, case .ear(let m, let j)? = f.last?.moment.now { return (l, i) != (m, j) }; return false }),
        (#"Listen once more\."#, { f, _ in if case .ear(let l, let i) = f.moment.now, case .ear(let m, let j)? = f.last?.moment.now { return (l, i) == (m, j) }; return false }),

        // Something known
        (#"To end with, something you know\."#, { f, _ in if case .known = f.moment.now { return true }; return false }),
        (#"There is time for one more\."#, { f, _ in if case .known = f.moment.now, case .known? = f.last?.moment.now { return f.last!.at + f.last!.took < Double(f.day.length.rawValue) * 60 }; return false }),
        (#"<B> of <T>, for yourself\. Nothing is marked\."#, { f, g in
            guard case .known(let p) = f.moment.now, let s = f.check.songs.first(where: { $0.id == p.songId }), s.title == g[1] else { return false }
            return names(g[0], p.bars, s)
        }),
        (#"You last played it <N> days ago\."#, { f, g in
            guard case .known(let p) = f.moment.now, let n = number(g[0]) else { return false }
            func has(_ d: Day) -> Bool { d.entries.contains { e in
                switch e.moment.now {
                case .known(let q): return q.songId == p.songId && e.did == .went
                case .review(let r), .spot(let r): if case .played = e.did { return r.song.id == p.songId }; return false
                case .lead(.turn(let t)) where !t.ask.isGraded: return e.did == .went && e.song == p.songId
                case .lead(.turn), .passage: if case .played = e.did { return e.song == p.songId }; return false
                default: return false
                }
            } }
            if let last = f.before.last(where: has) { return f.day.number - last.number == n }
            // Before the first day of all: longer ago than that.
            return n >= f.day.number
        }),

        // No piano
        (#"Connect your piano, and the lesson begins\."#, { f, _ in if case .connect = f.moment.now { return f.at == 0 }; return false }),
        (#"The piano is not connected\. The lesson waits here, and no time is counted\."#, { f, _ in if case .connect = f.moment.now { return true }; return false }),
        (#"Until then you can listen to <B> of <T>\."#, { f, g in f.isGoal(g[1]) && f.goal.map { bars(g[0], $0) != nil } == true }),

        // The end
        (#"That is today's lesson\."#, { f, _ in if case .end = f.moment.now { return true }; return false }),
        (#"Warm-up ([0-9]+b?) went from memory(|, and is done)\."#, { f, g in
            f.past.contains { e in
                guard case .warmUp(let w) = e.moment.now, w.fromMemory, case .played(true, _, true) = e.did, "\(w.rung.number)" == g[0] else { return false }
                return (f.days(w.rung.id) >= w.rung.days) == !g[1].isEmpty
            }
        }),
        (#"<B> of <T> (stayed|did not stay without a slip)\."#, { f, g in
            guard f.isGoal(g[1]), let goal = f.goal else { return false }
            return f.day.lead.contains { e in
                guard case .turn(let t) = e.now, t.ask.kind == .stayed, let r = e.result, names(g[0], t.ask.bars, goal) else { return false }
                return (r.passed && r.slips.isEmpty) == (g[2] == "stayed")
            }
        }),
        (#"Without a slip today: <B> of <T>, <H>\."#, { f, g in
            guard f.isGoal(g[1]), let goal = f.goal else { return false }
            return f.day.lead.contains { e in
                guard case .turn(let t) = e.now, let r = e.result, r.passed, r.slips.isEmpty, names(g[0], t.ask.bars, goal) else { return false }
                return isHow(g[2], g[3], t.ask.hand, t.ask.mode, t.ask.percent)
            }
        }),
        (#"(The beat of |)<B> of <T> can wait for next time\."#, { f, g in
            guard f.isGoal(g[2]), let goal = f.goal, let said = bars(g[1], goal) else { return false }
            // Something in those bars did not go today, or their beat came back and has not reached its speed yet.
            return f.day.lead.contains { e in
                guard case .turn(let t) = e.now, let r = e.result, !said.isDisjoint(with: t.ask.bars) else { return false }
                return g[0].isEmpty ? !r.slips.isEmpty || !r.passed : r.isOffBeat || !r.passed || t.ask.kind == .beat
            }
        }),
        (#"Every lesson of <T> is done\."#, { f, g in f.isGoal(g[0]) }),
        (#"<T> can rest for two weeks\."#, { f, g in f.isGoal(g[0]) && f.day.ticks.isEmpty }),
        (#"The lessons of every song are done\. Songs that are due come back here\."#, { f, _ in f.day.goal == nil }),
        (#"The lesson keeps its place\."#, { f, _ in f.day.goal != nil }),
        (#"Less than a minute\."#, { f, _ in f.day.seconds < 30 }),
        (#"About <N> minutes?\."#, { f, g in number(g[0]).map { abs(Double($0) * 60 - f.day.seconds) <= 31 } ?? false }),
    ]

    // MARK: The card

    /// How the card names the parts of a lesson.
    private static let onTheCard: [(String, WholePart)] = [
        ("warm-up", .warmUp), ("warm up", .warmUp), ("see what stayed", .stayed), ("a look back", .stayed), ("on with the song", .song), ("the first lesson of a new song", .song),
        ("four new bars", .reading), ("songs you know", .known),
    ]
    /// What is wrong with the card's line: a part it names is not in that lesson's list, or it says something else.
    static func untrue(_ c: WholeTrial.Day.Card) -> String? {
        var rest = c.line.lowercased(), named: [WholePart] = []
        for (words, part) in onTheCard where rest.contains(words) { rest = rest.replacingOccurrences(of: words, with: ""); named.append(part) }
        let left = rest.split { !$0.isLetter }.filter { !["a", "and", "then"].contains($0) }
        if named.isEmpty || !left.isEmpty { return "not known" }
        let none = named.filter { p in !c.rows.contains { $0.part == p } }
        if !none.isEmpty { return "not in the list: \(none.map(\.title).joined(separator: ", "))" }
        if named.contains(.song), c.line.lowercased().contains("a new song") == c.isBegun { return c.isBegun ? "the song is not new" : "the song is new" }
        if named.contains(.song), !c.isBegun, let what = c.rows.first(where: { $0.part == .song })?.what, what.contains(", lesson "), !what.hasSuffix(", lesson 1") { return "it is not the first lesson" }
        return nil
    }

    // MARK: Reading

    /// What is left of a text when every true sentence at its start has been taken off.
    func unread(_ text: String, _ f: Facts) -> String? {
        var rest = text.trimmingCharacters(in: .whitespaces)
        while !rest.isEmpty {
            let whole = NSRange(rest.startIndex..., in: rest)
            var taken: String?
            for (regex, isTrue) in patterns {
                guard let m = regex.firstMatch(in: rest, range: whole) else { continue }
                let g = (1..<max(1, m.numberOfRanges)).map { i in Range(m.range(at: i), in: rest).map { String(rest[$0]) } ?? "" }
                guard isTrue(f, g), let r = Range(m.range, in: rest) else { continue }
                taken = String(rest[r.upperBound...]).trimmingCharacters(in: .whitespaces)
                break
            }
            guard let next = taken else { return rest }
            rest = next
        }
        return nil
    }

    /// Words the plan rules out: the look of a mark, a scolding, a gush, the wrong word for a bar.
    static let banned = ["measure", "streak", "point", "score", "perfect", "amazing", "great", "well done", "unfortunately", "failed", "wrong", "lazy", "must", "!"]

    public func faults(_ days: [WholeTrial.Day]) -> (faults: [String], sentences: Int) {
        var out: [String] = [], count = 0
        for (n, d) in days.enumerated() {
            let before = Array(days[..<n])
            func read(_ s: String, _ at: Int, _ m: WholeMoment) {
                guard !s.isEmpty else { return }
                count += 1
                let f = Facts(check: self, day: d, before: before, at: at, moment: m)
                if let left = unread(s, f) { out.append("day \(d.number): “\(left)”") }
                // Short and plain. A title or an exercise's own words are not the lesson's.
                var plain = s
                for t in byTitle.keys { plain = plain.replacingOccurrences(of: t, with: "it") }
                if let b = WholeLessonCheck.banned.first(where: { plain.lowercased().contains($0) }) { out.append("day \(d.number): “\(b)” in “\(s)”") }
                for one in plain.components(separatedBy: ". ") where one.split(separator: " ").count > 22 { out.append("day \(d.number): a long sentence, “\(one)”") }
            }
            for (i, e) in d.entries.enumerated() { for s in [e.moment.over, e.moment.intro, e.moment.line, e.moment.why] { read(s, i, e.moment) } }
            for c in d.cards {
                count += 1
                if let f = WholeLessonCheck.untrue(c) { out.append("day \(d.number): the card for \(c.minutes) minutes, “\(c.line)”: \(f)") }
            }
            for m in d.waits { for s in [m.line, m.why] { read(s, 1, m) } }
            guard let end = d.end, case .end(let e) = end.now else { continue }
            for s in [end.over, end.line, e.time] + e.lines { read(s, d.entries.count, end) }
            // The one line about resting: in these words, after more than twenty minutes at the piano, and never without them.
            if let r = e.rest, r != "More than twenty minutes at the piano without a break. Rest your hands for about five before you play more." { out.append("day \(d.number): “\(r)”") }
            if (e.rest != nil) != (d.atPiano > 1200) { out.append("day \(d.number): \(e.rest == nil ? "no word" : "a word") about resting after \(Int(d.atPiano)) seconds at the piano") }
            if e.lines.count > 4 { out.append("day \(d.number): \(e.lines.count) lines at the end: \(e.lines.joined(separator: " "))") }
            // What was promised for next time.
            let said = d.entries.map(\.moment.over) + [end.over]
            func warmUp(_ d: Day) -> String? { d.entries.lazy.compactMap { if case .warmUp(let w) = $0.moment.now { return w.rung.id }; return nil }.first }
            if let next = days[(n + 1)...].first(where: { warmUp($0) != nil }), let was = d.entries.last(where: { $0.moment.part == .warmUp }), case .warmUp(let w) = was.moment.now {
                if said.contains(where: { $0.contains("It comes again next time.") }), warmUp(next) != w.rung.id { out.append("day \(d.number): warm-up \(w.rung.number) was to come again") }
                if said.contains(where: { $0.contains("Next time another one") }), warmUp(next) == w.rung.id { out.append("day \(d.number): warm-up \(w.rung.number) was not to come again") }
            }
            if e.lines.contains(where: { $0.hasSuffix("can wait for next time.") }), let next = days[(n + 1)...].first(where: { $0.goal == d.goal }), !next.lead.isEmpty || !next.entries.isEmpty {
                if !next.entries.contains(where: { $0.moment.part == .stayed && $0.song == d.goal }) { out.append("day \(d.number): something waited, and nothing looked back the next time") }
            }
        }
        return (out, count)
    }
}
