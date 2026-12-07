import MusicModel

/// A wrong key played in Wait for me, placed on the note that was due when it was played, so the result can show it
/// on the music (audit B11: "Passed, with 1 slip" while every note was green).
public struct Slip: Equatable, Sendable {
    /// The note that was due (its `matchKey` on the music).
    public var matchKey: String
    public var measureIndex: Int
    public var playedMidi: Int
    public var expectedMidi: Int?
}

public enum SlipMarks {
    /// The wrong keys of a run, in the order they were played. In Wait for me a wrong key is recorded while the music
    /// waits on one chord, before that chord's notes are recorded as played (or as missed when the run stops), so the
    /// note due is the first later evaluation in the same measure for the nearest expected pitch. In time, a wrong
    /// key already carries the note it was played for. Keys pressed where the music has no note (extra keys) and
    /// excluded keys have no note to sit on and are left out. Reads the report only: grading is unchanged.
    public static func make(_ report: AttemptReport) -> [Slip] {
        let evaluations = report.evaluations
        var out: [Slip] = []
        for (i, e) in evaluations.enumerated() where e.classification == .wrongPitch {
            guard let played = e.playedMidi else { continue }
            if let key = e.matchKey, let m = e.measureIndex {
                out.append(Slip(matchKey: key, measureIndex: m, playedMidi: played, expectedMidi: e.expectedMidi))
                continue
            }
            let later = evaluations[(i + 1)...].filter { $0.matchKey != nil && $0.measureIndex == e.measureIndex }
            guard let due = later.first(where: { $0.expectedMidi == e.expectedMidi }) ?? later.first,
                  let key = due.matchKey, let m = due.measureIndex else { continue }
            out.append(Slip(matchKey: key, measureIndex: m, playedMidi: played, expectedMidi: due.expectedMidi ?? e.expectedMidi))
        }
        return out
    }
}
