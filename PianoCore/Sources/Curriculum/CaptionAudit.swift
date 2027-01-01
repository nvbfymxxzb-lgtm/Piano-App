import Foundation
import MusicModel
import PracticeEngine

/// Every hand line of a piece as the practice screen shows it, moment by moment, for `CaptionCheck`: behind
/// `CaptionTests` and `pianotool captions`.
public struct CaptionAudit {
    public struct Passage: Sendable {
        public var measures: ClosedRange<Int>
        public var hand: HandSelection = .both
        /// Nil: Wait for me. Otherwise in time, at this speed.
        public var tempoPercent: Int?
        /// Each moment as if the notes after it were hidden, as before a hidden bar in Learn it by heart.
        public var hidesNext = false

        public init(measures: ClosedRange<Int>, hand: HandSelection = .both, tempoPercent: Int? = nil, hidesNext: Bool = false) {
            self.measures = measures; self.hand = hand; self.tempoPercent = tempoPercent; self.hidesNext = hidesNext
        }
    }

    /// The counts of `CaptionCheck` over many passages.
    public struct Counts: Sendable {
        public var played = 0, changes = 0, distances = 0, stays = 0, couldStay = 0
        /// Moments whose coming move has a reason the notes show.
        public var whys = 0
        /// Moments at which a hand plays and its line has a fault.
        public var faulty = 0
        public var faults: [CaptionCheck.Fault: Int] = [:]
        /// "song, bar, notes: line" for each fault.
        public var examples: [(fault: CaptionCheck.Fault, text: String)] = []

        public init() {}

        public mutating func add(_ o: Counts) {
            played += o.played; changes += o.changes; distances += o.distances; stays += o.stays; couldStay += o.couldStay
            faulty += o.faulty; whys += o.whys
            faults.merge(o.faults, uniquingKeysWith: +)
            examples += o.examples
        }
        mutating func add(_ r: CaptionCheck.Result, _ moments: [CaptionCheck.Moment], _ title: String) {
            played += r.played; changes += r.changes; distances += r.distances; stays += r.stays; couldStay += r.couldStay
            faulty += Set(r.faults.lazy.map(\.index).filter { !moments[$0].notes.isEmpty }).count
            for f in r.faults { add(f.fault, moments[f.index], title) }
        }
        mutating func add(_ fault: CaptionCheck.Fault, _ m: CaptionCheck.Moment, _ title: String) {
            faults[fault, default: 0] += 1
            examples.append((fault, "\(title), bar \(m.bar): \(m.words)  “\(m.line)”"))
        }
    }

    public let piece: SongEntry
    let size: HandSize
    let kept: Set<String>?
    private let numbers: [String: Int]
    private let names: [String: String]

    /// `kept`: an easier version's notes; the others are left out of what is due, as the practice screen does.
    public init(piece: SongEntry, size: HandSize = .average, kept: Set<String>? = nil) {
        self.piece = piece
        self.size = size
        self.kept = kept
        numbers = ChordFingers.suggested(for: piece.score, size: size)
        names = Dictionary(piece.score.notes.map { ($0.id, $0.pitch.name) }, uniquingKeysWith: { a, _ in a })
    }

    public var whole: ClosedRange<Int> { 0...max(0, piece.score.measures.count - 1) }

    /// A passage as the screen shows it: the moments with each hand's line, and the lines themselves.
    public struct Shown {
        public var hands: [(hand: Hand, moments: [CaptionCheck.Moment], lines: [HandCueLine])] = []
        public var groups: [(key: Int64, value: [ExpectedAttack])] = []
        /// At each moment: why a hand is about to move, and each hand's next arrow in the music.
        public var whys: [[HandWhy]] = [], arrows: [[HandMove]] = []
        public var hidesNext = false
    }

    public func shown(_ p: Passage) -> Shown { prepared(p).shown }

    private func timeline(_ p: Passage) -> PassageTimeline {
        let t = piece.score.timeline(passage: piece.score.passage(measures: p.measures.lowerBound, p.measures.upperBound), tempoPercent: p.tempoPercent ?? 100)
        return kept.map { t.keeping(noteIds: $0) } ?? t
    }

    /// The `shown` moments, with what looks up the lines and the drawn hands (`NotedCheck`).
    func prepared(_ p: Passage) -> (shown: Shown, captions: HandCaptions, guide: HandGuide.Prepared) {
        let score = piece.score, timeline = timeline(p)
        let attacks = timeline.attacks(for: p.hand)
        let guide = HandGuide.Prepared(attacks: attacks, handSize: size, chordNumbers: numbers)
        let places = HandPlaces(attacks: attacks, handSize: size, names: names, guide: guide, level: piece.hintLevel, preferFlats: score.prefersFlats)
        let captions = HandCaptions(attacks: attacks, places: places, guide: guide, names: names, level: piece.hintLevel,
                                    preferFlats: score.prefersFlats, barStartsUs: timeline.measureStartsUs, inTime: p.tempoPercent != nil)
        var out = Shown(groups: ExpectedAttack.groupedByTime(attacks), hidesNext: p.hidesNext)
        out.whys = out.groups.enumerated().map { i, g in captions.whys(atUs: g.key, nextAtUs: p.hidesNext || i + 1 == out.groups.count ? nil : out.groups[i + 1].key) }
        out.arrows = out.groups.map { captions.nextMoves(atUs: $0.key) }
        let starts = timeline.measureStartsUs
        for (h, start) in captions.startLines.enumerated() {
            var moments: [CaptionCheck.Moment] = [], lines: [HandCueLine] = [], bar = 0
            for (i, (t, due)) in out.groups.enumerated() {
                let next = i + 1 < out.groups.count ? out.groups[i + 1].key : nil
                while bar + 1 < starts.count, starts[bar + 1] <= t { bar += 1 }
                let line = captions.lines(atUs: t, nextAtUs: p.hidesNext ? nil : next)[h]
                let frame = PracticeHands(shapes: guide.shapes(atUs: t), due: due, cues: [line], chordNumbers: numbers)
                let part = frame.parts.first { $0.hand == start.hand }
                var notes: [CaptionCheck.Note] = []
                for target in due.contains(where: { $0.hand == start.hand }) ? part?.targets ?? [] : [] {
                    let all = due.filter { $0.hand == start.hand && $0.midi == target.midi }
                    notes.append(.init(finger: target.finger, midi: target.midi, name: names[all[0].noteId] ?? MIDINote.name(target.midi),
                                       endUs: all.map { $0.timeUs + $0.durationUs }.max()!))
                }
                moments.append(.init(bar: score.measures[due[0].measureIndex].number, timeUs: t, barUs: barUs(bar, timeline),
                                     notes: notes, thumb: part?.thumb, tips: part?.tips, line: line.sentence))
                moments[moments.count - 1].at = due[0].position.doubleValue
                lines.append(line)
            }
            let end = captions.endLines[h]
            moments.append(.init(bar: "end", timeUs: timeline.totalUs, barUs: Int64.max, notes: [], thumb: nil, tips: nil, line: end.sentence))
            lines.append(end)
            out.hands.append((start.hand, moments, lines))
        }
        return (out, captions, guide)
    }

    private func barUs(_ i: Int, _ t: PassageTimeline) -> Int64 {
        let starts = t.measureStartsUs
        if i + 1 < starts.count { return starts[i + 1] - starts[i] }
        return i > 0 ? starts[i] - starts[i - 1] : Int64.max
    }

    /// Checks a passage: every line, the line before Start, and, with `goingBack`, the lines after going back to each bar.
    public func check(_ p: Passage, goingBack: Bool = false) -> Counts {
        var counts = Counts()
        let (shown, captions, _) = prepared(p)
        let title = "\(piece.id), bars \(piece.score.measures[p.measures.lowerBound].number)–\(piece.score.measures[p.measures.upperBound].number), \(p.hand)"
            + (p.tempoPercent.map { ", in time at \($0)%" } ?? "")
        let inTime = p.tempoPercent != nil
        for (h, (hand, moments, lines)) in shown.hands.enumerated() {
            counts.add(CaptionCheck.check(moments, hand: hand, inTime: inTime), moments, title)
            for (m, line) in zip(moments, lines) where !CaptionCheck.symbolsAgree(line) { counts.add(.symbols, m, title) }
            // Before Start: the first notes' position.
            var early = Array(moments.prefix((moments.firstIndex { !$0.notes.isEmpty } ?? 0) + 120))
            early[0].line = captions.startLines[h].sentence
            for f in CaptionCheck.check(early, hand: hand).faults where f.index == 0 { counts.add(f.fault, early[0], title + ", before Start") }
            if inTime { for i in CaptionAudit.brief(moments) { counts.add(.brief, moments[i], title) } }
            checkMore(shown, captions, h, moments, lines, inTime: inTime, title, &counts)
            if !inTime { counts.whys += shown.whys.reduce(0) { $0 + $1.filter { $0.hand == hand }.count } }
            guard goingBack else { continue }
            var bar = ""
            for (i, m) in moments.dropLast().enumerated() where i > 0 && m.bar != bar {
                bar = m.bar
                // Up to the hand's own first notes from there, seen with enough before and after to know where the hand is.
                let upTo = moments.indices.first { $0 >= i && !moments[$0].notes.isEmpty } ?? i
                let from = max(0, i - 120)
                var back = Array(moments[from..<min(moments.count, upTo + 120)])
                for k in i...upTo { back[k - from].line = captions.lines(atUs: moments[k].timeUs, nextAtUs: k + 1 < shown.groups.count ? shown.groups[k + 1].key : nil, wentBackTo: m.timeUs)[h].sentence }
                for f in CaptionCheck.check(back, hand: hand, wentBackTo: i - from).faults where (i...upTo).contains(from + f.index) {
                    counts.add(f.fault, back[f.index], title + ", back to bar \(bar)")
                }
            }
        }
        return counts
    }

    /// What is said and drawn beside the lines: after a slip, the reasons, the arrows in the music.
    func checkMore(_ shown: Shown, _ captions: HandCaptions, _ h: Int, _ moments: [CaptionCheck.Moment], _ lines: [HandCueLine],
                           inTime: Bool, _ title: String, _ counts: inout Counts) {
        // (`shown` holds what the screen gets: reasons and arrows are read from there.)
        let hand = shown.hands[h].hand, changes = [": move ", ": pass ", ": cross "]
        var slips = moments, step = -1
        let steps = moments.filter { !$0.notes.isEmpty }
        // From each moment on, the first line that tells of a change.
        var changeAt = [Int?](repeating: nil, count: moments.count + 1)
        if !inTime { for i in moments.indices.reversed() {
            changeAt[i] = !moments[i].notes.isEmpty && changes.contains { moments[i].line.contains($0) } ? i : changeAt[i + 1]
        } }
        for (i, m) in moments.dropLast().enumerated() {
            let next = i + 1 < shown.groups.count && !shown.hidesNext ? shown.groups[i + 1].key : nil
            if !m.notes.isEmpty { step += 1 }
            if !inTime {
                slips[i].line = captions.lines(atUs: m.timeUs, nextAtUs: next, slipped: true)[h].sentence
                // A hand that plays and stays names its finger then; every other line is as before.
                let named = slips[i].line.contains(": stay, ")
                let wants = !m.notes.isEmpty && m.line.contains(": stay") && m.notes.contains { $0.finger != nil }
                if named != wants || !wants && slips[i].line != m.line { counts.add(.slip, slips[i], title) }
            }
            for why in shown.whys[i] where why.hand == hand {
                if lines[i].then == nil || !CaptionCheck.isTrue(why.words, of: hand, steps, at: step + 1) {
                    var said = moments[i + 1]
                    said.line = why.words
                    counts.add(.why, said, title)
                }
            }
            // The arrow for the next change stands at the first line from here that tells of one, and points the same way.
            guard !inTime, let to = changeAt[i] else { continue }
            let arrow = shown.arrows[i].first { $0.hand == hand }
            let way = moments[to].line.contains("to the right,") ? 1 : moments[to].line.contains("to the left,") ? -1
                : moments[to].line.contains(": pass ") == (hand == .right) ? 1 : -1
            if arrow?.timeUs != moments[to].timeUs || arrow?.direction != way { counts.add(.arrow, m, title) }
        }
        if !inTime { for f in CaptionCheck.check(slips, hand: hand).faults { counts.add(f.fault, slips[f.index], title + ", after a slip") } }
    }

    /// In time: the lines that show for less than a second, on the beat (the notes due now change as soon as the ones
    /// before are played) or listening (they change with the music). A passage's only line has all the time there is.
    static func brief(_ moments: [CaptionCheck.Moment]) -> [Int] {
        var out: [Int] = [], from = 0
        let n = moments.count - 1
        guard n > 0 else { return [] }
        for i in 1...n where i == n || moments[i].line != moments[from].line {
            let listening = i < n ? moments[i].timeUs - moments[from].timeUs : Int64.max
            let onTheBeat = from > 0 ? moments[i - 1].timeUs - moments[from - 1].timeUs : Int64.max
            if min(listening, onTheBeat) < 1_000_000, !(from == 0 && i == n), !moments[from].line.isEmpty { out.append(from) }
            from = i
        }
        return out
    }
}

extension CaptionCheck.Moment {
    /// "F4/1 A4/2 D5/5", or "–" while only the other hand plays.
    public var words: String {
        notes.isEmpty ? "–" : notes.map { "\($0.name)\($0.midi / 12 - 1)/\($0.finger.map(String.init) ?? "-")" }.joined(separator: " ")
    }
}

/// Which passages are checked, by kind, so that the test and the command go through the same ones.
public enum CaptionSweep {
    public struct Job: Sendable {
        public var kind: String
        public var run: @Sendable () -> CaptionAudit.Counts
    }

    private static let hands = [HandSelection.both, .right, .left]

    /// Whole songs in Wait for me, both hands and each alone: the moments the plan counts.
    public static func whole(_ songs: [SongEntry]) -> [Job] {
        songs.map { song in Job(kind: "Whole songs, Wait for me") { check(song) { a in hands.map { .init(measures: a.whole, hand: $0) } } } }
    }

    public static func inTime(_ songs: [SongEntry], _ percent: Int) -> [Job] {
        songs.map { song in Job(kind: "Whole songs, in time at \(percent)%") { check(song) { a in hands.map { .init(measures: a.whole, hand: $0, tempoPercent: percent) } } } }
    }

    /// Stretches of 1, 2 and 4 bars, each going back to every bar in it. `every`: how many are left out between two.
    public static func stretches(_ songs: [SongEntry], every: Int = 1, tempoPercent: Int? = nil) -> [Job] {
        songs.flatMap { song in [1, 2, 4].map { length in
            Job(kind: "Stretches of 1, 2 and 4 bars" + (tempoPercent.map { ", in time at \($0)%" } ?? "")) {
                check(song, goingBack: true) { a in
                    stride(from: 0, to: a.piece.score.measures.count, by: length * every).flatMap { bar in
                        hands.map { .init(measures: bar...min(bar + length - 1, a.whole.upperBound), hand: $0, tempoPercent: tempoPercent) }
                    }
                }
            }
        } }
    }

    /// Going back into the middle of the whole song.
    public static func goingBack(_ songs: [SongEntry]) -> [Job] {
        songs.map { song in Job(kind: "Whole songs, going back to each bar") { check(song, goingBack: true) { a in hands.map { .init(measures: a.whole, hand: $0) } } } }
    }

    public static func nextHidden(_ songs: [SongEntry]) -> [Job] {
        songs.map { song in Job(kind: "Whole songs, the next notes hidden") { check(song) { a in hands.map { .init(measures: a.whole, hand: $0, hidesNext: true) } } } }
    }

    public static func handSizes(_ songs: [SongEntry]) -> [Job] {
        songs.flatMap { song in HandSize.allCases.filter { $0 != .average }.map { size in
            Job(kind: "Whole songs, the smaller hand") { check(song, size: size) { a in hands.map { .init(measures: a.whole, hand: $0) } } }
        } }
    }

    /// The small pieces made from a song: its warm-up, its hard parts' drills and stages, and its easier versions.
    public static func madeFrom(_ songs: [SongEntry]) -> [Job] {
        songs.map { song in Job(kind: "Warm-ups, hard parts and easier versions") {
            var counts = small(WarmUp.entry(for: song))
            let plan = HardParts.plan(for: song), audit = CaptionAudit(piece: song)
            for part in plan.parts {
                if let drill = HardParts.drillEntry(for: part, in: song) { counts.add(small(drill)) }
                for stage in part.stages where stage.source == .piece {
                    for tempo in [nil, 60, 100] { counts.add(audit.check(.init(measures: stage.first...stage.last, hand: stage.hand, tempoPercent: tempo))) }
                }
            }
            for step in EasierVersions.make(for: song)?.steps ?? [] {
                let easier = CaptionAudit(piece: song, kept: Set(step.keptNoteIds))
                for tempo in [nil, 60, 100] { counts.add(easier.check(.init(measures: easier.whole, hand: step.learningStep.hand, tempoPercent: tempo))) }
            }
            return counts
        } }
    }

    public static func pieces(_ kind: String, _ pieces: [SongEntry]) -> [Job] { pieces.map { p in Job(kind: kind) { small(p) } } }

    /// A made-up song in every way of playing it from its chords: plain, minor, seventh and slash chords, two in a bar.
    public static var fromChords: [SongEntry] {
        var sheet = ChordSheet(name: "Made up", beats: .four, speed: 80)
        sheet.add(ChordText.read("C Am F G C/E F#m7b5 G7 C Bb Eb Cm D7 G D/F# Em Am7 Dm7 G7 Cmaj7 C", beats: .four), to: nil)
        return ChordWay.allCases.compactMap { sheet.preview($0) }
    }

    /// Runs the jobs, several at a time; the counts of each kind, in the order the kinds first come.
    public static func run(_ jobs: [Job]) -> [(kind: String, counts: CaptionAudit.Counts)] {
        let lock = NSLock()
        nonisolated(unsafe) var done = [CaptionAudit.Counts?](repeating: nil, count: jobs.count)
        DispatchQueue.concurrentPerform(iterations: jobs.count) { i in
            let counts = jobs[i].run()
            lock.withLock { done[i] = counts }
        }
        var out: [(kind: String, counts: CaptionAudit.Counts)] = []
        for (job, counts) in zip(jobs, done) {
            if let k = out.firstIndex(where: { $0.kind == job.kind }) { out[k].counts.add(counts!) } else { out.append((job.kind, counts!)) }
        }
        return out
    }

    private static func small(_ piece: SongEntry) -> CaptionAudit.Counts {
        check(piece) { a in hands.flatMap { h in [nil, 60, 100].map { .init(measures: a.whole, hand: h, tempoPercent: $0) } } }
    }

    private static func check(_ piece: SongEntry, size: HandSize = .average, goingBack: Bool = false,
                              _ passages: (CaptionAudit) -> [CaptionAudit.Passage]) -> CaptionAudit.Counts {
        let audit = CaptionAudit(piece: piece, size: size)
        var counts = CaptionAudit.Counts()
        for p in passages(audit) { counts.add(audit.check(p, goingBack: goingBack)) }
        return counts
    }
}
