import Foundation
import MusicModel

/// The hand-position guide (wishlist item 0). Advice from the score's fingering only: the app cannot see the hands,
/// so it never knows which finger was used. A "shift" is a note whose suggested finger puts the hand in a different
/// place from the note before it with a finger: the hand has to move before playing it.
public enum HandGuide {
    /// White-key index of a MIDI note, with each black key counted as the white key below it.
    static func whiteIndex(_ midi: Int) -> Int {
        let order = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]   // pitch class -> white key within the octave
        return (midi / 12) * 7 + order[((midi % 12) + 12) % 12]
    }

    /// Where the hand's thumb sits, as a white-key index, when this note is played with this finger.
    static func anchor(midi: Int, finger: Int) -> Int { whiteIndex(midi) - (finger - 1) }

    /// The attacks (ids) before which the hand must move, per hand. Attacks without a finger, and chords (a second
    /// note at the same time as the first), are skipped: they neither start nor end a position.
    public static func shiftIds(_ attacks: [ExpectedAttack]) -> Set<String> {
        var out = Set<String>()
        for hand in [Hand.right, Hand.left] {
            var last: (anchor: Int, finger: Int, midi: Int)?
            var lastTime: Int64?
            for a in attacks.filter({ $0.hand == hand }).sorted(by: { ($0.timeUs, $0.midi) < ($1.timeUs, $1.midi) }) {
                if lastTime == a.timeUs { continue }    // a chord note
                lastTime = a.timeUs
                guard let finger = a.finger else { continue }
                let here = anchor(midi: a.midi, finger: finger)
                if let prev = last, prev.anchor != here {
                    // A thumb passing under or over the hand for a neighbouring key is part of the same position.
                    let thumbPass = (finger == 1 || prev.finger == 1) && abs(a.midi - prev.midi) <= 3
                    if !thumbPass { out.insert(a.id) }
                }
                last = (here, finger, a.midi)
            }
        }
        return out
    }
}
