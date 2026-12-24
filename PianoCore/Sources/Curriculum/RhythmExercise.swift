import MusicModel

/// Original two-bar exercises, ordered by the rhythm they introduce.
public struct RhythmExercise: Identifiable, Sendable {
    public let id: String
    public let instruction: String
    /// What is new in it: "Quarter notes", "Adds rests".
    public let adds: String
    public let song: SongEntry
    public let picture: RhythmPicture

    /// The two speeds, in beats a minute. The scores are written at the full one.
    public static let slowBPM = 60, fullBPM = 80

    public static let all: [RhythmExercise] = [
        make("steady", "Steady beat", "Quarter notes", "Count 1, 2, 3, 4. Tap once on each number.",
             "B4:q B4 B4 B4 | B4:q B4 B4 B4"),
        make("eighths", "Between the beats", "Adds eighth notes", "Count 1 and 2 and 3 and 4 and. Tap twice on a beat with paired eighth notes.",
             "B4:q B4:e B4 B4:q B4 | B4:e B4 B4:q B4:e B4 B4:q"),
        make("rests", "Keep counting through rests", "Adds rests", "Count every beat. Leave the rests silent and come back in on time.",
             "B4:q r:q B4:q B4:q | r:q B4:q B4:e B4 r:q"),
        make("ties", "Play across the beat", "Adds tied notes", "Tap at the start of a tied note. Keep counting and leave the second note of the tie silent.",
             "B4:q B4:e B4:e~ B4:q B4:q | B4:e B4:e~ B4:q B4:q B4:q")
    ].compactMap { $0 }

    private static func make(_ id: String, _ title: String, _ adds: String, _ instruction: String, _ rhythm: String) -> RhythmExercise? {
        let source = SongSource(title: title, tempo: fullBPM, rh: rhythm, lh: "- | -")
        guard let score = try? TinyNotation.parse(source) else { return nil }
        return RhythmExercise(id: id, instruction: instruction, adds: adds,
                              song: SongEntry(id: "rhythm-\(id)", origin: .bundled, level: 1, score: score),
                              picture: RhythmPicture(score: score))
    }
}
