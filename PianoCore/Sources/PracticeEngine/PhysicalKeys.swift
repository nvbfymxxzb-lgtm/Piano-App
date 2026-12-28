import MusicModel

/// A single key can appear in two voices. Match one strike, retaining the other written IDs
/// for notation, comparison and transition checks. A later occurrence always needs a new strike.
struct PhysicalKeys {
    let attacks: [ExpectedAttack]
    private(set) var voices: [String: [ExpectedAttack]] = [:]

    init(_ notes: [ExpectedAttack]) {
        // Timeline order. Only keep a pitch table for the current chord.
        var at: Int64?
        var first: [Int: String] = [:]
        var unique: [ExpectedAttack] = []
        unique.reserveCapacity(notes.count)
        for note in notes {
            if at != note.timeUs {
                at = note.timeUs
                first.removeAll(keepingCapacity: true)
            }
            if let id = first[note.midi] {
                voices[id, default: []].append(note)
            } else {
                first[note.midi] = note.id
                unique.append(note)
            }
        }
        attacks = unique
    }

    var secondaryIDs: Set<String> { Set(voices.values.flatMap { $0.map(\.id) }) }
}

public extension [ExpectedAttack] {
    /// The keys to press for these notes (in timeline order), as hands do: a key written in both hands goes down once.
    /// For everything that plays by itself: made-up learners, `pianotool`, the scripted runs of the cloud build.
    var strikes: [ExpectedAttack] { PhysicalKeys(self).attacks }
}
