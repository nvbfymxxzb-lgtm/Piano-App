import Foundation
import MusicModel

/// A note name without an octave, such as F♯.
public struct NoteName: Hashable, Codable, Sendable, CustomStringConvertible {
    public var step: Step
    public var alter: Int
    public init(_ step: Step, _ alter: Int = 0) { self.step = step; self.alter = alter }

    public init?(_ text: String) {
        guard let p = SpelledPitch(text + "4") else { return nil }
        self.init(p.step, p.alter)
    }

    public var pitchClass: Int { ((step.semitones + alter) % 12 + 12) % 12 }
    public var description: String { step.letter + SpelledPitch.accidentalText(alter) }
    /// Plain-text form used in content files, such as "F#" or "Bb".
    public var ascii: String { step.letter + (alter > 0 ? String(repeating: "#", count: alter) : String(repeating: "b", count: -alter)) }

    /// The note a given number of letters and semitones above this one, spelled correctly.
    public func up(letters: Int, semitones: Int) -> NoteName {
        let target = step.advanced(by: letters).step
        var alter = (pitchClass + semitones) - target.semitones
        while alter > 6 { alter -= 12 }
        while alter < -6 { alter += 12 }
        return NoteName(target, alter)
    }
}

public enum ScaleType: String, Codable, CaseIterable, Sendable {
    case major, naturalMinor, harmonicMinor, melodicMinor

    public var steps: [Int] {
        switch self {
        case .major: return [0, 2, 4, 5, 7, 9, 11]
        case .naturalMinor: return [0, 2, 3, 5, 7, 8, 10]
        case .harmonicMinor: return [0, 2, 3, 5, 7, 8, 11]
        case .melodicMinor: return [0, 2, 3, 5, 7, 9, 11]
        }
    }
    public var title: String {
        switch self {
        case .major: return "major"
        case .naturalMinor: return "natural minor"
        case .harmonicMinor: return "harmonic minor"
        case .melodicMinor: return "melodic minor"
        }
    }
}

public enum ChordQuality: String, Codable, CaseIterable, Sendable {
    case major, minor, diminished, augmented, dominant7, major7, minor7, halfDiminished7, diminished7

    /// Semitones above the root for the third, fifth and (if any) seventh.
    public var intervals: [Int] {
        switch self {
        case .major: return [4, 7]
        case .minor: return [3, 7]
        case .diminished: return [3, 6]
        case .augmented: return [4, 8]
        case .dominant7: return [4, 7, 10]
        case .major7: return [4, 7, 11]
        case .minor7: return [3, 7, 10]
        case .halfDiminished7: return [3, 6, 10]
        case .diminished7: return [3, 6, 9]
        }
    }
    public var symbolSuffix: String {
        switch self {
        case .major: return ""
        case .minor: return "m"
        case .diminished: return "dim"
        case .augmented: return "aug"
        case .dominant7: return "7"
        case .major7: return "maj7"
        case .minor7: return "m7"
        case .halfDiminished7: return "m7♭5"
        case .diminished7: return "dim7"
        }
    }
    public var title: String {
        switch self {
        case .major: return "major"
        case .minor: return "minor"
        case .diminished: return "diminished"
        case .augmented: return "augmented"
        case .dominant7: return "dominant seventh"
        case .major7: return "major seventh"
        case .minor7: return "minor seventh"
        case .halfDiminished7: return "half-diminished seventh"
        case .diminished7: return "diminished seventh"
        }
    }
    public var isSeventh: Bool { intervals.count == 3 }
}

public struct ChordSpec: Hashable, Codable, Sendable {
    public var root: String            // "C", "F#", "Bb"
    public var quality: ChordQuality
    public var inversion: Int          // 0 root position, 1 first inversion…

    public init(root: String, quality: ChordQuality = .major, inversion: Int = 0) {
        self.root = root; self.quality = quality; self.inversion = inversion
    }

    public var rootName: NoteName { NoteName(root) ?? NoteName(.c) }

    /// Chord tones from the root up, correctly spelled.
    public var tones: [NoteName] {
        // The root's name read once (it is parsed from text).
        let root = rootName
        var result = [root]
        for (i, semis) in quality.intervals.enumerated() { result.append(root.up(letters: 2 * (i + 1), semitones: semis)) }
        return result
    }
    public var pitchClasses: Set<Int> { Set(tones.map { $0.pitchClass }) }
    public var bass: NoteName { tones[min(inversion, tones.count - 1)] }
    public var symbol: String {
        let base = rootName.description + quality.symbolSuffix
        return inversion == 0 ? base : "\(base)/\(bass)"
    }
    public var inversionName: String {
        ["root position", "first inversion", "second inversion", "third inversion"][min(inversion, 3)]
    }
    public var title: String { "\(rootName) \(quality.title)" }

    /// The chord in close position with its bass note at or above `lowest`.
    public func pitches(above lowest: Int = 48) -> [SpelledPitch] {
        let order = Array(tones[min(inversion, tones.count - 1)...] + tones[..<min(inversion, tones.count - 1)])
        var result: [SpelledPitch] = []
        var floor = lowest
        for name in order {
            var octave = floor / 12 - 2
            var p = SpelledPitch(step: name.step, alter: name.alter, octave: octave)
            while p.midi < floor { octave += 1; p = SpelledPitch(step: name.step, alter: name.alter, octave: octave) }
            result.append(p)
            floor = p.midi + 1
        }
        return result
    }
}

public enum Theory {
    public static let sharpOrder: [NoteName] = [NoteName(.f, 1), NoteName(.c, 1), NoteName(.g, 1), NoteName(.d, 1), NoteName(.a, 1), NoteName(.e, 1), NoteName(.b, 1)]
    public static let flatOrder: [NoteName] = [NoteName(.b, -1), NoteName(.e, -1), NoteName(.a, -1), NoteName(.d, -1), NoteName(.g, -1), NoteName(.c, -1), NoteName(.f, -1)]

    /// The seven notes of a scale plus the octave, correctly spelled.
    public static func scale(_ tonic: NoteName, _ type: ScaleType) -> [NoteName] {
        (0...7).map { i in tonic.up(letters: i, semitones: i == 7 ? 12 : type.steps[i]) }
    }

    /// The scale as pitches rising from the tonic nearest above `lowest`.
    public static func scalePitches(_ tonic: NoteName, _ type: ScaleType, from lowest: Int = 60, octaves: Int = 1) -> [SpelledPitch] {
        var start = SpelledPitch(step: tonic.step, alter: tonic.alter, octave: lowest / 12 - 2)
        while start.midi < lowest { start.octave += 1 }
        var result: [SpelledPitch] = []
        for o in 0..<octaves {
            for i in 0..<7 {
                let name = tonic.up(letters: i, semitones: type.steps[i])
                let (_, wraps) = tonic.step.advanced(by: i)
                result.append(SpelledPitch(step: name.step, alter: name.alter, octave: start.octave + o + wraps))
            }
        }
        result.append(SpelledPitch(step: tonic.step, alter: tonic.alter, octave: start.octave + octaves))
        return result
    }

    /// Number of sharps (positive) or flats (negative) for a major key.
    public static func fifths(majorTonic tonic: NoteName) -> Int {
        let letterFifths: [Step: Int] = [.c: 0, .g: 1, .d: 2, .a: 3, .e: 4, .b: 5, .f: -1]
        return (letterFifths[tonic.step] ?? 0) + 7 * tonic.alter
    }
    public static func fifths(minorTonic tonic: NoteName) -> Int { fifths(majorTonic: tonic.up(letters: 2, semitones: 3)) }

    public static func majorTonic(fifths: Int) -> NoteName {
        var n = NoteName(.c)
        if fifths > 0 { for _ in 0..<fifths { n = n.up(letters: 4, semitones: 7) } }
        if fifths < 0 { for _ in 0..<(-fifths) { n = n.up(letters: 3, semitones: 5) } }
        return n
    }
    public static func minorTonic(fifths: Int) -> NoteName { majorTonic(fifths: fifths).up(letters: 5, semitones: 9) }

    public static func signature(fifths: Int) -> [NoteName] {
        fifths >= 0 ? Array(sharpOrder.prefix(fifths)) : Array(flatOrder.prefix(-fifths))
    }

    public static func keyName(fifths: Int, minor: Bool) -> String {
        minor ? "\(minorTonic(fifths: fifths)) minor" : "\(majorTonic(fifths: fifths)) major"
    }

    /// The chord built on a scale degree (1–7). Minor keys use the harmonic minor, so V is major.
    public static func diatonicTriad(degree: Int, tonic: NoteName, minor: Bool) -> ChordSpec {
        let notes = scale(tonic, minor ? .harmonicMinor : .major)
        let i = (degree - 1) % 7
        let root = notes[i], third = notes[(i + 2) % 7], fifth = notes[(i + 4) % 7]
        let t = ((third.pitchClass - root.pitchClass) + 12) % 12, f = ((fifth.pitchClass - root.pitchClass) + 12) % 12
        let quality: ChordQuality = t == 4 ? (f == 8 ? .augmented : .major) : (f == 6 ? .diminished : .minor)
        return ChordSpec(root: root.ascii, quality: quality)
    }

    public static func roman(degree: Int, quality: ChordQuality) -> String {
        let numerals = ["I", "II", "III", "IV", "V", "VI", "VII"]
        let base = numerals[(degree - 1) % 7]
        switch quality {
        case .major: return base
        case .minor: return base.lowercased()
        case .diminished: return base.lowercased() + "°"
        case .augmented: return base + "+"
        case .dominant7: return base + "7"
        case .major7: return base + "maj7"
        case .minor7: return base.lowercased() + "7"
        case .halfDiminished7: return base.lowercased() + "ø7"
        case .diminished7: return base.lowercased() + "°7"
        }
    }

    /// Name of the interval from a lower note up to a higher one, such as "major third".
    public static func intervalName(from low: SpelledPitch, to high: SpelledPitch) -> String {
        let letters = (high.octave * 7 + high.step.rawValue) - (low.octave * 7 + low.step.rawValue)
        let semitones = high.midi - low.midi
        let simple = letters % 7
        let reference = [0, 2, 4, 5, 7, 9, 11][simple] + 12 * (letters / 7)
        let diff = semitones - reference
        let perfect = [0, 3, 4].contains(simple)
        let quality: String
        if perfect {
            quality = diff == 0 ? "perfect" : (diff == 1 ? "augmented" : (diff == -1 ? "diminished" : "altered"))
        } else {
            quality = diff == 0 ? "major" : (diff == -1 ? "minor" : (diff == 1 ? "augmented" : (diff == -2 ? "diminished" : "altered")))
        }
        let names = ["unison", "second", "third", "fourth", "fifth", "sixth", "seventh", "octave", "ninth", "tenth"]
        let number = letters < names.count ? names[letters] : "\(letters + 1)th"
        return "\(quality) \(number)"
    }

    public static let intervalNamesBySemitones = ["unison", "minor second", "major second", "minor third", "major third", "perfect fourth",
                                                  "tritone", "perfect fifth", "minor sixth", "major sixth", "minor seventh", "major seventh", "octave"]

    /// Standard one-octave fingering for a scale, rising. Returns nil where the app has no reference fingering.
    /// These are the fingerings commonly printed in scale manuals; check them against your own reference. The same table
    /// as tools/test_scale_runs.py (the owner's fingering guide, Part 3), but one octave alone: a left hand that starts
    /// on finger 3 ends on 2.
    public static func scaleFingering(tonic: NoteName, type: ScaleType, hand: Hand) -> [Int]? {
        let table: [String: (rh: [Int], lh: [Int])] = [
            "C": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "G": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "D": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "A": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "E": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "B": ([1, 2, 3, 1, 2, 3, 4, 5], [4, 3, 2, 1, 4, 3, 2, 1]),
            "F": ([1, 2, 3, 4, 1, 2, 3, 4], [5, 4, 3, 2, 1, 3, 2, 1]),
            "Bb": ([2, 1, 2, 3, 1, 2, 3, 4], [3, 2, 1, 4, 3, 2, 1, 2]),
            "Eb": ([3, 1, 2, 3, 4, 1, 2, 3], [3, 2, 1, 4, 3, 2, 1, 2]),
            "Ab": ([3, 4, 1, 2, 3, 1, 2, 3], [3, 2, 1, 4, 3, 2, 1, 2]),
            "Db": ([2, 3, 1, 2, 3, 4, 1, 2], [3, 2, 1, 4, 3, 2, 1, 2]),
        ]
        let minorTable: [String: (rh: [Int], lh: [Int])] = [
            "A": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "E": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "D": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "G": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "C": ([1, 2, 3, 1, 2, 3, 4, 5], [5, 4, 3, 2, 1, 3, 2, 1]),
            "B": ([1, 2, 3, 1, 2, 3, 4, 5], [4, 3, 2, 1, 4, 3, 2, 1]),
        ]
        let entry = type == .major ? table[tonic.ascii] : minorTable[tonic.ascii]
        guard let entry else { return nil }
        return hand == .right ? entry.rh : entry.lh
    }
}

/// A small, repeatable random number generator, so a generated exercise can be recreated from its seed.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func pick<T>(_ items: [T]) -> T { items[Int(next() % UInt64(items.count))] }
    public mutating func shuffled<T>(_ items: [T]) -> [T] {
        var a = items
        guard a.count > 1 else { return a }
        for i in stride(from: a.count - 1, to: 0, by: -1) { a.swapAt(i, Int(next() % UInt64(i + 1))) }
        return a
    }
}

/// Chord names worked out from a score's notes, for showing above the music.
public enum ChordFinder {
    /// The chord whose tones are exactly these pitch classes, or nil. The lowest note sets the inversion.
    /// `spellings` gives the written name for each pitch class, so the chord is spelled as in the score.
    public static func identify(pitchClasses: Set<Int>, bassPitchClass: Int, spellings: [Int: NoteName]) -> ChordSpec? {
        guard (3...4).contains(pitchClasses.count) else { return nil }
        var matches: [ChordSpec] = []
        for rootPC in pitchClasses.sorted() {
            guard let rootName = spellings[rootPC] else { continue }
            for quality in ChordQuality.allCases where quality.intervals.count + 1 == pitchClasses.count {
                let tones = Set([rootPC] + quality.intervals.map { (rootPC + $0) % 12 })
                guard tones == pitchClasses else { continue }
                var spec = ChordSpec(root: rootName.ascii, quality: quality)
                // The chord's own spelling must agree with the score's, or it is a different chord on paper.
                guard spec.tones.allSatisfy({ spellings[$0.pitchClass] == $0 }) else { continue }
                guard let inversion = spec.tones.firstIndex(where: { $0.pitchClass == bassPitchClass }) else { continue }
                spec.inversion = inversion
                matches.append(spec)
            }
        }
        // Augmented and diminished-seventh chords are symmetrical: with several possible roots, say nothing.
        return matches.count == 1 ? matches[0] : nil
    }

    /// One label per measure, or two for a clear mid-measure chord change in a full two- or four-beat measure.
    /// A left-hand chord can gain a seventh when both hands spell it and the added note supports the harmony.
    public static func labels(for score: Score) -> [ScorePosition: ChordSpec] {
        var result: [ScorePosition: ChordSpec] = [:]
        for m in score.measures {
            let notes = score.notes(inMeasure: m.index).filter { !$0.isGrace }
            guard !notes.isEmpty else { continue }
            typealias Label = (position: ScorePosition, chord: ChordSpec)
            func label(_ sounding: [ScoreNote], from: Rational) -> Label? {
                let left = sounding.filter { $0.hand == .left }
                func identifyGroup(_ group: [ScoreNote]) -> Label? {
                    guard let bass = group.min(by: { $0.midi < $1.midi }) else { return nil }
                    var spellings: [Int: NoteName] = [:]
                    var firstOnset: Rational?
                    for n in group {
                        spellings[n.pitch.pitchClass] = NoteName(n.pitch.step, n.pitch.alter)
                        if n.onset >= from { firstOnset = min(firstOnset ?? n.onset, n.onset) }
                    }
                    guard let chord = identify(pitchClasses: Set(spellings.keys), bassPitchClass: bass.pitch.pitchClass,
                                               spellings: spellings) else { return nil }
                    return (ScorePosition(measureIndex: m.index, onset: firstOnset ?? from), chord)
                }
                let bassChord = identifyGroup(left)
                guard left.count < sounding.count else { return bassChord }
                guard let bassChord else { return identifyGroup(sounding) }
                if bassChord.chord.tones.count == 3,
                   let fullChord = identifyGroup(sounding), fullChord.chord.tones.count == 4,
                   fullChord.chord.rootName == bassChord.chord.rootName {
                    let bassTones = bassChord.chord.pitchClasses
                    let hasVoicedSeventh = sounding.contains { note in
                        guard note.hand == .right, !bassTones.contains(note.pitch.pitchClass) else { return false }
                        let end = note.onset + note.duration
                        if note.duration >= m.time.beatLength,
                           left.contains(where: { $0.onset < end && $0.onset + $0.duration > note.onset }) {
                            return true
                        }
                        // A short seventh can still be part of a struck chord. A passing note over
                        // a single walking-bass tone is not enough to relabel the accompaniment.
                        let underNote = left.filter { $0.onset <= note.onset && $0.onset + $0.duration > note.onset }
                        return Set(underNote.map { $0.pitch.pitchClass }).count >= 2
                    }
                    if hasVoicedSeventh { return fullChord }
                }
                return bassChord
            }
            func spanLabel(_ from: Rational, _ to: Rational) -> Label? {
                // A note counts if it sounds during the span, including one held from earlier in the measure.
                label(notes.filter { $0.onset < to && $0.onset + $0.duration > from }, from: from)
            }
            let whole = spanLabel(.zero, m.length)
            if !m.isPickup && (m.time.beats == 4 || m.time.beats == 2) && m.length == m.time.length {
                let half = m.length * Rational(1, 2)
                let second = spanLabel(half, m.length)
                var first = spanLabel(.zero, half)
                if first == nil, second != nil {
                    // Passing notes can obscure a complete opening chord. Require the chord at
                    // the opening itself before adding a label to the first half (The Easy Winners).
                    first = label(notes.filter { $0.onset == .zero }, from: .zero)
                }
                if let first, let second, first.chord.rootName != second.chord.rootName {
                    result[first.position] = first.chord
                    result[second.position] = second.chord
                    continue
                }
                if whole == nil {
                    if let first { result[first.position] = first.chord }
                    if let second { result[second.position] = second.chord }
                }
            }
            if let whole { result[whole.position] = whole.chord }
        }
        return result
    }
}

extension ChordSpec {
    /// The chord as a label to print above the music.
    public var harmonyLabel: HarmonyLabel {
        let kind: String
        switch quality {
        case .major: kind = "major"
        case .minor: kind = "minor"
        case .diminished: kind = "diminished"
        case .augmented: kind = "augmented"
        case .dominant7: kind = "dominant"
        case .major7: kind = "major-seventh"
        case .minor7: kind = "minor-seventh"
        case .halfDiminished7: kind = "half-diminished"
        case .diminished7: kind = "diminished-seventh"
        }
        let bass = inversion == 0 ? nil : self.bass
        return HarmonyLabel(rootStep: rootName.step, rootAlter: rootName.alter, kind: kind, text: quality.symbolSuffix,
                            bassStep: bass?.step, bassAlter: bass?.alter ?? 0)
    }
}

extension ChordFinder {
    /// Chord labels for a score, ready for `MusicXMLWriter.write(_:harmonies:)`.
    public static func harmonyLabels(for score: Score) -> [ScorePosition: HarmonyLabel] {
        labels(for: score).mapValues { $0.harmonyLabel }
    }
}
