import Foundation
import MusicModel
import TheoryKit
import PracticeEngine

/// Today's sight-reading card: eight bars the learner has never seen, made by the app for their reading level, to play
/// once through, slowly and in time, without practising it first. Original by construction (random choices within
/// simple rules), and the same piece all day: the day, the level and a "another one" count seed it.
///
/// The shape is the one sight-reading books use: bars 1–4 end on a half close, bars 5–6 repeat bars 1–2 (spotting a
/// repeat is half of reading), and bars 7–8 close on the home note. The left hand plays the chords I, IV and V.
/// Today's lesson reads four bars instead (`docs/WHOLE-LESSON.md`): out from the home note and back to it. Four bars are
/// what the Royal Conservatory's reading tests ask at Levels 1 to 4 (2022 syllabus, pp. 20, 26, 32 and 39).
public enum SightReading {
    public struct Piece: Sendable {
        public var entry: SongEntry
        public var level: Int
        /// Where it stands among the small steps, 1 to `SightReading.steps`.
        public var step: Int
        public var keyName: String
        public var time: String
        /// The same for the same notes in the same rhythm, on every device: how bars that were read before are known again.
        var mark: Int {
            var h: UInt64 = 0xcbf29ce484222325
            for n in entry.score.notes { for v in [n.midi, n.measureIndex, Int(n.onset.n), Int(n.onset.d)] { h = (h ^ UInt64(v)) &* 0x100000001b3 } }
            return Int(h >> 32)
        }
    }

    /// Sight-reading sits a little below what the learner plays: one level under their own (`SongShelves.level`), from 1 to 4.
    public static func level(progress: AppProgress, songs: [SongEntry]) -> Int {
        min(max(SongShelves.level(songs: songs, progress: progress) - 1, 1), 4)
    }

    // MARK: Small steps

    /// The steps from the easiest bars to the hardest: the four levels, with two more between levels 2 and 3, where new
    /// keys, dotted notes and chords of three notes came all at once. 1: level 1. 2: level 2. 3: its bars, also in D major,
    /// A minor and E minor. 4: with dotted quarters and runs of eighths. 5: level 3, with chords. 6: level 4.
    public static let steps = 6
    /// The reading level a step belongs to; the two between belong to level 2.
    static func level(ofStep step: Int) -> Int { [1, 2, 2, 2, 3, 4][min(max(step, 1), steps) - 1] }
    /// The hardest step for the learner's own level: the whole of the reading level below it.
    public static func hardestStep(progress: AppProgress, songs: [SongEntry]) -> Int { [1, 2, 5, 6][level(progress: progress, songs: songs) - 1] }
    /// The step to read at today.
    public static func step(progress: AppProgress, songs: [SongEntry], day: String) -> Int {
        progress.reading.step(on: day, most: hardestStep(progress: progress, songs: songs))
    }

    /// What a piece is made of: the keys, the rhythms, and the left hand with the leaps, each of a level.
    private struct Mix { var keys: Int, rhythm: Int, level: Int, tempo: Int, name: String }
    private static func mix(_ step: Int) -> Mix {
        switch step {
        case 3: return Mix(keys: 3, rhythm: 2, level: 2, tempo: 66, name: "2k")
        case 4: return Mix(keys: 3, rhythm: 3, level: 2, tempo: 66, name: "2d")
        default:
            let l = level(ofStep: step)
            return Mix(keys: l, rhythm: l, level: l, tempo: [60, 66, 72, 80][l - 1], name: "\(l)")
        }
    }

    /// The keys used at each level as (sharps or flats, minor).
    static func keys(level: Int) -> [(fifths: Int, minor: Bool)] {
        var k: [(Int, Bool)] = [(0, false), (1, false)]
        if level >= 2 { k.append((-1, false)) }
        if level >= 3 { k += [(2, false), (0, true), (1, true)] }
        if level >= 4 { k += [(-2, false), (3, false), (-1, true)] }
        return k
    }

    /// Note lengths in quarters for each token.
    static let quarters: [String: Double] = ["w": 4, "h.": 3, "h": 2, "q.": 1.5, "q": 1, "e": 0.5]

    /// Rhythms for an ordinary bar, by level and beats.
    static func rhythms(level: Int, beats: Int) -> [[String]] {
        if beats == 3 {
            var r: [[String]] = [["q", "q", "q"], ["h", "q"], ["q", "h"]]
            if level >= 3 { r += [["q.", "e", "q"], ["e", "e", "q", "q"]] }
            if level >= 4 { r += [["q", "e", "e", "q"]] }
            return r
        }
        var r: [[String]] = [["q", "q", "q", "q"], ["h", "q", "q"], ["q", "q", "h"], ["h", "h"]]
        if level >= 2 { r += [["q", "q", "e", "e", "q"], ["h.", "q"]] }
        if level >= 3 { r += [["q.", "e", "q", "q"], ["e", "e", "e", "e", "h"]] }
        if level >= 4 { r += [["q.", "e", "e", "e", "q"], ["e", "e", "q", "e", "e", "q"]] }
        return r
    }

    /// A small seeded generator (SplitMix64), the same on every device.
    struct Random {
        var state: UInt64
        init(seed: String) {
            var h: UInt64 = 0xcbf29ce484222325
            for b in seed.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
            state = h
        }
        mutating func next() -> UInt64 {
            state &+= 0x9e3779b97f4a7c15
            var z = state
            z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
            z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
            return z ^ (z >> 31)
        }
        mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(n, 1))) }
        mutating func chance(_ p: Double) -> Bool { Double(next() % 10_000) / 10_000 < p }
        mutating func pick<T>(_ list: [T]) -> T { list[int(list.count)] }
    }

    /// The piece for `day` (a `PracticeLog.dayKey`) at `level` (1–4). `variant` > 0 gives another piece the same day.
    /// `short`: the four bars of today's lesson, never the opening of the day's eight.
    public static func piece(day: String, level: Int, variant: Int = 0, short: Bool = false) -> Piece? {
        piece(day: day, step: [1, 2, 5, 6][min(max(level, 1), 4) - 1], variant: variant, short: short)
    }
    /// The same at one of the small steps.
    public static func piece(day: String, step requested: Int, variant: Int = 0, short: Bool = false) -> Piece? {
        let step = min(max(requested, 1), steps), mix = mix(step), level = mix.level
        var rng = Random(seed: "sight|\(day)|\(mix.name)|\(variant)" + (short ? "|short" : ""))
        let key = rng.pick(keys(level: mix.keys))
        let beats = level >= 2 && rng.chance(0.35) ? 3 : 4
        let type: ScaleType = key.minor ? .naturalMinor : .major
        let tonic = key.minor ? Theory.minorTonic(fifths: key.fifths) : Theory.majorTonic(fifths: key.fifths)
        let rhScale = Theory.scalePitches(tonic, type, from: 60, octaves: 1)          // degrees 1–8
        let lhScale = Theory.scalePitches(tonic, type, from: 31, octaves: 2)          // home note G2–F♯3 at index 7
        // The right hand stays in the five-finger position on the home note up to level 3; level 4 reaches the sixth
        // (and, in major, the octave) without finger numbers.
        let top = level <= 3 ? 4 : (key.minor ? 5 : 7)
        let fingered = level <= 3
        let maxLeap = level <= 2 ? 2 : (level == 3 ? 3 : 4)

        // Harmony: I, then IV or V, I or IV, V (half close); I, bar 2's chord again, V, I. In four bars: I, IV or I, V, I.
        let harmony: [Int]
        if short { harmony = [0, rng.pick([3, 3, 0]), 4, 0] } else {
            let two = rng.chance(0.5) ? 3 : 4
            let three = two == 4 ? 0 : rng.pick([0, 3])
            harmony = [0, two, three, 4, 0, two, 4, 0]
        }
        let end = harmony.count - 1
        func tones(_ root: Int) -> [Int] { [root % 7, (root + 2) % 7, (root + 4) % 7] }

        // The melody as scale-degree indexes (0 = home note) with note-length tokens, bar by bar.
        var bars: [[(degree: Int, length: String)]] = []
        var previous = rng.pick([0, 2, 4].filter { $0 <= top })
        for bar in 0...end {
            if bar == 4 || bar == 5 { bars.append(bars[bar - 4]); previous = bars[bar].last!.degree; continue }
            let rhythm: [String]
            switch bar {
            case end: rhythm = [beats == 3 ? "h." : "w"]
            case 3: rhythm = beats == 3 ? ["q", "h"] : ["q", "q", "h"]
            default: rhythm = rng.pick(rhythms(level: mix.rhythm, beats: beats))
            }
            let chordTones = tones(harmony[bar]).flatMap { [$0, $0 + 7] }.filter { $0 <= top }
            var notes: [(Int, String)] = []
            var at = 0.0
            for (i, length) in rhythm.enumerated() {
                var d: Int
                let last = i == rhythm.count - 1
                if bar == end {
                    d = 0
                } else if bar == 3 && last {
                    // Half close: rest on the second or fifth degree.
                    d = [1, 4].filter { $0 <= top }.min { abs($0 - previous) < abs($1 - previous) }!
                } else if bar == end - 1 && last {
                    d = 1    // the step down to the home note
                } else if at.truncatingRemainder(dividingBy: 2) == 0 || at == 0 {
                    // Strong beats: a note of the chord, near the last note.
                    let near = chordTones.filter { abs($0 - previous) <= maxLeap }
                    let options = near.isEmpty ? [previous + (chordTones.min()! > previous ? 1 : -1)] : near
                    d = options.sorted { abs($0 - previous) < abs($1 - previous) }.prefix(2).randomElement(using: &rng)
                } else {
                    // Between them, mostly steps.
                    let step = rng.chance(level == 1 ? 0.8 : 0.65) ? 1 : rng.pick(Array(2...maxLeap))
                    d = previous + (rng.chance(0.5) ? step : -step)
                    if d < 0 || d > top { d = previous + (d < 0 ? step : -step) }
                    d = min(max(d, 0), top)
                }
                notes.append((d, length))
                previous = d
                at += quarters[length]!
            }
            bars.append(notes)
        }

        func name(_ p: SpelledPitch, raise: Bool = false) -> String {
            let alter = p.alter + (raise ? 1 : 0)
            return p.step.letter + (alter > 0 ? String(repeating: "#", count: alter) : String(repeating: "b", count: -alter)) + "\(p.octave)"
        }
        let rh = bars.map { bar in
            bar.map { n in name(rhScale[n.degree]) + ":" + n.length + (fingered ? "/\(n.degree + 1)" : "") }.joined(separator: " ")
        }.joined(separator: " | ")

        // Left hand: the root alone (level 1), root then fifth (level 2), or the chord close to the last (levels 3–4,
        // I in root position, IV with its fifth at the bottom, V with its third at the bottom). V in a minor key takes
        // the raised seventh, as the music of that key does.
        let whole = beats == 3 ? "h." : "w"
        let lh = harmony.map { root -> String in
            let lowPosition = [0: 0, 3: 3, 4: 4][root]!     // indexes in the left-hand five-finger position on the home note
            switch level {
            case 1:
                return name(lhScale[7 + lowPosition]) + ":" + whole + "/\(5 - lowPosition)"
            case 2:
                let other = [0: 4, 3: 0, 4: 1][root]!
                let second = beats == 3 ? "q" : "h"
                return name(lhScale[7 + lowPosition]) + ":h/\(5 - lowPosition) " + name(lhScale[7 + other]) + ":\(second)/\(5 - other)"
            default:
                let shape = [0: [7, 9, 11], 3: [7, 10, 12], 4: [6, 8, 11]][root]!
                let chord = "[" + shape.map { i in name(lhScale[i], raise: key.minor && root == 4 && i % 7 == 6) }.joined(separator: " ") + "]"
                if level == 3 { return chord + ":" + whole }
                return beats == 3 ? chord + ":h " + chord + ":q" : chord + ":h " + chord + ":h"
            }
        }.joined(separator: " | ")

        let source = SongSource(title: "Sight-reading", composer: "Made by the app", keyFifths: key.fifths, minor: key.minor,
                                time: beats == 3 ? "3/4" : "4/4", tempo: mix.tempo, rh: rh, lh: lh)
        guard let score = try? TinyNotation.parse(source) else { return nil }
        let entry = SongEntry(id: "sight-\(day)-\(mix.name)-\(variant)" + (short ? "-short" : ""), origin: .bundled, level: level, score: score,
                              intent: MusicalIntent(melody: .right, touch: .legato, dynamics: .even))
        return Piece(entry: entry, level: level, step: step, keyName: Theory.keyName(fifths: key.fifths, minor: key.minor),
                     time: beats == 3 ? "3/4" : "4/4")
    }
}

private extension Sequence {
    func randomElement(using rng: inout SightReading.Random) -> Element {
        let all = Array(self)
        return all[rng.int(all.count)]
    }
}
