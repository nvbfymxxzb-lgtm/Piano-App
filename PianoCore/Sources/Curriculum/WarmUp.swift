import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// "Warm up in this key" on the song page: the piece's scale up and down, then the chords it uses most, as one short
/// exercise to play before the piece. Practised like a lesson's scale: nothing is saved to the song.
public enum WarmUp {
    /// The scale the warm-up plays: major, or for a minor key harmonic minor when the piece raises the seventh note at
    /// least half as often as it plays it plain (classical minor), otherwise natural minor.
    public static func scaleType(for song: SongEntry) -> ScaleType {
        guard let first = song.score.measures.first, first.minor else { return .major }
        let tonic = Theory.minorTonic(fifths: first.keyFifths)
        let natural7 = (tonic.pitchClass + 10) % 12, raised7 = (tonic.pitchClass + 11) % 12
        let classes = song.score.notes.map { (($0.midi % 12) + 12) % 12 }
        let raised = classes.filter { $0 == raised7 }.count, plain = classes.filter { $0 == natural7 }.count
        return raised > 0 && raised * 2 >= plain ? .harmonicMinor : .naturalMinor
    }

    /// Up to four chords the piece uses most, in root position, in the order it first plays them. Falls back to
    /// I–IV–V–I of the key when the app names fewer than two chords in the piece.
    public static func chords(for song: SongEntry) -> [ChordSpec] {
        var count: [String: Int] = [:], firstSeen: [String: (index: Int, chord: ChordSpec)] = [:]
        for (i, item) in song.chordNames.enumerated() {
            var chord = item.chord
            chord.inversion = 0
            let s = chord.symbol
            count[s, default: 0] += 1
            if firstSeen[s] == nil { firstSeen[s] = (i, chord) }
        }
        let top = count.sorted { ($0.value, firstSeen[$1.key]!.index) > ($1.value, firstSeen[$0.key]!.index) }.prefix(4)
        let picked = top.map { firstSeen[$0.key]! }.sorted { $0.index < $1.index }.map(\.chord)
        if picked.count >= 2 { return picked }
        let first = song.score.measures.first
        let minor = first?.minor ?? false, fifths = first?.keyFifths ?? 0
        let tonic = minor ? Theory.minorTonic(fifths: fifths) : Theory.majorTonic(fifths: fifths)
        return [1, 4, 5, 1].map { Theory.diatonicTriad(degree: $0, tonic: tonic, minor: minor) }
    }

    /// "G major warm-up".
    public static func title(for song: SongEntry) -> String {
        let first = song.score.measures.first
        return "\(Theory.keyName(fifths: first?.keyFifths ?? 0, minor: first?.minor ?? false)) warm-up"
    }

    /// The warm-up as a practice piece. Both hands together from level 3 (the scale in parallel octaves), the right
    /// hand alone before that; the chords always have their bass note in the left hand.
    public static func entry(for song: SongEntry) -> SongEntry {
        let first = song.score.measures.first
        let minor = first?.minor ?? false, fifths = first?.keyFifths ?? 0
        let tonic = minor ? Theory.minorTonic(fifths: fifths) : Theory.majorTonic(fifths: fifths)
        let hand: HandSelection = song.level >= 3 ? .both : .right
        let scale = TheoryScores.scale(tonic: tonic, type: scaleType(for: song), hand: hand, tempo: song.level <= 2 ? 60 : 72)
        let chordScore = TheoryScores.chords(chords(for: song), keyFifths: fifths, minor: minor)
        let score = joined(scale, chordScore, title: title(for: song))
        return SongEntry(id: "warmup-\(song.id)", origin: .bundled, level: 1, score: score,
                         intent: MusicalIntent(melody: MusicalIntent.Melody.none, touch: .legato, dynamics: .even))
    }

    /// `b` after `a`, renumbered, keeping `a`'s tempo.
    static func joined(_ a: Score, _ b: Score, title: String) -> Score {
        var measures = a.measures, notes = a.notes
        let offset = a.measures.count
        for var m in b.measures {
            m.index += offset; m.number = "\(m.index + 1)"; m.tempoBPM = nil
            measures.append(m)
        }
        for var n in b.notes {
            n.measureIndex += offset; n.id = "w\(offset)-" + n.id
            notes.append(n)
        }
        return Score(title: title, measures: measures, notes: notes)
    }
}
