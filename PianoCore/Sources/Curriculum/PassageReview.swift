import Foundation
import MusicModel
import PracticeEngine

/// A short passage due for a later check. The schedule is reconstructed from
/// saved runs so existing learners can use it without migrating their progress.
enum PassageReview {
    private struct Phrase: Hashable {
        let first: Int
        let last: Int
        let hand: HandSelection
        let mode: PracticeMode

        init(_ context: RunContext) {
            first = context.firstMeasure
            last = context.lastMeasure
            hand = context.hand
            mode = context.mode
        }

        func overlaps(_ step: LearningStep) -> Bool {
            hand == step.hand && mode == step.mode && first <= step.lastMeasure && step.firstMeasure <= last
        }
    }

    static func next(songs: [SongEntry], progress: AppProgress, goalID: String, focus: LearningStep,
                     now: Date) -> ProgressCoach.Passage? {
        let calendar = Calendar(identifier: .gregorian)
        var best: (passage: ProgressCoach.Passage, due: Date)?
        for song in songs {
            guard let history = progress.songs[song.id]?.recentRuns else { continue }
            var phrases: [Phrase: [RunRecord]] = [:]
            for run in history {
                guard run.date <= now, let context = run.context,
                      song.score.measures.indices.contains(context.firstMeasure),
                      song.score.measures.indices.contains(context.lastMeasure),
                      (1...4).contains(context.span), context.span < song.score.measures.count,
                      (40...120).contains(context.tempoPercent) else { continue }
                let phrase = Phrase(context)
                if song.id == goalID && phrase.overlaps(focus) { continue }
                phrases[phrase, default: []].append(run)
            }
            for runs in phrases.values {
                // A slower warm-up must leave the learned tempo and its scheduled check intact.
                let cleanContexts = runs.lazy.filter(clean).compactMap(\.context)
                guard let learned = cleanContexts.max(by: { $0.tempoPercent < $1.tempoPercent }),
                      let due = dueDate(runs, atLeast: learned.tempoPercent, calendar: calendar),
                      due <= now,
                      PracticePhase.classify(assisted: false, context: learned, previous: runs, now: now) == .retention,
                      let passage = ProgressCoach.Passage(song: song, context: learned) else { continue }
                if let current = best {
                    // A stable choice across the Songs and Progress screens, including tied dates.
                    let old = current.passage
                    let a = (due, passage.songId, passage.context.firstMeasure, passage.context.lastMeasure,
                             passage.context.hand.rawValue, passage.context.mode.rawValue)
                    let b = (current.due, old.songId, old.context.firstMeasure, old.context.lastMeasure,
                             old.context.hand.rawValue, old.context.mode.rawValue)
                    guard a < b else { continue }
                }
                best = (passage, due)
            }
        }
        return best?.passage
    }

    private static func clean(_ run: RunRecord) -> Bool {
        run.passed && run.errorFree && run.context?.noteNamesShown == false
    }

    private static func dueDate(_ runs: [RunRecord], atLeast tempo: Int, calendar: Calendar) -> Date? {
        let gaps = SongProgress.reviewIntervalsInDays
        var box = 0
        var due: Date?
        for run in runs {
            guard let context = run.context, context.tempoPercent >= tempo else { continue }
            if let scheduled = due {
                guard run.phase == .retention, run.date >= scheduled else { continue }
                box = clean(run) ? min(box + 1, gaps.count - 1) : 0
            } else if !clean(run) {
                continue
            }
            due = calendar.date(byAdding: .day, value: gaps[box], to: calendar.startOfDay(for: run.date))
        }
        return due
    }
}
