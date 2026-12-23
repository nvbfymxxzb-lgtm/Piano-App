import MusicModel

/// "Hear the difference" (docs/GRADING.md): a finished, graded run placed beside the written music, bar by bar, so the
/// two can be played one after the other. Worked out once, after the run, from its recorded keys and its report. It
/// reads the grade and never makes, changes or saves one.
public struct PerformanceComparison: Sendable {
    /// How much to listen to.
    public enum Span: String, CaseIterable, Hashable, Sendable { case bar, context, whole }

    /// A key the learner pressed.
    public struct Press: Hashable, Sendable {
        /// In time: from the start of the passage, the piano's delay taken off, as graded. Wait for me: from the first
        /// key, long waits shortened (`RunReplay`).
        public var timeUs: Int64
        /// When its sound ended: the release, or the pedal coming up after it.
        public var endUs: Int64
        public var pitch: Int
        public var velocity: Int
        public var verdict: RunReplay.Verdict
        /// The written notes it counted as (`ExpectedAttack.id`). Empty for a wrong, extra or set-aside key.
        public var attackIds: [String]
        /// The bar of the passage it belongs to: the bar of the note it was graded against, not merely where the clock
        /// was, so a late last note stays with its own bar.
        public var bar: Int
        public var seq: Int64
    }

    /// One thing the grader found.
    public struct Difference: Hashable, Sendable {
        /// `outOfTime`: the right key, but too early or late for the grader to count it (it graded one missed note and one
        /// extra key).
        public enum Kind: Int, Hashable, Sendable { case wrong, missed, outOfTime, extra, late, early }
        public var kind: Kind
        /// Its place in the passage, counted in bars as played: a repeated bar has two.
        public var bar: Int
        public var attack: ExpectedAttack?
        public var playedMidi: Int?
        /// Late is positive. Nil where nothing was timed, always so in Wait for me.
        public var errorUs: Int64?
        var timeUs: Int64
    }

    public let score: Score
    public let hand: HandSelection
    public let mode: PracticeMode
    /// The written passage at the speed practised.
    public let timeline: PassageTimeline
    public let presses: [Press]
    public let differences: [Difference]
    /// The bar with the most trouble (the one the result names), as a place in the passage. Nil when nothing went wrong.
    public let problemBar: Int?
    /// Wait for me: the presses that came after a wait the replay shortens.
    private let afterShortenedWait: Set<Int64>

    /// Whether a run can be compared, without working anything out: a graded one with keys the grader heard, and without
    /// a jump back in the middle, after which its keys belong to more than one time through.
    public static func isOffered(_ report: AttemptReport) -> Bool {
        report.result.isGraded && !report.rewound && report.evaluations.contains { !$0.observedSeqs.isEmpty }
    }

    /// Nil unless the run was graded and keys were heard (`isOffered`). `timeline`: the passage at the speed to hear it (In time, the
    /// speed it was graded at), an easier version's left-out notes already dropped.
    public init?(score: Score, timeline: PassageTimeline, hand: HandSelection, events: [PerformanceEvent], report: AttemptReport,
                 calibrationOffsetUs: Int64 = 0) {
        guard Self.isOffered(report), !timeline.measureIndexes.isEmpty else { return nil }
        let waiting = report.mode == .wait
        let firstOccurrence = timeline.passage.firstOccurrence
        let lastBar = timeline.measureIndexes.count - 1
        let written = timeline.attacks(for: hand)
        let byId = Dictionary(written.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func bar(of a: ExpectedAttack) -> Int { min(max(a.occurrenceIndex - firstOccurrence, 0), lastBar) }
        func bar(at time: Int64) -> Int { max(timeline.measureStartsUs.lastIndex { $0 <= time } ?? 0, 0) }

        var gradedAs: [Int64: [Evaluation]] = [:]
        for e in report.evaluations { for s in e.observedSeqs { gradedAs[s, default: []].append(e) } }

        // Wait for me: the music stood on one chord until its last key, so every key up to that one was played at it.
        var chords: [(attacks: [ExpectedAttack], doneSeq: Int64)] = []
        if waiting {
            var done: [Int64: Int64] = [:], at: [Int64: [ExpectedAttack]] = [:]
            for e in report.evaluations where e.classification == .hit {
                guard let a = e.expectedId.flatMap({ byId[$0] }), let s = e.observedSeqs.max() else { continue }
                done[a.timeUs] = max(done[a.timeUs] ?? s, s)
                at[a.timeUs, default: []].append(a)
            }
            chords = done.keys.sorted().map { (at[$0]!, done[$0]!) }
        }
        func chord(for seq: Int64) -> [ExpectedAttack] { (chords.first { $0.doneSeq >= seq } ?? chords.last)?.attacks ?? [] }

        // The keys as they sounded, from `RunReplay`: the pedal's held sound and struck-again keys are worked out there.
        let items = RunReplay.items(events: events, report: report, shortenPauses: waiting)
        let times = Dictionary(events.map { ($0.seq, $0.timeUs) }, uniquingKeysWith: { a, _ in a })
        // In time the replay starts at the first key; the comparison starts at the beat, or a late first note would
        // sound on time.
        let shift = waiting ? 0 : (items.first.flatMap { times[$0.seq] } ?? 0) - calibrationOffsetUs
        var made: [Press] = [], sounding: [Int: Int] = [:]
        for item in items {
            let time = item.timeUs + shift
            guard item.isOn else {
                if let i = sounding.removeValue(forKey: item.pitch) { made[i].endUs = time }
                continue
            }
            let graded = gradedAs[item.seq] ?? []
            let hits = item.verdict == .wrong ? [] : graded.compactMap(\.expectedId)
            let place: Int
            if waiting {
                place = chord(for: item.seq).first.map { bar(of: $0) } ?? 0
            } else if let a = graded.lazy.compactMap({ $0.expectedId.flatMap { byId[$0] } }).first {
                place = bar(of: a)
            } else {
                place = bar(at: time)
            }
            sounding[item.pitch] = made.count
            made.append(Press(timeUs: time, endUs: time, pitch: item.pitch, velocity: item.velocity, verdict: item.verdict,
                              attackIds: hits, bar: place, seq: item.seq))
        }
        // In time, keys pressed during the count-in are not graded, and are not part of the passage.
        if !waiting { made.removeAll { gradedAs[$0.seq] == nil } }
        guard !made.isEmpty else { return nil }
        presses = made

        var shortened: Set<Int64> = []
        if waiting {
            var previous: Int64?
            var long = false
            for e in events.sorted(by: { $0.seq < $1.seq }) {
                if let previous, e.timeUs - previous > RunReplay.longestWaitUs { long = true }
                previous = e.timeUs
                if e.type == .noteOn { if long { shortened.insert(e.seq) }; long = false }
            }
        }
        afterShortenedWait = shortened

        // What the grader found, each at its bar.
        let pressBySeq = Dictionary(made.map { ($0.seq, $0) }, uniquingKeysWith: { a, _ in a })
        var found: [Difference] = []
        var tally: [Int: Int] = [:]      // as `Evaluator.report` weighs them, but by bar as played
        for e in report.evaluations {
            let a = e.expectedId.flatMap { byId[$0] }
            let press = e.observedSeqs.first.flatMap { pressBySeq[$0] }
            var made: Difference?
            switch e.classification {
            case .wrongPitch:
                // In Wait for me a wrong key names only the nearest key due; the chord it was played at has the note.
                let due = a ?? press.flatMap { p in chord(for: p.seq).first { $0.midi == e.expectedMidi } }
                made = press.map { Difference(kind: .wrong, bar: due.map { bar(of: $0) } ?? $0.bar, attack: due, playedMidi: $0.pitch,
                                              errorUs: nil, timeUs: $0.timeUs) }
            case .missed:
                made = a.map { Difference(kind: .missed, bar: bar(of: $0), attack: $0, playedMidi: nil, errorUs: nil, timeUs: $0.timeUs) }
            case .extra:
                made = press.map { Difference(kind: .extra, bar: $0.bar, attack: nil, playedMidi: $0.pitch, errorUs: nil, timeUs: $0.timeUs) }
            case .early, .late:
                made = a.map { Difference(kind: e.classification == .late ? .late : .early, bar: bar(of: $0), attack: $0,
                                          playedMidi: $0.midi, errorUs: e.onsetErrorUs, timeUs: $0.timeUs) }
            case .hit, .onTime, .excluded: break
            }
            guard let made else { continue }
            tally[made.bar, default: 0] += made.kind == .late || made.kind == .early ? 1 : 2
            found.append(made)
        }
        differences = Self.pairedOutOfTime(found, written: written).sorted {
            ($0.timeUs, $0.kind.rawValue, $0.attack?.midi ?? 0) < ($1.timeUs, $1.kind.rawValue, $1.attack?.midi ?? 0)
        }

        // The bar the result names; when a repeat plays it twice, the time through that went worse.
        problemBar = report.troubleMeasures.first.flatMap { measure in
            timeline.measureIndexes.indices.filter { timeline.measureIndexes[$0] == measure && tally[$0] != nil }
                .max { (tally[$0]!, -$0) < (tally[$1]!, -$1) }
        }
        self.score = score; self.hand = hand; self.mode = report.mode; self.timeline = timeline
    }

    /// Furthest a missed note's own key may have come from its beat to be told as early or late.
    static let outOfTimeUs: Int64 = 600_000

    /// A note played well outside the grading window is graded as one missed note and one extra key. When the extra key
    /// is that note's own, and no other written one is nearer, it is one difference: the right key at the wrong time.
    private static func pairedOutOfTime(_ found: [Difference], written: [ExpectedAttack]) -> [Difference] {
        var out = found.filter { $0.kind != .missed }
        for miss in found where miss.kind == .missed {
            guard let a = miss.attack,
                  let i = out.indices.filter({ out[$0].kind == .extra && out[$0].playedMidi == a.midi && abs(out[$0].timeUs - a.timeUs) <= outOfTimeUs })
                    .min(by: { abs(out[$0].timeUs - a.timeUs) < abs(out[$1].timeUs - a.timeUs) }),
                  !written.contains(where: { $0.midi == a.midi && $0.id != a.id && abs($0.timeUs - out[i].timeUs) < abs(a.timeUs - out[i].timeUs) })
            else { out.append(miss); continue }
            let error = out[i].timeUs - a.timeUs
            out.remove(at: i)
            out.append(Difference(kind: .outOfTime, bar: miss.bar, attack: a, playedMidi: a.midi, errorUs: error, timeUs: a.timeUs))
        }
        return out
    }

    // MARK: What to listen to

    private var allBars: ClosedRange<Int> { 0...(timeline.measureIndexes.count - 1) }

    /// The bars of the passage a span covers, as places in it.
    public func bars(_ span: Span) -> ClosedRange<Int> {
        guard let p = problemBar else { return allBars }
        switch span {
        case .bar: return p...p
        case .context: return max(p - 1, 0)...min(p + 1, allBars.upperBound)
        case .whole: return allBars
        }
    }

    /// The spans worth offering, the first the one to start with: none that repeats another, and only the whole
    /// passage when nothing went wrong.
    public var spans: [Span] {
        guard problemBar != nil else { return [.whole] }
        var out: [Span] = []
        for span in Span.allCases where span == .whole || bars(span) != allBars { out.append(span) }
        return out
    }

    /// "Bar 3", "Bars 2–4".
    public func name(_ span: Span) -> String {
        let b = bars(span)
        let first = number(b.lowerBound), last = number(b.upperBound)
        return b.count == 1 ? "Bar \(first)" : "Bars \(first)–\(last)"
    }

    private func number(_ bar: Int) -> String { score.measures[timeline.measureIndexes[bar]].number }

    /// The bars to open for practice, and the speed: the listening speed if slower than the run, else three quarters of
    /// it, on the speeds the app offers. Bars either side of a repeat's jump cannot be practised as one loop: then only
    /// the problem bar.
    public func practice(_ span: Span, listeningAt percent: Int) -> (firstMeasure: Int, lastMeasure: Int, tempoPercent: Int) {
        var measures = Array(timeline.measureIndexes[bars(span)])
        if span != .whole, let p = problemBar, zip(measures, measures.dropFirst()).contains(where: { $1 != $0 + 1 }) {
            measures = [timeline.measureIndexes[p]]
        }
        let slower = timeline.tempoPercent * (percent < 100 ? percent : 75) / 100
        let lowest = Score.practicePercents.first ?? 40, highest = Score.practicePercents.last ?? 120
        return (measures.min()!, measures.max()!, min(max(slower / 5 * 5, lowest), highest))
    }

    // MARK: What to say

    /// The most important difference, in one sentence, from the grade alone.
    public var headline: String {
        guard let p = problemBar, let d = differences.filter({ $0.bar == p }).min(by: { Self.rank($0) < Self.rank($1) }) else {
            return mode == .wait ? "No wrong keys in this run." : "No wrong, missed, early or late notes in this run."
        }
        return sentence(d)
    }

    /// Notes before timing; within a kind, the first played, and of late and early notes the furthest off.
    private static func rank(_ d: Difference) -> (Int, Int64) {
        let timing = d.kind == .late || d.kind == .early
        return (timing ? Difference.Kind.late.rawValue : d.kind.rawValue, timing ? -abs(d.errorUs ?? 0) : d.timeUs)
    }

    /// Which hand pressed a key cannot be known from the piano: only in a run of one hand is it "your right hand".
    /// With both hands the sentence says whose written note it was.
    public func sentence(_ d: Difference) -> String {
        let place = "in bar \(number(d.bar))\(timeThrough(d.bar))"
        let mine = hand == .both ? nil : (hand == .right ? "Your right hand" : "Your left hand")
        let note = d.attack.map { name($0) } ?? ""
        let theirs = hand == .both ? d.attack.map { "the \($0.hand == .right ? "right" : "left") hand's \(note)" } ?? note : note
        let played = d.playedMidi.map { name($0) } ?? ""
        let off = d.errorUs.map { "about \(Self.seconds($0)) \($0 < 0 ? "early" : "late")" } ?? ""
        switch d.kind {
        case .wrong:
            guard let a = d.attack, let key = d.playedMidi else { return "\(mine ?? "You") played a wrong \(played) \(place)." }
            if note == played, (key - a.midi) % 12 == 0 {
                let n = abs(key - a.midi) / 12
                return "\(mine ?? "You") played \(theirs) \(n == 1 ? "an octave" : "\(n) octaves") too \(key > a.midi ? "high" : "low") \(place)."
            }
            return "\(mine ?? "You") played \(played) instead of \(theirs) \(place)."
        case .missed: return "\(mine ?? "You") missed \(theirs) \(place)."
        case .extra: return "\(mine ?? "You") played an extra \(played) \(place)."
        case .outOfTime: return "\(mine ?? "You") played \(theirs) \(off) \(place), too far from the beat to count."
        case .late, .early: return "\(mine ?? "You") played \(theirs) \(off) \(place)."
        }
    }

    private static func seconds(_ us: Int64) -> String {
        let tenths = max(1, (abs(us) + 50_000) / 100_000)
        return "\(tenths / 10).\(tenths % 10) seconds"
    }

    /// ", the second time through" for a bar the passage plays more than once.
    private func timeThrough(_ bar: Int) -> String {
        let measure = timeline.measureIndexes[bar]
        guard timeline.measureIndexes.filter({ $0 == measure }).count > 1 else { return "" }
        let turn = timeline.measureIndexes[...bar].filter { $0 == measure }.count
        return turn == 1 ? ", the first time through" : turn == 2 ? ", the second time through" : ", time \(turn) through"
    }

    private func name(_ a: ExpectedAttack) -> String {
        score.notes.first { $0.id == a.noteId }?.pitch.name ?? name(a.midi)
    }

    private func name(_ midi: Int) -> String {
        (score.notes.first { $0.midi == midi }?.pitch ?? SpelledPitch.from(midi: midi, preferFlats: score.prefersFlats)).name
    }

    /// Everything found in a span, counted: "2 wrong notes, 1 late note". Nil when there is nothing.
    public func counts(_ span: Span) -> String? {
        let b = bars(span)
        let here = differences.filter { b.contains($0.bar) }
        let parts: [String] = [("wrong", Difference.Kind.wrong), ("missed", .missed), ("out of time", .outOfTime), ("extra", .extra),
                               ("late", .late), ("early", .early)].compactMap { word, kind in
            let n = here.filter { $0.kind == kind }.count
            guard n > 0 else { return nil }
            return kind == .outOfTime ? "\(n) out of time" : "\(n) \(word) note\(n == 1 ? "" : "s")"
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// What the learner should know about how a span is played back, in plain sentences. Empty when there is nothing.
    public func notes(_ span: Span) -> [String] {
        let b = bars(span)
        var out: [String] = []
        let mine = presses.filter { b.contains($0.bar) }
        if mode == .wait {
            let cut = mine.dropFirst().contains { afterShortenedWait.contains($0.seq) }
            out.append("The music waited for you, so listen to the notes, not the timing." + (cut ? " Your long pauses are shortened." : ""))
        }
        if mine.isEmpty { out.append("No keys were heard here, so your playing is silent.") }
        let start = timeline.measureStartsUs[b.lowerBound]
        if b.lowerBound > 0, timeline.attacks(for: hand).contains(where: { $0.timeUs < start && $0.timeUs + $0.durationUs > start + 50_000 }) {
            out.append("Notes held over from the bar before are left out of both.")
        }
        return out
    }

    // MARK: What to show

    /// The music to draw for a span, and where each bar of the passage is in it.
    public struct Page: Sendable {
        public let score: Score
        /// Only one hand was practised: draw its staff alone.
        public let singleStaff: Bool
        /// Bar of the passage -> measure of `score`.
        let drawn: [Int: Int]
        /// The measures of `score` the span covers; the others are there for context.
        public let highlighted: ClosedRange<Int>
        let firstOccurrence: Int

        /// The note's key on the drawn music (`ScoreNote.matchKey`). Nil when its bar is not on this page.
        public func key(_ a: ExpectedAttack) -> String? {
            drawn[a.occurrenceIndex - firstOccurrence].map { "\($0):\(a.midi):\(a.onsetInMeasure.n)/\(a.onsetInMeasure.d)" }
        }
    }

    /// The problem bar is drawn with the bars either side, in the order they were played, so the two shorter spans share
    /// one page. The whole passage is drawn as printed, its repeats as signs.
    public func page(_ span: Span) -> Page {
        let shown = span == .whole ? allBars : bars(.context)
        let played = timeline.measureIndexes
        var order: [Int] = [], drawn: [Int: Int] = [:]
        if span == .whole {
            order = Array(Set(played)).sorted()
            let place = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element, $0.offset) })
            for b in shown { drawn[b] = place[played[b]] }
        } else {
            for b in shown { drawn[b] = order.count; order.append(played[b]) }
        }
        var measures: [Measure] = [], notes: [ScoreNote] = []
        let byMeasure = Dictionary(grouping: score.notes, by: \.measureIndex)
        for (i, m) in order.enumerated() {
            var measure = score.measures[m]
            measure.index = i
            if span != .whole { measure.repeatStart = false; measure.repeatEnd = false; measure.endings = [] }
            measures.append(measure)
            // A tie to a bar that is not drawn beside this one would point at nothing.
            let cutBefore = i == 0 || order[i - 1] != m - 1, cutAfter = i == order.count - 1 || order[i + 1] != m + 1
            for var n in byMeasure[score.measures[m].index] ?? [] where hand == .both || n.hand.rawValue == hand.rawValue {
                n.measureIndex = i
                if cutBefore, n.onset == .zero { n.tie = n.tie == .stop ? nil : n.tie == .continue ? .start : n.tie }
                if cutAfter, n.onset + n.duration >= measure.length { n.tie = n.tie == .start ? nil : n.tie == .continue ? .stop : n.tie }
                notes.append(n)
            }
        }
        let b = bars(span)
        let marked = b.compactMap { drawn[$0] }
        return Page(score: Score(title: "", measures: measures, notes: notes), singleStaff: hand != .both, drawn: drawn,
                    highlighted: (marked.min() ?? 0)...(marked.max() ?? 0), firstOccurrence: timeline.passage.firstOccurrence)
    }

    /// The differences on the drawn notes, by the music page's mark names. A note with two (a repeat drawn once) shows
    /// the more serious. An extra key has no written note: the keyboard shows it.
    public func marks(on page: Page) -> [String: [String]] {
        var state: [String: Difference.Kind] = [:]
        for d in differences {
            guard let key = d.attack.flatMap({ page.key($0) }) else { continue }
            if let old = state[key], old.rawValue <= d.kind.rawValue { continue }
            state[key] = d.kind
        }
        var out: [String: [String]] = [:]
        for d in differences {
            guard let key = d.attack.flatMap({ page.key($0) }), state[key] == d.kind else { continue }
            state[key] = nil
            let name: String
            switch d.kind {
            case .wrong: name = "wrong"
            case .missed: name = "missed"
            case .late: name = "late"
            case .early: name = "early"
            case .outOfTime: name = (d.errorUs ?? 0) < 0 ? "early" : "late"
            case .extra: continue
            }
            out[name, default: []].append(key)
        }
        return out
    }

    /// The mark names in the order to draw them. A chord is one shape and takes the last colour it is given, so the most
    /// serious comes last: a chord with a wrong and a late note is always shown as wrong.
    public static let markOrder = ["early", "late", "missed", "wrong"]

    /// An easier version's left-out notes on the page, to grey.
    public func droppedKeys(on page: Page) -> [String] { Array(Set(timeline.droppedAttacks.compactMap { page.key($0) })).sorted() }
}
