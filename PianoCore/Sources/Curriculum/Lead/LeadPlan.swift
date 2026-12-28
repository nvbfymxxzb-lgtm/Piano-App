import Foundation
import MusicModel
import PracticeEngine

// "The app leads" (docs/THE-APP-LEADS.md): a lesson that runs as one. The parts of the song, the cards and the words about
// the notes are "Teach me this song"'s (`TeachPlan`). Here is what is asked in what order when all goes well: the route.
// What a run changes about it is `LeadSession`.

/// One thing on a lesson's route.
public struct LeadItem: Hashable, Sendable, Identifiable {
    public enum Kind: String, Hashable, Sendable {
        /// Teach me's card, its shapes on the keys, and its pattern from memory: nothing is graded.
        case card, find, memory
        /// A step of the song, or a bar or two of it that has none.
        case play, piece
        /// The line before this one, before the two are joined.
        case line
        case join
        /// A longer stretch of the whole song.
        case stretch
        /// "Play it for yourself": no marks and no result.
        case free
    }
    public var id: String
    public var kind: Kind
    public var bars: ClosedRange<Int>
    public var hand: HandSelection
    public var mode: PracticeMode
    public var percent: Int
    /// The step of the song it is, whose tick it earns by the usual rules.
    public var songStep: String?
    /// Teach me's step: its card, its shapes, its line about the hands together.
    public var teach: TeachStep?

    /// It is played and graded.
    public var isPlayed: Bool { switch kind { case .card, .find, .memory, .free: return false; default: return true } }
    var ask: LeadAsk { LeadAsk(.route, bars, hand, mode, percent) }
}

public struct LeadLesson: Hashable, Sendable, Identifiable {
    /// Teach me's lesson id, or its own for the whole song in stretches.
    public var id: String
    public var number: Int
    public var title: String
    public var summary: String
    public var minutes: Int
    public var bars: ClosedRange<Int>
    /// The song joined up, not a line of it.
    public var isWhole: Bool
    public var items: [LeadItem]

    /// The song's own steps in it: what decides whether it is done.
    public var songSteps: [String] { items.compactMap { $0.kind == .line ? nil : $0.songStep } }
    /// Both hands have a step in it, and each has one before that: it can begin with both hands instead.
    var canStartTogether: Bool { items.contains { $0.kind == .play && $0.hand == .both && $0.mode == .wait } }
    /// Teach me's first half of a long lesson: one hand at a time, and nothing with both.
    var isOneHandAtATime: Bool { !isWhole && !items.contains { $0.kind == .play && $0.hand == .both } }
}

/// A song's lessons as the app leads through them.
public struct LeadPlan: Sendable {
    public let songId: String
    public let lessons: [LeadLesson]
    public let needs: StepNeeds
    public let teach: TeachPlan
    let words: TeachWords
    let music: SongMusic
    let score: Score
    /// The song in lines, those that come back too.
    let lines: [ClosedRange<Int>]
    public let title: String
    /// Only one hand has anything to play.
    let hasOneHand: Bool
    private let steps: [LearningStep]

    /// Nil where Teach me has no plan: the song's page stays as it is.
    public static func make(_ song: SongEntry, teach: TeachPlan) -> LeadPlan? {
        guard !teach.lessons.isEmpty, teach.songId == song.id else { return nil }
        return LeadPlan(song, teach)
    }
    public static func make(_ song: SongEntry, handSize: HandSize = .average) -> LeadPlan? {
        TeachPlan.make(song, handSize: handSize).flatMap { make(song, teach: $0) }
    }

    /// For one turn that stands alone (`LeadSession.init(alone:)`): no patterns are looked for.
    init(alone song: SongEntry, _ lesson: LeadLesson) {
        songId = song.id; title = song.title; score = song.score; steps = song.steps
        teach = TeachPlan(songId: song.id, intro: "", map: [], headline: nil, lessons: [], cells: [:])
        words = TeachWords(score: song.score); music = SongMusic(song.score); needs = StepNeeds.of(song)
        hasOneHand = false; lines = [lesson.bars]; lessons = [lesson]
    }

    /// Music longer than this is a lesson by itself.
    static let longStretchSeconds = 180.0
    /// "Play it for yourself" goes back no further than this.
    static let freeSeconds = 90.0
    /// About how long a lesson of short stretches is, played once.
    static let lessonSeconds = 420.0

    private init(_ song: SongEntry, _ teach: TeachPlan) {
        songId = song.id; title = song.title; self.teach = teach; score = song.score
        words = TeachWords(score: song.score); music = SongMusic(song.score); needs = StepNeeds(song); steps = song.steps
        hasOneHand = Set(song.score.notes.filter { $0.isAttack && !$0.isGrace }.map(\.hand)).count < 2
        let count = song.score.measures.count
        // Where only the different phrases are taught (songs from chords), a phrase that comes back starts a line too.
        let starts = Set(song.phrases.map(\.lowerBound))
        var cuts = (0..<count).filter { starts.contains(song.twins[$0] ?? $0) }
        if cuts.first != 0 { cuts.insert(0, at: 0) }
        let own = cuts.enumerated().map { i, a in a...((i + 1 < cuts.count ? cuts[i + 1] : count) - 1) }
        lines = own
        let known = music
        var seconds = [0.0]
        for i in 0..<count { seconds.append(seconds[i] + song.score.barSeconds(i)) }
        func length(_ r: ClosedRange<Int>, _ percent: Int) -> Double { (seconds[r.upperBound + 1] - seconds[r.lowerBound]) * 100 / Double(percent) }

        let last = teach.lessons.last!
        let wholeSteps = last.steps.contains { $0.songStep == "whole.70" }
        var out: [LeadLesson] = []
        // A line's own step at 60%, for the line before a join.
        func slow(_ r: ClosedRange<Int>) -> LearningStep? {
            song.steps.first { $0.kind == .phrase && $0.firstMeasure == r.lowerBound && $0.lastMeasure == r.upperBound && $0.hand == .both && $0.mode == .rhythm && $0.tempoPercent == 60 }
        }
        func item(_ kind: LeadItem.Kind, _ s: TeachStep) -> LeadItem {
            LeadItem(id: s.id, kind: kind, bars: s.bars, hand: s.hand, mode: s.mode, percent: s.tempoPercent, songStep: s.songStep, teach: s)
        }
        for lesson in teach.lessons.dropLast(wholeSteps ? 1 : 0) {
            var items: [LeadItem] = []
            for s in lesson.steps {
                switch s.kind {
                case .look: items.append(item(.card, s))
                case .find: items.append(item(.find, s))
                case .turn: items.append(item(.memory, s))
                case .piece: items.append(item(.piece, s))
                case .play:
                    guard song.steps.first(where: { $0.id == s.songStep })?.kind == .join else { items.append(item(.play, s)); continue }
                    // One after the other before they are joined: the line just played needs no second time.
                    if let split = own.first(where: { $0.lowerBound > s.bars.lowerBound && s.bars.contains($0.lowerBound) })?.lowerBound,
                       own.filter({ s.bars.contains($0.lowerBound) }).count == 2 {
                        let before = s.bars.lowerBound...(split - 1), after = split...s.bars.upperBound
                        let other = items.last(where: { $0.mode == .rhythm })?.bars == after ? before : after
                        if let step = slow(other) {
                            items.append(LeadItem(id: "line.\(other.lowerBound)-\(other.upperBound)", kind: .line, bars: other, hand: .both, mode: .rhythm, percent: 60, songStep: step.id))
                        }
                    }
                    items.append(item(.join, s))
                }
            }
            // For yourself: everything up to here, or as much of its end as a minute and a half holds.
            if items.contains(where: { $0.kind == .play && $0.mode == .rhythm }) || items.contains(where: { $0.kind == .play && $0.hand == .both }) {
                let end = lesson.bars.upperBound
                var from = lesson.bars.lowerBound
                for l in own.reversed() where l.lowerBound < from && length(l.lowerBound...end, 60) <= LeadPlan.freeSeconds { from = l.lowerBound }
                items.append(LeadItem(id: "free.\(from)-\(end)", kind: .free, bars: from...end, hand: .both, mode: .wait, percent: 100))
            }
            out.append(LeadLesson(id: lesson.id, number: out.count + 1, title: lesson.title, summary: lesson.summary, minutes: lesson.minutes, bars: lesson.bars, isWhole: false, items: items))
        }
        guard wholeSteps else { lessons = out; return }

        // The song joined up, in stretches that double.
        let all = 0...(count - 1)
        var stretches: [LeadItem] = last.steps.filter { $0.songStep != "whole.70" }.map { item(.join, $0) }
        var size = 4
        while size < own.count {
            var seen: [ClosedRange<Int>] = []
            for a in stride(from: 0, to: own.count, by: size) {
                let b = min(a + size, own.count) - 1
                let r = own[a].lowerBound...own[b].upperBound
                // A short tail was joined one size smaller; music that comes back is joined already.
                guard (b - a + 1) * 2 > size, r != all, !seen.contains(where: { known.same($0, r) }) else { continue }
                seen.append(r)
                stretches.append(LeadItem(id: "stretch.\(r.lowerBound)-\(r.upperBound)", kind: .stretch, bars: r, hand: .both, mode: .rhythm, percent: 70))
            }
            size *= 2
        }
        for s in song.steps where [.wholeSlow, .wholeFull, .perform].contains(s.kind) {
            var one = LeadItem(id: s.id, kind: .stretch, bars: all, hand: s.hand, mode: s.mode, percent: s.tempoPercent, songStep: s.id)
            if s.kind == .wholeSlow { one.teach = last.steps.last { $0.songStep == s.id } }
            stretches.append(one)
        }
        var group: [LeadItem] = [], taken = 0.0
        func close() {
            guard let first = group.first else { return }
            let r = group.map(\.bars.lowerBound).min()!...group.map(\.bars.upperBound).max()!
            let whole = group.filter { ["whole.70", "whole.100", "perform"].contains($0.songStep ?? "") }
            let title: String, summary: String
            if whole.isEmpty { title = "\(TeachWords.capital(TeachWords(score: song.score).bars(r))), joined up"; summary = "Lines you know, in longer stretches at 70% speed." }
            else if whole.first?.songStep == "whole.70" { title = "The whole song"; summary = group.count > whole.count ? "Longer and longer stretches, then all of it." : whole.count > 1 ? "All of it: slowly, then at full speed." : "All of it, at 70% speed." }
            else if whole.first?.songStep == "whole.100" { title = "The whole song, full speed"; summary = "All of it, at its own speed." }
            else { title = "Perform"; summary = "The whole song once more, for the music." }
            out.append(LeadLesson(id: "whole.\(first.id)", number: out.count + 1, title: title, summary: summary, minutes: max(1, Int((taken / 60 * 1.4).rounded())), bars: r, isWhole: true, items: group))
            group = []; taken = 0
        }
        for s in stretches {
            let time = length(s.bars, s.percent)
            if !group.isEmpty, time > LeadPlan.longStretchSeconds || taken + time > LeadPlan.lessonSeconds || group.last.map({ length($0.bars, $0.percent) > LeadPlan.longStretchSeconds }) == true { close() }
            group.append(s); taken += time
        }
        close()
        lessons = out
    }

    // MARK: Reading it

    public func lesson(id: String?) -> LeadLesson? { id.flatMap { id in lessons.first { $0.id == id } } }
    /// What a part of a lesson is called where they are all listed: "Left hand alone", "Bars 1–8 joined, at 60% speed".
    public func name(of i: LeadItem) -> String {
        let bars = TeachWords.capital(LeadWords(plan: self).place(i.bars)), speed = i.mode == .wait ? "" : ", in time at \(i.percent)%"
        if i.songStep == "perform" { return "Perform the whole song" }
        switch i.kind {
        case .card: return i.hand == .both || hasOneHand ? "What to see" : "What to see: \(i.hand == .left ? "left" : "right") hand"
        case .find, .memory: return i.teach?.title ?? bars
        case .play: return (hasOneHand ? "Play it" : i.hand == .both ? "Both hands" : "\(i.hand == .left ? "Left" : "Right") hand alone") + (i.mode == .wait ? "" : speed)
        case .piece: return i.teach?.title ?? bars
        case .line: return bars + speed
        case .join, .stretch: return (i.bars.count == score.measures.count ? "The whole song" : "\(bars) joined") + speed
        case .free: return "\(bars) for yourself"
        }
    }

    /// Teach me's lesson with this step in it, for its strip of boxes.
    public func teachLesson(of item: LeadItem) -> TeachLesson? { item.teach.flatMap { s in teach.lessons.first { $0.steps.contains { $0.id == s.id } } } }
    /// The id Teach me keeps for this lesson: the song's last ones are one lesson there.
    public func teachLesson(_ lesson: LeadLesson) -> String? { (teach.lessons.first { $0.id == lesson.id } ?? teach.lessons.last)?.id }
    /// Ticked, or not needed.
    func isDone(_ lesson: LeadLesson, settled: Set<String>, stretches: Set<String>) -> Bool {
        let own = lesson.songSteps, plain = lesson.items.filter { $0.kind == .stretch && $0.songStep == nil }
        return own.count + plain.count > 0 && own.allSatisfy(settled.contains) && plain.allSatisfy { stretches.contains($0.id) || isCovered($0, by: settled) }
    }

    /// The song's step with exactly these bars, hand, mode and speed: one still open before one that is done.
    func step(_ ask: LeadAsk, settled: Set<String>) -> String? {
        let same = steps.filter { $0.kind != .listen && $0.kind != .mix && $0.firstMeasure == ask.first && $0.lastMeasure == ask.last && $0.hand == ask.hand && $0.mode == ask.mode && ($0.mode == .wait || $0.tempoPercent == ask.percent) }
        return (same.first { !settled.contains($0.id) && $0.kind != .perform } ?? same.first)?.id
    }

    /// A stretch that is no step of the song: joined already by something longer or faster.
    func isCovered(_ i: LeadItem, by done: Set<String>) -> Bool {
        let own = LearningStep(id: i.id, kind: .join, title: "", detail: "", firstMeasure: i.bars.lowerBound, lastMeasure: i.bars.upperBound, hand: i.hand, mode: i.mode, tempoPercent: i.percent)
        return steps.contains { done.contains($0.id) && StepNeeds.covers($0, own) }
    }

    /// "bars 5–8", as Teach me says it.
    public func bars(_ r: ClosedRange<Int>) -> String { words.bars(r) }
    /// The first time a line is asked for before a join: the reason is given once.
    var firstLine: String? { lessons.lazy.flatMap(\.items).first { $0.kind == .line }?.id }
    public func bars(_ b: [Int]) -> String { words.bars(b) }

    /// Where that hand first has these notes: what the keys show for them is kept once.
    func taught(_ s: LeadSpot) -> LeadSpot {
        let of = s.hand == .left ? music.left : music.right
        return LeadSpot(of.indices.contains(s.bar) ? of[s.bar] : s.bar, s.hand)
    }

    /// Whether that hand strikes anything there.
    func plays(_ hand: HandSelection, _ bar: Int) -> Bool {
        guard music.hands.indices.contains(bar) else { return false }
        switch hand { case .both: return !music.hands[bar].isEmpty; case .left: return music.hands[bar].contains(.left); case .right: return music.hands[bar].contains(.right) }
    }

    /// The shapes one hand holds in these bars, each as one chord, where it breaks them up in the song.
    func chords(_ hand: Hand, _ r: ClosedRange<Int>) -> (keys: [[TeachKey]], cells: [TeachCell])? {
        let cells = (teach.cells[hand] ?? []).filter { r.contains($0.bar) && !$0.isRest }
        guard !cells.isEmpty, cells.count <= 6 else { return nil }
        var keys: [[TeachKey]] = [], broken = false
        for c in cells {
            guard let s = c.shape, s.keys.count >= 2, s.keys.last!.midi - s.keys[0].midi <= 12 else { return nil }
            if s.strikes.count > 1 { broken = true }
            keys.append(s.keys)
        }
        return broken ? (keys, cells) : nil
    }
}

extension Score {
    /// How long a bar lasts at its written speed.
    func barSeconds(_ bar: Int) -> Double {
        guard measures.indices.contains(bar) else { return 0 }
        let l = measures[bar].length
        return Double(l.n) / Double(l.d) * 240 / Double(max(tempo(atMeasure: bar), 1))
    }
}
