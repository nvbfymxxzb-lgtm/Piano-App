import MusicModel
import PracticeEngine
import TheoryKit

/// What the practice screen's hint box says at one measure: the chord being played, what it does in the key, the
/// chords of the line it belongs to, and one tip for remembering them. Worked out once per song from the chord
/// names the app prints above the music; a song without those gets its key instead. Automated: no teacher wrote these.
public struct HarmonyHint: Equatable, Sendable {
    /// "C major", or "C major, then G major" when the chord changes inside the measure. For a song without chord
    /// names, the key: "Key of G major".
    public var title: String
    /// The chord's number in the key ("I", "V7", "vi"), when it is one of the key's own chords.
    public var roman: String?
    /// What the chord does: "Home chord of C major." or "Pulls back home to C."
    public var role: String
    /// The chords of the four-measure line, repeats run together: "C → G → C → F".
    public var pattern: String?
    /// The bars that line covers, for the label before the pattern: "Bars 5–8".
    public var patternBars: String?
    /// One memory tip: a line that repeats an earlier one, or which notes stay for the next chord.
    public var tip: String?
    /// One fingering tip for the measure (`FingeringTips`): a hand move, a thumb passing under, or a chord's fingers.
    /// The practice screen replaces it with the first of `fingeringTips` that suits the passage and hand.
    public var fingering: String?
    /// Every fingering tip for the measure, best first.
    public var fingeringTips: [FingeringTip]
    /// The tip `fingering` gives, with its hand and picture. Set and replaced together with `fingering`.
    public var fingeringTip: FingeringTip?
    /// The hint as pictures, for a glance from the bench; the sentences above stay for VoiceOver.
    public var picture: HintPicture

    public init(title: String, roman: String? = nil, role: String, pattern: String? = nil, patternBars: String? = nil,
                tip: String? = nil, fingering: String? = nil, fingeringTips: [FingeringTip] = [],
                picture: HintPicture = HintPicture()) {
        self.title = title; self.roman = roman; self.role = role; self.pattern = pattern; self.patternBars = patternBars
        self.tip = tip; self.fingering = fingering; self.fingeringTips = fingeringTips; self.picture = picture
    }

    /// Shows `tip` (or none) as the measure's fingering, words and picture together.
    public mutating func showFingering(_ tip: FingeringTip?) {
        fingeringTip = tip
        fingering = tip?.text
    }
}

/// What a chord does in its key, as an icon on the hint strip (the words are `HarmonyHint.role`).
public enum ChordRole: String, Equatable, Sendable {
    /// The key's home chord (I, or i in a minor key).
    case home
    /// V or V7: pulls back home.
    case leadsHome
    /// IV (iv in minor).
    case four
    /// vi in a major key, III in a minor key: shares two notes with home.
    case partner
    /// Another of the key's own chords.
    case other
    /// A chord from outside the key.
    case borrowed
    /// No chord names: the hint is about the key.
    case key
}

/// A harmony hint as pictures: a small keyboard with the chord's notes, an icon for what the chord does, the line's
/// chords as chips with this measure's lit, and the next chord with the notes the hand keeps. Changes per measure only.
public struct HintPicture: Equatable, Sendable {
    /// Notes to mark on a one-octave keyboard, as pitch classes (0 is C): the chord's notes, root first, or for a song
    /// without chord names the key signature's sharps or flats.
    public var marked: [Int]
    /// The chord's root, drawn stronger. Nil for a key.
    public var root: Int?
    public var role: ChordRole
    /// The four-bar line's chords as short names ("C", "G7", "Am"), when it has more than one.
    public var line: [String]
    /// Which of `line` sound in this measure.
    public var now: [Int]
    /// The next different chord ("G7"), and the notes this chord shares with it ("G").
    public var next: String?
    public var keep: [String]
    /// The earlier bars ("Bars 1–4") this line's chords repeat.
    public var sameAs: String?

    public init(marked: [Int] = [], root: Int? = nil, role: ChordRole = .key, line: [String] = [], now: [Int] = [],
                next: String? = nil, keep: [String] = [], sameAs: String? = nil) {
        self.marked = marked; self.root = root; self.role = role; self.line = line; self.now = now
        self.next = next; self.keep = keep; self.sameAs = sameAs
    }
}

public enum HarmonyHints {
    /// Measures per line of the pattern.
    public static let lineLength = 4

    /// One hint per measure index (pickup included), with that measure's fingering tip.
    /// `level`: the piece's level, for which hand changes are said as moves (`HandPlaces.Rules`).
    public static func make(score: Score, chordNames: [(position: ScorePosition, chord: ChordSpec)],
                            handSize: HandSize = .average, level: Int? = nil) -> [Int: HarmonyHint] {
        var out = harmony(score: score, chordNames: chordNames)
        for (measure, tips) in FingeringTips.all(score: score, handSize: handSize, level: level) {
            out[measure]?.fingeringTips = tips
            out[measure]?.showFingering(tips.first)
        }
        return out
    }

    static func harmony(score: Score, chordNames: [(position: ScorePosition, chord: ChordSpec)]) -> [Int: HarmonyHint] {
        var out: [Int: HarmonyHint] = [:]
        guard !score.measures.isEmpty else { return out }
        if chordNames.isEmpty {
            for m in score.measures { out[m.index] = keyHint(fifths: m.keyFifths, minor: m.minor) }
            return out
        }
        // Chord labels identify spans of notes, with no duration beyond their measure.
        // A measure with no label may have different harmony from the one before it.
        var starting: [Int: [ChordSpec]] = [:]
        for c in chordNames { starting[c.position.measureIndex, default: []].append(c.chord) }
        func chords(in m: Int) -> [ChordSpec] { starting[m] ?? [] }

        // Lines of four measures, counted from the first full measure.
        let firstFull = score.measures.first { !$0.isPickup }?.index ?? 0
        func line(of m: Int) -> Int { max(0, m - firstFull) / lineLength }
        var lines: [Int: [String]] = [:]
        // Which of its line's chords each measure plays, for the lit chip.
        var nowIndex: [Int: [Int]] = [:]
        for m in score.measures {
            let l = line(of: m.index)
            for c in chords(in: m.index) {
                let s = shortName(c)
                if lines[l]?.last != s { lines[l, default: []].append(s) }
                let i = (lines[l]?.count ?? 1) - 1
                if nowIndex[m.index]?.last != i { nowIndex[m.index, default: []].append(i) }
            }
        }
        // The first earlier line with the same chords, for "same as bars …".
        var sameAs: [Int: Int] = [:]
        let incompleteLines = Set(score.measures.filter { !$0.isPickup && starting[$0.index] == nil }.map { line(of: $0.index) })
        for l in lines.keys.sorted() {
            guard let seq = lines[l], seq.count > 1, !incompleteLines.contains(l) else { continue }
            if let earlier = lines.keys.sorted().first(where: { $0 < l && !incompleteLines.contains($0) && lines[$0] == seq }) {
                sameAs[l] = earlier
            }
        }
        // Each line's chords, and its first and last full measures' numbers, gathered in one pass (they were looked up
        // again for every measure, which a long piece pays for many times over).
        var lineChords: [Int: [ChordSpec]] = [:]
        var lineBars: [Int: (first: String, last: String)] = [:]
        for m in score.measures {
            let l = line(of: m.index)
            lineChords[l, default: []].append(contentsOf: chords(in: m.index))
            if !m.isPickup { lineBars[l] = (lineBars[l]?.first ?? m.number, m.number) }
        }
        func measureNumbers(ofLine l: Int) -> String {
            guard let (a, b) = lineBars[l] else { return "" }
            return a == b ? "bar \(a)" : "bars \(a)–\(b)"
        }
        // The key of each line, for each key signature found in it.
        struct LineKey: Hashable { var line: Int; var fifths: Int; var minor: Bool }
        var keys: [LineKey: Key] = [:]

        for m in score.measures {
            let here = chords(in: m.index)
            guard let first = here.first else { out[m.index] = keyHint(fifths: m.keyFifths, minor: m.minor); continue }
            let written = Key(fifths: m.keyFifths, minor: m.minor)
            let lineKey = LineKey(line: line(of: m.index), fifths: m.keyFifths, minor: m.minor)
            let key = keys[lineKey] ?? localKey(written: written, chords: lineChords[lineKey.line] ?? [])
            keys[lineKey] = key
            var titles: [String] = []
            for c in here where titles.last != c.title { titles.append(c.title) }
            // The single role chip and its picture describe the opening chord.
            let roman = key.roman(of: first)
            let l = line(of: m.index)
            let pattern = (lines[l]?.count ?? 0) > 1 ? lines[l]!.joined(separator: " → ") : nil
            var tip: String?
            let (role, roleText) = key.describe(first)
            var picture = HintPicture(marked: first.tones.map(\.pitchClass), root: first.rootName.pitchClass, role: role,
                                      line: pattern == nil ? [] : lines[l] ?? [], now: pattern == nil ? [] : nowIndex[m.index] ?? [])
            if let earlier = sameAs[l] {
                tip = "Same chords as \(measureNumbers(ofLine: earlier)): play this line the same way."
                picture.sameAs = capitalized(measureNumbers(ofLine: earlier))
            } else if let next = nextChord(after: m.index, current: here.last!, score: score, chords: chords) {
                let kept = keptNotes(from: here.last!, to: next)
                tip = commonToneTip(to: next, kept: kept)
                picture.next = shortName(next)
                picture.keep = kept
            }
            out[m.index] = HarmonyHint(title: titles.joined(separator: ", then "),
                                       roman: roman,
                                       role: (key.fifths != written.fifths ? "The music has moved to \(key.name). " : "") + roleText,
                                       pattern: pattern,
                                       patternBars: pattern == nil ? nil : capitalized(measureNumbers(ofLine: l)), tip: tip,
                                       picture: picture)
        }
        return out
    }

    // MARK: Pieces

    /// The key a four-bar line is in. Usually the key signature's; but when at least half of the line's chords (three or more in all) fall outside it
    /// and every one of them belongs to a key one sharp or flat away (same major or minor), the music has moved there
    /// without a new key signature (audit B10), and the numbers and roles follow that key.
    static func localKey(written: Key, chords: [ChordSpec]) -> Key {
        guard chords.count >= 3 else { return written }
        let outside = chords.filter { !written.isOwn($0) }.count
        guard outside * 2 >= chords.count else { return written }
        for f in [written.fifths + 1, written.fifths - 1] where (-7...7).contains(f) {
            let k = Key(fifths: f, minor: written.minor)
            if chords.allSatisfy(k.isOwn) { return k }
        }
        return written
    }

    static func capitalized(_ s: String) -> String? { s.isEmpty ? nil : s.prefix(1).uppercased() + s.dropFirst() }

    static func shortName(_ c: ChordSpec) -> String { c.rootName.description + c.quality.symbolSuffix }

    static func nextChord(after m: Int, current: ChordSpec, score: Score, chords: (Int) -> [ChordSpec]) -> ChordSpec? {
        for later in score.measures where later.index > m {
            let known = chords(later.index)
            guard !known.isEmpty else { return nil }
            if let next = known.first(where: { $0.pitchClasses != current.pitchClasses }) { return next }
        }
        return nil
    }

    /// Which notes the hand can keep for the next chord: the easiest way to remember a change.
    static func keptNotes(from a: ChordSpec, to b: ChordSpec) -> [String] {
        a.tones.filter { b.pitchClasses.contains($0.pitchClass) }.map { $0.description }
    }

    static func commonToneTip(from a: ChordSpec, to b: ChordSpec) -> String {
        commonToneTip(to: b, kept: keptNotes(from: a, to: b))
    }

    /// Only what the chords themselves tell. It said "Keep A and C; only the other note moves.", but what the hand plays
    /// of a chord, and where, is not known here.
    static func commonToneTip(to b: ChordSpec, kept: [String]) -> String {
        guard let last = kept.last else { return "Next chord: \(b.title). It shares no notes with this one." }
        let names = kept.count == 1 ? last : kept.dropLast().joined(separator: ", ") + " and " + last
        return "Next chord: \(b.title). It shares \(names) with this one."
    }

    static func keyHint(fifths: Int, minor: Bool) -> HarmonyHint {
        let key = Key(fifths: fifths, minor: minor)
        return HarmonyHint(title: "Key of \(key.name)", role: key.signatureText,
                           tip: "Listen for where the tune comes home to \(key.tonic.description).",
                           picture: HintPicture(marked: key.signatureNotes, role: .key))
    }

    /// A key from its signature.
    struct Key {
        let tonic: NoteName
        let minor: Bool
        let fifths: Int

        init(fifths: Int, minor: Bool) {
            let majors = ["Cb", "Gb", "Db", "Ab", "Eb", "Bb", "F", "C", "G", "D", "A", "E", "B", "F#", "C#"]
            let minors = ["Ab", "Eb", "Bb", "F", "C", "G", "D", "A", "E", "B", "F#", "C#", "G#", "D#", "A#"]
            let i = min(max(fifths + 7, 0), 14)
            self.tonic = NoteName(minor ? minors[i] : majors[i]) ?? NoteName(.c)
            self.minor = minor
            self.fifths = fifths
            let steps = minor ? [0, 2, 3, 5, 7, 8, 10, 11] : [0, 2, 4, 5, 7, 9, 11]
            let home = tonic.pitchClass
            self.scale = Set(steps.map { (home + $0) % 12 })
        }

        var name: String { "\(tonic) \(minor ? "minor" : "major")" }

        var signatureText: String {
            let sharps = ["F", "C", "G", "D", "A", "E", "B"], flats = ["B", "E", "A", "D", "G", "C", "F"]
            if fifths == 0 { return "No sharps or flats: white keys, unless a note shows a sign." }
            let list = fifths > 0 ? sharps.prefix(fifths).map { $0 + "♯" } : flats.prefix(-fifths).map { $0 + "♭" }
            if list.count == 1 { return "Every \(list[0].dropLast()) is played as \(list[0])." }
            return "Black keys from the key signature: \(list.joined(separator: ", "))."
        }

        /// The notes the key signature changes, as pitch classes (F sharp is 6), in signature order.
        var signatureNotes: [Int] {
            fifths > 0 ? Array([6, 1, 8, 3, 10, 5, 0].prefix(fifths)) : Array([10, 3, 8, 1, 6, 11, 4].prefix(-fifths))
        }

        /// Semitones from the key's home note to the chord's root.
        func degree(of c: ChordSpec) -> Int { (c.rootName.pitchClass - tonic.pitchClass + 12) % 12 }

        /// The key's own notes: the major scale, or for a minor key the natural minor with its raised 7th (the 7th that
        /// makes V a major chord).
        /// Worked out once, in `init`: every chord is checked against it.
        let scale: Set<Int>

        /// Every note of the chord belongs to the key.
        func isOwn(_ c: ChordSpec) -> Bool { c.pitchClasses.isSubset(of: scale) }

        /// The chord's number, only for one of the key's own chords: a borrowed chord gets none.
        func roman(of c: ChordSpec) -> String? {
            guard isOwn(c) else { return nil }
            let table: [Int: String] = minor
                ? [0: "I", 2: "II", 3: "III", 5: "IV", 7: "V", 8: "VI", 10: "VII", 11: "VII"]
                : [0: "I", 2: "II", 4: "III", 5: "IV", 7: "V", 9: "VI", 11: "VII", 10: "♭VII"]
            guard var r = table[degree(of: c)] else { return nil }
            switch c.quality {
            case .minor, .minor7: r = r.lowercased()
            case .diminished, .diminished7: r = r.lowercased() + "°"
            case .halfDiminished7: r = r.lowercased() + "ø"
            case .augmented: r += "+"
            case .major, .dominant7, .major7: break
            }
            // A major seventh is written "maj7", so it is not read as the dominant seventh "7".
            if c.quality == .major7 { r += "maj7" } else if c.quality.isSeventh { r += "7" }
            return r
        }

        func role(of c: ChordSpec) -> String { describe(c).1 }

        /// What the chord does in the key: the icon and the sentence.
        func describe(_ c: ChordSpec) -> (ChordRole, String) {
            let home = HarmonyHints.shortName(ChordSpec(root: tonic.ascii, quality: minor ? .minor : .major))
            // A role only when the chord is the type the key gives that note: D7 in D major leads away, not home.
            let isMinorType = [.minor, .minor7].contains(c.quality)
            let isMajorType = [.major, .major7].contains(c.quality)
            let homeType = minor ? isMinorType : isMajorType
            switch degree(of: c) {
            case 0 where homeType: return (.home, "Home chord of \(name).")
            case 7 where c.quality == .major || c.quality == .dominant7: return (.leadsHome, "Pulls back home to \(home).")
            case 5 where homeType: return (.four, "Built on the 4th note of the scale; it often leads back to \(home).")
            case 9 where !minor && isMinorType, 3 where minor && isMajorType:
                return (.partner, "Partner of the home chord \(home): they share two notes.")
            default:
                if let r = roman(of: c) { return (.other, "Chord \(r) in \(name).") }
                return (.borrowed, "Borrowed from outside \(name).")
            }
        }
    }
}
