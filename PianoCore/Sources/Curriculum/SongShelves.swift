import Foundation
import PracticeEngine

/// What the Songs page shows under today's card (UX plan 8.3, design A in `docs/design/songs-page/`): the learner's
/// level, the good next pieces, one shelf for each kind of music, the songs under way and finished, and the lines and
/// second button that go with today's lesson. Pure rules; the view only draws them. `songs` is always the library in
/// its own order (`ContentPack.ranked`, easiest first).
public enum SongShelves {
    // MARK: Your level

    /// The learner's level: the starting point they saved, else the highest level with a song they have played a step
    /// of (listening alone does not count), else 1. A level whose bundled songs are all finished is behind the learner,
    /// so the next level up with something left to finish is theirs; past the last one the level stays where it was.
    /// Songs made from chords do not count: their level is the learner's own choice of how to play them.
    public static func level(songs: [SongEntry], progress: AppProgress) -> Int {
        let played = songs.filter { song in
            guard song.origin != .chords, let done = progress.songs[song.id]?.completedSteps else { return false }
            return song.steps.contains { $0.kind != .listen && done.contains($0.id) }
        }.map(\.level).max()
        let base = progress.placement?.startLevel ?? played ?? 1
        let open = Set(songs.filter { $0.origin == .bundled && !isFinished($0, progress) }.map(\.level))
        return open.filter { $0 >= base }.min() ?? base
    }

    // MARK: Good next pieces

    public struct Suggestions: Hashable, Sendable {
        public var title: String
        /// Says how they were chosen, truly: at the level, or only near it.
        public var line: String
        public var songIds: [String]
    }

    /// New pieces to choose from. On a first day at level 1: the level's own songs. Otherwise the easiest piece not yet
    /// started of each kind at the learner's level; a kind with none there gives one from the nearest level that has
    /// one, the easier when two are as near. The learner's own songs have no kind and are never suggested. `excluding` is
    /// today's song, which is on the page already. Nil when nothing is left to start.
    public static func suggestions(songs: [SongEntry], progress: AppProgress, excluding: String? = nil) -> Suggestions? {
        let level = level(songs: songs, progress: progress)
        let bundled = songs.filter { $0.origin == .bundled }
        let firstDay = !songs.contains { isStarted($0, progress) }
        if firstDay && level == 1 {
            let all = bundled.filter { $0.level == 1 }
            let first = Array(all.prefix(4))
            guard !first.isEmpty else { return nil }
            let words = ["", "One piece", "Both", "All three", "All four"]
            return Suggestions(title: "Good first pieces", line: all.count == first.count ? "\(words[first.count]) at level 1" : "Four at level 1",
                               songIds: first.map(\.id))
        }
        let fresh = bundled.filter { !isStarted($0, progress) && $0.id != excluding }
        let picks = kinds.compactMap { kind in
            // `min` keeps the first of equals, so within a level the easiest wins.
            fresh.filter { $0.style == kind }.min {
                (abs($0.level - level), $0.level) < (abs($1.level - level), $1.level)
            }
        }
        guard !picks.isEmpty else { return nil }
        let place = picks.allSatisfy { $0.level == level } ? "at your level" : "near your level"
        return Suggestions(title: firstDay ? "Good first pieces" : "Good next pieces",
                           line: "New to you, \(place)" + (picks.count > 1 ? ", one of each kind" : ""),
                           songIds: picks.map(\.id))
    }

    // MARK: Shelves

    /// The shelves' order on the page: classical, then pop and film (the owner's choice), folk and hymns last.
    public static let kinds: [SongStyle] = [.classical, .pop, .rock, .jazz, .folk]

    public struct Shelf: Identifiable, Sendable {
        /// Nil for the learner's own songs: imported, or made from chords.
        public var kind: SongStyle?
        public var songs: [SongEntry]
        /// The song the shelf opens at: the first at the learner's level, else at the next level it has, else the
        /// first of its hardest level.
        public var openAt: String
        public var id: String { kind?.rawValue ?? "imported" }
        public var title: String { kind?.title ?? SongShelves.ownTitle }
        /// The songs whose level differs from the one before, so the shelf writes "Level N" over them.
        public func startsLevel(at index: Int) -> Bool { index == 0 || songs[index].level != songs[index - 1].level }
    }

    /// The shelf that holds the songs the learner added, from a music file or from chords.
    public static let ownTitle = "Your own songs"

    /// One shelf for each kind that has songs, easiest first, then one for the songs the learner added.
    public static func shelves(songs: [SongEntry], level: Int) -> [Shelf] {
        (kinds.map(Optional.some) + [nil]).compactMap { kind in
            let own = songs.filter { kind == nil ? $0.origin.isOwn || $0.style == nil : $0.style == kind }
            guard let last = own.last else { return nil }
            let open = own.first { $0.level >= level } ?? own.first { $0.level == last.level } ?? last
            return Shelf(kind: kind, songs: own, openAt: open.id)
        }
    }

    // MARK: On the music stand

    /// Songs with some steps done and not all, the most recently practised first. `excluding` is today's song.
    public static func underway(songs: [SongEntry], progress: AppProgress, excluding: String? = nil) -> [SongEntry] {
        recentFirst(songs.filter { $0.id != excluding && isStarted($0, progress) && !isFinished($0, progress) }, progress)
    }

    /// Songs with every step done, the most recently practised first.
    public static func finished(songs: [SongEntry], progress: AppProgress) -> [SongEntry] {
        recentFirst(songs.filter { isFinished($0, progress) }, progress)
    }

    // MARK: With today's lesson

    /// Reviews that are due and not already on today's card: a review is said once. The lesson counts only when it
    /// plays the whole piece; a passage it revisits does not stand in for the piece's own review.
    public static func reviews(choice: TodayChoice?, lesson: TodayLesson?) -> [String] {
        guard let choice else { return [] }
        let due = (choice.kind == .review && lesson != nil ? choice.songId.map { [$0] } ?? [] : []) + choice.alsoDue
        let included = lesson?.plan.items.first { $0.kind == .review && $0.step?.kind == .wholeFull }?.songId
        return due.filter { $0 != included }
    }

    /// The same beside today's whole lesson, which looks back at one whole song at most.
    public static func reviews(choice: TodayChoice?, offer: WholeOffer) -> [String] {
        guard let choice else { return [] }
        return ((choice.kind == .review ? choice.songId.map { [$0] } ?? [] : []) + choice.alsoDue).filter { $0 != offer.review }
    }

    /// The lesson the saved starting point suggests, when today's card is about something else.
    public static func startHere(choice: TodayChoice?, lesson: TodayLesson?, hasLesson: Bool = false) -> TodayChoice.StartHere? {
        guard let choice else { return nil }
        if choice.kind == .startHere, lesson != nil || hasLesson, let id = choice.lessonId {
            let prefix = "Start here: "
            let title = choice.title.hasPrefix(prefix) ? String(choice.title.dropFirst(prefix.count)) : choice.title
            return TodayChoice.StartHere(lessonId: id, title: title, reason: choice.reason)
        }
        return choice.startHere
    }

    /// The card's second button: straight on with today's song, without the lesson around it.
    public struct CarryOn: Hashable, Sendable {
        public var label: String
        public var songId: String
        public var step: LearningStep
        /// A saved passage to resume, with its own recording rules.
        public var continuation: SessionPlan.Item?
    }

    /// Nil when there is no lesson on the card, or its song has not been started.
    public static func carryOn(choice: TodayChoice?, lesson: TodayLesson?) -> CarryOn? {
        guard let choice, let lesson else { return nil }
        if let item = choice.continuation, let step = item.step, let id = item.songId {
            let what = item.kind == .check ? "the same bars, without help" : (step.id == "plan-passage" ? "the same bars" : spoken(step))
            return CarryOn(label: "Just carry on: \(what)", songId: id, step: step, continuation: item)
        }
        if let piece = choice.piece, piece.started, piece.songId == lesson.id, let step = piece.step {
            return CarryOn(label: "Just carry on: \(spoken(step))", songId: piece.songId, step: step, continuation: nil)
        }
        // A started song's next step is never its first, "Listen" (`SongProgress.nextStep`).
        if choice.kind == .nextStep, choice.songId == lesson.id, let step = choice.step, step.kind != .listen {
            return CarryOn(label: "Just carry on: \(spoken(step))", songId: lesson.id, step: step, continuation: nil)
        }
        return nil
    }

    /// A step's title inside a sentence: "Phrase 2: left hand" as "phrase 2, left hand".
    public static func spoken(_ step: LearningStep) -> String {
        (step.title.prefix(1).lowercased() + step.title.dropFirst()).replacingOccurrences(of: ": ", with: ", ")
    }

    // MARK: Small rules

    public static func isStarted(_ song: SongEntry, _ progress: AppProgress) -> Bool {
        !(progress.songs[song.id]?.completedSteps.isEmpty ?? true)
    }

    /// Every step ticked or not needed.
    public static func isFinished(_ song: SongEntry, _ progress: AppProgress) -> Bool {
        guard let p = progress.songs[song.id], !song.steps.isEmpty else { return false }
        return p.far(in: song).isFinished
    }

    private static func recentFirst(_ songs: [SongEntry], _ progress: AppProgress) -> [SongEntry] {
        func last(_ song: SongEntry) -> Date { progress.songs[song.id]?.lastPracticed ?? .distantPast }
        // Library order between songs practised at the same moment, so the order never flickers.
        return songs.enumerated().sorted { (last($1.element), $0.offset) < (last($0.element), $1.offset) }.map(\.element)
    }
}
