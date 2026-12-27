import Foundation
import MusicModel
import PracticeEngine

/// Reads every sentence of the lessons back against what was played (docs/THE-APP-LEADS.md, "Rules that do not bend").
/// It knows only the log: what was asked, what the grader found, what was said. It shares no code with `LeadSession` or
/// `LeadWords`, so a sentence made in new words is a fault until it is taught to read it.
public struct LeadCheck {
    let plan: LeadPlan
    private let numbers: [String: Int]
    private let opening: Bool
    private let taught: Set<String>
    private let oneHand: Bool

    public init(_ plan: LeadPlan) {
        self.plan = plan
        var n: [String: Int] = [:]
        for (i, m) in plan.score.measures.enumerated() where !m.isPickup { n[m.number] = i }
        numbers = n
        opening = plan.score.measures.first?.isPickup ?? false
        taught = Set(plan.lessons.flatMap { $0.items.compactMap { $0.teach?.line?.text } })
        oneHand = Set(plan.score.notes.filter { $0.isAttack && !$0.isGrace }.map(\.hand)).count == 1
    }

    /// The entries of each day, first day first.
    public func faults(_ days: [[LeadEntry]]) -> [String] {
        var out: [String] = []
        var before: [LeadEntry] = []
        for (d, day) in days.enumerated() {
            for (i, e) in day.enumerated() {
                let c = Context(check: self, now: e, today: Array(day[..<i]), before: before)
                for s in c.unread() { out.append("day \(d + 1), lesson \(e.lesson): “\(s)”") }
            }
            before += day
        }
        return out
    }

    // MARK: Bars

    /// "bar 4", "bars 3 and 4", "bars 2, 5 and 9–12", "the opening notes and bars 1–4", "the whole song".
    func bars(_ words: String) -> Set<Int>? {
        var s = words.prefix(1).lowercased() + words.dropFirst(), out: Set<Int> = []
        if s == "the whole song" { return Set(0..<plan.score.measures.count) }
        if s.hasPrefix("the opening notes") {
            guard opening else { return nil }
            out.insert(0); s = String(s.dropFirst("the opening notes".count))
            if s.isEmpty { return out }
            guard s.hasPrefix(" and ") else { return nil }
            s = String(s.dropFirst(5))
        }
        guard let word = ["bars ", "bar "].first(where: s.hasPrefix) else { return nil }
        for part in s.dropFirst(word.count).replacingOccurrences(of: " and ", with: ", ").components(separatedBy: ", ") {
            let ends = part.components(separatedBy: "–")
            guard let a = numbers[ends[0]], let b = numbers[ends.last!], a <= b, ends.count <= 2 else { return nil }
            out.formUnion(a...b)
        }
        // The opening notes belong to the bars after them and are not always named.
        return out
    }
    func same(_ said: Set<Int>, _ r: ClosedRange<Int>) -> Bool { said == Set(r) || opening && said.union([0]) == Set(r) }

    // MARK: One moment

    struct Context {
        let check: LeadCheck
        let now: LeadEntry
        let today: [LeadEntry], before: [LeadEntry]

        var plan: LeadPlan { check.plan }
        var turn: LeadTurn? { if case .turn(let t) = now.now { return t }; return nil }
        var ask: LeadAsk? { turn?.ask }
        /// The graded turns of today, last one last; those of this lesson.
        var played: [(ask: LeadAsk, r: LeadResult, item: String?, lesson: Int)] { LeadCheck.played(today) }
        var here: [(ask: LeadAsk, r: LeadResult, item: String?, lesson: Int)] { played.filter { $0.lesson == now.lesson } }
        var last: (ask: LeadAsk, r: LeadResult, item: String?, lesson: Int)? { played.last }
        var item: LeadItem? {
            switch now.now {
            case .card(let i, _), .find(let i, _), .memory(let i, _): return i
            default: return plan.lessons.first { $0.number == now.lesson }?.items.first { $0.id == now.item }
            }
        }

        /// Every sentence that is not true, or that cannot be read.
        func unread() -> [String] {
            switch now.now {
            case .card(let i, let why), .find(let i, let why), .memory(let i, let why):
                // Both hands at once: a card must not ask for small pieces that do not come.
                let small = why.contains("begins with both hands") ? i.teach?.card?.allLines.map(\.text).filter { $0.contains("at a time, one hand") || $0.hasPrefix("Take these bars") || $0 == "No simple pattern here" } ?? [] : []
                return said(why).filter { !isTrue($0) } + small
            case .turn(let t): return (isAsked(t.line, t) ? [] : [t.line]) + said(t.why).filter { !isTrue($0) }
            case .end(let e): return said(e.why).filter { !isTrue($0) } + e.lines.filter { !isEnd($0, e) }
            }
        }

        func said(_ why: String) -> [String] {
            var rest = why, out: [String] = []
            // Teach me's own sentences are read by its own checker; here only that they stand with their bars.
            for t in check.taught where rest.contains(t) { if item?.teach?.line?.text == t { rest = rest.replacingOccurrences(of: t, with: "") } }
            for s in rest.components(separatedBy: ". ") { let one = s.trimmingCharacters(in: .whitespaces); if !one.isEmpty { out.append(one.hasSuffix(".") ? one : one + ".") } }
            return out
        }

        static func match(_ s: String, _ pattern: String) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: "^" + pattern + "$"), let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
            return (1..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { String(s[$0]) } ?? "" }
        }

        func hand(_ s: String) -> HandSelection? { ["both hands": .both, "left hand": .left, "right hand": .right, "the left hand": .left, "the right hand": .right][s.lowercased()] }

        // MARK: What to do

        func isAsked(_ line: String, _ t: LeadTurn) -> Bool {
            let a = t.ask
            /// "the left hand of bars 1–4": the bars and the hand.
            func fits(_ s: String, _ r: ClosedRange<Int>? = nil) -> Bool {
                var words = s, said = HandSelection.both
                for (w, h) in [("the left hand of ", HandSelection.left), ("the right hand of ", .right)] where words.lowercased().hasPrefix(w) { said = h; words = String(words.dropFirst(w.count)) }
                guard let b = check.bars(words) else { return false }
                return check.same(b, r ?? a.bars) && said == a.hand
            }
            let isBeat = a.mode == .rhythm
            let speed = a.percent == 100 ? "full" : "\(a.percent)%"
            if line == "The whole song, for the music." { return a.bars.count == plan.score.measures.count && a.percent == 100 && isBeat && item?.songStep == "perform" }
            if let m = Context.match(line, "(.+) with (both hands|the left hand|the right hand), as slowly as you like\\.") { return !isBeat && hand(m[1]) == a.hand && (check.bars(m[0]).map { check.same($0, a.bars) } ?? false) }
            if let m = Context.match(line, "(.+) without the beat, as slowly as you like\\.") { return !isBeat && a.kind == .noBeat && fits(m[0]) }
            if let m = Context.match(line, "(.+), as slowly as you like\\.") { return !isBeat && check.oneHand && a.hand == .both && fits(m[0]) }
            if let m = Context.match(line, "(.+) with the beat, at (.+) speed\\.") { return isBeat && m[1] == speed && fits(m[0]) }
            if let m = Context.match(line, "Only (.+), with a slower beat, at (.+) speed\\.") { return isBeat && m[1] == speed && fits(m[0]) && slower(a) }
            if let m = Context.match(line, "(.+) with a slower beat, at (.+) speed\\.") { return isBeat && m[1] == speed && fits(m[0]) && slower(a) }
            if let m = Context.match(line, "Only (.+), until (it is|they are) right twice in a row\\.") { return a.kind == .spot && (m[1] == "it is") == isOne(m[0]) && fits(m[0]) }
            if let m = Context.match(line, "(.+) once more\\.") { return fits(m[0]) && last.map { $0.ask.isSame(as: a) && $0.r.isRight } ?? false }
            if let m = Context.match(line, "(.+), waiting since last time\\.") { return a.kind == .left && fits(m[0]) }
            if let m = Context.match(line, "(.+) again, with the bar (on each side|before|after)\\.") {
                let own = m[1] == "before" ? (a.first + 1)...a.last : m[1] == "after" ? a.first...(a.last - 1) : (a.first + 1)...(a.last - 1)
                return a.kind == .around && fits(m[0], own) && here.contains { $0.ask.bars == own }
            }
            if let m = Context.match(line, "Only (the left hand|the right hand) of (.+?)(, with the beat)?\\.") { return hand(m[0]) == a.hand && (check.bars(m[1]).map { check.same($0, a.bars) } ?? false) && (m[2].isEmpty || isBeat) && (a.kind != .lessHand || m[2].isEmpty != isBeat) }
            if let m = Context.match(line, "Only (.+)\\.") { return (a.kind == .half || a.kind == .oneBar) && fits(m[0]) }
            if let m = Context.match(line, "(.+): all its keys together, as one chord\\.") { return a.kind == .chord && t.chords.count == 1 && fits(m[0]) }
            if let m = Context.match(line, "(.+) as (.+) chords, the keys of each one together\\.") { return a.kind == .chord && fits(m[0]) && number(m[1]) == t.chords.count }
            if let m = Context.match(line, "Tap the rhythm of (.+) on any key\\.") { return a.kind == .tap && fits(m[0]) }
            if let m = Context.match(line, "(.+) from last time, without help(, at (.+) speed)?\\.") {
                return a.kind == .stayed && fits(m[0]) && isBeat == !m[1].isEmpty && (!isBeat || m[2] == speed) && t.help.values.allSatisfy { $0 == .music || a.dots }
                    && LeadCheck.played(before).contains { $0.ask.isSame(as: a) && $0.r.isRight }
            }
            if let m = Context.match(line, "(.+), for yourself\\. Nothing is marked\\.") { return a.kind == .free && fits(m[0]) }
            return false
        }

        /// Named as one: "bar 4", "Bar 4", "the left hand of bar 4"; not "bars 3 and 4", not "the opening notes".
        func isOne(_ s: String) -> Bool { (" " + s.lowercased()).contains(" bar ") }

        /// Slower than something else asked of these bars today.
        func slower(_ a: LeadAsk) -> Bool { today.contains { if case .turn(let t) = $0.now { return t.ask.mode == .rhythm && t.ask.percent > a.percent && t.ask.bars.overlaps(a.bars) }; return false } }

        func number(_ s: String) -> Int? { Int(s) ?? ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"].firstIndex(of: s).map { $0 + 1 } }

        // MARK: Why

        /// Slips of the last run as the learner meets them: those before the first note or in an empty bar count beside it.
        func slipped(_ said: Set<Int>, _ r: LeadResult, _ a: LeadAsk, all: Bool) -> Bool {
            let real = Set(r.slips.keys), named = said
            func near(_ b: Int) -> Bool { named.contains(b) || (!plan.plays(a.hand, b) || plan.score.measures[b].isPickup || !a.bars.contains(b)) && !named.isDisjoint(with: [b - 1, b + 1, a.first, a.last]) }
            guard named.contains(where: real.contains) || real.contains(where: near) else { return false }
            return !all || real.allSatisfy { near($0) || waits.contains($0) }
        }
        /// Bars said today to wait for tomorrow, and whose beat waits.
        var waits: Set<Int> {
            var out: Set<Int> = []
            for e in today + [now] {
                let why: String
                switch e.now { case .turn(let t): why = t.why; case .card(_, let w), .find(_, let w), .memory(_, let w): why = w; case .end(let e): why = e.why }
                for s in why.components(separatedBy: ". ") { if let m = Context.match(s.hasSuffix(".") ? s : s + ".", "(?:On we go: )?(.+) can wait for tomorrow(?:: ten goes are enough)?\\."), let b = check.bars(m[0]) { out.formUnion(b) }
                    if let m = Context.match(s.hasSuffix(".") ? s : s + ".", "(.+) (?:is|are) right after all\\."), let b = check.bars(m[0]) { out.subtract(b) } }
            }
            return out
        }
        /// Turns of this lesson with a slip there.
        func times(_ b: Set<Int>) -> Int { b.map { bar in here.filter { $0.r.slips[bar] != nil || $0.r.isOffBeat && $0.ask.bars.contains(bar) }.count }.max() ?? 0 }

        func isTrue(_ s: String) -> Bool {
            func set(_ t: String) -> Set<Int>? { check.bars(t) }
            let a = ask, r = last?.r
            switch s {
            case "Right the first time.", "No slips.", "Every note right.":
                guard let last, last.r.isRight, last.ask.mode == .wait else { return false }
                return s != "Right the first time." || here.filter { $0.item == last.item && ($0.ask.kind == .route || $0.ask.kind == .again) }.count == 1
            case "Right the first time, and on the beat.", "No slips, and on the beat.":
                guard let last, last.r.isRight, last.ask.mode == .rhythm else { return false }
                return !s.hasPrefix("Right") || here.filter { $0.item == last.item && ($0.ask.kind == .route || $0.ask.kind == .again) }.count == 1
            case "Right this time.": return r?.isRight == true && played.dropLast().contains { !$0.r.isRight && $0.ask.bars.overlaps(last!.ask.bars) } || r?.isRight == true && !LeadCheck.played(before).isEmpty
            case "Right.": return r?.isRight == true
            case "Right, and on the beat.": return r?.isRight == true && last?.ask.mode == .rhythm
            case "Right twice in a row.": return played.count >= 2 && played.suffix(2).allSatisfy { $0.r.isRight && $0.ask.isSame(as: last!.ask) }
            case "One more makes two in a row.": return r?.isRight == true && a.map { last!.ask.isSame(as: $0) } == true
            case "Every key was right, but not yet on the beat.": return r?.isOffBeat ?? false
            case "Every key was right.", "Every key was right, so on we go.": return r.map { $0.isOffBeat || $0.isRight } ?? false
            case "The beat can wait for tomorrow.": return played.last { $0.ask.mode == .rhythm }?.r.isOffBeat == true
            case "Its keys were right last time.": return a?.kind == .left
            case "Now its beat.": return a?.mode == .rhythm
            case "So just the way into it.": return a?.kind == .join && a?.bars.count == 2
            case "First the rhythm alone.": return a?.kind == .tap
            case "Now with a slower beat.": return a?.mode == .rhythm && slower(a!)
            case "So less at once.": return a?.kind == .lessHand
            case "Once more, slowly.": return !(turn?.demos.isEmpty ?? true) && turn!.demos.allSatisfy { $0.percent < max(70, a!.percent) }
            case "Once more after a much slower turn, and then it can wait.": return a.map { last!.ask.isSame(as: $0) } == true && (turn?.demos.first?.percent ?? 100) <= max(40, a!.percent - 30)
            case "Next time begins with it.", "Next time begins with them.": return r?.isRight == false
            case "The rest was right, so on we go.", "The rest was right.": return r?.passed == true && r!.slips.keys.allSatisfy { slipped(waits, r!, last!.ask, all: true) || waits.contains($0) }
            case "That time does not count.": return r == nil || r!.counts == false
            case "The same again, when you are ready.": return a.map { x in played.last.map { $0.ask.isSame(as: x) } ?? false } ?? false
            case "The app cannot check these notes, so on we go.", "The app cannot check these notes.": return r.map { !$0.isGraded } ?? false
            case "Not every note was right.": return r?.isRight == false
            case "Once more.": return a.map { last!.ask.isSame(as: $0) } == true
            case "Two lines right the first time, so this one begins with both hands.":
                // The last two lessons with a line of their own: nothing in them went wrong.
                let all = LeadCheck.played(before) + played.filter { $0.lesson != now.lesson }
                let lessons = all.filter { $0.item != nil }.map(\.lesson).reduce(into: [Int]()) { if $0.last != $1 { $0.append($1) } }.suffix(2)
                return lessons.count == 2 && lessons.allSatisfy { n in all.filter { $0.lesson == n && $0.item != nil }.allSatisfy(\.r.isRight) }
            // What comes now.
            case "Now both hands.": return a?.hand == .both && a?.mode == .wait
            case "Now both hands again.": return a?.hand == .both && last?.ask.hand != .both
            case "Now with the beat, slowly.": return a?.mode == .rhythm && a!.percent < 100
            case "Now the two lines as one.": return a?.mode == .rhythm && item?.kind == .join
            case "Now from memory.": if case .memory = now.now { return true }; return false
            case "Now play it for yourself.": return a?.kind == .free
            case "Now a longer stretch.": return item?.kind == .stretch && (a?.bars.count ?? 0) > (last?.ask.bars.count ?? 0)
            case "Now the next stretch.": return item?.kind == .stretch && item?.songStep == nil
            case "Now all of it.": return a?.bars.count == plan.score.measures.count
            case "Now at full speed.": return a?.percent == 100 && a?.mode == .rhythm
            case "Now once more, for the music.": return item?.songStep == "perform"
            case "Now all of it again.": return a.map { x in x.kind == .again && played.contains { $0.ask.isSame(as: x) } || x.kind == .again && !LeadCheck.played(before).isEmpty } ?? false
            case "Now all of it, again.": return false
            default: break
            }
            if let m = Context.match(s, "Only (.+) had a slip, so just (that bar|those bars)\\.") {
                guard let b = set(m[0]), let last, let a else { return false }
                return last.r.slips.values.reduce(0, +) - last.r.slips.filter { waits.contains($0.key) && !b.contains($0.key) }.values.reduce(0, +) == 1 && slipped(b, last.r, last.ask, all: true) && check.same(b, a.bars) && (m[1] == "that bar") == isOne(m[0])
            }
            if let m = Context.match(s, "The slips were (?:all )?in (.+), so just (that bar|those bars)\\.") {
                guard let b = set(m[0]), let last, let a else { return false }
                return last.r.slips.values.reduce(0, +) > 1 && slipped(b, last.r, last.ask, all: true) && check.same(b, a.bars)
            }
            if let m = Context.match(s, "(A slip|Slips) in (.+), so just (that bar|those bars)\\.") { return last.map { l in set(m[1]).map { b in slipped(b, l.r, l.ask, all: false) && a.map { check.same(b, $0.bars) } ?? false } ?? false } ?? false }
            if let m = Context.match(s, "(.+) again, so just (that bar|those bars)\\.") {
                guard let b = set(m[0]), let last, let a else { return false }
                return slipped(b, last.r, last.ask, all: false) && check.same(b, a.bars) && here.count > 1
            }
            if let m = Context.match(s, "Slips in several bars, most of them in (the left hand|the right hand)\\.") {
                guard let last, let h = hand(m[0]), last.r.slips.count > 2 else { return false }
                let n = [Hand.left, .right].map { h in last.r.byHand.values.reduce(0) { $0 + ($1[h] ?? 0) } }
                return h == .left ? n[0] > n[1] : n[1] > n[0]
            }
            if let m = Context.match(s, "Slips in several bars, so less at once: first (.+)\\.") { return (last?.r.slips.count ?? 0) > 2 && set(m[0]).map { b in a.map { check.same(b, $0.bars) } ?? false } ?? false }
            if s == "Slips in several bars." { return (last?.r.slips.count ?? 0) > 2 }
            if let m = Context.match(s, "Slips in (.+)\\.") { return last.map { l in set(m[0]).map { slipped($0, l.r, l.ask, all: false) } ?? false } ?? false }
            if let m = Context.match(s, "First (.+)\\.") { return set(m[0]).map { b in a.map { check.same(b, $0.bars) } ?? false } ?? false }
            if let m = Context.match(s, "(.+) had a slip too\\.") { return set(m[0]).map { b in b.contains { b in played.contains { $0.r.slips[b] != nil } } || times(b) > 0 || here.contains { slipped(b, $0.r, $0.ask, all: false) } } ?? false }
            if let m = Context.match(s, "Another slip in (.+)\\.") { return last.map { l in set(m[0]).map { b in slipped(b, l.r, l.ask, all: false) && (l.ask.kind == .left || times(b) >= 2 || here.filter { slipped(b, $0.r, $0.ask, all: false) }.count >= 2) } ?? false } ?? false }
            if let m = Context.match(s, "(The third time in (.+)|Not there yet), so something easier: (.+)\\.") {
                guard let a, let last, !last.r.isRight else { return false }
                if !m[1].isEmpty { guard let b = set(m[1]), a.bars.overlaps((b.min() ?? 0)...(b.max() ?? 0)), here.filter({ x in x.r.isOffBeat && x.ask.bars.contains(where: b.contains) || !x.r.slips.isEmpty && slipped(b, x.r, x.ask, all: false) }).count >= 3 else { return false } }
                switch m[2] {
                case "one hand": return a.hand != .both && a.kind == .hand
                case "one bar at a time": return a.kind == .oneBar && a.bars.count == 1
                case "a slower beat": return a.mode == .rhythm && slower(a)
                case "without the beat": return a.mode == .wait && a.kind == .noBeat
                case "its keys as one chord": return a.kind == .chord && turn?.chords.count == 1
                case "its keys as chords": return a.kind == .chord && (turn?.chords.count ?? 0) > 1
                default: return false
                }
            }
            if let m = Context.match(s, "Now (.+) (with both hands|together|at (.+) speed|as it is) again\\.") {
                guard let a, let b = set(m[0]), check.same(b, a.bars) else { return false }
                return m[1] == "with both hands" ? a.hand == .both : m[1] == "together" ? a.bars.count == 2 : m[1] == "as it is" ? a.mode == .wait : a.mode == .rhythm && m[2] == (a.percent == 100 ? "full" : "\(a.percent)%")
            }
            if let m = Context.match(s, "Now at (.+) speed again\\.") { return a.map { $0.mode == .rhythm && m[0] == ($0.percent == 100 ? "full" : "\($0.percent)%") } ?? false }
            if s == "Now the same keys as they are written." { return a?.kind == .spot || a?.kind == .left }
            if let m = Context.match(s, "Every key was right, but the first note of (.+) came late\\.") {
                guard let r, r.isOffBeat, let b = set(m[0]) else { return false }
                return r.beat?.kind == .lateAfterMove && b == [r.beat!.measureIndex]
            }
            if let m = Context.match(s, "That is enough of (.+) for (today|now)\\.") { return set(m[0]).map { b in last.map { $0.ask.bars.contains(where: b.contains) && !$0.r.isRight } ?? false } ?? false }
            if let m = Context.match(s, "On we go: (.+) can wait for tomorrow\\.") { return set(m[0]).map { b in last.map { !$0.r.passed && $0.r.slips.keys.allSatisfy(b.contains) } ?? false } ?? false }
            if let m = Context.match(s, "(.+) can wait for tomorrow: ten goes are enough\\.") { return set(m[0]).map { b in here.filter { x in x.ask.place.map { !b.isDisjoint(with: $0[0]...$0[1]) } ?? false }.count >= 10 } ?? false }
            if let m = Context.match(s, "(.+) can wait for tomorrow\\.") { return set(m[0]).map { b in last.map { !$0.r.isRight && $0.ask.bars.contains(where: b.contains) } ?? false } ?? false }
            if let m = Context.match(s, "(.+) (is|are) right after all\\.") { return last.map { l in set(m[0]).map { b in l.ask.bars.contains(b.min()!) && l.ask.bars.contains(b.max()!) && b.allSatisfy { l.r.slips[$0] == nil } && (m[1] == "is") == isOne(m[0]) } ?? false } ?? false }
            if let m = Context.match(s, "(.+) stayed\\.") { return last.map { l in l.ask.kind == .stayed && l.r.isRight && (set(m[0]).map { check.same($0, l.ask.bars) } ?? false) } ?? false }
            if let m = Context.match(s, "(.+) (was|were) right\\.") { return (m[1] == "was") == isOne(m[0]) && last.map { l in set(m[0]).map { b in l.r.slips.keys.allSatisfy { !b.contains($0) } } ?? false } ?? false }
            if let m = Context.match(s, "Now the (left|right) hand( again)?\\.") {
                let h: HandSelection = m[0] == "left" ? .left : .right
                switch now.now { case .card(let i, _), .find(let i, _): return i.teach?.card?.hand.map { ($0 == .left) == (h == .left) } ?? (i.hand == h); default: return a?.hand == h }
            }
            if let m = Context.match(s, "Now (.+) once: going from one line to the other feels harder, and tends to stick better\\.") { return set(m[0]).map { b in a.map { check.same(b, $0.bars) } ?? false } ?? false }
            if let m = Context.match(s, "Now (.+) once, then both lines as one\\.") { return item?.kind == .line && (set(m[0]).map { b in a.map { check.same(b, $0.bars) } ?? false } ?? false) }
            if let m = Context.match(s, "Now (?:all of )?(.+?)(, joined| as written|, left hand|, right hand)?\\.") {
                guard let b = set(m[0]) else { return false }
                if m[1].hasSuffix("hand"), let a, hand("the" + m[1].dropFirst()) != a.hand { return false }
                let lesson = plan.lessons.first { $0.number == now.lesson }
                return a.map { check.same(b, $0.bars) } ?? false || item.map { check.same(b, $0.bars) } ?? false || lesson.map { check.same(b, $0.bars) } ?? false
            }
            return false
        }

        // MARK: The end

        func isEnd(_ s: String, _ e: LeadEnd) -> Bool {
            if s == "About fifteen minutes of playing: a good place to stop. The lesson keeps its place." { return e.reason == .long }
            if let m = Context.match(s, "(.+): (both hands, |left hand, |right hand, )?(at your own speed|in time at (.+) speed)(, right the first time)?\\.") {
                guard let b = check.bars(m[0]) else { return false }
                let h: HandSelection = m[1].hasPrefix("left") ? .left : m[1].hasPrefix("right") ? .right : .both
                if m[1].isEmpty != check.oneHand { return false }
                // Lessons can go over more than one day.
                let all = (LeadCheck.played(before) + played).filter { $0.lesson == now.lesson && check.same(b, $0.ask.bars) && $0.ask.hand == h && ($0.ask.mode == .wait) == m[3].isEmpty && (m[3].isEmpty || m[3] == ($0.ask.percent == 100 ? "full" : "\($0.ask.percent)%")) }
                return all.contains(where: \.r.passed) && (m[4].isEmpty || all.contains { $0.ask.kind == .route && $0.r.isRight })
            }
            if let m = Context.match(s, "(.+) took (.+) tries, and was right twice in a row\\.") {
                guard let b = check.bars(m[0]), let bar = b.first, let n = number(m[1]) else { return false }
                let at = here.filter { $0.ask.place.map { ($0[0]...$0[1]).contains(bar) } ?? false }
                return at.count == n && zip(at, at.dropFirst()).contains { $0.ask.isSame(as: $1.ask) && $0.r.isRight && $1.r.isRight }
            }
            if let m = Context.match(s, "(.+) played through\\.") {
                return check.bars(m[0]).map { b in !here.contains { $0.r.isGraded } && b.isSubset(of: here.reduce(into: Set<Int>()) { $0.formUnion($1.ask.bars) }) } ?? false
            }
            if let m = Context.match(s, "(.+) bars wait for another day\\.") { return number(m[0].lowercased()).map { $0 <= waits.union(beats).union(open).count } ?? false }
            if let m = Context.match(s, "(.+) (waits|wait) for tomorrow\\.") { return check.bars(m[0]).map { $0.isSubset(of: waits.union(beats).union(open)) && (m[1] == "waits") == isOne(m[0]) } ?? false }
            return false
        }
        /// Bars that went wrong the last time they were played today, by themselves or in a longer turn.
        var open: Set<Int> {
            var out: Set<Int> = [], before: (ask: LeadAsk, r: LeadResult, item: String?, lesson: Int)?
            for l in played {
                for b in l.ask.bars { if l.r.slips[b] != nil || l.r.isOffBeat { out.insert(b) } else if l.ask.place == nil || l.r.isRight { out.remove(b) } }
                // A place is done when it was right twice in a row, or right with its neighbours.
                if let p = l.ask.place, l.ask.kind != .around || !l.r.isRight, !(l.r.isRight && before.map { $0.r.isRight && $0.ask.isSame(as: l.ask) } ?? false) { out.formUnion(p[0]...p[1]) }
                before = l
            }
            return out
        }
        /// Bars of a line whose beat was said to wait.
        var beats: Set<Int> {
            var out: Set<Int> = []
            for (i, e) in (today + [now]).enumerated() {
                let why: String
                switch e.now { case .turn(let t): why = t.why; case .card(_, let w), .find(_, let w), .memory(_, let w): why = w; case .end(let e): why = e.why }
                if why.contains("The beat can wait for tomorrow."), let l = LeadCheck.played(Array((today + [now])[..<i])).last { out.formUnion(l.ask.bars) }
            }
            return out
        }
    }

    static func played(_ entries: [LeadEntry]) -> [(ask: LeadAsk, r: LeadResult, item: String?, lesson: Int)] {
        entries.compactMap { e in
            guard e.did == .played, case .turn(let t) = e.now, let r = e.result else { return nil }
            return (t.ask, r, e.item, e.lesson)
        }
    }
}
