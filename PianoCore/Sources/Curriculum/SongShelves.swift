import Foundation
import MusicModel
import PracticeEngine

/// What the Songs page shows under today's card (UX plan 8.3, design A in `docs/design/songs-page/`): the learner's
/// level, the good next pieces, one shelf for each kind of music, the songs under way and finished, and the lines and
/// second button that go with today's lesson. Pure rules; the view only draws them. `songs` is always the library in
/// its own order (`ContentPack.ranked`, easiest first).
public enum SongShelves {
    // MARK: Your level

    /// The learner's level, the one rule for the good next pieces, the offer of the hard parts, the new bars to read and
    /// a song's chords (docs/GRADING.md, "Your level"): the hardest level where they have played a whole song, slowly or
    /// faster, with both hands. The starting point they saved is the least it can be. A song only begun or listened to
    /// never counts, however many of its steps are done; but whoever has played a phrase of a song of level 2 or more with
    /// both hands and the beat is at level 2 at least. Songs made from chords do not count: their level is the learner's
    /// own choice of how to play them.
    /// A level whose bundled songs are all finished is behind the learner, so the next one with something left to finish is
    /// theirs, but never the last level: that takes a whole song played there.
    public static func level(songs: [SongEntry], progress: AppProgress) -> Int {
        var base = max(progress.placement?.startLevel ?? 1, 1)
        for song in songs where song.origin != .chords && song.level > base {
            guard let p = progress.songs[song.id], !p.completedSteps.isEmpty || p.reviewBox > 0 else { continue }
            if isPlayedWhole(song, progress) { base = song.level }
            else if base < 2, song.steps.contains(where: { p.completedSteps.contains($0.id) && isTogetherInTime($0) }), hasBothHands(song) { base = 2 }
        }
        let bundled = songs.filter { $0.origin == .bundled }, last = bundled.map(\.level).max() ?? base
        let open = Set(bundled.filter { $0.level >= base && $0.level < last && !isFinished($0, progress) }.map(\.level))
        return open.min() ?? base
    }

    /// The whole song, with both hands and the beat, at 70% speed or faster: "Whole piece, slowly", a step that asks for
    /// more, or a run at full speed that brought the song into the reviews. A song for one hand is not one.
    public static func isPlayedWhole(_ song: SongEntry, _ progress: AppProgress) -> Bool {
        guard let p = progress.songs[song.id] else { return false }
        let last = song.score.measures.count - 1
        return (p.reviewBox > 0 || song.steps.contains { s in
            p.completedSteps.contains(s.id) && isTogetherInTime(s) && s.tempoPercent >= 70 && s.segments == nil && s.firstMeasure == 0 && s.lastMeasure == last
        }) && hasBothHands(song)
    }
    private static func isTogetherInTime(_ s: LearningStep) -> Bool { s.kind != .listen && s.hand == .both && s.mode == .rhythm }
    private static func hasBothHands(_ song: SongEntry) -> Bool { [Hand.left, .right].allSatisfy { h in song.score.notes.contains { $0.hand == h } } }

    // MARK: Good next pieces

    public struct Suggestions: Hashable, Sendable {
        public var title: String
        /// Says how they were chosen, truly: at the level, or only near it.
        public var line: String
        public var songIds: [String]
    }

    /// New pieces to choose from. On a first day at level 1: the level's own songs. Otherwise the easiest piece not yet
    /// started of each kind at the learner's level; a kind with none there gives one from the nearest level that has
    /// one, the easier when two are as near (the harder once the level's songs are all finished). The learner's own songs have no kind and are never suggested. `excluding` is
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
        // With every song of the level finished, the way on is up.
        let isUp = bundled.contains { $0.level == level } && bundled.allSatisfy { $0.level != level || isFinished($0, progress) }
        let picks = kinds.compactMap { kind in
            // `min` keeps the first of equals, so within a level the easiest wins.
            fresh.filter { $0.style == kind }.min {
                (abs($0.level - level), isUp ? -$0.level : $0.level) < (abs($1.level - level), isUp ? -$1.level : $1.level)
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

    /// The reviews on the line "Also today": by name, and with more than three of them the first two and how many more.
    /// Every one that is due is named or counted.
    public struct AlsoToday: Hashable, Sendable {
        public var named: [String]
        /// "3 more reviews", or nil when all are named.
        public var more: String?

        public init(due: [String], showAll: Bool = false) {
            named = showAll || due.count <= 3 ? due : Array(due.prefix(2))
            more = named.count < due.count ? "\(due.count - named.count) more reviews" : nil
        }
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

    /// The same, and one door for each song: nil for a song that is not today's and has its own play button on the music
    /// stand just beside. `stand` are the songs shown there. A saved passage keeps its button: only it opens those bars.
    public static func carryOn(choice: TodayChoice?, lesson: TodayLesson?, today: String?, stand: [String]) -> CarryOn? {
        guard let carry = carryOn(choice: choice, lesson: lesson) else { return nil }
        return carry.continuation == nil && carry.songId != today && stand.contains(carry.songId) ? nil : carry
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
