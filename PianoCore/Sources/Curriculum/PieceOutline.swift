import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// "How this piece is built", for the song page: the key and what its signature means, the parts in the order they come
/// (A A B A), which parts repeat one you already know, the chords of each part and how often each hand moves.
/// Worked out from the notes by the app (automated, not a teacher's analysis).
public struct PieceOutline: Sendable, Hashable {
    public enum Kind: Hashable, Sendable {
        /// Music not heard earlier in the piece.
        case new
        /// The same notes in both hands as an earlier part.
        case same(as: Int)
        /// The same right-hand tune as an earlier part, with a different left hand.
        case sameTune(as: Int)
        /// Mostly the same notes as an earlier part, `changed` of them different (often a new ending).
        case nearly(as: Int, changed: Int)
    }

    public struct Part: Hashable, Sendable {
        public var measures: ClosedRange<Int>
        /// A for the first new music, B for the next, A′ for a part close to A.
        public var letter: String
        public var kind: Kind
        /// Chord symbols in playing order, each change once (empty when the piece shows no chord names).
        public var chords: [String]
        /// For new music: an earlier part whose left hand this one plays again note for note (a repeating bass or riff).
        public var sameLeftHandAs: Int?
    }

    public var keyName: String
    /// "One sharp: every F is played as F♯ unless the music marks it otherwise." Nil for no sharps or flats.
    public var keySignature: String?
    public var parts: [Part]
    /// Parts of new music (`Kind.new`); the rest repeat or nearly repeat earlier music.
    public var newParts: Int { parts.filter { $0.kind == .new }.count }
    /// Measures where each hand moves to a new place on the keyboard (from the suggested fingers), in order.
    public var handMoves: [Hand: [Int]]

    /// The letters in order: "A A B A".
    public var form: String { parts.map(\.letter).joined(separator: " ") }

    /// One plain sentence about how much there is to learn.
    public var summary: String {
        let bars = parts.reduce(0) { $0 + $1.measures.count }
        let count = parts.count
        let head = "\(bars) bars in \(count) part\(count == 1 ? "" : "s")"
        guard count > 1 else { return head + "." }
        let repeats = count - newParts
        if repeats == 0 { return "\(head). No part repeats an earlier one, so each one is new music." }
        return "\(head). Only \(newParts) of them \(newParts == 1 ? "is" : "are") new music: the other \(repeats) repeat\(repeats == 1 ? "s" : "") or nearly repeat\(repeats == 1 ? "s" : "") a part you will already know."
    }

    public static func make(_ song: SongEntry) -> PieceOutline {
        let score = song.score
        let first = score.measures.first
        let fifths = first?.keyFifths ?? 0, minor = first?.minor ?? false

        // What each part plays, measured from its own first bar, so two parts can be compared.
        struct Sound: Hashable { let bar: Int; let onset: Rational; let midi: Int; let duration: Rational; let hand: Hand }
        var byMeasure: [Int: [ScoreNote]] = [:]
        for n in score.notes where !n.isGrace { byMeasure[n.measureIndex, default: []].append(n) }
        func sounds(_ r: ClosedRange<Int>, hand: Hand? = nil) -> [Sound: Int] {
            var out: [Sound: Int] = [:]
            for m in r {
                for n in byMeasure[m] ?? [] where hand == nil || n.hand == hand {
                    out[Sound(bar: m - r.lowerBound, onset: n.onset, midi: n.midi, duration: n.duration, hand: n.hand), default: 0] += 1
                }
            }
            return out
        }
        func lengths(_ r: ClosedRange<Int>) -> [Rational] { r.map { score.measures[$0].length } }

        var parts: [Part] = []
        var all: [[Sound: Int]] = [], tunes: [[Sound: Int]] = [], basses: [[Sound: Int]] = []
        var nextLetter = 0
        var letterOf: [Int: String] = [:]   // index of a new part → its letter
        for r in song.phrases {
            let both = sounds(r), tune = sounds(r, hand: .right), bass = sounds(r, hand: .left)
            var kind = Kind.new
            for (i, earlier) in parts.enumerated() where earlier.measures.count == r.count && lengths(earlier.measures) == lengths(r) {
                if all[i] == both, !both.isEmpty { kind = .same(as: i); break }
            }
            if kind == .new {
                for (i, earlier) in parts.enumerated() where earlier.measures.count == r.count && lengths(earlier.measures) == lengths(r) {
                    if tunes[i] == tune, !tune.isEmpty, !both.isEmpty { kind = .sameTune(as: i); break }
                }
            }
            if kind == .new {
                // Close enough to count as the same music with a change: three quarters of the notes in common.
                var best: (index: Int, changed: Int, share: Double)?
                for (i, earlier) in parts.enumerated() where earlier.measures.count == r.count {
                    let a = all[i], total = max(a.values.reduce(0, +), both.values.reduce(0, +))
                    guard total >= 8 else { continue }
                    let common = both.reduce(0) { $0 + min($1.value, a[$1.key] ?? 0) }
                    let share = Double(common) / Double(total)
                    if share >= 0.75, share > (best?.share ?? 0) { best = (i, total - common, share) }
                }
                if let best { kind = .nearly(as: best.index, changed: best.changed) }
            }
            let letter: String
            switch kind {
            case .new:
                letter = PieceOutline.letter(nextLetter); letterOf[parts.count] = letter; nextLetter += 1
            case .same(let i):
                letter = parts[i].letter
            case .sameTune(let i), .nearly(let i, _):
                letter = parts[i].letter.hasSuffix("′") ? parts[i].letter : parts[i].letter + "′"
            }
            let chords = song.chordNames.filter { r.contains($0.position.measureIndex) }.map(\.chord.symbol)
                .reduce(into: [String]()) { list, s in if list.last != s { list.append(s) } }
            var sameLeft: Int?
            if kind == .new, !bass.isEmpty {
                sameLeft = parts.indices.first { basses[$0] == bass && lengths(parts[$0].measures) == lengths(r) }
            }
            parts.append(Part(measures: r, letter: letter, kind: kind, chords: chords, sameLeftHandAs: sameLeft))
            all.append(both); tunes.append(tune); basses.append(bass)
        }

        let attacks = score.timeline(passage: score.wholePassage, tempoPercent: 100).attacks(for: .both)
        let shifts = HandGuide.shiftIds(attacks)
        var moves: [Hand: [Int]] = [.right: [], .left: []]
        for a in attacks where shifts.contains(a.id) { moves[a.hand, default: []].append(a.measureIndex) }

        return PieceOutline(keyName: Theory.keyName(fifths: fifths, minor: minor),
                            keySignature: keySignatureLine(fifths), parts: parts, handMoves: moves)
    }

    /// A, B, … Z, then A2, B2 for very long pieces.
    static func letter(_ i: Int) -> String {
        let base = String(UnicodeScalar(UInt8(65 + i % 26)))
        return i < 26 ? base : base + "\(i / 26 + 1)"
    }

    /// What the key signature asks of the player, in words.
    static func keySignatureLine(_ fifths: Int) -> String? {
        guard fifths != 0 else { return nil }
        let count = min(abs(fifths), 7)
        let notes = Array((fifths > 0 ? Theory.sharpOrder : Theory.flatOrder).prefix(count)).map { $0.description }
        let words = ["one", "two", "three", "four", "five", "six", "seven"]
        let kind = fifths > 0 ? "sharp" : "flat"
        let plainNames = Array((fifths > 0 ? Theory.sharpOrder : Theory.flatOrder).prefix(count)).map { $0.step.letter }
        return "\(words[count - 1].capitalized) \(kind)\(count == 1 ? "" : "s") in the key signature: every \(joined(plainNames)) is played as \(joined(notes)), unless the music marks it otherwise."
    }

    /// "F", "F and C", "F, C and G".
    static func joined(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
    }
}
