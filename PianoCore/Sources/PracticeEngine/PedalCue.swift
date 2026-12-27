import Foundation
import MusicModel

/// What to do with the sustain pedal at the chord the learner plays next, in Wait for me (overnight list, the pedal
/// cue). Worked out from the piece's chord changes and their pedal tasks (`docs/GRADING.md`); a task the piece does
/// not know says nothing, and so does every chord that is not a change.
public enum PedalCue: String, Equatable, Hashable, Sendable {
    /// The first change, with the pedal still up: press it just after this chord.
    case press
    /// A change with the pedal down: lift as this chord sounds, and press again straight after.
    case liftAndPress
    /// Lift as this chord sounds and stay up.
    case lift

    /// The word or words on the cue, short enough to read from the bench.
    public var words: String {
        switch self {
        case .press: return "Press"
        case .liftAndPress: return "Lift, press"
        case .lift: return "Lift"
        }
    }

    /// The same, said in full for VoiceOver.
    public var spoken: String {
        switch self {
        case .press: return "Pedal: press it just after this chord."
        case .liftAndPress: return "Pedal: lift as you play this chord, then press it again."
        case .lift: return "Pedal: lift as you play this chord, and leave it up."
        }
    }

    /// The cue for each group of notes to play, by its index in `groups` (Wait for me plays them in this order).
    /// A change counts at the first group at or after it in the same pass through the music; going back to an
    /// earlier place (a repeat) starts a new pass. The pedal is taken as up when the passage starts; `PedalCueBox`
    /// puts that right when the learner's foot is already down.
    public static func cues(groups: [OnsetGroup], changes: [ScorePosition], tasks: [PedalTask]) -> [Int: PedalCue] {
        guard !changes.isEmpty else { return [:] }
        func before(_ a: ScorePosition, _ b: ScorePosition) -> Bool {
            a.measureIndex != b.measureIndex ? a.measureIndex < b.measureIndex : a.onset < b.onset
        }
        let marked = changes.enumerated().map { ($0.element, $0.offset < tasks.count ? tasks[$0.offset] : PedalTask.clearAndRepedal) }
            .sorted { before($0.0, $1.0) }
        var out: [Int: PedalCue] = [:]
        var down = false
        var previous: ScorePosition?
        for (i, group) in groups.enumerated() {
            guard let first = group.attacks.first else { continue }
            let here = ScorePosition(measureIndex: first.measureIndex, onset: first.onsetInMeasure)
            // The changes passed since the previous group; at the start or after going back, those in this measure
            // up to here.
            let passed = marked.filter { change, _ in
                if let previous, before(previous, here) {
                    return before(previous, change) && !before(here, change)
                }
                return change.measureIndex == here.measureIndex && !before(here, change)
            }
            previous = here
            // Several changes passed at once (a chord change inside a long held note): the last one decides.
            guard let task = passed.last?.1 else { continue }
            switch task {
            case .clearAndRepedal:
                out[i] = down ? .liftAndPress : .press
                down = true
            case .releaseOnly:
                if down { out[i] = .lift }
                down = false
            case .holdThrough, .unknown:
                continue
            }
        }
        return out
    }
}

/// What the pedal box says at the chord to play next: the cue worked out before the run (`PedalCue.cues`), except that a
/// chord that says "Press" says "Lift, press" when the pedal is really down as that chord comes up: after going back to an
/// earlier bar, in the next round of a loop, or with Start pressed while the foot is down. Decided once for each time a
/// chord comes up and kept while it is waited for, so pressing the pedal never makes the box change its words.
public struct PedalCueBox: Equatable, Sendable {
    private var planned: [Int: PedalCue]
    private var shown: PedalCue?
    private var shownAt: Int?

    public init(_ planned: [Int: PedalCue] = [:]) { self.planned = planned }

    /// The cue for the group of notes waited for now, by its index.
    public mutating func cue(at index: Int, pedalDown: Bool) -> PedalCue? {
        if index != shownAt {
            shownAt = index
            shown = planned[index]
            if shown == .press && pedalDown { shown = .liftAndPress }
        }
        return shown
    }

    /// The run goes back, or stops for a moment: the next chord comes up afresh, even when it is the same one.
    public mutating func startOver() { shownAt = nil; shown = nil }
}
