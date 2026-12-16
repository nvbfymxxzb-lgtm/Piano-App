import Foundation

extension Score {
    /// Whether the piece's key signature uses flats, so a pitch the music never writes is named with a flat.
    public var prefersFlats: Bool { (measures.first?.keyFifths ?? 0) < 0 }

    /// How the music itself spells each pitch it uses (the first time it appears), so the app names a key the way the
    /// page shows it: B♭, not A♯, in a flat key.
    public func spellings() -> [Int: SpelledPitch] {
        var out: [Int: SpelledPitch] = [:]
        for note in notes where out[note.pitch.midi] == nil { out[note.pitch.midi] = note.pitch }
        return out
    }

    /// A key named the way this piece writes it, with its octave ("B♭4" in a flat key, never "A♯4"): the note
    /// `attackId` as written when given (an `ExpectedAttack.id`, "noteId@occurrence"), otherwise as the piece first
    /// writes that key, otherwise from the key signature. For one message after a run: it looks through the notes.
    public func spelledName(_ midi: Int, attackId: String? = nil) -> String {
        if let attackId {
            let noteId = attackId.lastIndex(of: "@").map { String(attackId[..<$0]) } ?? attackId
            if let note = notes.first(where: { $0.id == noteId && $0.midi == midi }) { return note.pitch.description }
        }
        if let note = notes.first(where: { $0.pitch.midi == midi }) { return note.pitch.description }
        return SpelledPitch.from(midi: midi, preferFlats: prefersFlats).description
    }
}
