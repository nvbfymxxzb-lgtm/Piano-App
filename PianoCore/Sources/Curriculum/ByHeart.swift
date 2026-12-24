import MusicModel
import PracticeEngine

// "Learn it by heart" (docs/BY-HEART.md): the parts of a song, which bars are hidden, and what a time through changes.
// No screen code here. The app asks `ByHeartSession` what to cover and tells it how each time through went.

/// The parts of a song to know by heart, in the order they are learned, and which bars give each other away.
public struct ByHeartPlan: Sendable, Equatable {
    public struct Phrase: Sendable, Equatable {
        public var bars: ClosedRange<Int>
        /// The earlier phrase with the same music, where this one is learned.
        public var sameAs: Int?
    }

    public enum Kind: Sendable, Equatable {
        case phrase(Int)
        /// This phrase together with the one before it.
        case joined(Int)
        case whole
    }

    public struct Part: Sendable, Equatable, Identifiable {
        public var kind: Kind
        /// First and last bar, as places in the score.
        public var range: ClosedRange<Int>
        /// The bars played, each once, in the order they first come. With repeat signs this can reach outside `range`.
        public var bars: [Int]
        /// What is saved. It names the bars, so it means the same whatever parts come before it.
        public var id: String { "\(range.lowerBound)-\(range.upperBound)" }
    }

    public private(set) var phrases: [Phrase] = []
    /// Every part to learn, in order. Music that comes back is left out.
    public private(set) var parts: [Part] = []
    public let barCount: Int
    /// The hands that have something to play.
    public let hands: Set<Hand>
    private let names: [String]
    private let pickup: Bool
    /// For each bar, the first bar with the same music: in both hands, and in each hand (nil where that hand has nothing).
    private var music: [Int] = [], right: [Int?] = [], left: [Int?] = []
    private let order: [Int]

    /// `twins`: a bar → the same bar the first time, where the song itself knows (songs made from chords).
    public init(score: Score, phrases given: [ClosedRange<Int>], twins: [Int: Int] = [:]) {
        let count = score.measures.count
        barCount = count
        names = score.measures.map(\.number)
        pickup = count > 1 && score.measures[0].isPickup
        order = score.playbackOrder().map(\.measureIndex)

        struct Sound: Hashable { var onset: Rational, midi: Int, duration: Rational, attack: Bool }
        struct HandMusic: Hashable { var length: Rational; var sounds: Set<Sound> }
        var sounds: [Hand: [Int: Set<Sound>]] = [:]
        var played: Set<Int> = [], used: Set<Hand> = []
        for n in score.notes where !n.isGrace && n.measureIndex >= 0 && n.measureIndex < count {
            sounds[n.hand, default: [:]][n.measureIndex, default: []].insert(Sound(onset: n.onset, midi: n.midi, duration: n.duration, attack: n.isAttack))
            if n.isAttack { played.insert(n.measureIndex); used.insert(n.hand) }
        }
        hands = used
        func first(of hand: Hand) -> [Int?] {
            var seen: [HandMusic: Int] = [:]
            return (0..<count).map { bar in
                guard let here = sounds[hand]?[bar] else { return nil }
                let key = HandMusic(length: score.measures[bar].length, sounds: here)
                if let earlier = seen[key] { return earlier }
                seen[key] = bar
                return bar
            }
        }
        right = first(of: .right)
        left = first(of: .left)
        struct Both: Hashable { var length: Rational; var right: Int?, left: Int? }
        var seen: [Both: Int] = [:]
        for bar in 0..<count {
            let key = Both(length: score.measures[bar].length, right: right[bar], left: left[bar])
            if let twin = twins[bar], twin >= 0, twin < bar { music.append(music[twin]) }
            else { music.append(seen[key] ?? bar) }
            if seen[key] == nil { seen[key] = bar }
        }
        guard count > 0, !played.isEmpty else { return }

        // The phrases cover the whole piece, each bar once: bars before the first (a pickup) belong to it. One with nothing
        // to play goes with the phrase before it (the first with the one after), so that no part can be finished without
        // playing a note.
        var sorted = Set(given.map(\.lowerBound).filter { $0 >= 0 && $0 < count }).sorted()
        if sorted.isEmpty { sorted = [0] } else { sorted[0] = 0 }
        var ranges: [ClosedRange<Int>] = []
        for (i, start) in sorted.enumerated() {
            let here = start...((i + 1 < sorted.count ? sorted[i + 1] : count) - 1)
            if let last = ranges.last, !here.contains(where: played.contains) || !last.contains(where: played.contains) {
                ranges[ranges.count - 1] = last.lowerBound...here.upperBound
            } else { ranges.append(here) }
        }
        for r in ranges {
            phrases.append(Phrase(bars: r, sameAs: ranges.prefix(phrases.count).firstIndex { sameMusic($0, r) }))
        }

        func part(_ kind: Kind, _ r: ClosedRange<Int>) -> Part {
            guard order.count != count else { return Part(kind: kind, range: r, bars: Array(r)) }
            let p = score.passage(measures: r.lowerBound, r.upperBound)
            var once: Set<Int> = []
            return Part(kind: kind, range: r, bars: order[p.firstOccurrence...p.lastOccurrence].filter { once.insert($0).inserted })
        }
        var joins: [ClosedRange<Int>] = []
        for (i, phrase) in phrases.enumerated() {
            if phrase.sameAs == nil { parts.append(part(phrases.count == 1 ? .whole : .phrase(i), phrase.bars)) }
            // Two phrases joined are the whole piece, which comes last anyway.
            if i > 0, phrases.count > 2 {
                let both = phrases[i - 1].bars.lowerBound...phrase.bars.upperBound
                if !joins.contains(where: { sameMusic($0, both) }) { parts.append(part(.joined(i), both)); joins.append(both) }
            }
        }
        if phrases.count > 1 { parts.append(part(.whole, 0...(count - 1))) }
    }

    public init(_ song: SongEntry) {
        self.init(score: song.score, phrases: song.phrases, twins: song.twins)
    }

    private func sameMusic(_ a: ClosedRange<Int>, _ b: ClosedRange<Int>) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { music[$0] == music[$1] }
    }

    public var whole: Part? { parts.last }
    public func part(id: String) -> Part? { parts.first { $0.id == id } }
    /// Where that phrase is learned: itself, or the earlier phrase with the same music.
    public func partTeaching(phrase i: Int) -> Part? {
        guard phrases.indices.contains(i) else { return nil }
        let r = phrases[phrases[i].sameAs ?? i].bars
        return parts.first { $0.range == r }
    }
    /// The one phrase of a short piece is the whole piece, but it has to be right like any phrase.
    public func isLongWhole(_ part: Part) -> Bool { part.kind == .whole && phrases.count > 1 }

    // MARK: What gives a hidden bar away

    /// Bars outside the part to hide as well: they have the same notes in one hand as a hidden bar, and could be read
    /// further along the page. Notes that also stand in a bar of the part that is showing are no secret.
    func givingAway(_ hidden: Set<Int>, in part: Part) -> Set<Int> {
        guard !hidden.isEmpty else { return [] }
        let inside = Set(part.bars), showing = inside.subtracting(hidden)
        func secrets(_ hand: [Int?]) -> Set<Int> { Set(hidden.compactMap { hand[$0] }).subtracting(showing.compactMap { hand[$0] }) }
        let r = secrets(right), l = secrets(left)
        return Set((0..<barCount).filter { bar in
            !inside.contains(bar) && (right[bar].map(r.contains) == true || left[bar].map(l.contains) == true)
        })
    }

    /// The tune of a bar: its right hand, or its left where the right has nothing.
    private func tune(_ bar: Int) -> Int? { right[bar] ?? left[bar].map { -1 - $0 } }

    /// Of these finished bars, the ones to keep hidden: the same tune is still to come from memory.
    func stillSecret(_ finished: Set<Int>, before ahead: Set<Int>) -> Set<Int> {
        let coming = Set(ahead.compactMap(tune))
        return finished.filter { tune($0).map(coming.contains) == true }
    }

    // MARK: Words

    /// "Bar 3", "Bars 3 and 4", "Bars 5–8", "Bars 2 and 5–8", "The opening notes".
    public func name(_ bars: some Collection<Int>) -> String {
        let sorted = Set(bars).sorted()
        let opening = pickup && sorted.first == 0
        let full = opening ? Array(sorted.dropFirst()) : sorted
        guard !full.isEmpty else { return opening ? "The opening notes" : "" }
        var runs: [(Int, Int)] = []
        for b in full { if let last = runs.last, last.1 == b - 1 { runs[runs.count - 1].1 = b } else { runs.append((b, b)) } }
        let words = runs.flatMap { a, b in b - a >= 2 ? ["\(names[a])–\(names[b])"] : (a...b).map { names[$0] } } + (opening ? ["the opening notes"] : [])
        return "Bar\(full.count == 1 ? "" : "s") \(PieceOutline.joined(words))"
    }

    /// "Phrase 1", "Phrases 1 and 2", "The whole piece".
    public func title(_ part: Part) -> String {
        switch part.kind {
        case .phrase(let i): return "Phrase \(i + 1)"
        case .joined(let i): return "Phrases \(i) and \(i + 1)"
        case .whole: return "The whole piece"
        }
    }

    /// For a phrase that comes back: "Phrase 3 is phrase 1 again, so you learn it there."
    public func sameLine(phrase i: Int) -> String? {
        guard phrases.indices.contains(i), let first = phrases[i].sameAs else { return nil }
        return "Phrase \(i + 1) is phrase \(first + 1) again, so you learn it there."
    }
}

/// What is saved for one song.
public struct ByHeartProgress: Codable, Hashable, Sendable {
    /// Parts known by heart (`ByHeartPlan.Part.id`) → the day (`PracticeLog.dayKey`) they were last played from memory.
    public var known: [String: String] = [:]
    /// The hidden bars of parts being learned.
    public var hidden: [String: [Int]] = [:]
    /// The part last practised.
    public var current: String?

    public init() {}

    enum CodingKeys: String, CodingKey { case known, hidden, current }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        known = try c.decodeIfPresent([String: String].self, forKey: .known) ?? [:]
        hidden = try c.decodeIfPresent([String: [Int]].self, forKey: .hidden) ?? [:]
        current = try c.decodeIfPresent(String.self, forKey: .current)
    }

    public func knows(phrase i: Int, in plan: ByHeartPlan) -> Bool {
        plan.partTeaching(phrase: i).map { known[$0.id] != nil } ?? false
    }
    public func knownPhrases(in plan: ByHeartPlan) -> Int { plan.phrases.indices.filter { knows(phrase: $0, in: plan) }.count }
    public func knowsWhole(_ plan: ByHeartPlan) -> Bool { plan.whole.map { known[$0.id] != nil } ?? false }

    /// On the song's page once it has been begun: "By heart: 3 of 8 phrases".
    public func line(in plan: ByHeartPlan) -> String {
        if knowsWhole(plan) { return "You know it by heart" }
        let n = plan.phrases.count
        return "By heart: \(knownPhrases(in: plan)) of \(n) phrase\(n == 1 ? "" : "s")"
    }
}

/// Learning one song by heart, while its screen is open.
public struct ByHeartSession: Sendable {
    public enum Goal: Sendable, Equatable {
        case learn(ByHeartPlan.Part)
        /// Another day: the phrases known from the start of the piece (this many), once through from memory.
        case check(ByHeartPlan.Part, phrases: Int)

        public var part: ByHeartPlan.Part { switch self { case .learn(let p), .check(let p, _): return p } }
        public var isCheck: Bool { if case .check = self { return true }; return false }
    }

    /// What a time through changed.
    public enum Change: Sendable, Equatable {
        case nothing
        /// These bars are hidden from now on.
        case hid([Int])
        /// These bars show again next time.
        case back([Int])
        /// The part is known: the round stops and the card opens.
        case known
        /// A check is over: the round stops and the card opens. The phrases to look at again, none when all were right.
        case checked(again: [Int])

        /// The round stops here, and a card says what comes next.
        public var stops: Bool { switch self { case .known, .checked: return true; default: return false } }
    }

    public struct Outcome: Sendable, Equatable {
        public var change: Change
        /// One line under the music.
        public var line: String
        /// The card, when the round stops.
        public var title = ""
        public var detail = ""
    }

    public let plan: ByHeartPlan
    public private(set) var progress: ByHeartProgress
    public private(set) var goal: Goal
    public private(set) var hand: HandSelection = .both
    /// The part's bars that are hidden, before any is shown on the way.
    public private(set) var hidden: Set<Int> = []
    /// Bars brought back during this time through.
    public private(set) var shown: Set<Int> = []
    /// "Show the music" is on.
    public private(set) var musicShown = false
    private var musicWasShown = false

    /// Opens on the check when one is due, else on what comes next. Nil when the song has nothing to play.
    public init?(plan: ByHeartPlan, progress: ByHeartProgress = ByHeartProgress(), today: String) {
        guard let whole = plan.whole else { return nil }
        self.plan = plan; self.progress = progress
        if let check = ByHeartSession.check(plan, progress, today: today) { goal = check }
        else if let part = progress.current.flatMap(plan.part(id:)), progress.known[part.id] == nil { goal = .learn(part) }
        else { goal = .learn(ByHeartSession.next(plan, progress, after: nil) ?? whole) }
        hidden = startingHidden()
    }

    public var part: ByHeartPlan.Part { goal.part }

    /// "Phrase 1", or for a check "Phrases 1–3 again".
    public var title: String {
        guard case .check(let part, let n) = goal else { return plan.title(part) }
        return plan.isLongWhole(part) || plan.phrases.count == 1 ? "The whole piece again" : (n == 1 ? "Phrase 1 again" : "Phrases 1–\(n) again")
    }

    // MARK: What comes next

    /// The first part not known after `part`, going round to the start. Phrases are joined once both are known, and the
    /// whole piece comes when every phrase is. Nil when everything is known.
    static func next(_ plan: ByHeartPlan, _ progress: ByHeartProgress, after part: ByHeartPlan.Part?) -> ByHeartPlan.Part? {
        let from = part.flatMap { p in plan.parts.firstIndex { $0.id == p.id } }.map { $0 + 1 } ?? 0
        return (plan.parts[from...] + plan.parts[..<from]).first { p in
            guard progress.known[p.id] == nil else { return false }
            switch p.kind {
            case .phrase: return true
            case .joined(let i): return progress.knows(phrase: i - 1, in: plan) && progress.knows(phrase: i, in: plan)
            case .whole: return plan.phrases.count == 1 || progress.knownPhrases(in: plan) == plan.phrases.count
            }
        }
    }

    static func check(_ plan: ByHeartPlan, _ progress: ByHeartProgress, today: String) -> Goal? {
        guard let whole = plan.whole else { return nil }
        let leading = plan.phrases.indices.prefix { progress.knows(phrase: $0, in: plan) }.count
        if let day = progress.known[whole.id] { return day < today ? .check(whole, phrases: plan.phrases.count) : nil }
        guard leading > 0 else { return nil }
        let due = (0..<leading).contains { i in plan.partTeaching(phrase: i).flatMap { progress.known[$0.id] }.map { $0 < today } ?? false }
        guard due else { return nil }
        // Every bar from the start; none of these phrases can be the whole piece, which is not known.
        return .check(plan.stretch(phrases: leading), phrases: leading)
    }

    /// What the big button on the card goes to. Nil when everything is known.
    public var nextPart: ByHeartPlan.Part? {
        if goal.isCheck { return ByHeartSession.next(plan, progress, after: nil) }
        return ByHeartSession.next(plan, progress, after: part)
    }
    /// "Next: phrase 2", "Next: phrases 1 and 2 together", "Next: the whole piece".
    public var nextTitle: String? {
        nextPart.map { p in
            let t = plan.title(p)
            var line = "Next: " + t.prefix(1).lowercased() + t.dropFirst()
            if case .joined = p.kind { line += " together" }
            return line
        }
    }

    // MARK: Choosing

    private func startingHidden() -> Set<Int> {
        let all = Set(part.bars)
        if goal.isCheck || progress.known[part.id] != nil { return all }
        if counts, let saved = progress.hidden[part.id] { return all.intersection(saved) }
        if case .phrase = part.kind { return [] }
        return plan.isLongWhole(part) || part.kind != .whole ? all : []
    }

    public mutating func go(to part: ByHeartPlan.Part) {
        goal = .learn(part)
        restart()
    }
    public mutating func goOn() { if let nextPart { go(to: nextPart) } }
    /// A phrase in the strip, or the phrase where the same music is learned.
    public mutating func go(toPhrase i: Int) { if let p = plan.partTeaching(phrase: i) { go(to: p) } }

    private mutating func restart() {
        hidden = startingHidden(); shown = []; musicShown = false; musicWasShown = false
    }

    /// Whether a time through with this hand can make a part known: both hands, or the only one the piece has.
    public var counts: Bool {
        switch hand {
        case .both: return true
        case .right: return !plan.hands.contains(.left)
        case .left: return !plan.hands.contains(.right)
        }
    }

    /// A change of hand starts the part's fading again.
    public mutating func choose(hand new: HandSelection) {
        guard new != hand else { return }
        hand = new
        if !goal.isCheck { progress.hidden[part.id] = nil }
        restart()
    }

    // MARK: Hiding and showing

    public var hidesEverything: Bool { hidden.isSuperset(of: part.bars) }

    public mutating func hideAll() {
        hidden = Set(part.bars); shown = []; musicShown = false
        save()
    }
    public mutating func showMusic() { musicShown = true; musicWasShown = true }
    public mutating func hideAgain() { musicShown = false }
    /// "Show this bar". For the rest of this time through, and for the next one.
    public mutating func show(bar: Int) { if hidden.contains(bar) { shown.insert(bar) } }

    /// The bars whose notes are off the page now. `ahead`: the bars still to be played this time, the one being played
    /// among them; nil when nothing is being played.
    public func covered(ahead: Set<Int>? = nil) -> Set<Int> {
        guard !musicShown else { return [] }
        let away = hidden.subtracting(shown)
        guard let ahead else { return away.union(plan.givingAway(away, in: part)) }
        let coming = away.intersection(ahead)
        return coming.union(plan.stillSecret(away.subtracting(ahead), before: coming)).union(plan.givingAway(away, in: part))
    }

    // MARK: A time through

    public mutating func begin() {
        musicWasShown = musicShown
        progress.current = goal.isCheck ? progress.current ?? part.id : part.id
        save()
    }
    /// Stopped or cut off: nothing changes, and the bars shown on the way are hidden again.
    public mutating func stop() { shown = [] }

    private mutating func save() {
        guard counts, !goal.isCheck, progress.known[part.id] == nil else { return }
        progress.hidden[part.id] = hidden.sorted()
    }

    /// The bars with a missed, wrong or extra note. An extra note between bars goes to the last one played.
    static func mistakes(_ report: AttemptReport, in part: ByHeartPlan.Part) -> Set<Int> {
        var out: Set<Int> = []
        var stood = part.bars.first ?? 0
        for e in report.evaluations {
            if let bar = e.measureIndex { stood = bar }
            if [.missed, .wrongPitch, .extra].contains(e.classification) { out.insert(stood) }
        }
        return out
    }

    /// After a time through to the last bar. Rules 2 to 6 of docs/BY-HEART.md.
    public mutating func finish(_ report: AttemptReport, today: String) -> Outcome {
        let wasShown = shown, sawMusic = musicWasShown
        shown = []; musicWasShown = musicShown
        if report.result == .interrupted { return Outcome(change: .nothing, line: "") }
        if report.rewound { return Outcome(change: .nothing, line: "You went back, so the same again.") }
        if sawMusic {
            return Outcome(change: .nothing, line: musicShown ? "The music stays until you press Hide it again." : "The same again, with those bars hidden.")
        }
        let wrong = ByHeartSession.mistakes(report, in: part)
        if case .check(_, let n) = goal { return finishCheck(phrases: n, report, wrong: wrong, shown: wasShown, today: today) }
        // The whole of a longer piece may have a slip or two, as an ordinary pass may.
        let right = wrong.isEmpty || (plan.isLongWhole(part) && ByHeartSession.isPass(report))
        let back = hidden.intersection(right ? wasShown : wasShown.union(wrong)).sorted()
        if !back.isEmpty {
            hidden.subtract(back)
            save()
            return Outcome(change: .back(back), line: "\(plan.name(back)) \(back.count == 1 && !plan.name(back).hasSuffix("s") ? "is" : "are") back. Once more.")
        }
        guard right else { return Outcome(change: .nothing, line: "Nearly. Look at \(lowercased(plan.name(wrong))) and play it again.") }
        if hidesEverything {
            guard counts else { return Outcome(change: .nothing, line: "Your \(hand == .left ? "left" : "right") hand knows it. Now try both hands.") }
            return learned(today: today)
        }
        let showing = part.bars.filter { !hidden.contains($0) }
        let away = Array(showing.suffix((part.bars.count + 3) / 4))
        hidden.formUnion(away)
        save()
        return Outcome(change: .hid(away), line: hidesEverything ? "Right! Now all of it from memory."
                       : "Right! \(plan.name(away)) \(away.count == 1 && !plan.name(away).hasSuffix("s") ? "is" : "are") hidden now.")
    }

    /// An ordinary pass. A piece the app cannot fully grade (an import with marks it does not know) is judged by its slips.
    private static func isPass(_ r: AttemptReport) -> Bool {
        r.result == .pass || (r.result == .inconclusive && r.mistakeCount <= Evaluator.slipAllowance(scoredNotes: r.scoredCount))
    }

    private mutating func learned(today: String) -> Outcome {
        let before = progress.knownPhrases(in: plan)
        // Whoever plays more than a phrase from memory knows the phrases in it.
        for p in plan.parts where p.id == part.id || (p.range.lowerBound >= part.range.lowerBound && p.range.upperBound <= part.range.upperBound) {
            progress.known[p.id] = today
            progress.hidden[p.id] = nil
        }
        if plan.isLongWhole(part) || plan.phrases.count == 1 {
            return Outcome(change: .known, line: "", title: "You know it by heart",
                           detail: "You played the whole piece from memory. Another day, see if it is still there.")
        }
        let r = part.range
        var detail = "You played \(lowercased(plan.name(r))) from memory."
        if case .phrase(let i) = part.kind {
            let copies = plan.phrases.indices.filter { plan.phrases[$0].sameAs == i }.map { "\($0 + 1)" }
            if !copies.isEmpty, before < progress.knownPhrases(in: plan) {
                detail += " Phrase\(copies.count == 1 ? "" : "s") \(PieceOutline.joined(copies)) \(copies.count == 1 ? "is" : "are") the same music, so you know \(copies.count == 1 ? "that" : "those") too."
            }
        }
        return Outcome(change: .known, line: "", title: "\(plan.title(part)) by heart", detail: detail)
    }

    private mutating func finishCheck(phrases n: Int, _ report: AttemptReport, wrong: Set<Int>, shown: Set<Int>, today: String) -> Outcome {
        guard counts else { return Outcome(change: .nothing, line: "Now try it with both hands.") }
        let whole = progress.knowsWhole(plan)
        let look = whole && plan.isLongWhole(part) && ByHeartSession.isPass(report) ? shown : wrong.union(shown)
        var again: [Int] = [], bars: [Int: Set<Int>] = [:]
        for i in 0..<n {
            let phrase = plan.phrases[i], home = phrase.sameAs ?? i
            let here = look.filter(phrase.bars.contains)
            guard !here.isEmpty else { continue }
            // The bars to look at again, in the phrase where this music is learned.
            bars[home, default: []].formUnion(here.map { $0 - phrase.bars.lowerBound + plan.phrases[home].bars.lowerBound })
            if !again.contains(home) { again.append(home) }
        }
        for i in 0..<n where plan.phrases[i].sameAs == nil {
            guard let p = plan.partTeaching(phrase: i) else { continue }
            if let show = bars[i] {
                progress.known[p.id] = nil
                progress.hidden[p.id] = p.bars.filter { !show.contains($0) }
            } else { progress.known[p.id] = today }
        }
        // Every phrase played through without a mistake is the whole piece by heart, known as such before or not.
        if whole || (again.isEmpty && n == plan.phrases.count), let id = plan.whole?.id { progress.known[id] = again.isEmpty ? today : nil }
        if !again.isEmpty { progress.current = nil }
        again.sort()
        if again.isEmpty {
            return Outcome(change: .checked(again: []), line: "", title: "Still by heart", detail: "You played \(whole ? "the whole piece" : lowercased(plan.name(part.range))) from memory.")
        }
        // A piece of one phrase has no phrase to name.
        let name = plan.phrases.count == 1 ? lowercased(plan.name(bars[0] ?? [])) : "phrase\(again.count == 1 ? "" : "s") \(PieceOutline.joined(again.map { "\($0 + 1)" }))"
        let few = plan.phrases.count > 1 || (bars[0]?.count ?? 0) == 1
        return Outcome(change: .checked(again: again), line: "", title: again.count < n ? "Most of it is still there" : "Good to come back to it",
                       detail: "Next, \(name) again, with \(few && again.count == 1 && bars[again[0]]?.count == 1 ? "one bar" : "a few bars") showing.")
    }

    private func lowercased(_ s: String) -> String { s.prefix(1).lowercased() + s.dropFirst() }
}

extension ByHeartPlan {
    /// The first `n` phrases as one stretch to play.
    func stretch(phrases n: Int) -> Part {
        let r = 0...phrases[n - 1].bars.upperBound
        if let part = parts.first(where: { $0.range == r }) { return part }
        // Repeat signs can bring in bars outside the phrases; the parts already know which.
        var once: Set<Int> = []
        let bars = order.count == barCount ? Array(r) : order[...(order.firstIndex(of: r.upperBound) ?? order.count - 1)].filter { once.insert($0).inserted }
        return Part(kind: .joined(n - 1), range: r, bars: bars)
    }
}
