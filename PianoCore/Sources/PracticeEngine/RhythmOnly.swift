import Foundation
import MusicModel

/// Rhythm-only practice (review T11): tap the rhythm of a passage on any key. Pitch is ignored entirely;
/// only when each tap lands is graded, with the same windows as in-time practice.
public enum RhythmOnly {
    /// Keys pressed this close together count as one tap (a chord, or two fingers landing).
    public static let sameTapUs: Int64 = 60_000
    static let tapPitch = 60

    /// The passage as taps: one per distinct onset of the chosen hand(s).
    public static func timeline(_ timeline: PassageTimeline, hand: HandSelection) -> PassageTimeline {
        timeline.collapsedToOnsets(hand: hand, pitch: tapPitch)
    }

    /// Every key press becomes the same tap; releases and pedal are dropped; near-simultaneous presses count once.
    public static func taps(_ events: [PerformanceEvent]) -> [PerformanceEvent] {
        var out: [PerformanceEvent] = []
        var lastTap: Int64?
        for e in events.sorted(by: { ($0.timeUs, $0.seq) < ($1.timeUs, $1.seq) }) {
            switch e.type {
            case .noteOn:
                if let lastTap, e.timeUs - lastTap < sameTapUs { continue }
                lastTap = e.timeUs
                var tap = e; tap.pitch = tapPitch
                out.append(tap)
            case .disconnect, .reconnect, .allNotesOff, .seek:
                out.append(e)
            default:
                continue
            }
        }
        return out
    }

    public static func evaluate(timeline: PassageTimeline, hand: HandSelection, events: [PerformanceEvent],
                                tolerances: Tolerances = Tolerances()) -> AttemptReport {
        RhythmEvaluator.evaluate(timeline: self.timeline(timeline, hand: hand), hand: .right, events: taps(events), tolerances: tolerances)
    }

    /// The result line (review R9): "every tap in time" only when every tap was on time and none was missed or extra.
    /// Pitch-error-free alone ignores timing, so it never earns this line.
    public static func headline(_ r: AttemptReport) -> String {
        switch r.result {
        case .interrupted: return "Stopped: the piano disconnected."
        case .inconclusive: return r.rewound ? "You went back, so this run was not counted." : "This passage could not be checked."
        case .fail: return "Not yet: try it again."
        case .pass: return r.isErrorFree && r.allOnTime ? "Every tap in time." : "Passed, with some taps early, late or missing."
        }
    }

    /// The result card's title (UX plan 7.4): the headline, as a title without its closing full stop, like the card
    /// after a practice run.
    public static func cardTitle(_ r: AttemptReport) -> String {
        let h = headline(r)
        return h.hasSuffix(".") ? String(h.dropLast()) : h
    }

    /// The one line under the card's title: the tap count, or what a disconnect means. Empty when there is nothing to add.
    public static func cardLine(_ r: AttemptReport) -> String {
        switch r.result {
        case .interrupted: return "This run was not graded and does not count. Reconnect, then start again."
        case .inconclusive: return ""
        case .pass, .fail:
            let mistakes = r.mistakeCount > 0 ? ", \(r.mistakeCount) missed or extra" : ""
            return "\(r.onTimeCount) of \(r.scoredCount) taps on time\(mistakes)."
        }
    }

    /// One thing to say about one tap or missing tap, in the learner's terms.
    public struct Remark: Hashable, Sendable {
        public enum Kind: String, Hashable, Sendable { case early, late, missed, extra }
        public var kind: Kind
        public var measureNumber: String
        /// "beat 2", "the 'and' of beat 2", or "between beats".
        public var position: String
        /// How far off, for early and late taps.
        public var offMs: Int?
        public var text: String {
            switch kind {
            case .early: return "Measure \(measureNumber), \(position): \(offMs ?? 0) ms early."
            case .late: return "Measure \(measureNumber), \(position): \(offMs ?? 0) ms late."
            case .missed: return "Measure \(measureNumber), \(position): no tap."
            case .extra: return "Measure \(measureNumber): a tap where the music has none (a rest, or a held or tied note)."
            }
        }
    }

    /// Where an onset falls in its measure, counted the way a player counts: pickups count back from the bar line,
    /// and in 6/8 the beat is the dotted quarter.
    public static func position(onset: Rational, in measure: Measure) -> String {
        let beat = measure.time.beatLength
        let fromBar = measure.isPickup ? onset + (measure.time.length - measure.length) : onset
        let beats = fromBar / beat
        let whole = Int64((beats.doubleValue + 1e-9).rounded(.down))
        let rest = beats - Rational(whole)
        if rest == .zero { return "beat \(whole + 1)" }
        if rest == Rational(1, 2) { return "the 'and' of beat \(whole + 1)" }
        return "between beats \(whole + 1) and \(whole + 2)"
    }

    /// Remarks for a graded rhythm-only report, worked out from the same evaluations that were saved.
    public static func remarks(report: AttemptReport, timeline taps: PassageTimeline, score: Score) -> [Remark] {
        let byId = Dictionary(uniqueKeysWithValues: taps.attacks.map { ($0.id, $0) })
        var out: [Remark] = []
        for e in report.evaluations {
            let kind: Remark.Kind
            switch e.classification {
            case .early: kind = .early
            case .late: kind = .late
            case .missed: kind = .missed
            case .extra, .wrongPitch: kind = .extra
            default: continue
            }
            let attack = e.expectedId.flatMap { byId[$0] }
            let mIndex = attack?.measureIndex ?? e.measureIndex ?? taps.measureIndex(atUs: 0) ?? 0
            guard score.measures.indices.contains(mIndex) else { continue }
            let measure = score.measures[mIndex]
            let where_ = attack.map { position(onset: $0.onsetInMeasure, in: measure) } ?? ""
            let off = e.onsetErrorUs.map { Int((Double(abs($0)) / 1000).rounded()) }
            out.append(Remark(kind: kind, measureNumber: measure.number, position: where_, offMs: kind == .early || kind == .late ? off : nil))
        }
        return out
    }
}
