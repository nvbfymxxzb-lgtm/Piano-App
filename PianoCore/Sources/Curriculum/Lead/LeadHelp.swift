import MusicModel
import PracticeEngine

/// How much the keys show for one hand in one bar (docs/THE-APP-LEADS.md, "Help on the keys").
public enum LeadHelp: Int, Codable, Hashable, Sendable, Comparable, CaseIterable {
    /// Dots, finger numbers and key names.
    case all = 0
    /// Only where the hands lie.
    case hands = 1
    /// Nothing but what was played.
    case music = 2
    public static func < (a: LeadHelp, b: LeadHelp) -> Bool { a.rawValue < b.rawValue }

    /// The words of the strip, so that colour never says it alone.
    public var words: String {
        switch self { case .all: return "dots on the keys"; case .hands: return "hands on the keys"; case .music: return "music only" }
    }
}

/// One hand's part of one bar.
public struct LeadSpot: Hashable, Sendable {
    public var bar: Int
    public var hand: Hand
    public init(_ bar: Int, _ hand: Hand) { self.bar = bar; self.hand = hand }
    var key: String { "\(bar)\(hand == .left ? "L" : "R")" }
}

/// What is known of one hand's part of one bar. Saved as one small number.
struct LeadMark: Hashable, Sendable {
    /// Earned by right tries, lost by slips.
    var level = LeadHelp.all
    /// What was shown the last time.
    var shown = LeadHelp.all
    /// It has been played with the other hand, and with the beat.
    var both = false, beat = false

    var saved: Int { level.rawValue | shown.rawValue << 2 | (both ? 16 : 0) | (beat ? 32 : 0) }
    init() {}
    init(saved n: Int) {
        level = LeadHelp(rawValue: n & 3) ?? .all; shown = LeadHelp(rawValue: n >> 2 & 3) ?? .all
        both = n & 16 != 0; beat = n & 32 != 0
    }

    /// One new thing at a time: never less help than last time in the turn that adds the other hand or the beat.
    func help(for ask: LeadAsk) -> LeadHelp {
        let isNew = ask.hand == .both && !both || ask.mode == .rhythm && !beat
        return isNew ? min(level, shown) : level
    }

    /// `slipped` nil: not known to be right or wrong (the learner stopped, or the bar was left for tomorrow).
    mutating func played(_ ask: LeadAsk, shown now: LeadHelp, slipped: Bool?) {
        shown = now
        if ask.hand == .both { both = true }
        if ask.mode == .rhythm { beat = true }
        guard let slipped else { return }
        level = slipped ? LeadHelp(rawValue: max(0, min(level, now).rawValue - 1))! : max(level, LeadHelp(rawValue: min(2, now.rawValue + 1))!)
    }
}
