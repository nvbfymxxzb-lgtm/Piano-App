import Foundation
import MusicModel
import PracticeEngine

public enum ExerciseKind: String, Codable, Sendable {
    case playChord          // play a named chord on the piano
    case playProgression    // play a series of chords
    case playScale          // play a scale; graded by the practice engine
    case playInterval       // play the note a given interval above a starting note
    case earInterval        // hear two notes, name the interval
    case earChord           // hear a chord, name its type
    case choice             // answer a question by tapping
    case playNote           // play the note shown on the staff (review T11)
}

/// One question in a lesson.
public struct Exercise: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var kind: ExerciseKind
    public var prompt: String
    public var chord: ChordSpec?
    public var requireInversion: Bool?
    public var chords: [ChordSpec]?
    public var labels: [String]?
    public var scaleTonic: String?
    public var scaleType: ScaleType?
    public var hand: HandSelection?
    public var octaves: Int?
    public var rootMidi: Int?
    public var semitones: Int?
    public var options: [String]?
    public var answer: Int?
    /// For interval questions: the two written notes, such as "C#4" and "E#4". Labels, prompt and answer all come from these.
    public var rootSpelled: String?
    public var targetSpelled: String?
    public var explanation: String?
    public var skillIds: [String]?
    /// Notes to draw on a staff above the question, such as ["G4"] or ["E4", "G4"].
    public var staffNotes: [String]?
    /// "treble" or "bass". Nil means treble.
    public var clef: String?

    public init(id: String, kind: ExerciseKind, prompt: String, chord: ChordSpec? = nil, requireInversion: Bool? = nil,
                chords: [ChordSpec]? = nil, labels: [String]? = nil, scaleTonic: String? = nil, scaleType: ScaleType? = nil,
                hand: HandSelection? = nil, octaves: Int? = nil, rootMidi: Int? = nil, semitones: Int? = nil,
                options: [String]? = nil, answer: Int? = nil, explanation: String? = nil, skillIds: [String]? = nil) {
        self.id = id; self.kind = kind; self.prompt = prompt; self.chord = chord; self.requireInversion = requireInversion
        self.chords = chords; self.labels = labels; self.scaleTonic = scaleTonic; self.scaleType = scaleType; self.hand = hand
        self.octaves = octaves; self.rootMidi = rootMidi; self.semitones = semitones; self.options = options
        self.answer = answer; self.explanation = explanation; self.skillIds = skillIds
    }

    /// True when the exercise is answered on the piano keys.
    public var usesPiano: Bool { [.playChord, .playProgression, .playScale, .playInterval, .playNote].contains(kind) }

    /// Staff position counted in letter steps from the bottom line (0 = bottom line, 1 = first space, -2 = one ledger line below).
    public static func staffStep(_ pitch: SpelledPitch, clef: String?) -> Int {
        let diatonic = pitch.octave * 7 + pitch.step.rawValue
        let bottom = clef == "bass" ? 2 * 7 + Step.g.rawValue : 4 * 7 + Step.e.rawValue   // G2 or E4
        return diatonic - bottom
    }
}

public enum ChordAnswer: Equatable, Sendable {
    case correct
    case incomplete(missing: [String])
    case wrongNotes(extra: [Int])
    case wrongInversion(expectedBass: String)
    case nothing
}

public enum ExerciseChecker {
    /// Checks the keys currently held against a chord. Any octave and any doubling is accepted.
    public static func chord(held: Set<Int>, spec: ChordSpec, requireInversion: Bool) -> ChordAnswer {
        guard !held.isEmpty else { return .nothing }
        let target = spec.pitchClasses
        let heldClasses = Set(held.map { $0 % 12 })
        let extra = held.filter { !target.contains($0 % 12) }.sorted()
        if !extra.isEmpty { return .wrongNotes(extra: extra) }
        let missing = spec.tones.filter { !heldClasses.contains($0.pitchClass) }
        if !missing.isEmpty { return .incomplete(missing: missing.map { $0.description }) }
        if requireInversion, let lowest = held.min(), lowest % 12 != spec.bass.pitchClass {
            return .wrongInversion(expectedBass: spec.bass.description)
        }
        return .correct
    }

    /// Checks an interval answer: the target note must be held, alone or with the starting note.
    public static func interval(held: Set<Int>, rootMidi: Int, semitones: Int) -> ChordAnswer {
        guard !held.isEmpty else { return .nothing }
        let target = rootMidi + semitones
        let extra = held.filter { $0 != target && $0 != rootMidi }.sorted()
        if !extra.isEmpty { return .wrongNotes(extra: extra) }
        return held.contains(target) ? .correct : .incomplete(missing: [MIDINote.name(target)])
    }

    public static func choice(_ exercise: Exercise, picked: Int) -> Bool { exercise.answer == picked }

    /// One exact key: the written octave matters, because the staff shows it.
    public static func note(held: Set<Int>, midi: Int) -> ChordAnswer {
        guard !held.isEmpty else { return .nothing }
        let extra = held.filter { $0 != midi }.sorted()
        if !extra.isEmpty { return .wrongNotes(extra: extra) }
        return .correct
    }
}

public enum TheoryScores {
    /// Notes for a staff question, written as one measure of equal notes, as MusicXML for a single staff.
    public static func staffXML(notes: [String], clef: String?) -> String {
        let pitches = notes.compactMap(SpelledPitch.init)
        let count = max(pitches.count, 1)
        let time = TimeSignature(beats: 4, beatType: 4)
        let length = Rational(1, Int64(count))
        let staffNotes = pitches.enumerated().map { i, p in
            ScoreNote(id: "q\(i)", measureIndex: 0, staff: 1, voice: 1, pitch: p, onset: length * Rational(Int64(i)), duration: length,
                      hand: clef == "bass" ? .left : .right)
        }
        let score = Score(title: "", measures: [Measure(index: 0, number: "1", length: Rational(1, 1), time: time)], notes: staffNotes)
        return MusicXMLWriter.write(score, showFingering: false, singleStaff: true, showTempo: false, clef: clef ?? "treble")
    }

    /// A scale written out as a short score, with standard fingering where the app has one.
    public static func scale(tonic: NoteName, type: ScaleType, hand: HandSelection = .right, octaves: Int = 1, tempo: Int = 72) -> Score {
        func line(_ h: Hand) -> String {
            let up = Theory.scalePitches(tonic, type, from: h == .right ? 60 : 48, octaves: octaves)
            // Melodic minor descends as natural minor.
            let downSource = type == .melodicMinor ? Theory.scalePitches(tonic, .naturalMinor, from: h == .right ? 60 : 48, octaves: octaves) : up
            let down = Array(downSource.reversed().dropFirst())
            var fingersUp: [Int?] = Array(repeating: nil, count: up.count)
            if let f = Theory.scaleFingering(tonic: tonic, type: type == .major ? .major : .naturalMinor, hand: h), octaves == 1 {
                fingersUp = f.map { Optional($0) }
            }
            let fingersDown = Array(fingersUp.reversed().dropFirst())
            var tokens: [String] = []
            let all = Array(zip(up, fingersUp)) + Array(zip(down, fingersDown))
            for (i, (p, f)) in all.enumerated() {
                let name = p.step.letter + (p.alter > 0 ? String(repeating: "#", count: p.alter) : String(repeating: "b", count: -p.alter)) + "\(p.octave)"
                let isLast = i == all.count - 1
                tokens.append(name + (isLast ? ":h" : ":q") + (f.map { "/\($0)" } ?? ""))
                if isLast && (all.count + 1) % 4 != 0 { tokens.append("r:h") }
                if (i + 1) % 4 == 0 && !isLast { tokens.append("|") }
            }
            return tokens.joined(separator: " ")
        }
        let measures = (octaves * 14 + 2 + 3) / 4
        let rest = Array(repeating: "r:w", count: measures).joined(separator: " | ")
        let fifths = type == .major ? Theory.fifths(majorTonic: tonic) : Theory.fifths(minorTonic: tonic)
        let source = SongSource(title: "\(tonic) \(type.title) scale", keyFifths: max(-7, min(7, fifths)), minor: type != .major, time: "4/4", tempo: tempo,
                                rh: hand == .left ? rest : line(.right), lh: hand == .right ? rest : line(.left))
        // The generator above always fills whole measures, so a failure here is a programming error.
        return (try? TinyNotation.parse(source)) ?? Score(title: source.title, measures: [], notes: [])
    }

    /// Chords written as whole notes, one per measure, for showing a progression.
    public static func chords(_ specs: [ChordSpec], keyFifths: Int = 0, minor: Bool = false, title: String = "Chords") -> Score {
        var rh: [String] = [], lh: [String] = []
        for spec in specs {
            let notes = spec.pitches(above: 60).map { $0.step.letter + ($0.alter > 0 ? String(repeating: "#", count: $0.alter) : String(repeating: "b", count: -$0.alter)) + "\($0.octave)" }
            rh.append("[\(notes.joined(separator: " "))]:w")
            let b = spec.bass
            var bass = SpelledPitch(step: b.step, alter: b.alter, octave: 2)
            if bass.midi < 41 { bass.octave = 3 }
            // The bass with the little finger, so the drawn left hand goes to it (the owner, 14 December 2026).
            lh.append(b.step.letter + (b.alter > 0 ? String(repeating: "#", count: b.alter) : String(repeating: "b", count: -b.alter)) + "\(bass.octave):w/5")
        }
        let source = SongSource(title: title, keyFifths: keyFifths, minor: minor, time: "4/4", tempo: 60, rh: rh.joined(separator: " | "), lh: lh.joined(separator: " | "))
        return (try? TinyNotation.parse(source)) ?? Score(title: title, measures: [], notes: [])
    }
}

/// Describes a set of questions to create. The same seed always creates the same questions.
public struct GeneratorSpec: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case chordPlay, chordSpell, keySignature, intervalName, intervalPlay, earInterval, earChord, romanPlay, romanName, scaleNotes
        /// Play the note shown on the staff (from `notes`).
        case staffNote
        /// Two notes on the staff: step, skip or repeat? (from `notes`)
        case stepSkip
    }
    public var kind: Kind
    public var count: Int
    /// Major-key tonics such as "C", "G", "Bb". Minor keys are written "Am".
    public var keys: [String]?
    public var qualities: [ChordQuality]?
    public var inversions: Bool?
    public var semitones: [Int]?
    public var degrees: [Int]?
    /// Spelled notes for staff questions, such as ["C4", "G4", "C5"].
    public var notes: [String]?
    /// "treble" or "bass" for staff questions.
    public var clef: String?

    public init(kind: Kind, count: Int, keys: [String]? = nil, qualities: [ChordQuality]? = nil, inversions: Bool? = nil,
                semitones: [Int]? = nil, degrees: [Int]? = nil, notes: [String]? = nil, clef: String? = nil) {
        self.kind = kind; self.count = count; self.keys = keys; self.qualities = qualities
        self.inversions = inversions; self.semitones = semitones; self.degrees = degrees
        self.notes = notes; self.clef = clef
    }
}

public enum ExerciseGenerator {
    static func parseKey(_ text: String) -> (tonic: NoteName, minor: Bool) {
        if text.hasSuffix("m"), let n = NoteName(String(text.dropLast())) { return (n, true) }
        return (NoteName(text) ?? NoteName(.c), false)
    }

    static func options(correct: String, distractors: [String], rng: inout SeededGenerator) -> (options: [String], answer: Int) {
        var unique: [String] = []
        for d in distractors where d != correct && !unique.contains(d) { unique.append(d) }
        let picked = Array(rng.shuffled(unique).prefix(3))
        let all = rng.shuffled(picked + [correct])
        return (all, all.firstIndex(of: correct) ?? 0)
    }

    public static func make(_ spec: GeneratorSpec, seed: UInt64, idPrefix: String = "gen") -> [Exercise] {
        var rng = SeededGenerator(seed: seed)
        let keys = spec.keys ?? ["C", "G", "F", "D", "Bb"]
        let qualities = spec.qualities ?? [.major, .minor]
        let roots = ["C", "D", "E", "F", "G", "A", "B", "Bb", "Eb", "F#", "Ab"]
        var result: [Exercise] = []
        var lastSignature = ""
        var attempts = 0
        while result.count < spec.count && attempts < spec.count * 20 {
            attempts += 1
            let id = "\(idPrefix).\(result.count)"
            var e: Exercise
            switch spec.kind {
            case .chordPlay:
                let chordRoots = spec.keys ?? roots
                var chord = ChordSpec(root: rng.pick(chordRoots), quality: rng.pick(qualities))
                if spec.inversions == true { chord.inversion = Int(rng.next() % UInt64(chord.tones.count)) }
                let needInversion = spec.inversions == true
                e = Exercise(id: id, kind: .playChord,
                             prompt: needInversion ? "Play \(chord.title), \(chord.inversionName) (\(chord.bass) at the bottom)." : "Play a \(chord.title) chord.",
                             chord: chord, requireInversion: needInversion,
                             explanation: "\(chord.title) is \(chord.tones.map { $0.description }.joined(separator: " – ")).")
            case .chordSpell:
                let chord = ChordSpec(root: rng.pick(spec.keys ?? roots), quality: rng.pick(qualities))
                let correct = chord.tones.map { $0.description }.joined(separator: " – ")
                var wrong: [String] = []
                for q in ChordQuality.allCases where q.isSeventh == chord.quality.isSeventh && q != chord.quality {
                    wrong.append(ChordSpec(root: chord.root, quality: q).tones.map { $0.description }.joined(separator: " – "))
                }
                let o = options(correct: correct, distractors: wrong, rng: &rng)
                e = Exercise(id: id, kind: .choice, prompt: "Which notes make a \(chord.title) chord?", options: o.options, answer: o.answer,
                             explanation: "\(chord.title) is \(correct).")
            case .keySignature:
                let k = parseKey(rng.pick(keys))
                let f = k.minor ? Theory.fifths(minorTonic: k.tonic) : Theory.fifths(majorTonic: k.tonic)
                func text(_ n: Int) -> String { n == 0 ? "no sharps or flats" : (n > 0 ? "\(n) sharp\(n == 1 ? "" : "s")" : "\(-n) flat\(n == -1 ? "" : "s")") }
                let o = options(correct: text(f), distractors: [f + 1, f - 1, -f, f + 2, f - 2].filter { abs($0) <= 6 }.map(text), rng: &rng)
                let sig = Theory.signature(fifths: f).map { $0.description }.joined(separator: ", ")
                e = Exercise(id: id, kind: .choice, prompt: "What is the key signature of \(k.tonic) \(k.minor ? "minor" : "major")?", options: o.options, answer: o.answer,
                             explanation: f == 0 ? "\(k.tonic) \(k.minor ? "minor" : "major") has no sharps or flats." : "\(k.tonic) \(k.minor ? "minor" : "major") has \(text(f)): \(sig).")
            case .intervalName, .earInterval, .intervalPlay:
                let wanted = Set(spec.semitones ?? [2, 3, 4, 5, 7, 12])
                let types = IntervalType.all.filter { wanted.contains($0.semitones) }
                guard !types.isEmpty else { continue }
                let type = rng.pick(types)
                guard let (root, target) = IntervalType.spell(type, rootChoices: IntervalType.roots, rng: &rng) else { continue }
                let rootText = root.description, targetText = target.description
                let keyNote = MIDINote.name(target.midi)
                let sameKey = keyNote == targetText ? "" : " On the keyboard that is the key also called \(keyNote)."
                if spec.kind == .intervalPlay {
                    e = Exercise(id: id, kind: .playInterval, prompt: "Play the note a \(type.name) above \(rootText).",
                                 rootMidi: root.midi, semitones: target.midi - root.midi,
                                 explanation: "A \(type.name) above \(rootText) is \(targetText): \(type.letterText) and \(type.semitones) half steps.\(sameKey)")
                } else if spec.kind == .earInterval {
                    // By ear, notes that sound the same cannot be told apart, so the answer is the sound, not the spelling.
                    let pool = types.map { IntervalType.earName(semitones: $0.semitones) } + ["major third", "perfect fifth", "major second", "octave"]
                    let correct = IntervalType.earName(semitones: type.semitones)
                    let o = options(correct: correct, distractors: pool, rng: &rng)
                    e = Exercise(id: id, kind: .earInterval, prompt: "Listen. Which interval is it?",
                                 rootMidi: root.midi, semitones: target.midi - root.midi, options: o.options, answer: o.answer,
                                 explanation: "That was a \(correct): \(type.semitones) half steps, for example \(rootText) up to \(targetText).")
                } else {
                    let distractors = IntervalType.all.filter { $0.name != type.name && abs($0.semitones - type.semitones) <= 2 }.map { $0.name }
                    let o = options(correct: type.name, distractors: distractors, rng: &rng)
                    e = Exercise(id: id, kind: .choice, prompt: "What is the interval from \(rootText) up to \(targetText)?",
                                 rootMidi: root.midi, semitones: target.midi - root.midi, options: o.options, answer: o.answer,
                                 explanation: "\(rootText) up to \(targetText) is a \(type.name): \(type.letterText), and \(type.semitones) half steps.")
                }
                e.rootSpelled = root.description.replacingOccurrences(of: "♯", with: "#").replacingOccurrences(of: "♭", with: "b")
                e.targetSpelled = target.description.replacingOccurrences(of: "♯", with: "#").replacingOccurrences(of: "♭", with: "b")
            case .earChord:
                let chord = ChordSpec(root: rng.pick(roots), quality: rng.pick(qualities))
                let o = options(correct: chord.quality.title, distractors: qualities.map { $0.title } + ["major", "minor", "diminished"], rng: &rng)
                e = Exercise(id: id, kind: .earChord, prompt: "Listen. What kind of chord is it?", chord: chord, options: o.options, answer: o.answer,
                             explanation: "That was \(chord.title): \(chord.tones.map { $0.description }.joined(separator: " – ")).")
            case .romanPlay, .romanName:
                let k = parseKey(rng.pick(keys))
                let degree = rng.pick(spec.degrees ?? [1, 4, 5, 6])
                let chord = Theory.diatonicTriad(degree: degree, tonic: k.tonic, minor: k.minor)
                let roman = Theory.roman(degree: degree, quality: chord.quality)
                let keyName = "\(k.tonic) \(k.minor ? "minor" : "major")"
                if spec.kind == .romanPlay {
                    e = Exercise(id: id, kind: .playChord, prompt: "Play the \(roman) chord in \(keyName).", chord: chord, requireInversion: false,
                                 explanation: "\(roman) in \(keyName) is \(chord.title): \(chord.tones.map { $0.description }.joined(separator: " – ")).")
                } else {
                    let others = [1, 2, 3, 4, 5, 6].map { Theory.diatonicTriad(degree: $0, tonic: k.tonic, minor: k.minor) }.map { $0.symbol }
                    let o = options(correct: chord.symbol, distractors: others, rng: &rng)
                    e = Exercise(id: id, kind: .choice, prompt: "Which chord is \(roman) in \(keyName)?", options: o.options, answer: o.answer,
                                 explanation: "\(roman) in \(keyName) is \(chord.symbol) (\(chord.tones.map { $0.description }.joined(separator: " – "))).")
                }
            case .staffNote:
                let pool = (spec.notes ?? ["C4", "G4", "C5"]).compactMap(SpelledPitch.init)
                guard !pool.isEmpty else { return result }
                let note = rng.pick(pool)
                let clefName = spec.clef ?? "treble"
                let place = Exercise.staffStep(note, clef: clefName)
                let where_ = place < 0 ? "below the staff" : (place > 8 ? "above the staff" : (place % 2 == 0 ? "on line \(place / 2 + 1)" : "in space \(place / 2 + 1)"))
                e = Exercise(id: id, kind: .playNote, prompt: "Play this note.", rootMidi: note.midi,
                             explanation: "That is \(note.description), \(where_) of the \(clefName) staff\(note.midi == 60 ? ": middle C" : "").")
                e.staffNotes = [note.description]; e.clef = clefName
            case .stepSkip:
                let pool = (spec.notes ?? ["C4", "D4", "E4", "F4", "G4", "A4", "B4", "C5"]).compactMap(SpelledPitch.init)
                guard pool.count >= 2 else { return result }
                let a = rng.pick(pool)
                let near = pool.filter { abs(Exercise.staffStep($0, clef: nil) - Exercise.staffStep(a, clef: nil)) <= 2 }
                let b = rng.pick(near)
                let gap = abs(Exercise.staffStep(b, clef: spec.clef) - Exercise.staffStep(a, clef: spec.clef))
                let answers = ["Repeat (the same note)", "Step (next line to next space)", "Skip (line to line, or space to space)"]
                let correct = gap == 0 ? 0 : (gap == 1 ? 1 : 2)
                e = Exercise(id: id, kind: .choice, prompt: "From the first note to the second: repeat, step or skip?", options: answers, answer: correct,
                             explanation: gap == 0 ? "Both notes sit in the same place: a repeat." : (gap == 1 ? "\(a.name) to \(b.name) moves from a line to the next space (or space to line): a step." : "\(a.name) to \(b.name) jumps over one letter: a skip, line to line or space to space."))
                e.staffNotes = [a.description, b.description]; e.clef = spec.clef
            case .scaleNotes:
                let k = parseKey(rng.pick(keys))
                let type: ScaleType = k.minor ? .naturalMinor : .major
                let notes = Theory.scale(k.tonic, type)
                let degree = 1 + Int(rng.next() % 6) + 1
                let correct = notes[degree - 1].description
                let ordinal = ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th"][degree - 1]
                let o = options(correct: correct, distractors: notes.map { $0.description } + [notes[degree - 1].up(letters: 0, semitones: 1).description, notes[degree - 1].up(letters: 0, semitones: -1).description], rng: &rng)
                e = Exercise(id: id, kind: .choice, prompt: "What is the \(ordinal) note of the \(k.tonic) \(type.title) scale?", options: o.options, answer: o.answer,
                             explanation: "\(k.tonic) \(type.title): \(notes.prefix(7).map { $0.description }.joined(separator: " "))." )
            }
            // Avoid asking the same thing twice in a row.
            let signature = "\(e.prompt)|\(e.rootMidi ?? -1)|\(e.semitones ?? -1)|\(e.chord?.symbol ?? "")|\(e.staffNotes ?? [])"
            if signature == lastSignature { continue }
            lastSignature = signature
            result.append(e)
        }
        return result
    }
}

/// A written interval: how many letter names it spans and how many half steps.
struct IntervalType: Hashable {
    let letters: Int          // 0 unison … 7 octave
    let semitones: Int
    let name: String

    static let all: [IntervalType] = [
        .init(letters: 1, semitones: 1, name: "minor second"), .init(letters: 1, semitones: 2, name: "major second"),
        .init(letters: 2, semitones: 3, name: "minor third"), .init(letters: 2, semitones: 4, name: "major third"),
        .init(letters: 3, semitones: 5, name: "perfect fourth"), .init(letters: 3, semitones: 6, name: "augmented fourth"),
        .init(letters: 4, semitones: 6, name: "diminished fifth"), .init(letters: 4, semitones: 7, name: "perfect fifth"),
        .init(letters: 5, semitones: 8, name: "minor sixth"), .init(letters: 5, semitones: 9, name: "major sixth"),
        .init(letters: 6, semitones: 10, name: "minor seventh"), .init(letters: 6, semitones: 11, name: "major seventh"),
        .init(letters: 7, semitones: 12, name: "perfect octave"),
    ]

    /// Roots in the middle of the keyboard, including flats and sharps.
    static let roots: [String] = ["C", "D", "E", "F", "G", "A", "B", "Bb", "Eb", "Ab", "F#", "C#", "Db", "G#"]

    var letterText: String {
        let words = ["the same letter", "two letter names", "three letter names", "four letter names", "five letter names",
                     "six letter names", "seven letter names", "eight letter names"]
        return "\(words[letters]) counting both ends"
    }

    static func earName(semitones: Int) -> String {
        semitones == 6 ? "tritone (augmented fourth or diminished fifth)" : (semitones == 12 ? "octave" : Theory.intervalNamesBySemitones[min(max(semitones, 0), 12)])
    }

    /// A spelled root and the spelled note this interval above it. Skips spellings that would need double sharps or flats.
    static func spell(_ type: IntervalType, rootChoices: [String], rng: inout SeededGenerator) -> (SpelledPitch, SpelledPitch)? {
        for _ in 0..<20 {
            guard let name = NoteName(rng.pick(rootChoices)) else { continue }
            var root = SpelledPitch(step: name.step, alter: name.alter, octave: 4)
            if root.midi > 67 { root.octave = 3 }
            let targetName = name.up(letters: type.letters, semitones: type.semitones)
            guard abs(targetName.alter) <= 1 else { continue }
            let octaves = root.step.advanced(by: type.letters).octaves
            let target = SpelledPitch(step: targetName.step, alter: targetName.alter, octave: root.octave + octaves)
            guard target.midi - root.midi == type.semitones else { continue }
            return (root, target)
        }
        return nil
    }
}

extension GeneratorSpec.Kind {
    /// What one question of a drill asks about, for the drill's own count: "Chord 2 of 6", not "Question 2 of 6",
    /// which read as a contradiction beside the lesson's "Questions answered: 0 of 4" (UX plan 5.7).
    public var itemName: String {
        switch self {
        case .chordPlay, .chordSpell, .earChord, .romanPlay, .romanName: return "Chord"
        case .keySignature: return "Key signature"
        case .intervalName, .intervalPlay, .earInterval: return "Interval"
        case .scaleNotes: return "Scale note"
        case .staffNote: return "Note"
        case .stepSkip: return "Pair of notes"
        }
    }

    /// "Chord 2 of 6".
    public func count(_ position: Int, of total: Int) -> String { "\(itemName) \(position) of \(total)" }
}
