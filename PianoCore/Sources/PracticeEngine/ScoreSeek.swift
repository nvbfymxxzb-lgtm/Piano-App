import Foundation
import MusicModel

/// Where a tap on the sheet music moves the play position.
///
/// While a run is going, a tap can only go back, and it snaps to the start of a measure
/// inside the current step. Tapping further ahead does nothing, so a brush of the finger
/// cannot skip music. Before Start, the practice screen still uses a tap to choose a loop.
public enum ScoreSeek {
    /// How far into a measure the playhead must be before a tap on that same measure
    /// counts as going back to its start. A tap on the note you have only just reached does not restart it.
    public static let sameMeasureSlackUs: Int64 = 300_000

    public enum Ignore: Equatable, Sendable {
        /// Not in a run. The practice screen may still use the tap to set a loop.
        case notPlaying
        /// Outside the measures of this step or phrase.
        case outsideStep
        /// Further on than the playhead. Going ahead is refused.
        case ahead
        /// Already at the start of that measure, or still waiting on its first note.
        case alreadyThere
        /// The measure is not in this passage.
        case noSuchMeasure
    }

    public struct Jump: Equatable, Sendable {
        /// Measure index in the score, not the printed number.
        public var measureIndex: Int
        /// Passage time, in microseconds, where that measure begins.
        public var timeUs: Int64
        /// Index into the passage timeline's measure list. When a bar is played twice, this is the most recent time it started.
        public var occurrenceSlot: Int

        public init(measureIndex: Int, timeUs: Int64, occurrenceSlot: Int) {
            self.measureIndex = measureIndex
            self.timeUs = timeUs
            self.occurrenceSlot = occurrenceSlot
        }
    }

    public enum Decision: Equatable, Sendable {
        case ignore(Ignore)
        case jump(Jump)
    }

    /// Beats to count before the notes, the same count the app uses at the start of an in-time run.
    /// A full bar of the measure's meter. A pickup counts the beats left in the bar, and adds
    /// another full bar when that would leave fewer than two beats.
    public static func countInBeats(for measure: Measure) -> Int {
        let fullBeats = max(1, Int((measure.time.length / measure.time.beatLength).doubleValue.rounded()))
        // A "pickup" as long as a full bar is not one. Count a full bar, never a negative number of beats.
        guard measure.isPickup, measure.length < measure.time.length else { return fullBeats }
        let pickupBeats = Int((measure.length / measure.time.beatLength).doubleValue.rounded(.up))
        var countBeats = fullBeats - pickupBeats
        if countBeats < 2 { countBeats += fullBeats }
        return max(1, countBeats)
    }

    /// `playheadUs` is how far the run has reached. In Wait-for-me that is the time of the note being waited for.
    /// In In-time it is the clock. During a count-in, pass the time the notes will resume.
    /// `waitingAtUs` is set only in Wait-for-me, so a tap does not restart a note the learner has not left yet.
    public static func decide(tappedMeasure: Int, playing: Bool, passageFirst: Int, passageLast: Int, playheadUs: Int64,
                              timeline: PassageTimeline, hand: HandSelection, waitingAtUs: Int64? = nil) -> Decision {
        guard playing else { return .ignore(.notPlaying) }
        guard tappedMeasure >= passageFirst, tappedMeasure <= passageLast else { return .ignore(.outsideStep) }
        let slots = timeline.measureIndexes.indices.filter { timeline.measureIndexes[$0] == tappedMeasure }
        guard !slots.isEmpty else { return .ignore(.noSuchMeasure) }
        // The most recent time this bar has already started. An earlier repeat is not used, so a tap
        // cannot leap back through a whole repeated section by accident.
        let started = slots.filter { timeline.measureStartsUs[$0] <= playheadUs }
        guard let slot = started.max(by: { timeline.measureStartsUs[$0] < timeline.measureStartsUs[$1] }) else {
            return .ignore(.ahead)
        }
        let target = timeline.measureStartsUs[slot]
        guard playheadUs - target >= sameMeasureSlackUs else { return .ignore(.alreadyThere) }
        if let waitingAtUs {
            let next = timeline.attacks(for: hand).map(\.timeUs).first { $0 >= target }
            if next == nil || waitingAtUs <= next! { return .ignore(.alreadyThere) }
        }
        return .jump(Jump(measureIndex: tappedMeasure, timeUs: target, occurrenceSlot: slot))
    }
}
