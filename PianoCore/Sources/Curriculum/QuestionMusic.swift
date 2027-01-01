import Foundation
import MusicModel
import PracticeEngine

/// The bars a question asks about ("Which would you do here?"): bars of a song, or a line written into the lesson. Drawn
/// without finger numbers first, since they would give the answer away, and with them once the question is answered. The
/// numbers are the song's own, as the practice screen shows them; none is typed into the lesson.
public struct QuestionMusic: Sendable {
    public let song: SongEntry
    public let first: Int
    public let last: Int
    public let hand: Hand
    /// A line of the lesson itself, not of a song.
    public let isOriginal: Bool

    /// Nil for a question without music.
    public init?(_ block: LessonBlock, song named: (String) -> SongEntry?) {
        guard block.type == .exercise, block.notation != nil || block.songId != nil,
              let song = block.inlineSong ?? block.songId.flatMap(named),
              let m = block.measures, m.count == 2, m[0] <= m[1], song.score.measures.indices.contains(m[0]), song.score.measures.indices.contains(m[1]),
              let hand = block.hand, hand != .both else { return nil }
        self.song = song; first = m[0]; last = m[1]
        self.hand = hand == .left ? .left : .right
        isOriginal = block.notation != nil
    }

    /// These bars of this hand alone, with the finger numbers the song shows at this hand size.
    public func excerpt(handSize: HandSize) -> Score {
        let all = song.numberedScore(handSize: handSize)
        var s = all
        s.measures = (first...last).enumerated().map { i, from in
            var m = all.measures[from]; m.index = i; m.repeatStart = false; m.repeatEnd = false; m.endings = []; return m
        }
        s.notes = all.notes.filter { (first...last).contains($0.measureIndex) && $0.hand == hand }
            .map { var n = $0; n.measureIndex -= first; return n }
        return s
    }

    /// One staff: the numbers only when `numbered`.
    public func xml(numbered: Bool, handSize: HandSize) -> String {
        MusicXMLWriter.write(excerpt(handSize: handSize), showFingering: numbered, singleStaff: true, showTempo: false, clef: hand == .left ? "bass" : "treble")
    }

    /// Under the picture once the numbers are there.
    public var caption: String {
        isOriginal ? "The small numbers are fingers that work here. They are a draft." : "The small numbers are the fingers this song shows. They are a draft."
    }

    /// What VoiceOver reads in place of the picture: every note and rest in order, with the fingers only when `numbered`.
    public func spoken(numbered: Bool, handSize: HandSize) -> String {
        let s = excerpt(handSize: handSize)
        var out = [hand == .left ? "Left hand." : "Right hand."]
        for m in s.measures {
            let notes = s.notes.filter { $0.measureIndex == m.index && !$0.isGrace }
            var parts: [String] = [], at = Rational.zero
            for onset in Set(notes.map(\.onset)).sorted() {
                if onset > at { parts.append("rest") }
                let struck = notes.filter { $0.onset == onset }.sorted { $0.midi < $1.midi }
                let names = struck.map { n in "\(n.pitch)" + (numbered ? n.finger.map { " finger \($0)" } ?? "" : "") }
                let long = struck.map(\.duration).max() ?? .zero
                parts.append(names.joined(separator: " and ") + (QuestionMusic.lengths[long].map { ", \($0)" } ?? ""))
                at = max(at, onset + long)
            }
            if at < m.length { parts.append("rest") }
            out.append("Bar \(m.number): \(parts.joined(separator: "; ")).")
        }
        return out.joined(separator: " ")
    }

    private static let lengths: [Rational: String] = [
        Rational(1, 1): "whole note", Rational(3, 4): "dotted half note", Rational(1, 2): "half note", Rational(3, 8): "dotted quarter note",
        Rational(1, 4): "quarter note", Rational(3, 16): "dotted eighth note", Rational(1, 8): "eighth note", Rational(1, 16): "sixteenth note",
    ]
}
