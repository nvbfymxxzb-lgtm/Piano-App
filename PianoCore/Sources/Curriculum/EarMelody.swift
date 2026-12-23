import MusicModel

/// Original right-hand exercises written for Piano Tutor. Order within a level is
/// stable for saved daily sessions. Every representation comes from this score.
public struct EarMelody: Sendable {
    public let score: Score
    public let notes: [Int]
    public let names: [String]
    public let timeline: PassageTimeline
    public static let titles = ["Steps", "Skips", "Memory", "New keys", "Rhythm"]

    public static let levels: [[EarMelody]] = [
        ["C4 D4 E4","E4 D4 C4","C4 D4 C4","D4 E4 D4","F4 E4 D4","D4 C4 D4","D4 E4 F4","E4 F4 E4"],
        ["C4 E4 D4","G4 E4 F4","D4 F4 D4","E4 G4 F4","E4 D4 F4","F4 D4 C4","C4 E4 G4","G4 E4 C4"],
        ["C4 D4 E4 E4","G4 G4 E4 D4","E4 D4 C4 E4","D4 F4 E4 D4",
         "C4 E4 G4 E4 C4","D4 D4 E4 F4 E4","G4 F4 D4 D4 E4","E4 G4 F4 D4 C4"],
        ["D4 E4 F#4 G4","G4 F#4 E4 D4","F4 A4 Bb4 A4","C5 Bb4 A4 F4",
         "G4 E4 F#4 G4 A4","A4 F#4 G4 E4 D4","F4 G4 Bb4 A4 F4","C5 A4 Bb4 G4 F4"],
        ["C4:q D4:e E4:e G4:q E4:q","G4:e F4:e E4:q D4:q C4:q",
         "E4:q r:e E4:e G4:e F4:e E4:q","C4:e D4:e E4:q G4:e E4:e C4:q",
         "D4:h F4:q E4:q | D4:q r:q C4:h","C4:q E4:q G4:h | G4:q E4:q D4:q C4:q",
         "G4:q E4:e F4:e G4:h | E4:q D4:q C4:h","F4:h E4:q D4:q | r:q D4:e E4:e C4:h"]
    ].map { group in group.compactMap { pattern -> EarMelody? in
        let count = pattern.split(separator: " ").count
        let meter = pattern.contains(":") ? "4/4" : "\(count)/4"
        let key = pattern.contains("#") ? 1 : pattern.contains("Bb") ? -1 : 0
        let source = SongSource(title: "Play by ear", keyFifths: key, time: meter, tempo: 80,
                                rh: pattern, lh: pattern.contains("|") ? "- | -" : "-")
        guard let score = try? TinyNotation.parse(source) else { return nil }
        let timeline = score.timeline(passage: score.wholePassage)
        return EarMelody(score: score, notes: timeline.attacks.map(\.midi),
                         names: score.notes.filter(\.isAttack).map { $0.pitch.description }, timeline: timeline)
    }}
}
