import Foundation
import MusicModel
import PracticeEngine

/// A read-only view of the graded runs still on this device. A check is an attempt,
/// so several checks can refer to the same written passage.
public struct ProgressCoach: Sendable {
    public struct Passage: Hashable, Sendable {
        public let songId: String
        public let title: String
        public let context: RunContext
        public let description: String

        public init?(song: SongEntry, context c: RunContext) {
            guard c.firstMeasure <= c.lastMeasure,
                  song.score.measures.indices.contains(c.firstMeasure),
                  song.score.measures.indices.contains(c.lastMeasure),
                  (40...120).contains(c.tempoPercent) else { return nil }
            songId = song.id
            title = song.title
            context = c
            let a = song.score.measures[c.firstMeasure].number
            let b = song.score.measures[c.lastMeasure].number
            let bars = c.firstMeasure == c.lastMeasure ? "Bar \(a)" : "Bars \(a)–\(b)"
            let hand = c.hand == .both ? "both hands" : (c.hand == .left ? "left hand" : "right hand")
            let mode = c.mode == .wait ? "Wait for me" : "In time at \(c.tempoPercent)%"
            description = "\(bars) · \(hand) · \(mode)"
        }

        /// An ordinary practice loop. Current help preferences apply. No curriculum step is awarded.
        public var step: LearningStep {
            LearningStep(id: "progress-revisit", kind: .trouble, title: description,
                         detail: "Play the passage twice, listening for an even beat.",
                         firstMeasure: context.firstMeasure, lastMeasure: context.lastMeasure,
                         hand: context.hand, mode: context.mode, tempoPercent: context.tempoPercent)
        }
    }

    public struct Check: Identifiable, Sendable {
        public let id: String
        public let passage: Passage
        public let date: Date
        public let passed: Bool
    }

    public struct Tip: Sendable {
        public let passage: Passage
        public let heading: String
        public let reason: String
    }

    public let week: String
    public let win: Tip?
    public let focus: Tip?
    public let checks: [Check]
    public let rows: [String: Passage]

    private struct Candidate {
        let priority: Int
        let date: Date
        let tip: Tip

        func outranks(_ other: Candidate?) -> Bool {
            guard let other else { return true }
            return priority > other.priority || (priority == other.priority && date > other.date)
        }
    }

    public init(songs: [SongEntry], progress: AppProgress, practice: ProgressCharts.PracticeCalendar,
                tiles: ProgressCharts.Tiles, now: Date) {
        let days = Array(practice.days.suffix(7))
        week = Self.weekLine(days: days, tiles: tiles)
        let start = days.first?.start ?? now
        var best: Candidate?
        var next: Candidate?
        var history: [Check] = []
        var links: [String: Passage] = [:]

        for song in songs {
            guard let saved = progress.songs[song.id] else { continue }
            let runs = saved.recentRuns.filter { run in
                guard run.date <= now, let c = run.context else { return false }
                return Passage(song: song, context: c) != nil
            }
            // If a trend is printed, the row must open that passage at its latest recorded tempo.
            let trend = saved.mainContext.flatMap { saved.errorTrend(for: $0) == nil ? nil : $0 }
            if let c = runs.last(where: { run in
                guard let trend else { return true }
                return run.context?.isComparable(to: trend) == true
            })?.context {
                links[song.id] = Passage(song: song, context: c)
            }

            var seen: [RunContext] = []
            for (index, run) in runs.enumerated().reversed() {
                guard let c = run.context, let passage = Passage(song: song, context: c) else { continue }
                if run.phase == .retention {
                    history.append(Check(id: "\(song.id)-\(index)", passage: passage, date: run.date, passed: run.passed))
                }
                // A later success supersedes an older failure on the same passage, even if the tempo changed.
                guard !seen.contains(where: { $0.isComparable(to: c) }) else { continue }
                seen.append(c)
                let recent = run.date >= start
                let candidate: Candidate
                if recent && !run.passed {
                    let check = run.phase == .retention
                    candidate = Candidate(priority: check ? 3 : 2, date: run.date,
                        tip: Tip(passage: passage, heading: "Needs attention",
                                 reason: check ? "Your last check here, without help on a later day, did not pass. Aim for two clean runs in a row before checking again."
                                               : "Your last run here did not pass. Aim for two clean runs in a row."))
                } else {
                    candidate = Candidate(priority: recent ? 1 : 0, date: run.date,
                        tip: Tip(passage: passage, heading: recent ? "Keep it fresh" : "Pick up where you left off",
                                 reason: recent ? "Play it once more and listen for an even beat." : "Start with the last passage you played."))
                }
                if candidate.outranks(next) { next = candidate }
                guard recent, run.passed else { continue }

                // Only what the saved runs show (AGENTS.md rule 5; docs/GRADING.md, "Progress coaching"): the same measures,
                // hand, mode, speed and help settings, the last three runs against the three before.
                let six = runs.filter { $0.context == c }.suffix(6)
                let earlier = six.prefix(3).reduce(0) { $0 + $1.mistakes }
                let latest = six.suffix(3).reduce(0) { $0 + $1.mistakes }
                let gain: Candidate
                if six.count == 6 && latest < earlier {
                    gain = Candidate(priority: 3, date: run.date,
                        tip: Tip(passage: passage, heading: "Fewer mistakes",
                                 reason: "Your last 3 runs here, at the same speed and help, had \(latest) \(latest == 1 ? "mistake" : "mistakes") in all, down from \(earlier) in the 3 before."))
                } else if run.phase == .retention && run.errorFree {
                    gain = Candidate(priority: 2, date: run.date,
                        tip: Tip(passage: passage, heading: "No mistakes on a later day",
                                 reason: "You came back on a later day and played it without help, with no mistakes."))
                } else if run.errorFree {
                    gain = Candidate(priority: 1, date: run.date,
                        tip: Tip(passage: passage, heading: "No mistakes",
                                 reason: "Your latest run here had no missed, wrong or extra notes and no hints."))
                } else { continue }
                if gain.outranks(best) { best = gain }
            }
        }
        win = best?.tip
        focus = next?.tip
        rows = links
        checks = history.sorted { $0.date > $1.date }
    }

    private static func weekLine(days: [ProgressCharts.Day], tiles: ProgressCharts.Tiles) -> String {
        let count = days.filter(\.practised).count
        guard count > 0 else { return "No practice recorded in the last 7 days." }
        let prefix = days.contains(where: \.mayBeMissing) ? "At least " : ""
        let recorded = "\(prefix)\(count) \(count == 1 ? "day" : "days") of practice"
        guard let seconds = tiles.weekSeconds, seconds > 0 else { return recorded }
        let time = seconds < 60 ? "under a minute" : ProgressCharts.durationText(seconds: seconds)
        if seconds < 60 && tiles.weekSecondsAtLeast { return recorded }
        return "\(recorded) · \(tiles.weekSecondsAtLeast ? "at least " : "")\(time)"
    }
}
