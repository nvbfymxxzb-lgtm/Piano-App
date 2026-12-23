import Foundation
import MusicModel

/// "Hear my run": the keys of a finished run, ready to play back exactly as they were pressed (never a microphone).
/// Worked out from the recorded events only, so it is the same for a saved recording.
public enum RunReplay {
    public struct Item: Hashable, Sendable {
        /// From the first key press, after long pauses are shortened.
        public var timeUs: Int64
        public var pitch: Int
        /// 1...127 for a key press; 0 for a release.
        public var velocity: Int
        public var isOn: Bool { velocity > 0 }
        /// For a key press: the written notes it counted as (`ScoreNote.matchKey`), to follow on the music. Empty for a
        /// wrong or extra key, and for releases.
        public var matchKeys: [String]
        /// For a key press: what the grader made of it.
        public var verdict: Verdict
        /// For a key press: the event it came from (`PerformanceEvent.seq`); -1 for a release.
        public var seq: Int64 = -1
    }

    /// `other`: a key the grader set aside (the other hand, a note an easier version leaves out), neither right nor wrong.
    public enum Verdict: String, Hashable, Sendable { case right, early, late, wrong, other, release }

    /// A Wait for me run waits for the learner, so it can hold long silences. Longer than this, they are shortened to
    /// this. In time keeps every gap: the timing is what the learner wants to hear. A pause for a lost connection is
    /// always shortened.
    public static let longestWaitUs: Int64 = 1_200_000
    /// A key still down at the end of the recording sounds this long after the last event.
    public static let tailUs: Int64 = 800_000

    /// The run as timed note-ons and note-offs, sorted by time. A release while the sustain pedal is down is moved to the
    /// moment the pedal comes up (or the end), so the replay sounds as it did with the pedal: the app's sound has no
    /// pedal of its own.
    public static func items(events: [PerformanceEvent], report: AttemptReport?, shortenPauses: Bool) -> [Item] {
        // Recorded order, not time order: after the learner taps the music to go back, times restart from that measure.
        let ordered = events.sorted { $0.seq < $1.seq }
        guard let firstIndex = ordered.firstIndex(where: { $0.type == .noteOn && $0.pitch != nil }) else { return [] }

        // What each key press counted as.
        var keysBySeq: [Int64: [String]] = [:]
        var verdictBySeq: [Int64: Verdict] = [:]
        for e in report?.evaluations ?? [] {
            let verdict: Verdict
            switch e.classification {
            case .hit, .onTime: verdict = .right
            case .early: verdict = .early
            case .late: verdict = .late
            case .wrongPitch, .extra: verdict = .wrong
            case .missed: continue
            case .excluded: verdict = .other
            }
            for s in e.observedSeqs {
                if verdict == .right || verdict == .early || verdict == .late, let key = e.matchKey {
                    keysBySeq[s, default: []].append(key)
                }
                if verdictBySeq[s] == nil || verdict == .wrong { verdictBySeq[s] = verdict }
            }
        }

        var out: [Item] = []
        var clock: Int64 = 0                // replay time of the previous event
        var previous = ordered[firstIndex].timeUs
        var pedalDown = false
        var down: Set<Int> = []             // keys held by the finger
        var sustained: Set<Int> = []        // keys let go while the pedal was down: still sounding
        func release(_ p: Int) { out.append(Item(timeUs: clock, pitch: p, velocity: 0, matchKeys: [], verdict: .release)) }
        // The pedal before the first key press still counts.
        for e in ordered[..<firstIndex] where e.type == .pedal { pedalDown = (e.pedalValue ?? 0) >= 64 }
        for e in ordered[firstIndex...] {
            if e.type == .seek {
                // Times restart at the measure the run went back to: count the next gap from there, as a short pause at most.
                previous = e.timeUs
                continue
            }
            var gap = max(0, e.timeUs - previous)
            if shortenPauses || e.type == .reconnect { gap = min(gap, longestWaitUs) }
            clock += gap
            previous = e.timeUs
            switch e.type {
            case .noteOn:
                guard let p = e.pitch else { continue }
                if down.contains(p) || sustained.contains(p) {
                    // Struck again while still sounding: end the old sound first.
                    release(p)
                    sustained.remove(p)
                }
                down.insert(p)
                let v = min(127, max(1, e.velocity ?? 70))
                out.append(Item(timeUs: clock, pitch: p, velocity: v, matchKeys: keysBySeq[e.seq] ?? [],
                                verdict: verdictBySeq[e.seq] ?? .other, seq: e.seq))
            case .noteOff:
                guard let p = e.pitch, down.contains(p) else { continue }
                down.remove(p)
                if pedalDown { sustained.insert(p) } else { release(p) }
            case .pedal:
                let now = (e.pedalValue ?? 0) >= 64
                if pedalDown && !now {
                    for p in sustained.sorted() { release(p) }
                    sustained = []
                }
                pedalDown = now
            case .allNotesOff, .disconnect:
                for p in down.union(sustained).sorted() { release(p) }
                down = []; sustained = []; pedalDown = false
            case .reconnect, .seek:
                continue
            }
        }
        let end = clock + tailUs
        for p in down.union(sustained).sorted() { out.append(Item(timeUs: end, pitch: p, velocity: 0, matchKeys: [], verdict: .release)) }
        return out
    }

    /// How long the replay lasts, for the label ("about 12 seconds").
    public static func durationUs(_ items: [Item]) -> Int64 { items.map(\.timeUs).max() ?? 0 }
}
