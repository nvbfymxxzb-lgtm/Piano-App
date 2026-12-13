import Foundation
import MusicModel

/// The one answer to "which notes does the player play now?", that every part of the practice screen reads: the dots on
/// the keyboard, the cursor on the music, the drawn hands, the bar's hint and the hand-move cue (owner, 13 December:
/// "I should be able to look at the thing at the keyboard or at the iPad and then know exactly what to play").
///
/// Wait for me takes the notes due now from `WaitModeSession.currentGroup`. In time takes them from `DueNow.Cursor`,
/// which moves on to the next notes as soon as the notes due now have all been played, or shortly before the next
/// notes' beat if they were not. Before, In time kept showing the notes just played until the very beat of the next
/// ones, so between notes every display named a note already passed. Both modes then build what they show with
/// `DueNow.view(of:guide:)`.
public enum DueNow {
    /// The notes that start together, earliest first, as Wait for me groups them (unscored notes included: they are
    /// shown in time, as the score marks them).
    public static func groups(_ attacks: [ExpectedAttack]) -> [OnsetGroup] {
        var built: [OnsetGroup] = []
        for a in attacks.sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
            if let last = built.last, last.timeUs == a.timeUs { built[built.count - 1].attacks.append(a) }
            else { built.append(OnsetGroup(index: built.count, timeUs: a.timeUs, attacks: [a])) }
        }
        return built
    }

    /// What every display shows for one set of notes due now.
    public struct View: Equatable, Sendable {
        /// The notes due now. Empty when nothing is left to play.
        public var attacks: [ExpectedAttack]
        /// The keys with a dot on the keyboard.
        public var pitches: Set<Int>
        /// The notes the cursor marks on the music.
        public var matchKeys: [String]
        /// The bar the hint above the music is about.
        public var measureIndex: Int?
        /// The moment the drawn hands show: the start of the notes due now.
        public var handsAtUs: Int64?
        /// The hand move to show, if any: a move to a note due now, or (`moveIsNext`) the move to the notes right after.
        public var move: ExpectedAttack?
        /// True when `move` is for the notes after the ones due now: the cue must read "next", never "now".
        public var moveIsNext: Bool

        public static let nothing = View(attacks: [], pitches: [], matchKeys: [], measureIndex: nil, handsAtUs: nil, move: nil, moveIsNext: false)
    }

    /// What to show for `due`. Every display reads this one value, so they always name the same notes.
    /// `nextAtUs` is when the notes after `due` start: a move cue shown early must be for exactly those notes. The
    /// guide looks ahead to the next fingered note, which can be several notes later (The Entertainer's unfingered
    /// octaves); such a cue would name neither the notes due now nor the next ones, so it waits for its own note.
    public static func view(of due: [ExpectedAttack], nextAtUs: Int64?, guide: HandGuide.Prepared?) -> View {
        guard !due.isEmpty else { return .nothing }
        let ids = Set(due.map(\.id))
        var move = guide?.announcedShift(among: due)
        if let m = move, !ids.contains(m.id), m.timeUs != nextAtUs { move = nil }
        return View(attacks: due, pitches: Set(due.map(\.midi)), matchKeys: due.map(\.matchKey),
                    measureIndex: due.first?.measureIndex, handsAtUs: due.map(\.timeUs).min(),
                    move: move, moveIsNext: move.map { !ids.contains($0.id) } ?? false)
    }

    /// The same for a group of `groups`, looking ahead only to the group after it.
    public static func view(of index: Int, in groups: [OnsetGroup], guide: HandGuide.Prepared?) -> View {
        guard groups.indices.contains(index) else { return .nothing }
        return view(of: groups[index].attacks, nextAtUs: index + 1 < groups.count ? groups[index + 1].timeUs : nil, guide: guide)
    }

    /// In time: when each group of notes becomes the one shown as due now, if the player has not already played the
    /// notes before it. A group is shown `leadUs` before its beat (the earliest a note counts as played, the
    /// grader's acceptance window), but never in the first half of the gap after the notes before it, so a played
    /// note's mark is seen. The first group shows from the count-in.
    public static func showTimes(_ groups: [OnsetGroup], leadUs: Int64) -> [Int64] {
        groups.indices.map { k in
            guard k > 0 else { return Int64.min }
            let before = groups[k - 1].timeUs, at = groups[k].timeUs
            return max(before + (at - before) / 2, at - leadUs)
        }
    }

    /// In time: which group is due now. Moved on by the clock (`reached`) and by the notes played (`played`).
    /// Each call is a dictionary lookup and a few comparisons, and says whether the group changed, so the screen
    /// publishes only on a change.
    public struct Cursor: Sendable {
        public let groups: [OnsetGroup]
        public let showTimesUs: [Int64]
        /// The group shown as due now; `groups.count` once every group has been played or passed.
        public private(set) var index = 0
        private let groupOf: [String: Int]
        private var played: [Int: Set<String>] = [:]

        public init(attacks: [ExpectedAttack], leadUs: Int64) {
            let built = DueNow.groups(attacks)
            groups = built
            showTimesUs = DueNow.showTimes(built, leadUs: leadUs)
            var map: [String: Int] = [:]
            for g in built { for a in g.attacks { map[a.id] = g.index } }
            groupOf = map
        }

        public var current: OnsetGroup? { index < groups.count ? groups[index] : nil }
        public var due: [ExpectedAttack] { current?.attacks ?? [] }
        /// What every display shows now.
        public func view(guide: HandGuide.Prepared?) -> View { DueNow.view(of: index, in: groups, guide: guide) }

        /// The run's clock reached `timeUs`: show the latest group whose show time has come.
        @discardableResult
        public mutating func reached(_ timeUs: Int64) -> Bool {
            var next = index
            while next + 1 < groups.count, showTimesUs[next + 1] <= timeUs { next += 1 }
            return moveTo(next)
        }

        /// The note `attackId` was played. Once every note of the group due now (or of a later group) has been played,
        /// the next group is shown, as Wait for me does.
        @discardableResult
        public mutating func played(_ attackId: String) -> Bool {
            guard let g = groupOf[attackId], g >= index else { return false }
            played[g, default: []].insert(attackId)
            guard played[g]!.count >= groups[g].attacks.count else { return false }
            return moveTo(g + 1)
        }

        /// Going back (a tap on an earlier bar, Loop): the first group at or after `timeUs`, nothing played since.
        public mutating func seek(toUs timeUs: Int64) {
            index = groups.firstIndex { $0.timeUs >= timeUs } ?? groups.count
            played = [:]
        }

        private mutating func moveTo(_ next: Int) -> Bool {
            guard next > index else { return false }
            index = next
            return true
        }
    }
}
