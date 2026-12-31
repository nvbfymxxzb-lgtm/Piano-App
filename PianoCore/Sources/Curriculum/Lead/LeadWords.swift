import MusicModel
import PracticeEngine

/// What the lesson says: one line on what to do and a smaller one on why (docs/THE-APP-LEADS.md, "Rules that do not bend").
/// "Right" is only ever the hand: with the hands on the keys nobody reads twice. Plain words, short sentences, only what the runs showed. `LeadCheck` reads every sentence made here back against
/// the runs, so a new way of saying something needs a rule there.
struct LeadWords: Sendable {
    let plan: LeadPlan

    func bars(_ r: ClosedRange<Int>) -> String { plan.words.bars(r) }
    func bars(_ b: [Int]) -> String { plan.words.bars(b) }
    func capital(_ s: String) -> String { TeachWords.capital(s) }
    static func hand(_ h: HandSelection) -> String { h == .both ? "both hands" : h == .left ? "the left hand" : "the right hand" }
    func isAll(_ r: ClosedRange<Int>) -> Bool { r.count > 1 && r.lowerBound == 0 && r.upperBound == plan.score.measures.count - 1 }
    /// "bars 1–4", "the whole song".
    func place(_ r: ClosedRange<Int>) -> String { isAll(r) && r.count > 8 ? "the whole song" : bars(r) }
    /// "that bar", "those bars".
    func that(_ r: ClosedRange<Int>) -> String { isOne(Array(r)) ? "that bar" : "those bars" }
    /// It says that something waits for another day.
    static func isWaiting(_ s: String) -> Bool { s.contains("for tomorrow") || s.contains("for today") || s.hasPrefix("Next time begins with") }
    /// Called one bar: "bar 1" with the opening notes before it too, which are plural by themselves.
    func isOne(_ b: [Int]) -> Bool { bars(b).hasPrefix("bar ") }

    // MARK: What to do

    func line(_ ask: LeadAsk, _ item: LeadItem?, rights: Int) -> String {
        let r = ask.bars, own = ask.spot ?? r
        let one = plan.hasOneHand
        /// "the left hand of bar 4", or just "bar 4".
        let hand = ask.hand == .both ? "" : LeadWords.hand(ask.hand) + " of "
        switch ask.kind {
        case .route, .again, .beat:
            if ask.kind != .beat, item?.kind == .stretch, item?.songStep == "perform" { return "The whole song, for the music." }
            if ask.mode == .rhythm { return capital("\(hand)\(place(r)) with the beat, at \(ask.percent == 100 ? "full" : "\(ask.percent)%") speed.") }
            if one { return capital("\(place(r)), as slowly as you like.") }
            return capital("\(place(r)) with \(LeadWords.hand(ask.hand)), as slowly as you like.")
        case .spot:
            if rights > 0 { return "\(capital(hand + bars(r))) once more." }
            return "Only \(hand)\(bars(r)), until \(isOne(Array(r)) ? "it comes" : "they come") twice in a row without a slip."
        case .once: return "Only \(hand)\(bars(r)), once without a slip."
        case .faster: return "Only \(hand)\(bars(r)), faster, at \(ask.percent == 100 ? "full" : "\(ask.percent)%") speed."
        case .left:
            if rights > 0 { return "\(capital(hand + bars(r))) once more." }
            return "\(capital(hand + bars(r))), waiting since last time."
        case .around:
            let before = r.lowerBound < own.lowerBound, after = r.upperBound > own.upperBound
            return "\(capital(hand + bars(own))) again, with the bar \(before && after ? "on each side" : before ? "before" : "after")."
        case .hand: return "Only \(LeadWords.hand(ask.hand)) of \(bars(r))."
        case .oneBar: return "Only \(hand)\(bars(r))."
        case .slower: return "\(capital(hand + bars(r))) with a slower beat, at \(ask.percent)% speed."
        case .noBeat: return "\(capital(hand + bars(r))) without the beat, as slowly as you like."
        case .chord:
            let n = ask.hand == .both ? 1 : plan.chords(ask.hand == .left ? .left : .right, r)?.keys.count ?? 1
            return n == 1 ? "\(capital(hand + bars(r))): all its keys together, as one chord." : "\(capital(hand + bars(r))) as \(TeachWords.number(n)) chords, the keys of each one together."
        case .lessHand: return "Only \(LeadWords.hand(ask.hand)) of \(bars(r))\(ask.mode == .rhythm ? ", with the beat" : "")."
        case .half: return "Only \(hand)\(bars(r))."
        case .tap: return "Tap the rhythm of \(hand)\(bars(r)) on any key."
        case .join: return "Only \(hand)\(bars(r)), with a slower beat, at \(ask.percent)% speed."
        case .steady: return "\(capital(hand + place(r))) with a slower beat, at \(ask.percent)% speed."
        case .stayed: return "\(capital(bars(r))) from last time, without help\(ask.mode == .rhythm ? ", at \(ask.percent)% speed" : "")."
        case .free: return "\(capital(hand + place(r))), for yourself. Nothing is marked."
        }
    }

    // MARK: How it went

    /// Not the same words each time; which ones depends on nothing but how many turns went right before.
    /// `opened`: these bars were tried before, in this lesson or another, so this is not the first try of all.
    func praise(_ ask: LeadAsk, firstTime: Bool, again opened: Bool, _ n: Int) -> String {
        if firstTime, opened { return ask.mode == .rhythm ? "No slips, and on the beat." : "No slips." }
        if !firstTime { return "No slips this time." }
        if ask.mode == .rhythm { return ["First try, and on the beat.", "No slips, and on the beat."][n % 2] }
        return ["First try, no slips.", "No slips.", "Straight through, no slips."][n % 3]
    }

    /// "Only bar 4 had a slip, so just that bar."
    func slips(_ places: [ClosedRange<Int>], count: Int, of all: Int, again: Bool, isAll: Bool) -> String {
        guard let p = places.first else { return "" }
        if all == 1 {
            // Bars that wait for tomorrow had slips too.
            if !isAll, all == 1 { return "\(count == 1 ? "A slip" : "Slips") in \(bars(p)), so just \(that(p))." }
            if again { return "\(capital(bars(p))) again, so just \(that(p))." }
            return count == 1 ? "Only \(bars(p)) had a slip, so just \(that(p))." : isOne(Array(p)) ? "The slips were all in \(bars(p)), so just \(that(p))." : "The slips were in \(bars(p)), so just \(that(p))."
        }
        if all == 2 { return "Slips in \(bars(Array(places[0]) + Array(places[1]))). First \(bars(p))." }
        return "Slips in several bars. First \(bars(p))."
    }

    /// What comes next on the route, after a word on how the last turn went.
    func next(_ item: LeadItem?, in lesson: LeadLesson?, after last: LeadItem?) -> String {
        guard let item else { return "" }
        switch item.kind {
        case .card, .find:
            guard let hand = item.teach?.card?.hand ?? (item.hand == .both ? nil : item.hand == .left ? .left : .right) else { return "" }
            if last?.hand == TeachMaker.select(hand) { return "" }
            return plan.hasOneHand ? "" : "Now the \(TeachWords.handName(hand))."
        case .memory: return "Now from memory."
        case .free: return "Now play it for yourself."
        case .line:
            return "Now \(bars(item.bars)) once" + (item.id == plan.firstLine ? ": going from one line to the other feels harder, and tends to stick better." : ", then both lines as one.")
        case .join:
            guard let last, last.kind == .line || last.mode == .rhythm else { return "Now \(place(item.bars)), joined." }
            return plan.lines.filter({ item.bars.contains($0.lowerBound) }).count == 2 ? "Now the two lines as one." : "Now \(place(item.bars)), joined."
        case .stretch:
            if item.songStep == "whole.100" { return "Now at full speed." }
            if item.songStep == "perform" { return "Now once more, for the music." }
            return item.songStep == nil ? (item.bars.count > last?.bars.count ?? 0 ? "Now a longer stretch." : "Now the next stretch.") : "Now all of it."
        case .piece: return "Now \(bars(item.bars))\(last.map { $0.hand != item.hand && item.hand != .both } == true ? ", \(TeachWords.handName(item.hand == .left ? .left : .right))" : "")."
        case .play:
            if item.mode == .rhythm { return "Now with the beat, slowly." }
            if plan.hasOneHand { return "Now \(bars(item.bars)) as written." }
            if item.hand == .both { return "Now both hands." }
            return last?.hand == item.hand && last?.kind == .piece ? "Now all of \(bars(item.bars))." : "Now \(LeadWords.hand(item.hand))."
        }
    }
}
