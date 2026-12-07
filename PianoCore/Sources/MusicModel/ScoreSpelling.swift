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
}
