import Foundation
import MusicModel
import PracticeEngine

/// Reads a lesson's sentence back against the keys and the pedal. Written apart from what makes the sentences: it goes by the
/// words alone, works everything out again from the raw events, and shares only the limits. A sentence it cannot read is a
/// fault, so a new wording has to be taught to it.
public enum TouchCheck {
    /// What is wrong with the sentence, or nil when it is true.
    public static func fault(_ sentence: String, turn: TouchLesson.Turn, events raw: [PerformanceEvent]) -> String? {
        let s = sentence.lowercased(), steps = turn.task.steps
        let ev = raw.sorted { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }
        let ons = ev.filter { $0.type == .noteOn }

        // What could not be told.
        if s.contains("can't tell") {
            let wanted = steps.flatMap { $0.right + $0.left }
            func pedalDown(_ t: Int64) -> Bool { (ev.last { $0.type == .pedal && $0.timeUs <= t }?.pedalValue ?? 0) >= 64 }
            if s.contains("not the notes") { return ons.map { $0.pitch! }.sorted() == wanted.sorted() && inOrder(ons, steps) ? "they were the notes" : nil }
            if s.contains("missing") { return ons.count < wanted.count ? nil : "none is missing" }
            if s.contains("same loudness") { return Set(ons.map { $0.velocity ?? -1 }).count == 1 ? nil : "the loudness differs" }
            if s.contains("no pedal arrived") { return ev.contains { $0.type == .pedal && ($0.pedalValue ?? 0) >= 64 } ? "the pedal was pressed" : nil }
            if s.contains("pedal was down") { return ev.contains { $0.type == .noteOff && pedalDown($0.timeUs) } ? nil : "the pedal was up" }
            if s.contains("disconnected") { return ev.contains { $0.type == .disconnect } ? nil : "it was connected" }
            return "unreadable: \(sentence)"
        }

        // The keys of each step, straight from the events, in the order the task asks for them.
        struct K { var on: Double, off: Double, v: Double, left: Bool }
        var used = Set<Int>(), grid: [[K]] = []
        for step in steps {
            var row: [K] = []
            for (p, isLeft) in step.right.map({ ($0, false) }) + step.left.map({ ($0, true) }) {
                guard let i = ev.indices.first(where: { !used.contains($0) && ev[$0].type == .noteOn && ev[$0].pitch == p }) else { return "a note is missing" }
                used.insert(i)
                let off = ev[(i + 1)...].first { $0.type == .noteOff && $0.pitch == p }?.timeUs ?? ev.last!.timeUs
                row.append(K(on: Double(ev[i].timeUs) / 1000, off: Double(off) / 1000, v: Double(ev[i].velocity ?? 0), left: isLeft))
            }
            grid.append(row)
        }
        let n = grid.count
        func avg(_ v: [Double]) -> Double { v.reduce(0, +) / Double(v.count) }
        let start = grid.map { $0.map(\.on).min()! }, stop = grid.map { $0.map(\.off).max()! }, loud = grid.map { avg($0.map(\.v)) }
        let step = zip(start.dropFirst(), start).map { $0 - $1 }

        // Which note the sentence means, and that its name is right.
        let words = s.split { !$0.isLetter && $0 != "♯" && $0 != "♭" }.map(String.init)
        let counts = ["first": 0, "second": 1, "third": 2, "fourth": 3, "fifth": 4]
        var at: Int?
        for (i, w) in words.enumerated() where at == nil {
            if let c = counts[w], i + 1 < words.count, ["note", "short", "chord", "pair"].contains(words[i + 1]) { at = words[i + 1] == "short" ? c + n / 2 : c }
        }
        if let at, s.contains("note, ") || s.contains("chord, ") {
            guard at < n else { return "no such note" }
            let named = ["note, ", "chord, "].compactMap { sentence.range(of: $0) }.first.map { sentence[$0.upperBound...] }.map { String($0.prefix { $0 != " " && $0 != "." && $0 != "," }) }
            let letters = [0: "C", 2: "D", 4: "E", 5: "F", 7: "G", 9: "A", 11: "B"]
            if named != letters[(steps[at].right + steps[at].left).min()! % 12] { return "the wrong name" }
        }
        func say(_ ok: Bool, _ why: String) -> String? { ok ? nil : why }
        let between = zip(stop, start.dropFirst()).map { $1 - $0 }      // above zero: silence
        let mean = avg(step), middle = avg(loud)

        // Goals met.
        if s.hasPrefix("even:") {
            return say(step.allSatisfy { abs($0 / mean - 1) * 100 <= TouchLimits.spacing.value } && loud.allSatisfy { abs($0 - middle) <= TouchLimits.loudness.value }, "not even")
        }
        if s.hasPrefix("no gaps") { return say(between.allSatisfy { $0 <= TouchLimits.gap.value }, "there is a gap") }
        if s.hasPrefix("short and light") {
            let half = n / 2
            return say((half..<n).allSatisfy { stop[$0] - start[$0] <= TouchLimits.shortMs.value } && avg(Array(loud[half...])) - avg(Array(loud[..<half])) <= TouchLimits.shortLouder.value, "not short and light")
        }
        if s.hasPrefix("they grew") { return say(loud[n - 1] - loud[0] >= TouchLimits.grows.value && zip(loud, loud.dropFirst()).allSatisfy { $0 - $1 <= TouchLimits.dip.value }, "it did not grow") }
        if s.hasPrefix("heavy, then light") { return say(loud[0] - loud[1] >= TouchLimits.lean.value && between[0] <= TouchLimits.gap.value, "not heavy and light") }
        if s.hasPrefix("together:") { return say(grid.allSatisfy { abs($0.first { $0.left }!.on - $0.first { !$0.left }!.on) <= TouchLimits.together.value }, "apart") }
        let tunes = grid.joined().filter { !$0.left }.map(\.v), under = grid.joined().filter(\.left).map(\.v)
        if s.contains("clearly louder than the left") { return say(avg(tunes) - avg(under) >= TouchLimits.tune.value, "not on top") }

        // The pedal: is it down at a moment, in milliseconds?
        var pedals: [(Double, Bool)] = []
        for e in ev where e.type == .pedal {
            let isDown = (e.pedalValue ?? 0) >= 64
            if isDown != (pedals.last?.1 ?? false) { pedals.append((Double(e.timeUs) / 1000, isDown)) }
        }
        func down(_ t: Double) -> Bool { pedals.last { $0.0 <= t }?.1 ?? false }
        func cleared(_ i: Int) -> Bool { pedals.contains { !$0.1 && $0.0 >= start[i] - 150 && $0.0 <= start[i] + 300 } }
        if s.hasPrefix("clear changes") { return say((1..<n).allSatisfy { i in cleared(i) && pedals.contains { $0.1 && $0.0 >= start[i] - 21 && $0.0 <= start[i] + 801 } }, "not clear") }

        // What was not there yet.
        if s.contains("not much louder than the first") { return say(loud[n - 1] - loud[0] < TouchLimits.grows.value, "it was louder") }
        if s.contains("louder than the tune") { return say(avg(under) > avg(tunes), "it was softer") }
        if s.contains("only a little louder than the left") { return say(avg(tunes) >= avg(under) && avg(tunes) - avg(under) < TouchLimits.tune.value, "not a little") }
        if s.contains("short notes were louder") { return say(avg(Array(loud[(n / 2)...])) - avg(Array(loud[..<(n / 2)])) > TouchLimits.shortLouder.value, "not louder") }
        guard let i = at else { return "unreadable: \(sentence)" }
        if s.contains("longer wait before") { return say(i > 0 && step[i - 1] == step.max() && step[i - 1] > mean * 1.1, "no longer wait") }
        if s.contains("came sooner than") { return say(i > 0 && step[i - 1] == step.min() && step[i - 1] < mean * 0.9, "not sooner") }
        if s.contains("was louder than the others") { return say(loud[i] == loud.max(), "another is louder") }
        if s.contains("was softer than the others") { return say(loud[i] == loud.min(), "another is softer") }
        if s.hasPrefix("there was a gap after") { return say(between[i] > TouchLimits.gap.value && between.filter { $0 > TouchLimits.gap.value }.count == 1, "not one gap there") }
        if s.hasPrefix("there were gaps") { return say(between[i] >= between.max()! - 0.01 && between.filter { $0 > TouchLimits.gap.value }.count > 1, "not the longest of several") }
        if s.contains("still down well after") { return say(-between[i] > TouchLimits.blur.value, "not down that long") }
        if s.contains("too long to be short") {
            let far = (n / 2..<n).filter { stop[$0] - start[$0] > min(TouchLimits.shortMs.value, 0.5 * step[min($0, n - 2)]) }
            return say(s.hasPrefix("several") == (far.count > 1) && far.contains(i) && stop[i] - start[i] > min(TouchLimits.shortMs.value, 0.5 * step[min(i, n - 2)]) - 0.01, "it was short")
        }
        if s.contains("softer than the one before") { return say(loud[i] < loud[i - 1] - TouchLimits.dip.value, "not softer") }
        if s.contains("not much softer than the first") { return say(loud[0] - loud[i] < TouchLimits.lean.value, "it was softer") }
        if s.contains("hand came first") {
            let l = grid[i].first { $0.left }!.on, r = grid[i].first { !$0.left }!.on
            let far = grid.map { abs($0.first { $0.left }!.on - $0.first { !$0.left }!.on) }
            if s.hasPrefix("several") ? far.filter({ $0 > TouchLimits.together.value }).count < 2 || far[i] < far.max()! : far.filter({ $0 > TouchLimits.together.value }).count != 1 { return "not that many pairs" }
            return say(s.contains("the left hand") ? r - l > TouchLimits.together.value : l - r > TouchLimits.together.value, "that hand did not")
        }
        if s.contains("stayed down as") { return say(!cleared(i) && down(start[i]), "it came up") }
        if s.contains("already up when") { return say(!down(start[i]), "it was down") }
        if s.contains("not after it") { return say(pedals.contains { $0.1 && $0.0 < start[i] && $0.0 > start[i] - 150 }, "not early") }
        if s.contains("down again late") { return say(!down(start[i] + 250) && cleared(i), "not late") }
        if s.contains("did not go down again") {
            let next = i + 1 < n ? start[i + 1] : .infinity
            let up = pedals.first { !$0.1 && $0.0 >= start[i] - 150 }?.0 ?? .infinity
            return say(!pedals.contains { $0.1 && $0.0 > up && $0.0 < next }, "it did")
        }
        if s.contains("silence before") {
            return say(stop[i - 1] < start[i] && !down(start[i] - 21), "something sounded")
        }
        return "unreadable: \(sentence)"
    }

    private static func inOrder(_ ons: [PerformanceEvent], _ steps: [TouchTask.Step]) -> Bool {
        for hand in [\TouchTask.Step.right, \TouchTask.Step.left] {
            let wanted = steps.map { $0[keyPath: hand] }.filter { !$0.isEmpty }, all = Set(wanted.joined())
            var played = ons.compactMap(\.pitch).filter(all.contains)
            for chord in wanted {
                guard played.count >= chord.count, Set(played.prefix(chord.count)) == Set(chord) else { return false }
                played.removeFirst(chord.count)
            }
        }
        return true
    }
}
