import Foundation

/// "Tap the changes" (docs/PLAY-FROM-CHORDS.md): the learner plays the recording and taps with its beat, then once at each
/// chord change. A value that is given the taps' times, in seconds from any start, and holds no clock and hears nothing.
///
/// Each part is tapped the first time the song's order comes to it. When it comes back, the learner rests until the next
/// part that has not been tapped. The first tap of a part also ends the one before it.
public struct TapChanges: Hashable, Sendable {
    /// One tap: a chord, with the part's boxes it stands for. Neighbours that sound the same are one.
    struct Chord: Hashable, Sendable {
        var boxes: Range<Int>
        var shown: String
    }
    /// A part to be tapped.
    struct Run: Hashable, Sendable {
        var part: ChordSheet.Part
        var chords: [Chord]
        /// The parts that come back between this one and the next to be tapped, as they are played.
        var resting: [String]
        /// The first chord of what is played straight after it, and whether that part was tapped before. Nil at the song's end.
        var next: (name: String, chord: String, again: Bool)?

        static func == (a: Run, b: Run) -> Bool {
            a.part == b.part && a.chords == b.chords && a.resting == b.resting && a.next?.name == b.next?.name && a.next?.chord == b.next?.chord && a.next?.again == b.next?.again
        }
        func hash(into hasher: inout Hasher) { hasher.combine(part); hasher.combine(resting) }
    }

    public enum Stage: Hashable, Sendable {
        /// Tapping with the beat, before any chord.
        case beat
        case changes
        /// A part tapped before is being played again.
        case resting
        case done
    }

    /// What the taps have made of the song so far. Kept for each tap, so that one can be taken back.
    private struct Place: Hashable, Sendable {
        var beatTaps: [Double] = []
        var beat: Double?
        var run = 0
        /// The taps of each run, up to one more than it has chords.
        var taps: [[Double]]
        var isResting = false
    }

    public static let beatTaps = 8
    /// Two touches closer than this are one, as in `TapSpeed`: a chord pressed on the piano, two fingers on the glass.
    static let together = 0.15

    let runs: [Run]
    let beats: ChordSheet.Beats
    private let sheet: ChordSheet
    private var now: Place
    private var earlier: [Place] = []
    private var last: Double?
    /// The last tap came so long after the one before that the learner must have stopped: the part was started again.
    public private(set) var stopped = false

    /// Nil when there is nothing to tap: no part in the order has a chord.
    public init?(_ sheet: ChordSheet) {
        let played = sheet.order.compactMap(sheet.part).filter { !$0.boxes.isEmpty }
        var runs: [Run] = []
        for (i, part) in played.enumerated() {
            guard !runs.contains(where: { $0.part.id == part.id }) else {
                runs[runs.count - 1].resting.append(part.name)
                continue
            }
            let next = i + 1 < played.count ? played[i + 1] : nil
            runs.append(Run(part: part, chords: TapChanges.joined(part.boxes), resting: [], next: next.map { n in
                (n.name, n.boxes[0].shown, n.id == part.id || runs.contains { $0.part.id == n.id })
            }))
        }
        guard !runs.isEmpty else { return nil }
        self.runs = runs
        self.sheet = sheet
        beats = sheet.beats
        now = Place(taps: runs.map { _ in [] })
    }

    /// Neighbours the ear cannot tell apart are one: the same name, or the same keys under another (A♯ and B♭).
    static func joined(_ boxes: [ChordSheet.Box]) -> [Chord] {
        func same(_ a: ChordSheet.Box, _ b: ChordSheet.Box) -> Bool {
            switch (a.reading, b.reading) {
            case (.chord(let x), .chord(let y)):
                return x.root.pitchClass == y.root.pitchClass && x.kind == y.kind && x.bass?.pitchClass == y.bass?.pitchClass
            case (.rest, .rest): return true
            case (.unknown, .unknown): return a.text == b.text
            default: return false
            }
        }
        var out: [Chord] = []
        for (i, box) in boxes.enumerated() {
            if i > 0, same(boxes[i - 1], box) { out[out.count - 1].boxes = out[out.count - 1].boxes.lowerBound..<(i + 1) }
            else { out.append(Chord(boxes: i..<(i + 1), shown: box.shown)) }
        }
        return out
    }

    // MARK: Taps

    public var stage: Stage {
        if now.beat == nil { return .beat }
        if now.run >= runs.count { return .done }
        return now.isResting ? .resting : .changes
    }

    /// A tap at a time in seconds. False when it was not counted: a second finger, or the beat still being tapped.
    @discardableResult
    public mutating func tap(at time: Double) -> Bool {
        if let last, abs(time - last) < Self.together { return false }
        guard stage != .done else { return false }
        let before = now
        guard let beat = now.beat else {
            // After a pause, or a clock that went back, the beat is counted from the start.
            if let last = now.beatTaps.last, time - last > 2.5 || time < last { now.beatTaps = [] }
            now.beatTaps.append(time)
            if now.beatTaps.count == Self.beatTaps { now.beat = Self.beat(of: now.beatTaps) }
            return counted(time, before)
        }
        // Fingers go on tapping the beat for a moment after the eighth tap. Those are no chord changes.
        if now.run == 0, now.taps[0].isEmpty, let last = now.beatTaps.last, time - last < 1.5 * beat {
            now.beatTaps.append(time)
            self.last = time
            return false
        }
        if let before = now.taps[now.run].last, time < before || time - before > longest * beat {
            again()
            stopped = true
            last = time
            return true
        }
        now.isResting = false
        now.taps[now.run].append(time)
        if now.taps[now.run].count > runs[now.run].chords.count {
            let run = runs[now.run]
            now.run += 1
            if now.run < runs.count {
                if run.resting.isEmpty { now.taps[now.run] = [time] } else { now.isResting = true }
            }
        }
        return counted(time, before)
    }

    private mutating func counted(_ time: Double, _ before: Place) -> Bool {
        earlier.append(before)
        last = time
        stopped = false
        return true
    }

    /// Beats between two taps, more than which nobody waits for a chord: the learner stopped. Eight bars, or twice what
    /// the boxes say when that is longer.
    private var longest: Double {
        guard now.run < runs.count, let count = Optional(now.taps[now.run].count), count > 0 else { return .infinity }
        let run = runs[now.run]
        let quarters = run.part.boxes[run.chords[count - 1].boxes].reduce(0) { $0 + $1.length }
        return Double(min(max(8, quarters / 2), 32) * beats.count) + 1
    }

    public var canTakeBack: Bool { !earlier.isEmpty }

    /// As before the last tap.
    public mutating func takeBack() {
        guard let before = earlier.popLast() else { return }
        now = before
        stopped = false
        last = nil
    }

    /// Whether the part being tapped has a tap to throw away.
    public var canStartPartAgain: Bool { stage == .changes && !now.taps[now.run].isEmpty }

    /// The part being tapped from its first chord. The parts before it stay.
    public mutating func again() {
        stopped = false
        last = nil
        if now.beat == nil {
            now.beatTaps = []
        } else if canStartPartAgain {
            now.taps[now.run] = []
        } else { return }
        earlier = []
    }

    /// The beat's length from taps made with it: the line through them all. A beat left out is counted, not stretched.
    static func beat(of taps: [Double]) -> Double {
        let gaps = zip(taps.dropFirst(), taps).map { $0 - $1 }, sorted = gaps.sorted()
        let middle = (sorted[sorted.count / 2] + sorted[(sorted.count - 1) / 2]) / 2
        var count = 0.0
        let counts = [0] + gaps.map { gap -> Double in count += max(1, (gap / middle).rounded()); return count }
        let meanCount = counts.reduce(0, +) / Double(counts.count), meanTime = taps.reduce(0, +) / Double(taps.count)
        let up = zip(counts, taps).reduce(0) { $0 + ($1.0 - meanCount) * ($1.1 - meanTime) }
        return up / counts.reduce(0) { $0 + ($1 - meanCount) * ($1 - meanCount) }
    }

    // MARK: What to show

    public var beatsTapped: Int { min(now.beatTaps.count, Self.beatTaps) }
    /// Beats a minute, as tapped.
    public var tappedSpeed: Int? { now.beat.map { Int((60 / $0).rounded()) } }

    /// What the next tap is for.
    public struct Coming: Hashable, Sendable {
        /// "Verse", or "Verse again".
        public var part: String
        /// "Tap when it changes to", "Tap when the Chorus starts".
        public var line: String
        /// The chord to come, to be shown very large; "End" after the last one.
        public var chord: String
        /// The two after it, in this part.
        public var after: [String]
        /// Chords of the part whose start was tapped, and how many there are.
        public var tapped: Int
        public var of: Int
        /// "Tap at the change to G", for VoiceOver.
        public var spoken: String
    }

    public var coming: Coming? {
        guard stage == .changes || stage == .resting else { return nil }
        let run = runs[now.run], tapped = now.taps[now.run].count
        let names = run.chords.map(\.shown)
        func later(_ i: Int) -> [String] { Array(names.dropFirst(i).prefix(2)) }
        if now.isResting {
            let back = runs[now.run - 1].resting
            let line = "Rest, and tap when \(Self.the(run.part.name)) starts."
            return Coming(part: back.joined(separator: ", then ") + " again", line: line, chord: names[0], after: later(1), tapped: 0, of: names.count, spoken: line)
        }
        if tapped == 0 {
            let line = "Tap when \(Self.the(run.part.name)) starts."
            return Coming(part: run.part.name, line: line, chord: names[0], after: later(1), tapped: 0, of: names.count, spoken: line)
        }
        if tapped < names.count {
            return Coming(part: run.part.name, line: "Tap when it changes to", chord: names[tapped], after: later(tapped + 1), tapped: tapped, of: names.count,
                          spoken: "Tap at the change to \(names[tapped])")
        }
        let line = run.next.map { "Tap when \(Self.the($0.name)) starts\($0.again ? " again" : "")." } ?? "Tap when it ends."
        return Coming(part: run.part.name, line: line, chord: run.next?.chord ?? "End", after: [], tapped: tapped, of: names.count, spoken: line)
    }

    /// "the Verse", but "Verse 2" and "Anna's part" as they are.
    static func the(_ name: String) -> String {
        ["verse", "chorus", "bridge", "intro", "pre-chorus", "solo", "ending"].contains(name.lowercased()) ? "the \(name)" : name
    }

    /// Parts that are done, and all there are to tap.
    public var partsDone: Int { zip(runs, now.taps).filter { $1.count > $0.chords.count }.count }
    public var partsToTap: Int { runs.count }

    // MARK: The result

    /// What the finished parts' taps come to. Nil when no part is finished.
    public var result: TapResult? {
        guard let beat = now.beat else { return nil }
        let bar = beats.count
        let done = zip(runs, now.taps).compactMap { run, taps -> TapResult.Tapped? in
            guard taps.count > run.chords.count, let found = ChordLengths(bar: bar, beat: beat).find(taps) else { return nil }
            return TapResult.Tapped(run: run, taps: taps, beats: found.beats, sure: found.sureness.map { $0 >= TapResult.sure })
        }
        return done.isEmpty ? nil : TapResult(sheet: sheet, found: done)
    }
}

/// The lengths and the speed found from the taps, to be looked at before they go into the song.
public struct TapResult: Hashable, Sendable {
    struct Tapped: Hashable, Sendable {
        var run: TapChanges.Run
        var taps: [Double]
        /// Beats, for each of the run's chords.
        var beats: [Int]
        var sure: [Bool]
        var seconds: Double { taps[taps.count - 1] - taps[0] }
    }

    /// A chord less sure than this is marked "Check".
    static let sure = 0.9

    private let sheet: ChordSheet
    /// As found from the taps, and with the beat twice as fast or slow once or more.
    private let found: [Tapped]
    private var tapped: [Tapped]
    /// 1: every chord twice as many beats as found; -1: half as many.
    private var twice = 0

    init(sheet: ChordSheet, found: [Tapped]) {
        self.sheet = sheet; self.found = found; tapped = found
    }

    public struct Part: Hashable, Identifiable, Sendable {
        public var id: String
        public var name: String
        public var boxes: [ChordSheet.Box]
        /// The boxes whose length the app is unsure of.
        public var unsure: Set<Int>
    }

    /// The tapped parts with their new boxes, in the order they were tapped.
    public var parts: [Part] {
        tapped.map { t in
            var boxes: [ChordSheet.Box] = [], unsure: Set<Int> = [], at = 0
            for (i, chord) in t.run.chords.enumerated() {
                let new = TapResult.boxes(Array(t.run.part.boxes[chord.boxes]), beats: t.beats[i], from: at, sheet.beats)
                if !t.sure[i] { unsure.formUnion(boxes.count..<(boxes.count + new.count)) }
                boxes += new
                at = (at + t.beats[i]) % sheet.beats.count
            }
            return Part(id: t.run.part.id, name: t.run.part.name, boxes: boxes, unsure: unsure)
        }
    }

    private static func exactSpeed(_ tapped: [Tapped]) -> Double {
        Double(tapped.reduce(0) { $0 + $1.beats.reduce(0, +) }) * 60 / max(tapped.reduce(0) { $0 + $1.seconds }, 0.001)
    }

    /// Beats a minute, over all that was tapped.
    public var speed: Int {
        min(max(Int(TapResult.exactSpeed(tapped).rounded()), ChordSheet.speeds.lowerBound), ChordSheet.speeds.upperBound)
    }

    public var unsureCount: Int { tapped.reduce(0) { $0 + $1.sure.filter { !$0 }.count } }

    /// The song with these lengths and this speed. Parts that were not tapped are as they were.
    public func applied(to sheet: ChordSheet) -> ChordSheet {
        var out = sheet
        for part in parts {
            guard let p = out.parts.firstIndex(where: { $0.id == part.id }) else { continue }
            out.parts[p].boxes = part.boxes
        }
        out.speed = speed
        return out
    }

    /// Why this cannot be used, or nil.
    public var problem: String? {
        let bars = applied(to: sheet).barCount
        return bars > ChordSheet.mostBars ? "This makes the song \(bars) bars long. The app takes up to \(ChordSheet.mostBars)." : nil
    }

    // MARK: Twice and half

    /// Every chord twice as many beats: the learner tapped every other beat. Nil when that is faster than the app goes.
    public var twiceAsLong: TapResult? { moved(1) }
    /// Every chord half as many: two taps were made to a beat. Nil when the lengths do not halve, or it gets too slow.
    public var halfAsLong: TapResult? { moved(-1) }

    private func moved(_ by: Int) -> TapResult? {
        var out = self
        out.twice += by
        out.tapped = found
        for _ in 0..<abs(out.twice) {
            var next: [Tapped] = []
            for t in out.tapped {
                guard let one = out.twice > 0 ? t.doubled : t.halved(bar: sheet.beats.count) else { return nil }
                next.append(one)
            }
            out.tapped = next
        }
        let speed = TapResult.exactSpeed(out.tapped).rounded()
        return speed >= Double(ChordSheet.speeds.lowerBound) && speed <= Double(ChordSheet.speeds.upperBound) ? out : nil
    }

    // MARK: Beats to boxes

    /// Boxes for a chord of some beats that begins `from` beats into a bar: what is left of that bar, whole bars, and the
    /// rest, since a box of a bar or more starts a new one. The learner's own boxes stay when they already say this.
    static func boxes(_ old: [ChordSheet.Box], beats: Int, from: Int, _ kind: ChordSheet.Beats) -> [ChordSheet.Box] {
        let bar = kind.count, name = old[0].text
        if from == 0, old.allSatisfy({ $0.length >= 4 }), old.reduce(0, { $0 + $1.length }) == beats / bar * 4, beats % bar == 0 { return old }
        /// Quarters of a bar for beats inside one. Three beats divide two and one, so the last two are one and one.
        func inside(_ n: Int, _ at: Int) -> [Int] {
            switch kind {
            case .four: return [n]
            case .three: return n == 2 && at == 1 ? [1, 1] : [n]
            case .six: return [2]
            }
        }
        var lengths: [Int] = [], left = beats
        if from > 0 {
            let first = min(left, bar - from)
            lengths += inside(first, from)
            left -= first
        }
        while left >= 2 * bar { lengths.append(8); left -= 2 * bar }
        if left >= bar { lengths.append(4); left -= bar }
        if left > 0 { lengths += inside(left, 0) }
        return lengths.map { ChordSheet.Box(name, length: $0) }
    }
}

extension TapResult.Tapped {
    var doubled: TapResult.Tapped {
        var out = self
        out.beats = beats.map { $0 * 2 }
        return out
    }

    /// Exactly half where the lengths allow it. Where a few do not, the taps are counted again with the slower beat;
    /// where most do not, the beat was right and there is no half.
    func halved(bar: Int) -> TapResult.Tapped? {
        var out = self
        if beats.allSatisfy({ $0 % 2 == 0 }), beats.reduce(0, +) % (2 * bar) == 0 {
            out.beats = beats.map { $0 / 2 }
            return out
        }
        let beat = seconds / Double(max(beats.reduce(0, +), 1))
        guard beats.filter({ $0 % 2 == 0 }).count * 4 >= beats.count * 3,
              let found = ChordLengths(bar: bar, beat: beat * 2).find(taps) else { return nil }
        out.beats = found.beats
        out.sure = found.sureness.map { $0 >= TapResult.sure }
        return out
    }
}
