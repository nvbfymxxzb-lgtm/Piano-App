import Foundation
import MusicModel
import PracticeEngine

// What the screens show around the lesson (docs/WHOLE-LESSON.md): its parts, how long is left, the card that opens it,
// and one turn of it on the lead's own screen.

extension WholePart {
    public var title: String {
        switch self {
        case .warmUp: return "Warm-up"
        case .stayed: return "What stayed"
        case .song: return "The song"
        case .reading: return "Reading"
        case .minute: return "A minute of something else"
        case .known: return "Something you know"
        }
    }
}

extension SessionPlan.Length {
    /// The minutes of the parts that have something in them today. What the others would have taken goes where the lesson
    /// takes it: to the song; with no song left, to the known pieces, which come one after another until the time is up.
    /// With neither of them nothing fills the time: the lesson is shorter, and so is the list.
    func shared(among parts: Set<WholePart>, withMinute: Bool) -> [WholePart: Int] {
        var out: [WholePart: Int] = [:]
        for p in parts where minutes(p, withMinute: withMinute) > 0 { out[p] = minutes(p, withMinute: withMinute) }
        if let filler = [WholePart.song, .known].first(where: { out[$0] != nil }) { out[filler]! += rawValue - out.values.reduce(0, +) }
        return out
    }
}

/// One part in the list of them.
public struct WholeRow: Hashable, Sendable, Identifiable {
    public var part: WholePart
    public var minutes: Int
    /// "Five keys, joined", "Lesson 3: bars 9–12".
    public var what: String
    public var isOver: Bool
    public var id: WholePart { part }
}

extension WholeLessonSession {
    /// The parts of today's lesson that have something in them, in their order.
    public var rows: [WholeRow] {
        let whats = WholePart.allCases.reduce(into: [WholePart: String]()) { if minutes($1) > 0 { $0[$1] = what($1) } }
        let shared = length.shared(among: Set(whats.keys), withMinute: saved.hasMinute)
        return WholePart.allCases.compactMap { p in
            whats[p].map { WholeRow(part: p, minutes: shared[p] ?? 0, what: $0, isOver: saved.ended.contains(p)) }
        }
    }
    /// About how long is left; what the parts passed over would have taken is not.
    public var minutesLeft: Int {
        let left = Double(length.rawValue * 60) - saved.seconds
        // The song takes what the parts before it leave.
        let own = saved.ended.contains(.song) ? rows.filter { !$0.isOver }.reduce(0) { $0 + Double($1.minutes) * 60 } - (now.part == nil ? 0 : partSeconds) : left
        return isEnd ? 0 : max(1, Int((min(left, own) / 60).rounded()))
    }
    /// The quiet line over the screen: "The song · about 9 minutes left".
    public var placeLine: String {
        guard let p = here else { return "Today's lesson" }
        let n = minutesLeft
        return "\(p.title) · about \(n) minute\(n == 1 ? "" : "s") left"
    }
    /// The same for a narrow window: "The song · about 9 min".
    public var shortPlaceLine: String {
        guard let p = here else { return "Today's lesson" }
        return "\(p == .minute ? "Something else" : p.title) · about \(minutesLeft) min"
    }

    /// Kept with the practice, as every lesson was: what was done, and "How did it go?". Only "Hard" keeps the passage, for
    /// the same bars again, slower. Nil when nothing was played.
    public func record(_ reflection: SessionReflection?, now: Date) -> SessionRecord? {
        var done: [SessionPlan.Kind] = [], last: (ask: LeadAsk, passed: Bool)?
        for e in log {
            switch e.did { case .played(_, _, true), .went, .heard: break; default: continue }
            switch e.moment.part {
            case .warmUp?: done.append(.warmUp)
            case .stayed?: done.append(.review)
            case .song?: done.append(.focus)
            default: done.append(.check)
            }
            if e.moment.part == .song, case .lead(.turn(let t)) = e.moment.now, t.ask.isGraded, !t.ask.isOnlyATry, case .played(let passed, _, true) = e.did { last = (t.ask, passed) }
        }
        guard !done.isEmpty else { return nil }
        let kinds = [SessionPlan.Kind.review, .warmUp, .focus].filter(done.contains)
        let passage = reflection == .hard ? last.map { LearningStep(id: "plan-passage", kind: .trouble, title: "Practice passage", detail: "Play this passage again.",
                                                                   firstMeasure: $0.ask.first, lastMeasure: $0.ask.last, hand: $0.ask.hand, mode: $0.ask.mode, tempoPercent: $0.ask.percent) } : nil
        return SessionRecord(date: now, minutes: length.rawValue, goalSongId: goal?.id, done: kinds, reflection: reflection, checkPassed: nil, lastPassage: passage, focusPassed: last?.passed)
    }
}

/// Today's card, on the Songs page and under Progress: worked out from what is saved alone, in no time. No song's lessons
/// are made for it.
public struct WholeOffer: Hashable, Sendable {
    /// Nil when every song is finished.
    public var songId: String?
    public var minutes: Int
    public var line: String
    public var button: String
    /// The whole song today's lesson looks back at, so that its review is said once.
    public var review: String?
    public var isDone: Bool

    /// `touchLessons`: they can be opened as warm-ups, as in the app.
    public static func make(songs: [SongEntry], progress: AppProgress, now: Date, calendar: Calendar = .autoupdatingCurrent, touchLessons: Bool = true) -> WholeOffer {
        let today = PracticeLog.dayKey(now, calendar: calendar)
        var saved = progress.wholeLesson
        saved.takeUp(today: today)
        let length = saved.minutes.flatMap(SessionPlan.Length.init) ?? .ten
        let isToday = saved.day == today, isDone = isToday && WholePart.allCases.allSatisfy { length.minutes($0, withMinute: saved.hasMinute) == 0 || saved.ended.contains($0) }
        let song = WholeLessonSession.likelyGoal(songs: songs, progress: progress, today: today, saved: isToday && !isDone ? saved.song : nil)
        let isBegun = isToday && !isDone && saved.seconds > 0
        let name = song.map(\.title)
        let line: String, button: String
        if isBegun {
            line = "You are in the middle of it. It goes on where you left it."
            button = "Go on with the lesson"
        } else if isDone {
            line = "Today's lesson is done. There can be one more."
            button = "One more lesson \u{00B7} \(length.rawValue) min"
        } else {
            let isNew = song.map { progress.songs[$0.id]?.completedSteps.isEmpty ?? true && progress.lead[$0.id]?.day == nil } ?? false
            // Only what this lesson has: five minutes have no warm-up, and every third lesson of ten no song you know.
            let hasMinute = isToday ? saved.hasMinute : length == .ten && (saved.tens + 1) % 3 == 0
            func has(_ p: WholePart) -> Bool { length.minutes(p, withMinute: hasMinute) > 0 }
            if name == nil {
                let warms = has(.warmUp) && (isToday && saved.rung != nil || saved.nextRung(touch: touchLessons) != nil)
                let reads = !(isToday && saved.reads > 0) && !progress.sightReadingDays.contains(today)
                let parts = [warms ? "a warm-up" : nil, "a look back", has(.known) ? "songs you know" : reads ? "four new bars" : nil].compactMap { $0 }
                let all = parts.count == 3 ? "\(parts[0]), \(parts[1]), and \(parts[2])." : parts.joined(separator: " and ") + "."
                line = all.prefix(1).uppercased() + all.dropFirst()
            } else if isNew {
                line = has(.warmUp) ? "Warm up, then the first lesson of a new song." : "The first lesson of a new song."
            } else {
                line = has(.warmUp) ? "Warm up, see what stayed, then on with the song." : "See what stayed, then on with the song."
            }
            button = "Open lesson \u{00B7} \(length.rawValue) min"
        }
        return WholeOffer(songId: song?.id, minutes: length.rawValue, line: line, button: button,
                          review: isToday && saved.ended.contains(.stayed) ? nil : WholeLessonSession.dueSong(songs: songs, progress: progress, not: song?.id, length: length, now: now)?.id, isDone: isDone)
    }
}

/// What the practice screen plays of today's lesson, as the lead plays a turn of a song's lesson.
public struct WholeTurn: Sendable {
    public let song: SongEntry
    public let session: LeadSession
    /// Saved as any run of its song. A warm-up and a piece to read are not songs.
    public let isSaved: Bool
    /// Without help: it counts as a check.
    public let isUnassisted: Bool
    /// The music and the dots are hidden.
    public let isFromMemory: Bool
}

extension WholeLessonSession {
    /// Nil for what has a screen of its own: a rhythm, a melody, a touch lesson, the end.
    public var turn: WholeTurn? {
        let m = place
        func alone(_ s: SongEntry, _ kind: LeadAsk.Kind, _ r: ClosedRange<Int>, _ hand: HandSelection = .both, _ mode: PracticeMode = .wait, _ percent: Int = 100, help: LeadHelp = .all,
                   step: String? = nil, title: String, saved: Bool = false, unassisted: Bool = false, memory: Bool = false) -> WholeTurn {
            let ask = LeadAsk(kind, r, hand, mode, percent)
            var shown: [LeadSpot: LeadHelp] = [:]
            for bar in r { for h in [Hand.left, .right] where hand == .both || TeachMaker.select(h) == hand { shown[LeadSpot(bar, h)] = help } }
            let turn = LeadTurn(ask: ask, demos: [], help: shown, step: step, line: m.line, why: m.why)
            return WholeTurn(song: s, session: LeadSession(alone: turn, of: s, title: title), isSaved: saved, isUnassisted: unassisted, isFromMemory: memory)
        }
        func all(_ s: SongEntry) -> ClosedRange<Int> { 0...max(0, s.score.measures.count - 1) }
        func step(_ s: SongEntry, _ x: LearningStep) -> String? { s.steps.first { $0.id == x.id }?.id }
        switch m.now {
        case .warmUp(let w):
            return alone(w.piece, .route, all(w.piece), .both, w.fromMemory ? .rhythm : .wait, help: w.fromMemory ? .music : .all, title: "Warm-up \(w.rung.number.ofAll)", memory: w.fromMemory)
        case .ownWarmUp(let s): return alone(s, .free, all(s), title: "Warm-up")
        case .review(let v):
            return alone(v.song, .stayed, v.step.firstMeasure...v.step.lastMeasure, v.step.hand, v.step.mode, v.step.tempoPercent, help: .music, step: step(v.song, v.step), title: v.song.title, saved: true, unassisted: true)
        case .spot(let v): return alone(v.song, .once, v.step.firstMeasure...v.step.lastMeasure, v.step.hand, v.step.mode, v.step.tempoPercent, title: v.song.title, saved: true)
        case .passage(let i):
            guard let goal, let s = i.step else { return nil }
            return alone(goal, .route, s.firstMeasure...s.lastMeasure, s.hand, s.mode, s.tempoPercent, help: i.unassisted ? .music : .all, step: step(goal, s), title: goal.title, saved: true, unassisted: i.unassisted)
        // Where the hands lie, and no dots: reading is what it is for.
        case .reading(let p): return alone(p.entry, .route, all(p.entry), .both, .rhythm, help: .hands, title: "A minute of reading")
        case .known(let p): return songs.first { $0.id == p.songId }.map { alone($0, .free, p.bars, title: $0.title) }
        case .lead:
            guard let lead, let goal else { return nil }
            return WholeTurn(song: goal, session: lead, isSaved: true, isUnassisted: false, isFromMemory: false)
        case .connect, .touch, .rhythm, .ear, .end: return nil
        }
    }
}
